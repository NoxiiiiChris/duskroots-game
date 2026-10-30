class_name Fish
extends Creature
## A fish of living water (creatures.md §8.1c, fish stage 1): one of the 13
## kinds of the fish palette (tools/blender_pixel/fish; runtime export F1:
## game/assets/runtime/creatures/fish_<kind>/v1 is its first morph, the
## others its forms beside it, v1_<morph>), peaceful (kinds.json). Its body
## (F2) is FishSwim: it glides at its clips' paces with its poses on the
## world's beat, in its kind's depth band, clear of the player and every
## mob (fish keep apart only within a school, FishSchool). Its
## mind (F4) only sets what it wants: `wanted_way`, `wanted_mode`,
## `wanted_depth`, and asks it to leap (FishSwim.leap). It is placed before
## it comes into the world (its first tick reads where it is). Wild fish are
## not saved: FishHabitat plans them from the seed, FishSpawner brings them
## into a resident chunk (F3). Its health and what its fall leaves (F6) are
## FishVitals: a blow finds it (WorldImpacts.QUARRY_GROUP, never a world
## actor: it keeps clear of bodies by its own rule) and it takes the hit by
## its own rule (take_hit).
## The node is the adapter of its FishBody, which the rules talk to: it keeps
## what only a node has (its sprite, its look, its collision shape, its
## groups, the blows' entry, its bars and its tier in the simulation) and
## hands the body's pose and its movement against the walls to them.

## It was defeated (its spawner takes it out of the water).
signal defeated(fish: Fish)

## Its export (a kind and a morph folder) and its kind's body table.
const RUNTIME := "res://assets/runtime/creatures/%s/%s/"
const FIRST_FORM := "v1"
const FORM_FOLDER := "v1_%s"
const TABLE_PATH := "res://data/creatures/fish.json"
const TABLE_SCHEMA := 2
## A glowing morph's look: crack glow and pixel halo in its glow colour, as
## the fragment mobs' (its depth look and light are F5's).
const GLOW_STRENGTH := 1.4
const HALO_RADIUS := 1.0
## A plain morph's crack colour: none a texel has (sRGB 0..255), so nothing
## of it glows.
const NO_GLOW := Vector3(-1.0,-1.0,-1.0)

## The fish as data (FishBody): every rule reads and writes it, this node is
## its adapter (fish-manager.md package 3, the node path). Made with the node:
## a stage sets a fish's wishes before it comes into the world. Before a tick
## it takes this node's place and velocity (a test may have moved the node),
## after it the node takes the body's.
var body := FishBody.new()
## Its sprite (the node's own: what only a node has).
var visual := AnimatedSprite3D.new()
## Whether its health is shown (MobBars, from its first hit on).
var _on_bars := false
var _look_state := CreatureLookState.new()
## fish.json, read once.
static var _table: Dictionary = {}

# --- the body's fields, read and written on the node too ---------------------------

## Its kind ("fish_trout"), its form (a morph of its export's forms; "": the
## first), its export's library.json and its kind's row of fish.json.
var kind: String:
	get: return body.kind
	set(value): body.kind = value
var form: String:
	get: return body.form
	set(value): body.form = value
var data: Dictionary:
	get: return body.data
	set(value): body.data = value
var traits: Dictionary:
	get: return body.traits
	set(value): body.traits = value
## The player its body keeps clear of (the mobs it finds by their group).
var player: Node3D:
	get: return body.player
	set(value): body.player = value
## Its size against its kind's (FishHabitat.SIZE_SPREAD): its body, its
## sprite and its paces scale with it.
var size: float:
	get: return body.size
	set(value): body.size = value
var swim: FishSwim:
	get: return body.swim
	set(value): body.swim = value
## What its mind wants: the way on the ground plane (zero: none), how it
## swims (FishSwim's modes), where in its band (0 the top, 1 the bottom).
var wanted_way: Vector3:
	get: return body.wanted_way
	set(value): body.wanted_way = value
var wanted_mode: String:
	get: return body.wanted_mode
	set(value): body.wanted_mode = value
var wanted_depth: float:
	get: return body.wanted_depth
	set(value): body.wanted_depth = value
## A height its mind wants its axis at outside its band (a hunt; NAN: its band).
var wanted_height: float:
	get: return body.wanted_height
	set(value): body.wanted_height = value
## Its mind (F4; null: its wishes are set from outside, as on a test stage),
## how it is seen under water (F5) and its health (F6; null: unhurt, no
## blow finds it).
var mind: FishBrain:
	get: return body.mind
	set(value): body.mind = value
var look: FishLook:
	get: return body.look
	set(value): body.look = value
