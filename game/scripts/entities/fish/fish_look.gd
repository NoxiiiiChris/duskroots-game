class_name FishLook
extends RefCounted
## How a fish is seen (fish F5, creatures.md §8.1c; user 2026-10-24/26):
## under water it takes the water's colour by its depth (dr_creature_water:
## its line the surface over it, its share SURFACE_MIX just under the
## surface and LIMIT_MIX at LIMIT_M down) and its pixels below LIMIT_M are
## not drawn, a hard edge with no raster (dr_creature_cut: a fish crossing
## the limit dips into the dark). A glowing form carries a real light (its
## glow colour), dimmed by the same share and dark below the limit; of a
## school only its first member lights, for all of it (one light, not a
## dozen on the same ground), through the one budget of every creature's
## effect lights (EffectLights). A jumper breaks the surface with a splash and
## a wave leaving and entering, a fish wading with its back out a ripple on
## each beat it moves (Footfalls), and a defeated one vanishes in a water ring
## and bubbles (F6, user 2026-10-27). Its sounds (user 2026-10-27: natural and
## wet): its own splash, its vanishing, a school's burst when its first member
## takes flight, a resting bottom fish's bubbles near its player. Presentation
## only: nothing simulated
## reads it. Picked on capture_fish_depth.gd's pictures (user 2026-10-26:
## B, the cut line, the light 1.2 / 3 m, its effect under water tuned with
## the visual finish, A8.5).

## Just under the surface it takes this share of the water's colour.
const SURFACE_MIX := 0.1
## Its light at its middle, dark beyond LIGHT_SIGHT on the ground from the
## point the camera looks at (CreatureLook.from_view), a school's light
## reaching this much further per member past the first.
const LIGHT_ATTENUATION := 1.6
const LIGHT_SIGHT := 24.0
const SCHOOL_REACH := 0.15
## A splash's weight is its length times this, a ripple's scale the other.
const SPLASH_WEIGHT := 1.0
const RIPPLE_SCALE := 0.5
## Its light is looked at this often (s; as a glowing slime's, SlimeForm), and
## a shader parameter is set only when it changed by more than PARAM_STEP
## (fish performance, user 2026-10-26: a material set every frame is updated
## every frame).
const LIGHT_LOOK_S := 0.25
const PARAM_STEP := 0.001
## Shader parameters it sets.
const WATER_LINE := &"water_line"
const WATER_MIX := &"water_mix"
const DEPTH_CUT := &"depth_cut"
const FAR_BELOW := -10000.0

## The depth it fades out at (m) and its share of the water's colour there;
## its light's energy just under the surface and its reach (m).
const LIMIT_M := 1.2
const LIMIT_MIX := 0.6
const LIGHT_ENERGY := 1.2
const LIGHT_RANGE_M := 3.0
## Its sounds, and how near its player a resting fish's bubbles are heard
## (m: many may lie on a lake's bed).
const SPLASH_SOUND := &"sfx_cr_fish_splash"
const VANISH_SOUND := &"sfx_cr_fish_vanish"
const BURST_SOUND := &"sfx_cr_fish_burst"
const REST_SOUND := &"sfx_cr_fish_rest_loop"
const REST_EAR_M := 10.0

var fish: FishBody
var light: OmniLight3D
## What it shows (line, share, cut): its passes' parameters, or the flock's
## values for it when FishFlock draws it (fish-manager.md package 2).
var shown := Vector3(INF,INF,INF)
## The passes last given their parameters and the light's next look.
var _passes: Array = []
var _light_in := 0.0
## The sounds' director (found once), its rest loop's key, and whether it
## fled and rested at the last look.
var _audio: AudioDirector
var _rest_key: StringName
var _fled := false
var _resting := false

func _init(body: FishBody) -> void:
	fish = body
	var glow: Variant = fish.data.get("glow")
	if glow is Array:
		light = OmniLight3D.new()
		light.name = "FishLight"
		light.light_color = Color8(int(glow[0]),int(glow[1]),int(glow[2]))
		light.omni_attenuation = LIGHT_ATTENUATION
		light.shadow_enabled = false
		light.visible = false
		fish.anchor().add_child(light)
	fish.swim.left_water.connect(_splash)
	fish.swim.entered_water.connect(_splash)
	fish.swim.broke_surface.connect(_ripple)
	# A node fish is quiet when its node leaves the tree; a data fish has none
	# (its node is its spawner), so it is quiet when it retires (FishBody.retiring)
	# and keys its loop by its own id.
	if fish.picture==null:
		_rest_key = StringName("fish_rest_%d" % fish.node.get_instance_id())
		fish.node.tree_exiting.connect(quiet)
	else: _rest_key = StringName("fish_rest_%d" % fish.get_instance_id())

