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
## and bubbles (F6, user 2026-10-27). Presentation only: nothing simulated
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

var fish: Fish
var light: OmniLight3D
## The passes last given their parameters, what they were given (line, share,
## cut) and the light's next look.
var _passes: Array = []
var _shown := Vector3(INF,INF,INF)
var _light_in := 0.0

func _init(body: Fish) -> void:
	fish = body
	var glow: Variant = fish.data.get("glow")
	if glow is Array:
		light = OmniLight3D.new()
		light.name = "FishLight"
		light.light_color = Color8(int(glow[0]),int(glow[1]),int(glow[2]))
		light.omni_attenuation = LIGHT_ATTENUATION
		light.shadow_enabled = false
		light.visible = false
		fish.add_child(light)
	fish.swim.left_water.connect(_splash)
	fish.swim.entered_water.connect(_splash)
	fish.swim.broke_surface.connect(_ripple)

## Each frame after its look presented: the water's colour and the cut by
## its depth, its light.
func present() -> void:
	var surface := fish.swim.surface
	var under := not is_nan(surface) and fish.swim.jump==FishSwim.Jump.NONE
	var depth := surface-fish.global_position.y if under else 0.0
	var share := lerpf(SURFACE_MIX,LIMIT_MIX,clampf(depth/LIMIT_M,0.0,1.0)) if under else 0.0
	var now := Vector3(surface if under else ActorWater.DRY_LINE,share,surface-LIMIT_M if under else FAR_BELOW)
	# New passes (its look bound anew) take everything at once.
	if fish.creature_look.passes!=_passes:
		_passes = fish.creature_look.passes.duplicate()
		_shown = Vector3(INF,INF,INF)
	if absf(now.x-_shown.x)>PARAM_STEP or absf(now.y-_shown.y)>PARAM_STEP or absf(now.z-_shown.z)>PARAM_STEP:
		_shown = now
		for pass_material: ShaderMaterial in fish.creature_look.passes:
			pass_material.set_shader_parameter(WATER_LINE,now.x)
			pass_material.set_shader_parameter(WATER_MIX,now.y)
			pass_material.set_shader_parameter(DEPTH_CUT,now.z)
	_light_in -= fish.get_process_delta_time()
	if _light_in>0.0: return
	_light_in = LIGHT_LOOK_S
	_light(depth<=LIMIT_M,share)

## Its light wants its energy from the one budget of every creature's effect
## lights (EffectLights: at most MAX_LIGHTS shown, never past the engine's
## lights an object takes; Codex 2026-10-26), none while it is not to show.
func _light(seen: bool, share: float) -> void:
	if light==null: return
	var school: FishSchool = fish.mind.school if fish.mind!=null else null
	var leads: bool = school==null or (not school.members.is_empty() and school.members[0]==fish)
	var camera := fish.get_viewport().get_camera_3d() if fish.is_inside_tree() else null
	if not (seen and leads and camera!=null and CreatureLook.from_view(camera,fish.global_position)<=LIGHT_SIGHT):
		EffectLights.want(light,0.0)
		return
	var members := school.members.size() if school!=null else 1
	light.omni_range = LIGHT_RANGE_M*fish.size*(1.0+SCHOOL_REACH*float(members-1))
	EffectLights.want(light,LIGHT_ENERGY*(1.0-share))

func _splash(at: Vector3) -> void:
	var feet := Footfalls.of(fish)
	if feet!=null: feet.splash(at,fish.swim.length()*SPLASH_WEIGHT)

## A defeated fish's last sight: a water ring and bubbles at the surface over
## it (it is freed at once, as an eaten one).
func vanish() -> void:
	var feet := Footfalls.of(fish)
	if feet==null: return
	var scale := fish.swim.length()*RIPPLE_SCALE
	feet.ripple(fish.global_position,scale)
	feet.bubbles(fish.global_position,scale)

func _ripple(at: Vector3) -> void:
	var feet := Footfalls.of(fish)
	if feet!=null: feet.ripple(at,fish.swim.length()*RIPPLE_SCALE)