var vitals: FishVitals:
	get: return body.vitals
	set(value): body.vitals = value
## The flock that draws it (FishFlock; null: its own sprite draws it).
var flock: FishFlock:
	get: return body.flock
	set(value): body.flock = value

## Its body stands for it in the tree, shows its pose and facing on this
## node's sprite and moves by this node's slide.
func _init() -> void:
	body.node = self
	body.posed = _show_pose
	body.turned = _show_turn
	body.slider = _slide_body

## Its kind and form, the player and its size, before it comes into the world.
func configure(kind_id: String, morph: String, local_player: Node3D, individual_size: float = 1.0) -> void:
	kind = kind_id
	form = morph
	player = local_player
	size = individual_size

## Its export's folder: the first morph's (also by that morph's own name,
## the first of its kind's forms in fish.json), or its form's beside it.
## Read from the table, never by building a library (a chunk's plan names
## its roots before the loader has them, MobDirector.chunk_plan).
static func root_of(kind_id: String, morph: String) -> String:
	var forms: Array = traits_of(kind_id).get("forms",[])
	if morph.is_empty() or (not forms.is_empty() and str(forms[0])==morph): return RUNTIME % [kind_id,FIRST_FORM]
	return RUNTIME % [kind_id,FORM_FOLDER % morph]

## The kinds of fish.json, in its order.
static func kinds() -> Array:
	return (_read_table().get("kinds",{}) as Dictionary).keys()

## A kind's row of fish.json ({} for a kind not in it).
static func traits_of(kind_id: String) -> Dictionary:
	return (_read_table().get("kinds",{}) as Dictionary).get(kind_id,{})

## A band's shares of the water column from the surface down ([top, bottom]).
static func band_of(band: String) -> Array:
	return (_read_table().get("bands",{}) as Dictionary).get(band,[0.0,1.0])

static func _read_table() -> Dictionary:
	if _table.is_empty():
		var text := FileAccess.get_file_as_string(TABLE_PATH)
		var parsed: Variant = JSON.parse_string(text) if not text.is_empty() else null
		if parsed is Dictionary and int((parsed as Dictionary).get("schema",0))==TABLE_SCHEMA: _table = parsed
		else: push_warning("Fish: %s cannot be read (schema %d expected)" % [TABLE_PATH,TABLE_SCHEMA])
	return _table

## The look a fish of this export wears (`export_data`: its library's data):
## crack glow and halo in its glow colour, none for a plain morph; no sun shadow and
## no cast shadow. The node path binds one on each fish's sprite, the data path
## once on each export's template (FishExport).
static func look_profile(export_data: Dictionary) -> CreatureLookProfile:
	var glow: Variant = export_data.get("glow")
	var profile := CreatureLookProfile.crack_halo(Vector3(glow[0],glow[1],glow[2]) if glow is Array else NO_GLOW,GLOW_STRENGTH,HALO_RADIUS)
	if not glow is Array: profile.shading = CreatureLookProfile.Shading.CRACK
	else:
		# Its glow and its halo in its glow colour, as its cracks and its light
		# (user 2026-10-29: they were white, element_tint unset).
		var tint := Color8(int(glow[0]),int(glow[1]),int(glow[2]))
		profile.pass_setup = func(material: ShaderMaterial, _data: Dictionary) -> void: material.set_shader_parameter(&"element_tint",tint)
	profile.sun_shadow = false
	profile.casts_shadow = false
	return profile

func _ready() -> void:
	# Placed before it came into the world (ActorContact.enter): the body takes its place.
	_take_place()
	collision_layer = 0
	collision_mask = FishSwim.WALL_MASK
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	# Fails closed: without its export, its kind's traits or its body's row it stays inert.
	var library := Creature.library_of(root_of(kind,form))
	data = library.get("data",{})
	traits = traits_of(kind)
	take_spec(kind)
	if data.is_empty() or not data.get("runtime",{}).has("swim") or traits.is_empty() or spec==null:
		push_warning("Fish: %s (%s) cannot swim: export, kinds.json or fish.json row missing" % [kind,form])
		_inert()
		return
	creature_look = CreatureLook.new(look_profile(data))
	body.creature_look = creature_look
	swim = FishNative.swim_for(body)
	swim.size = size
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = maxf(swim.back(),swim.belly())
	shape.shape = sphere
	add_child(shape)
	if not creature_look.bind(self,visual,library,float(data.pixel_size)*size,sphere.radius):
		_inert()
		return
	creature_look.pivot(facing)
	look = FishLook.new(body)
	# Drawn with every fish of its export by its world's flock, which also
	# presents its looks each tick (fish-manager.md package 2).
	var drawn_by := FishFlock.of(self)
	if drawn_by!=null and drawn_by.add(self):
		flock = drawn_by
		set_process(false)

