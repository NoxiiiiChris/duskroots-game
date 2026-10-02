"""GDScript pass 2: walk every function body and turn what it touches into edges.

Resolution has three levels, strongest first: declared or constructed types,
a member name that only one user type carries (`app.audio`), and a method name
that exactly one function in the project has. The last one never fires for a
name that is also seen as an engine method somewhere in the code.
"""
from __future__ import annotations

from tree_sitter import Node

from gd_parse import (ClassFacts, FuncFacts, RES_PREFIX, line_of, literal_text, read_params,
                      res_to_repo_path)
from gd_project import Builtin, Project, SignalRef
from gd_registry import Registry
from graph_model import SCORE_EXTRACTED, SCORE_REASONABLE, SCORE_STRONG

LOAD_CALLS = {'preload', 'load'}
GROUP_JOIN_CALLS = {'add_to_group'}
GROUP_QUERY_CALLS = {'remove_from_group', 'is_in_group', 'get_nodes_in_group',
                     'get_first_node_in_group', 'call_group', 'has_group'}
SHADER_PARAM_CALLS = {'set_shader_parameter', 'get_shader_parameter',
                      'set_instance_shader_parameter', 'get_instance_shader_parameter'}
GLOBAL_UNIFORM_CALLS = {'global_shader_parameter_set', 'global_shader_parameter_get'}
# Calls that name a method in a string.
DYNAMIC_CALLS = {'has_method', 'call', 'call_deferred', 'callv'}
# Input and InputMap methods take the action name as a string (`is_action_pressed`, `add_action`).
ACTION_CALL_MARKERS = ('action', 'get_vector', 'get_axis')
_EXPRESSIONS = {'identifier', 'attribute', 'call', 'binary_operator',
                'parenthesized_expression', 'await_expression'}
# Engine types of literals: `", ".join(parts)` is a String method, not a user function.
_LITERAL_TYPES = {'string': 'String', 'string_name': 'StringName', 'array': 'Array',
                  'dictionary': 'Dictionary', 'integer': 'int', 'float': 'float'}


def _is_callable_invocation(node: Node, script) -> bool:
    """`callback.call("text")` on an untyped receiver invokes a Callable; its string
    argument is data, not a method name."""
    return (node.type == 'attribute_call' and bool(node.named_children)
            and script.text(node.named_children[0]) in ('call', 'callv'))


class Resolver:
    """Runs pass 2 over the whole project and settles what needs every script first."""

    def __init__(self, project: Project, registry: Registry) -> None:
        self.project = project
        self.builder = project.builder
        self.registry = registry
        # Method names seen on an engine-typed receiver, or called bare without a
        # user definition: never resolved by name alone.
        self.engine_methods: set[str] = set()
        self.deferred: list[tuple[str, str, int, str, str, str]] = []

    def run(self) -> None:
        project = self.project
        for cls in project.all_classes():
            Walker(self, cls, project.anchor_id(cls)).walk_class_level()
            for func in cls.funcs.values():
                Walker(self, cls, project.func_id(func)).walk_function(func)
        for source, path, line, name, relation, context in self.deferred:
            candidates = project.funcs_by_name.get(name, [])
            if len(candidates) == 1 and name not in self.engine_methods:
                self.builder.add_edge(source, project.func_id(candidates[0]), relation, path, line,
                                      SCORE_REASONABLE, context)


