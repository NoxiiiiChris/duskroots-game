class_name Fish
extends Creature
## A fish of living water (creatures.md §8.1c, fish stage 1): one of the 13
## kinds of the fish palette (tools/blender_pixel/fish; runtime export F1:
## game/assets/runtime/creatures/fish_<kind>/v1 is its first morph, the
## others its forms beside it, v1_<morph>), peaceful (kinds.json). Its body
## (F2) is FishSwim: it glides at its clips' paces with its poses on the
## world's beat, in its kind's depth band, clear of every other body. Its
## mind (F4) only sets what it wants: `wanted_way`, `wanted_mode`,
## `wanted_depth`, and asks it to leap (FishSwim.leap). It is placed before
## it comes into the world (its first tick reads where it is). Wild fish are
## not saved: FishHabitat plans them from the seed, FishSpawner brings them
## into a resident chunk (F3).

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

## Its kind ("fish_trout"), its form (a morph of its export's forms; "": the
## first), its export's library.json and its kind's row of fish.json.
var kind := ""
var form := ""
var data: Dictionary = {}
var traits: Dictionary = {}
## The player its body keeps clear of (the mobs it finds by their group).
var player: Node3D
## Its size against its kind's (FishHabitat.SIZE_SPREAD): its body, its
## sprite and its paces scale with it.
var size := 1.0
var visual := AnimatedSprite3D.new()
var swim: FishSwim
## What its mind wants: the way on the ground plane (zero: none), how it
## swims (FishSwim's modes), where in its band (0 the top, 1 the bottom).
var wanted_way := Vector3.ZERO
var wanted_mode := FishSwim.HOVER
var wanted_depth := FishSwim.BAND_MIDDLE
## A height its mind wants its axis at outside its band (a hunt; NAN: its band).
var wanted_height := NAN
## Its mind (F4; null: its wishes are set from outside, as on a test stage)
## and how it is seen under water (F5).
var mind: FishBrain
var look: FishLook
var _clip := ""
var _look_state := CreatureLookState.new()
## fish.json, read once.
static var _table: Dictionary = {}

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

func _ready() -> void:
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
	var glow: Variant = data.get("glow")
	var profile := CreatureLookProfile.crack_halo(Vector3(glow[0],glow[1],glow[2]) if glow is Array else NO_GLOW,GLOW_STRENGTH,HALO_RADIUS)
	if not glow is Array: profile.shading = CreatureLookProfile.Shading.CRACK
	profile.sun_shadow = false
	profile.casts_shadow = false
	creature_look = CreatureLook.new(profile)
	swim = FishSwim.new(self)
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
	look = FishLook.new(self)

func _inert() -> void:
	swim = null
	set_physics_process(false)
	set_process(false)

func _physics_process(delta: float) -> void:
	if swim==null: return
	delta = SimTiers.step(self,delta)
	if delta<=0.0: return
	if mind!=null: mind.think(delta)
	swim.step(delta)

func _process(_delta: float) -> void:
	if creature_look==null or visual.sprite_frames==null or not visual.sprite_frames.has_animation(visual.animation): return
	creature_look.present(_look_state)
	if look!=null: look.present()

## Its school keeps in step (SimTiers); a leap and a snap run at full rate
## (their reach counts ticks).
func sim_group() -> Object:
	return mind.school if mind!=null else null

func sim_full() -> bool:
	return swim!=null and (swim.jump!=FishSwim.Jump.NONE or swim.snapping)

## Shows it facing `direction` (an OctantFacing name), on the same pose.
func turn_to(direction: String) -> void:
	if direction==facing: return
	facing = direction
	if creature_look!=null: creature_look.pivot(facing)
	if not _clip.is_empty() and visual.sprite_frames!=null:
		var frame := visual.frame
		visual.animation = _clip+"_"+facing
		visual.frame = frame

## Holds `pose` of `clip` (the beat's, not the sprite's clock).
func show_pose(clip: String, pose: int) -> void:
	_clip = clip
	var animation := clip+"_"+facing
	if visual.sprite_frames==null or not visual.sprite_frames.has_animation(animation): return
	if visual.animation!=animation: visual.animation = animation
	visual.pause()
	visual.frame = pose

## The clip shown (without its direction).
func shown_clip() -> String:
	return _clip

func beat_clip() -> String:
	return _clip