## Gives it its health (F6), its spawn's id `fish_id`'s: from then on blows
## find it, measured to its body's half length. Without its export's element
## it stays unhurt.
func give_vitals(fish_id: String) -> void:
	if not body.give_vitals(fish_id): return
	entity = body.entity
	set_meta(ActorContact.RADIUS_META,swim.length()*0.5)
	add_to_group(WorldImpacts.QUARRY_GROUP)

## A blow's hit (WorldImpacts): it loses `amount` and flees from `from` as
## from a fright, whoever dealt it; no push moves it (it swims off). Its
## health shows from its first hit on (MobBars, its bar over its back and
## the damage numbers; a fish never fights, so no bar before). Returns what
## it lost.
func take_hit(amount: float, from: Vector3, element: String = "", _push: float = 0.0, _attacker: Node = null) -> float:
	if vitals==null or not vitals.alive() or amount<=0.0 or is_queued_for_deletion(): return 0.0
	if not _on_bars:
		_on_bars = true
		MobBars.show_creature(entity,self,swim.back(),Callable())
	if vitals.take(amount,element):
		remove_from_group(WorldImpacts.QUARRY_GROUP)
		defeated.emit(self)
		return amount
	if mind!=null: mind.hear(from)
	return amount

func _inert() -> void:
	swim = null
	set_physics_process(false)
	set_process(false)

func _physics_process(delta: float) -> void:
	if swim==null: return
	delta = SimTiers.step(self,delta)
	if delta<=0.0: return
	tick(delta)

## One tick of its body over `delta` (SimTiers' share): the body takes the
## node's place and velocity, its mind looks round and its swim steps, the
## node takes the body's.
func tick(delta: float) -> void:
	_take_place()
	if body.mind!=null: body.mind.think(delta)
	body.swim.step(delta)
	_give_place()

func _process(delta: float) -> void:
	if creature_look==null or visual.sprite_frames==null or not visual.sprite_frames.has_animation(visual.animation): return
	creature_look.present(_look_state)
	if look!=null: look.present(delta)

## It leaves the world (freed or taken out of the tree): its body retires,
## so none of the references between it and its parts outlives it. Not a
## `_notification` override: that runs for every notification of every fish.
func _exit_tree() -> void:
	body.retire()

## Puts it into its band where it is (FishSwim.settle, its spawner, before
## its first tick) and takes the body's place; false when the water there
## does not take it.
func settle() -> bool:
	_take_place()
	var settled := body.swim.settle()
	if settled: _give_place()
	return settled

## The body takes this node's place and velocity.
func _take_place() -> void:
	body.global_position = global_position
	body.velocity = velocity

## This node takes the body's place and velocity (a place left as it is is
## not written again).
func _give_place() -> void:
	if global_position!=body.global_position: global_position = body.global_position
	velocity = body.velocity

## Its body's mover: this node's slide (move_and_slide over the ticks its
## tier stands for) with the body's place and velocity handed over and read
## back.
func _slide_body() -> bool:
	_give_place()
	var collided := slide()
	_take_place()
	return collided

## Its tier keeps in step with its school; a leap and a snap run at full rate
## (their reach counts ticks); it keeps the world's beat (SimTiers).
func sim_group() -> Object:
	return body.sim_group()

func sim_full() -> bool:
	return body.sim_full()

func sim_keeps_beat() -> bool:
	return true

## Shows it facing `direction` (an OctantFacing name), on the same pose.
func turn_to(direction: String) -> void:
	body.turn_to(direction)

## Holds `pose` of `clip` (the beat's, not the sprite's clock).
func show_pose(clip: String, pose: int) -> void:
	body.show_pose(clip,pose)

## The clip shown (without its direction).
func shown_clip() -> String:
	return body.shown_clip()

func beat_clip() -> String:
	return body.beat_clip()

## The body's pose on its sprite: `clip` for the facing it has.
func _show_pose(clip: String, pose: int) -> void:
	var animation := clip+"_"+body.facing
	if visual.sprite_frames==null or not visual.sprite_frames.has_animation(animation): return
	if visual.animation!=animation: visual.animation = animation
	visual.pause()
	visual.frame = pose

## The body's new facing on its pivot and its sprite, on the same pose.
func _show_turn() -> void:
	facing = body.facing
	if creature_look!=null: creature_look.pivot(facing)
	if not body.shown_clip().is_empty() and visual.sprite_frames!=null:
		var frame := visual.frame
		visual.animation = body.shown_clip()+"_"+facing
		visual.frame = frame