## Each frame after its look presented (each tick with its flock, which
## draws what `shown` holds): the water's colour and the cut by its depth,
## its light; `delta` the time since the last.
func present(delta: float) -> void:
	var surface := fish.swim.surface
	var under := not is_nan(surface) and fish.swim.jump==FishSwim.Jump.NONE
	var depth := surface-fish.global_position.y if under else 0.0
	var share := lerpf(SURFACE_MIX,LIMIT_MIX,clampf(depth/LIMIT_M,0.0,1.0)) if under else 0.0
	var now := Vector3(surface if under else ActorWater.DRY_LINE,share,surface-LIMIT_M if under else FAR_BELOW)
	# New passes (its look bound anew) take everything at once.
	if fish.creature_look.passes!=_passes:
		_passes = fish.creature_look.passes.duplicate()
		shown = Vector3(INF,INF,INF)
	if absf(now.x-shown.x)>PARAM_STEP or absf(now.y-shown.y)>PARAM_STEP or absf(now.z-shown.z)>PARAM_STEP:
		shown = now
		# Drawn by its flock, its sprite's passes show nothing.
		if fish.flock==null:
			for pass_material: ShaderMaterial in _passes:
				pass_material.set_shader_parameter(WATER_LINE,now.x)
				pass_material.set_shader_parameter(WATER_MIX,now.y)
				pass_material.set_shader_parameter(DEPTH_CUT,now.z)
	_sounds()
	_light_in -= delta
	if _light_in>0.0: return
	_light_in = LIGHT_LOOK_S
	_light(depth<=LIMIT_M,share)

## Its light wants its energy from the one budget of every creature's effect
## lights (EffectLights: at most MAX_LIGHTS shown, never past the engine's
## lights an object takes; Codex 2026-10-26), none while it is not to show.
func _light(seen: bool, share: float) -> void:
	if light==null: return
	var school: FishSchool = fish.mind.school if fish.mind!=null else null
	var leads: bool = school==null or school.first()==fish
	var camera := fish.node.get_viewport().get_camera_3d() if fish.node.is_inside_tree() else null
	if not (seen and leads and camera!=null and CreatureLook.from_view(camera,fish.global_position)<=LIGHT_SIGHT):
		EffectLights.want(light,0.0)
		return
	var members := school.members.size() if school!=null else 1
	light.omni_range = LIGHT_RANGE_M*fish.size*(1.0+SCHOOL_REACH*float(members-1))
	EffectLights.want(light,LIGHT_ENERGY*(1.0-share))

func _splash(at: Vector3) -> void:
	var feet := Footfalls.of(fish.node)
	if feet!=null: feet.splash(at,fish.swim.length()*SPLASH_WEIGHT,SPLASH_SOUND)

## A school bursts with one sound, its first member's as it takes flight; a
## resting bottom fish bubbles while its player is within REST_EAR_M.
func _sounds() -> void:
	var mind := fish.mind
	if mind==null or not _heard(): return
	var fleeing := mind.state==FishBrain.Mind.FLEE
	if fleeing and not _fled and mind.school!=null and mind.school.first()==fish: _audio.play(BURST_SOUND,fish.global_position)
	_fled = fleeing
	var resting := mind.state==FishBrain.Mind.REST and is_instance_valid(fish.player) and fish.global_position.distance_to(fish.player.global_position)<=REST_EAR_M
	if resting==_resting: return
	_resting = resting
	if resting: _audio.start_loop(_rest_key,REST_SOUND,fish.anchor())
	else: _audio.stop_loop(_rest_key)

## Whether its sounds have a director (found once; none on a stage without one).
func _heard() -> bool:
	if _audio==null or not is_instance_valid(_audio): _audio = AudioDirector.of(fish.node)
	return _audio!=null

## It leaves the world: its bubbles fade where it was and its light is dark.
func quiet() -> void:
	if _resting and _heard(): _audio.stop_loop(_rest_key)
	_resting = false
	if light!=null and is_instance_valid(light): EffectLights.want(light,0.0)

## A defeated fish's last sight: a water ring and bubbles at the surface over
## it (it is freed at once, as an eaten one).
func vanish() -> void:
	var feet := Footfalls.of(fish.node)
	if feet==null: return
	var scale := fish.swim.length()*RIPPLE_SCALE
	feet.ripple(fish.global_position,scale)
	feet.bubbles(fish.global_position,scale)
	if _heard(): _audio.play(VANISH_SOUND,fish.global_position)

func _ripple(at: Vector3) -> void:
	var feet := Footfalls.of(fish.node)
	if feet!=null: feet.ripple(at,fish.swim.length()*RIPPLE_SCALE)
