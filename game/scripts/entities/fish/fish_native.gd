class_name FishNative
extends RefCounted
## The fish's native swim prototype (Documentation/plan/performance.md §10;
## user 2026-10-29: a measurement, logic only; whether the fish switch to it
## is the user's decision): FishSwim's computing parts in C++
## (FishSwimCore, native/fish_swim, built by tools/native/build_fish_native.py
## into game/native_bin, not in git). With SWITCH on the command line every
## new fish swims with them (game/native/fish_swim_native.gd); without it,
## or when the class is not loaded, every fish swims in GDScript (the game's
## own path, with one warning). The engine loads the extension at its start
## once an import has listed the built game/native_bin/fish_swim.gdextension
## (GDScript knows a native class only when it is loaded at the start: the
## core's calls are typed); a machine that never built it has no such file.

const SWITCH := "--fish-native"
const NATIVE_SWIM := "res://native/fish_swim_native.gd"
const CORE := &"FishSwimCore"

## Whether new fish swim with the native parts (the switch; a test or the
## bench sets it before the fish come).
static var wanted := SWITCH in OS.get_cmdline_user_args()
static var _native: GDScript
static var _tried := false

## A fish's swim: the native one while wanted and loaded, else FishSwim.
static func swim_for(fish: FishBody) -> FishSwim:
	var native := native_swim() if wanted else null
	return native.new(fish) if native!=null else FishSwim.new(fish)

## The native swim's script, found once (null: the class is not loaded).
static func native_swim() -> GDScript:
	if not _tried:
		_tried = true
		_native = _load()
	return _native

static func _load() -> GDScript:
	if not ClassDB.class_exists(CORE):
		push_warning("FishNative: %s is not loaded: every fish swims in GDScript (build it with tools/native/build_fish_native.py, then one headless import)" % CORE)
		return null
	var native := load(NATIVE_SWIM) as GDScript
	if native==null or not native.can_instantiate():
		push_warning("FishNative: %s does not compile: every fish swims in GDScript" % NATIVE_SWIM)
		return null
	return native
