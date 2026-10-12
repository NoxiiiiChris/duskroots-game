# Draft for the Godot issue tracker: GDScript's exit cleanup stops early and leaves scripts uncleared

Status: draft, not sent (the user sends it, or releases it to be sent). Found
on 2026-10-12 while three of this game's tests printed leak errors at exit;
the patch is kept as `tools/perf/godot-4.6-gdscript-finish-cleanup.patch`
and is part of the repository's engine build (plan, package 6e).

## Title

GDScript: `GDScriptLanguage::finish()` reads a freed list element and stops,
leaving most scripts uncleared ("ObjectDB instances leaked at exit",
depending on script load order)

## Tested versions

- Reproducible in 4.6.stable (`89cea1439`) and 4.5.2.stable (`6ce3de25a`),
  official macOS editor builds, headless.

## System information

macOS 27.0, MacBook Air M4, `--headless`.

## Issue description

`GDScriptLanguage::finish()` walks `script_list` to break the references
between scripts:

```cpp
SelfList<GDScript> *s = script_list.first();
while (s) {
	Ref<GDScript> scr = s->self();
	if (scr.is_valid()) {
		// ... clears the type references ...
		scr->clear();
	}
	s = s->next();
}
```

The comment says the `Ref` keeps the current script alive until the next
one is known. But `scr` is released at the end of the loop body, after `s`
has advanced. If that release destroys the current script and the current
script held the last reference to the script that follows it in the list
(its base class, loaded while the subclass was compiled, sits right behind
it), the next script is destroyed too and `s` points at freed memory. The
next iteration reads it (reference count 0, `clearing` set, an empty path,
`next()` null) and the loop ends.

Every script behind that point is never cleared: its static variables,
constants and function references stay, and everything they hold is
reported at exit.

Seen with prints in a throwaway build: 288 scripts listed, the loop visited
65. The 65th was `local_load_job.gd` (`class_name LocalLoadJob extends
LoadJob`, 2 references), the next element `load_job.gd`; both destructors
ran between the two visits, and the visit after them read `valid=0 refs=0
clearing=1 destructing=1`. The other 223 scripts leaked, with what their
static caches held:

```
ERROR: 5237 RID allocations of type 'PN13RendererDummy14TextureStorage12DummyTextureE' were leaked at exit.
WARNING: ObjectDB instances leaked at exit (run with --verbose for details).
ERROR: 5457 resources still in use at exit (run with --verbose for details).
ERROR: Pages in use exist at exit in PagedAllocator: N7Variant5Pools12BucketMediumE
```

(10,887 leaked instances with `--verbose`: 5,252 `Image`, 5,200
`CompressedTexture2D`, 295 `GDScript`, materials, a `RegEx`, mutexes.)

Whether it happens depends only on the order in which scripts were loaded,
which decides who still holds whom when the loop reaches a subclass. In this
project one unused line in the main loop script was enough:

- a `--script` main loop that opens the game scene, frees it and quits:
  no leak;
- the same script with `const Held := preload("res://.../rift_tool.gd")`
  (never used): the leak above.

The read of freed memory is there in both cases where the pattern occurs;
the leak is its visible form.

## Steps to reproduce

No minimal project yet. The shape: script `A` extends script `B`, `B` is
loaded only through `A` (so it follows `A` in `script_list`), and at
`finish()` every other holder of `A` and `B` comes earlier in the list, so
that `A`'s last references are the loop's own `Ref` and one that `clear()`
drops.

## Suggested change

Hold every listed script until all of them are cleared, then release them:
take a snapshot of `Ref`s under the language's mutex (as `reload_scripts`
does), clear each, and drop the snapshot afterwards. With it the run above
leaks nothing and the project's three affected tests exit clean.

Fetching `s->next()` after releasing `scr` would not do: `s` itself may be
gone by then.

## Patch

Against 4.6-stable (`89cea1439`):

```diff
diff --git a/modules/gdscript/gdscript.cpp b/modules/gdscript/gdscript.cpp
index 8b13396..54ecac3 100644
--- a/modules/gdscript/gdscript.cpp
+++ b/modules/gdscript/gdscript.cpp
@@ -2185,32 +2185,37 @@ void GDScriptLanguage::finish() {
 
 	// Clear dependencies between scripts, to ensure cyclic references are broken
 	// (to avoid leaks at exit).
-	SelfList<GDScript> *s = script_list.first();
-	while (s) {
-		// This ensures the current script is not released before we can check
-		// what's the next one in the list (we can't get the next upfront because we
-		// don't know if the reference breaking will cause it -or any other after
-		// it, for that matter- to be released so the next one is not the same as
-		// before).
-		Ref<GDScript> scr = s->self();
-		if (scr.is_valid()) {
-			for (KeyValue<StringName, GDScriptFunction *> &E : scr->member_functions) {
-				GDScriptFunction *func = E.value;
-				for (int i = 0; i < func->argument_types.size(); i++) {
-					func->argument_types.write[i].script_type_ref = Ref<Script>();
-				}
-				func->return_type.script_type_ref = Ref<Script>();
+	// Every script is held until all of them are cleared: breaking the references
+	// of one script can release others, and releasing the script itself can
+	// release the one that follows it in the list (a base class loaded while its
+	// subclass was compiled), so the list cannot be walked while scripts are freed.
+	LocalVector<Ref<GDScript>> scripts;
+	{
+		MutexLock lock(mutex);
+		for (SelfList<GDScript> *s = script_list.first(); s; s = s->next()) {
+			Ref<GDScript> scr = s->self();
+			if (scr.is_valid()) {
+				scripts.push_back(scr);
 			}
-			for (KeyValue<StringName, GDScript::MemberInfo> &E : scr->member_indices) {
-				E.value.data_type.script_type_ref = Ref<Script>();
+		}
+	}
+	for (Ref<GDScript> &scr : scripts) {
+		for (KeyValue<StringName, GDScriptFunction *> &E : scr->member_functions) {
+			GDScriptFunction *func = E.value;
+			for (int i = 0; i < func->argument_types.size(); i++) {
+				func->argument_types.write[i].script_type_ref = Ref<Script>();
 			}
-
-			// Clear backup for scripts that could slip out of the cyclic reference
-			// check
-			scr->clear();
+			func->return_type.script_type_ref = Ref<Script>();
 		}
-		s = s->next();
+		for (KeyValue<StringName, GDScript::MemberInfo> &E : scr->member_indices) {
+			E.value.data_type.script_type_ref = Ref<Script>();
+		}
+
+		// Clear backup for scripts that could slip out of the cyclic reference
+		// check
+		scr->clear();
 	}
+	scripts.clear();
 	script_list.clear();
 	function_list.clear();
 
```
