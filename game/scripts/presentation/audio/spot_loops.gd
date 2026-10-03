class_name SpotLoops
extends Node
## Positional loops at the nearest spots around the local player (the shared
## part of LiquidSounds and RuinSounds): a subclass names its kinds of spots
## (`kinds`) and finds them (`spots`); per kind the nearest few sound, at
## least SPACING apart. It rescans every SCAN_SECONDS and the loops' anchors
## glide to their new spots, so a loop never jumps. Presentation only: it
## reads the world, never changes it. Loops stop with the world
## (AudioDirector.stop_all_loops) and when this node leaves the tree. At
## home they sound muffled like the other outdoor ambience
## (AmbienceDirector.INDOOR_OUTSIDE_WEIGHT, user 2026-09-30): a change
## restarts them at the other level.

## Seconds between two scans for spots.
const SCAN_SECONDS := 0.5
## Two spots of one kind sound at least this far apart (m).
const SPACING := 8.0
## Anchors glide to a new spot at this speed (m/s).
const GLIDE := 6.0

var app: Node
## "kind/slot" -> anchor Node3D, its target spot and whether it sounds.
var _anchors: Dictionary = {}
var _targets: Dictionary = {}
var _sounding: Dictionary = {}
var _scan: float = 0.0
var _indoors: bool = false

func configure(owner_app: Node) -> void:
	app = owner_app

## Kind -> {id: the loop, budget: how many spots sound at once[, db: its
## level beside the catalogue's]}.
func kinds() -> Dictionary:
	return {}

## Kind -> the spots (Vector3) around `at`.
func spots(_at: Vector3) -> Dictionary:
	return {}

## Prefix of the loops' keys in the AudioDirector (one per system).
func loop_prefix() -> String:
	return str(name)+"_"

## A kind's slot as the key of its anchor (and, behind the prefix, its loop).
static func slot_key(kind: String, slot: int) -> String:
	return "%s/%d" % [kind,slot]

## A subclass's own sounds at its sounding spots, every frame.
func extras(_audio: AudioDirector, _delta: float) -> void:
	pass

func _process(delta: float) -> void:
	var audio: AudioDirector = app.audio
	# Nothing sounds over the loading screen (the world start stops all loops).
	if audio==null or not app.world_ready or app.player==null or not is_instance_valid(app.player): return
	var indoors: bool = app.base!=null and app.base.at_home
	if indoors!=_indoors:
		_indoors = indoors
		for key: String in _sounding: audio.stop_loop(StringName(loop_prefix()+key))
		_sounding.clear()
		_scan = 0.0
	_scan -= delta
	if _scan<=0.0:
		_scan = SCAN_SECONDS
		_rescan(audio,app.player.global_position)
	for key: String in _anchors:
		var anchor: Node3D = _anchors[key]
		anchor.global_position = anchor.global_position.move_toward(_targets[key],GLIDE*delta)
	extras(audio,delta)

func _exit_tree() -> void:
	var audio := AudioDirector.of(self)
	if audio==null: return
	for key: String in _sounding: audio.stop_loop(StringName(loop_prefix()+key))

func _rescan(audio: AudioDirector, at: Vector3) -> void:
	var found := spots(at)
	var table := kinds()
	for kind: String in table:
		var budget := int(table[kind].budget)
		var chosen := _nearest(found.get(kind,[]),at,budget)
		for slot: int in range(budget):
			var key := slot_key(kind,slot)
			var loop_key := StringName(loop_prefix()+key)
			if slot<chosen.size():
				if not _anchors.has(key):
					var anchor := Node3D.new()
					add_child(anchor)
					_anchors[key] = anchor
				_targets[key] = chosen[slot]
				# A silent anchor moves straight to its spot; a sounding one glides.
				if not audio.is_looping(loop_key):
					(_anchors[key] as Node3D).global_position = chosen[slot]
					var level := linear_to_db(AmbienceDirector.INDOOR_OUTSIDE_WEIGHT) if _indoors else 0.0
					audio.start_loop(loop_key,table[kind].id,_anchors[key],level+float(table[kind].get("db",0.0)))
				_sounding[key] = true
			elif _sounding.has(key):
				audio.stop_loop(loop_key)
				_sounding.erase(key)

## Up to `budget` spots nearest to `at`, at least SPACING apart.
static func _nearest(found: Array, at: Vector3, budget: int) -> Array:
	found.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(at)<b.distance_squared_to(at))
	var chosen := []
	for spot: Vector3 in found:
		if chosen.size()>=budget: break
		if chosen.all(func(other: Vector3) -> bool: return other.distance_to(spot)>=SPACING): chosen.append(spot)
	return chosen