class Walker:
    def __init__(self, resolver: Resolver, cls: ClassFacts, source: str) -> None:
        self.resolver = resolver
        self.project = resolver.project
        self.registry = resolver.registry
        self.script = cls.script
        self.cls = cls
        self.source = source
        self.scope: dict[str, object] = {}
        self.score = SCORE_EXTRACTED
        self.muted = 0

    # ------------------------------------------------------------- entry points

    def walk_class_level(self) -> None:
        for statement in self.cls.statements:
            for child in statement.named_children:
                self.walk(child)

    def walk_function(self, func: FuncFacts) -> None:
        self._declare_params(func.params, func.node)
        if func.return_type:
            self._reference_types(func.return_type, func.node)
        body = func.node.child_by_field_name('body')
        if body is not None:
            self.walk(body)

    # ---------------------------------------------------------------- traversal

    def walk(self, node: Node) -> None:
        kind = node.type
        if kind in _EXPRESSIONS:
            self.infer(node)
        elif kind in ('variable_statement', 'const_statement'):
            self._declare_local(node)
        elif kind == 'lambda':
            self._walk_lambda(node)
        elif kind == 'for_statement':
            self._walk_for(node)
        elif kind == 'pattern_binding':
            for name in node.named_children:
                self.scope[self.script.text(name)] = None
        elif kind == 'type':
            self._reference_types(self.script.text(node), node)
        elif kind in ('string', 'string_name'):
            self._literal(node)
        else:
            for child in node.named_children:
                self.walk(child)

    def infer(self, node: Node):
        """Walk an expression and return its type when it is knowable."""
        kind = node.type
        if kind == 'identifier':
            return self._identifier(node)
        if kind == 'attribute':
            return self._chain(node)
        if kind == 'call':
            return self._bare_call(node)
        if kind == 'binary_operator':
            return self._binary(node)
        if kind in ('parenthesized_expression', 'await_expression'):
            result = None
            for child in node.named_children:
                result = self.infer(child)
            if kind == 'await_expression' and isinstance(result, SignalRef):
                self._edge(self.project.signal_id(result.owner, result.name), 'references', node,
                           context='signal_await')
            return result
        self.walk(node)
        return Builtin(_LITERAL_TYPES[kind]) if kind in _LITERAL_TYPES else None

    def _quiet_infer(self, node: Node):
        """Type of an expression without emitting edges for it (it is walked elsewhere)."""
        self.muted += 1
        try:
            return self.infer(node)
        finally:
            self.muted -= 1

    def _edge(self, target: str | None, relation: str, node: Node, score: float | None = None,
              context: str | None = None, source: str | None = None) -> None:
        if self.muted or not target:
            return
        self.resolver.builder.add_edge(source or self.source, target, relation, self.script.path,
                                       line_of(node), self.score if score is None else score, context)

    # ------------------------------------------------------------- declarations

    def _declare_params(self, params: dict[str, str | None], node: Node) -> None:
        for name, declared in params.items():
            if declared:
                self._reference_types(declared, node)
            self.scope[name] = self.project.resolve_type(declared, self.cls)

    def _declare_local(self, node: Node) -> None:
        name_node = node.child_by_field_name('name')
        type_node = node.child_by_field_name('type')
        value = node.child_by_field_name('value')
        declared = None
        if type_node is not None and type_node.type == 'type':
            text = self.script.text(type_node)
            self._reference_types(text, type_node)
            declared = self.project.resolve_type(text, self.cls)
        inferred = self.infer(value) if value is not None else None
        if name_node is not None:
            self.scope[self.script.text(name_node)] = declared if declared is not None else inferred

    def _walk_for(self, node: Node) -> None:
        """The loop variable is a new name: it must not resolve to a member or function."""
        variable = node.child_by_field_name('left')
        type_node = node.child_by_field_name('type')
        iterable = node.child_by_field_name('right')
        body = node.child_by_field_name('body')
        declared = None
        if type_node is not None and type_node.type == 'type':
            text = self.script.text(type_node)
            self._reference_types(text, type_node)
            declared = self.project.resolve_type(text, self.cls)
        if iterable is not None:
            self.infer(iterable)
        saved = dict(self.scope)
        if variable is not None:
            self.scope[self.script.text(variable)] = declared
        if body is not None:
            self.walk(body)
        self.scope = saved

    def _walk_lambda(self, node: Node) -> None:
        saved = dict(self.scope)
        parameters = node.child_by_field_name('parameters')
        self._declare_params(read_params(self.script, parameters), node)
        for child in node.named_children:
            if child != parameters and child.type != 'type':
                self.walk(child)
        self.scope = saved

    def _reference_types(self, text: str, node: Node) -> None:
        for name in self.project.type_names(text):
            cls = self.project.resolve_class(name, self.cls)
            if cls is not None and cls is not self.cls:
                self._edge(self.project.anchor_id(cls), 'references', node, SCORE_EXTRACTED, 'type')

    # -------------------------------------------------------------- expressions

    def _identifier(self, node: Node):
        name = self.script.text(node)
        project = self.project
        if name in self.scope:
            return self.scope[name]
        if name == 'self':
            return self.cls
        if name == 'super':
            return project.parent(self.cls)
        if project.has_member(self.cls, name):
            return project.member_type(self.cls, name)
        signal = project.find_signal(self.cls, name)
        if signal is not None:
            return signal
        found = project.find_const(self.cls, name)
        if found is not None:
            const = found[0]
            if const.kind == 'preload' and const.text in project.scripts:
                return self._class_reference(project.scripts[const.text].root, node)
            return Builtin('String') if const.kind == 'string' else None
        func = project.find_func(self.cls, name)
        if func is not None:
            self._edge(project.func_id(func), 'references', node, SCORE_EXTRACTED, 'callable')
            return None
        cls = project.resolve_class(name, self.cls)
        if cls is not None:
            return self._class_reference(cls, node)
        return Builtin(name) if name[:1].isupper() and not name.isupper() else None

    def _class_reference(self, cls: ClassFacts, node: Node) -> ClassFacts:
        if cls is not self.cls:
            self._edge(self.project.anchor_id(cls), 'references', node, SCORE_EXTRACTED, 'class')
        return cls

    def _binary(self, node: Node):
        left = node.child_by_field_name('left')
        right = node.child_by_field_name('right')
        operators = {child.type for child in node.children if child != left and child != right}
        if left is not None:
            self.infer(left)
        if right is None:
            return None
        if 'as' in operators:
            text = self.script.text(right)
            self._reference_types(text, right)
            return self.project.resolve_type(text, self.cls)
        self.infer(right)
        return None

    def _chain(self, node: Node):
        """`a.b.c(d).e`: follow the type from segment to segment."""
        children = node.named_children
        saved, self.score = self.score, SCORE_EXTRACTED
        current = self.infer(children[0])
        for member in children[1:]:
            if member.type == 'identifier':
                current = self._member(current, self.script.text(member), member)
            elif member.type == 'attribute_call':
                current = self._method(current, member)
            else:
                # `a.b[i]`: the first child is the member name, the rest the index.
                for child in member.named_children[1:]:
                    self.walk(child)
                current = None
        self.score = saved
        return current

    def _member(self, current, name: str, node: Node):
        project = self.project
        if isinstance(current, ClassFacts):
            inner = project.member_class(current, name)
            if inner is not None:
                self._edge(project.anchor_id(inner), 'references', node, context='class')
                return inner
            signal = project.find_signal(current, name)
            if signal is not None:
                return signal
            if project.has_member(current, name):
                return project.member_type(current, name)
            func = project.find_func(current, name)
            if func is not None:
                self._edge(project.func_id(func), 'references', node, context='callable')
            return None
        if isinstance(current, SignalRef):
            # `sig.emit.call_deferred()`: the emit is taken as a callable, and will run.
            if name == 'emit':
                self._edge(project.signal_id(current.owner, current.name), 'calls', node,
                           context='signal_emit')
            return None
        if current is None or (isinstance(current, Builtin) and current.name in project.scriptable_bases):
            member_class = project.member_class_by_name.get(name)
            if member_class is not None:
                self.score = min(self.score, SCORE_STRONG)
                return member_class
            owners = project.signals_by_name.get(name, [])
            if len(owners) == 1:
                self.score = min(self.score, SCORE_STRONG)
                return SignalRef(owners[0], name)
        return None

    def _method(self, current, member: Node):
        name = self.script.text(member.named_children[0])
        arguments = member.child_by_field_name('arguments')
        args = arguments.named_children if arguments is not None else []
        project = self.project
        consumed = self._special_method(current, name, args, member)
        for arg in args:
            self.walk(arg)
        if consumed or isinstance(current, SignalRef):
            return None
        if name == 'new':
            if isinstance(current, ClassFacts):
                self._edge(project.anchor_id(current), 'references', member, context='instantiate')
                self._edge(self._find_func_id(current, '_init'), 'calls', member)
            return current
        if isinstance(current, ClassFacts):
            func = project.find_func(current, name)
            if func is None:
                self.resolver.engine_methods.add(name)
                return None
            self._edge(project.func_id(func), 'calls', member)
            return project.resolve_type(func.return_type, func.owner)
        if isinstance(current, Builtin) and current.name not in project.scriptable_bases:
            self.resolver.engine_methods.add(name)
        else:
            self._defer(name, member, 'calls', 'by_name')
        return None

    def _bare_call(self, node: Node):
        callee = node.named_children[0] if node.named_children else None
        arguments = node.child_by_field_name('arguments')
        args = arguments.named_children if arguments is not None else []
        if callee is None or callee.type != 'identifier':
            for child in node.named_children:
                self.walk(child)
            return None
        name = self.script.text(callee)
        project = self.project
        result = None
        if name in LOAD_CALLS:
            result = self._load(args, node, name)
        elif name == 'Callable' and len(args) > 1:
            self._dynamic(self._quiet_infer(args[0]), args[1:], node)
        elif not self._special_method(self.cls, name, args, node):
            func = project.find_func(self.cls, name)
            if func is not None:
                self._edge(project.func_id(func), 'calls', node, SCORE_EXTRACTED)
                result = project.resolve_type(func.return_type, func.owner)
            else:
                self.resolver.engine_methods.add(name)
                # `Vector3(1, 2, 3)`: an engine constructor, and what it returns.
                result = Builtin(name) if name[:1].isupper() else None
        for arg in args:
            self.walk(arg)
        return result

    def _find_func_id(self, cls: ClassFacts, name: str) -> str | None:
        func = self.project.find_func(cls, name)
        return self.project.func_id(func) if func is not None else None

    def _defer(self, name: str, node: Node, relation: str, context: str) -> None:
        if not self.muted:
            self.resolver.deferred.append(
                (self.source, self.script.path, line_of(node), name, relation, context))

    # ------------------------------------------------------- engine conventions

    def _special_method(self, current, name: str, args: list[Node], node: Node) -> bool:
        """Engine calls whose string or callable argument carries the real link.
        Returns True when the call is fully handled (signal connect and emit)."""
        if isinstance(current, SignalRef) and name in ('connect', 'emit'):
            signal = self.project.signal_id(current.owner, current.name)
            if name == 'emit':
                self._edge(signal, 'calls', node, context='signal_emit')
            else:
                self._connect(signal, args, node)
            return True
        if not args:
            return False
        if name in GROUP_JOIN_CALLS or name in GROUP_QUERY_CALLS:
            self._group(args[0], node, joins=name in GROUP_JOIN_CALLS)
        elif name in SHADER_PARAM_CALLS or name in GLOBAL_UNIFORM_CALLS:
            uniform = literal_text(self.script, args[0])
            if uniform and not self.muted:
                self.registry.shader_param_use(self.source, self.script.path, line_of(node), uniform,
                                               is_global=name in GLOBAL_UNIFORM_CALLS)
        elif name in DYNAMIC_CALLS:
            self._dynamic(current, args, node)
        elif any(marker in name for marker in ACTION_CALL_MARKERS):
            for arg in args:
                action = self.registry.action_id(literal_text(self.script, arg))
                self._edge(action, 'uses', node, SCORE_EXTRACTED, 'input_action')
        return False

    def _connect(self, signal: str, args: list[Node], node: Node) -> None:
        self._edge(signal, 'references', node, context='signal_connect')
        if not args:
            return
        handler = self._callable_target(args[0])
        # A lambda handler lives in the connecting function itself.
        listener = handler or (self.source if args[0].type == 'lambda' else None)
        self._edge(listener, 'indirect_call', node, context='signal_listener', source=signal)

    def _callable_target(self, expression: Node) -> str | None:
        """The function a callable expression names: `_on_x`, `_on_x.bind(..)`, `obj.method`."""
        project = self.project
        if expression.type == 'identifier':
            return self._find_func_id(self.cls, self.script.text(expression))
        if expression.type != 'attribute':
            return None
        first, *members = expression.named_children
        if first.type == 'identifier':
            own = self._find_func_id(self.cls, self.script.text(first))
            if own is not None:
                return own
        receiver = self._quiet_infer(first)
        for member in members:
            if member.type != 'identifier' or not isinstance(receiver, ClassFacts):
                return None
            method = project.find_func(receiver, self.script.text(member))
            if method is not None:
                return project.func_id(method)
            receiver = project.member_type(receiver, self.script.text(member))
        return None

    def _group(self, argument: Node, node: Node, joins: bool) -> None:
        name, origin = self._string_value(argument)
        if name is None:
            return
        path, line = origin or (self.script.path, line_of(node))
        group = self.registry.group_id(name, path, line, defined=origin is not None)
        if joins:
            self._edge(group, 'uses', node, SCORE_EXTRACTED, 'group_join')
        else:
            self._edge(group, 'references', node, SCORE_EXTRACTED, 'group_query')

    def _dynamic(self, receiver, args: list[Node], node: Node) -> None:
        """`has_method("x")`, `call("x")`, `Callable(obj, "x")`, and `"_tick_" + state`."""
        project = self.project
        argument = args[0]
        name = literal_text(self.script, argument)
        if name is not None:
            if isinstance(receiver, ClassFacts):
                self._edge(self._find_func_id(receiver, name), 'indirect_call', node, context='dynamic')
            elif not _is_callable_invocation(node, self.script):
                self._defer(name, node, 'indirect_call', 'dynamic')
            return
        if argument.type != 'binary_operator' or not isinstance(receiver, ClassFacts):
            return
        prefix = literal_text(self.script, argument.child_by_field_name('left'))
        if not prefix:
            return
        for cls in project.family(receiver):
            for func in cls.funcs.values():
                if func.name.startswith(prefix):
                    self._edge(project.func_id(func), 'indirect_call', node, SCORE_REASONABLE,
                               'dynamic_prefix')

    def _load(self, args: list[Node], node: Node, call: str):
        if not args:
            return None
        path, _ = self._string_value(args[0])
        if not path or not path.startswith(RES_PREFIX):
            return None
        repo_path = res_to_repo_path(path)
        self._edge(self.registry.file_node(repo_path), 'imports_from', node, SCORE_EXTRACTED, call)
        script = self.project.scripts.get(repo_path)
        return script.root if script is not None else None

    def _literal(self, node: Node) -> None:
        text = literal_text(self.script, node)
        if not text:
            return
        if text.startswith(RES_PREFIX):
            target = self.registry.file_node(res_to_repo_path(text))
            self._edge(target, 'references', node, SCORE_EXTRACTED, 'path')
        else:
            self._edge(self.registry.data_id(text), 'uses', node, SCORE_EXTRACTED, 'data_id')

    def _string_value(self, expression: Node) -> tuple[str | None, tuple[str, int] | None]:
        """A string argument, literal or through a constant: (value, (file, line) of the constant)."""
        text = literal_text(self.script, expression)
        if text is not None:
            return text, None
        project = self.project
        found = None
        if expression.type == 'identifier':
            name = self.script.text(expression)
            if name not in self.scope:
                found = project.find_const(self.cls, name)
        elif expression.type == 'attribute':
            parts = [self.script.text(child) for child in expression.named_children]
            if all(child.type == 'identifier' for child in expression.named_children):
                owner = project.resolve_class('.'.join(parts[:-1]), self.cls)
                if owner is not None:
                    found = project.find_const(owner, parts[-1])
        if found is not None and found[0].kind == 'string':
            return found[0].text, (found[1].path, found[0].line)
        return None, None
