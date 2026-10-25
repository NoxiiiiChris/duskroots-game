class_name SpellKinds
extends RefCounted
## Which behaviour each kind of spell has (spells.md §7; user 2026-10-17: base
## classes and kinds that inherit them): the data's "kind" names one class
## below Spell. A new spell of a known kind is a data entry only; a new kind
## is a subclass of InstantSpell, ChargedSpell, HeldSpell or UltimateSpell
## named here. One behaviour per spell id, built on first use and shared (they
## hold no state); a resolved spec's behaviour is its own (`of`).

static var _made: Dictionary = {}

## The class of `kind`, or null for a kind without one (a match: class names
## are no constant expression for a const table).
static func script_of(kind: String) -> GDScript:
	match kind:
		"bolt": return BoltSpell
		"line": return LineSpell
		"shield": return ShieldSpell
		"cone": return ConeSpell
		"slam_area": return AreaSlamSpell
		"ring": return RingSpell
		"beast": return BeastSpell
	return null

## Whether the game has a behaviour for `kind`.
static func has(kind: String) -> bool:
	return script_of(kind)!=null

## The behaviour of `spec`, or null for a kind without one. A spell's own data
## (SpellBook's spec) shares one behaviour per id; a resolved spec (a caster's
## focus form and modifiers, SpellResolver) gets one of its own and never
## replaces the shared one, so no caster's values reach another's cast.
static func of(spec: SpellSpec) -> Spell:
	if spec==null or not has(spec.kind): return null
	if spec!=SpellBook.spec(spec.id): return script_of(spec.kind).new(spec)
	var made: Spell = _made.get(spec.id)
	if made==null or made.spec!=spec:
		made = script_of(spec.kind).new(spec)
		_made[spec.id] = made
	return made

## Forgets the behaviours (SpellBook.reset; tests).
static func reset() -> void:
	_made.clear()
