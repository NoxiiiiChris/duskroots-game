class_name LookProbeCaveLook
extends Node
## The look probe's variants for scene 2, the cave (visual-finish.md §16.11,
## user 2026-10-18): what the lava, the crystals, the fungi, the moss, the
## swarm, the embers, the gate and the memory grey do in each variant, on
## what scene 1 decided for every scene: soft islands (exponent 2), a soft
## halo of its own round a light, shadow twins of the two nearest pooled
## lights, the figure lit by the local lights without normal maps. "today"
## is the game in a cave as it stands: the finds' and the gate's lights with
## the engine's falloff, the figure's glow underground, the memory grey, and
## nothing of the probe. DEFAULTS are first proposals for the user's choice.

const DEFAULTS := {
	"sky_overrides":{},"ambient_scale":1.0,
	"soft":true,"soft_exponent":2.0,
	"lava_colour":Color(1.0,0.52,0.2),"lava_energy":1.6,"lava_reach":4.0,"lava_lift":1.0,
	"ember_light_energy":0.5,"ember_light_range":4.0,
	"crystal_energy":1.3,"crystal_range":4.0,
	"fungus":"teal","fungus_colour":Color(0.35,0.95,0.72),"fungus_glow":0.9,"fungus_energy":0.8,"fungus_range":3.0,
	"moss":true,"moss_colour":Color(0.32,0.9,0.62),"moss_glow":0.9,"moss_energy":0.35,"moss_reach":1.0,
	"moth_energy":0.5,"moth_range":1.8,
	"gate":"wall","gate_energy":RiftGates.LIGHT_NIGHT,
	"rift_range":PlayerGlow.CAVE_LIGHT_RANGE,
	"halos":true,"halo_size":2.2,"halo_strength":0.5,"halo_softness":2.2,
	"halo_lava":1.6,"halo_crystal":1.0,"halo_fungus":0.6,"halo_moth":0.45,"halo_gate":1.2,
	"embers":160,"ember_colour":Color(1.0,0.62,0.22),"ember_cool":Color(0.62,0.14,0.04),"ember_strength":1.6,
	"ember_size":0.05,"ember_rise":1.6,"pool":"mesh",
	"memory":1.0,
	"twins":true,"twin_darkness":0.45,"twin_reach":1.0,"twin_tint":Color(0.04,0.05,0.09),
	"figure":"probe","figure_normals":false,"figure_diffuse":1.0,"figure_glint":0.5,"figure_glint_roughness":0.45,
	"figure_rim":0.6,"figure_rim_width":0.4,"figure_moon_rim":true,
}
## The user's picks (round 1, 2026-10-21): the lava light as the cave waters
## set it, the crystals as today, the fungi in both colours (teal and their
## own warm glow), moss, halos and 160 embers as proposed, the gate in the
## back wall or on the floor, today's darkness and memory grey, and the light
## budget per terrain chunk (pool "mesh").
## Named variants: overrides of DEFAULTS.
const VARIANTS := {
	"probe":{},
	"lava_soft":{"lava_energy":1.0},
	"lava_strong":{"lava_energy":2.6},
	"lava_wide":{"lava_reach":6.0},
	"lava_high":{"lava_lift":2.6},
	"pool_one":{"pool":"one"},
	"crystal_soft":{"crystal_energy":0.8},
	"crystal_strong":{"crystal_energy":2.0,"crystal_range":5.0},
	"fungus_own":{"fungus":"own"},
	"fungus_own_untwinned":{"fungus":"own","twins":false},
	"moss_off":{"moss":false},
	"moss_strong":{"moss_glow":1.6,"moss_energy":0.6},
	"halos_off":{"halos":false},
	"embers_off":{"embers":0},
	"embers_dense":{"embers":400},
	"memory_off":{"memory":0.0},
	"gate_floor":{"gate":"floor"},
	"ambient_up":{"ambient_scale":2.0},
	"ambient_down":{"ambient_scale":0.5},
	"twins_off":{"twins":false},
}
## The picture's own keys (LookProbeView), as scene 1 decided them: today's
## picture, no outline.
const VIEW_KEYS: Array[String] = ["buffer","render_step","texel_k","texel_m","outline","outline_jump","outline_darkness",
	"outline_thickness","outline_inner"]
## What "today" turns off of the probe, and the lights it keeps at the
## game's own values (CaveFindLook, CaveFinds, RiftGates).
const OFF := {"soft":false,"halos":false,"moss":false,"embers":0,"twins":false,"figure":"today","fungus":"own",
	"lava_energy":0.0,"ember_light_energy":0.0,"moth_energy":0.0,"moss_energy":0.0,
	"crystal_energy":LookProbeCave.FIND_LIGHT_ENERGY,"crystal_range":LookProbeCave.CRYSTAL_RANGE,
	"fungus_energy":LookProbeCave.FIND_LIGHT_ENERGY,"fungus_range":LookProbeCave.FUNGUS_RANGE,"gate_energy":RiftGates.LIGHT_NIGHT}
## The embers' clock in every still (s), so each variant shows them alike.
const FROZEN_TIME := 7.3
## The moss's noise seed.
const MOSS_SEED := 41
## A crystal's halo sits this high over its light (m), on the cluster.
const CRYSTAL_HALO_LIFT := 0.4

var app: Node
var stage: LookProbeCave
var mask: LookProbeLightMask
var embers: LookProbeEmbers
var twins: LookProbeTwins
var figure: LookProbeFigure
## Halo per light: key -> MeshInstance3D.
var halos := {}
## The fungi's own materials (WorldPropScatter's shared ones) and their
## recoloured twins.
var _fungus_own := {}
var _fungus_tinted := {}
var pooled: Array[Dictionary] = []

func setup(owner_app: Node, cave: LookProbeCave) -> void:
	app = owner_app
	stage = cave
	mask = LookProbeLightMask.new()
	mask.centre_on(LookProbeCave.CENTRE)
	embers = LookProbeEmbers.new()
	embers.name = "ProbeEmbers"
	stage.add_child(embers)
	embers.setup()
	twins = LookProbeTwins.new()
	twins.name = "ProbeTwins"
	stage.add_child(twins)
	figure = LookProbeFigure.new()
	figure.setup(stage.player)
	for key: String in _halo_keys():
		var halo := LookProbeLights.halo_node(key)
		stage.add_child(halo)
		halos[key] = halo

## The variant `name`, every value resolved.
static func variant(name: String) -> Dictionary:
	var look := DEFAULTS.duplicate()
	for key: String in VIEW_KEYS: look[key] = LookProbeLook.DEFAULTS[key]
	look.merge(VARIANTS.get(name,{}),true)
	return look

## Sets the variant `name` (the shot only moves the camera); returns its values.
func apply(_shot: String, name: String) -> Dictionary:
	var today := name=="today"
	var look := variant("probe" if today else name)
	if today: look.merge(OFF,true)
	var sky: Dictionary = {"ambient":app.CAVE_AMBIENT,"ambient_energy":app.CAVE_AMBIENT_ENERGY,"background":app.CAVE_BACKGROUND}
	sky.merge(look.sky_overrides,true)
	var night := LookProbeSky.apply(app,"cave",sky,float(look.ambient_scale))
	var glow: PlayerGlow = stage.player.glow
	glow.set_night_factor(night)
	glow.set_depth(1.0)
	stage.show_gate(str(look.gate))
	_lights(look,today)
	_fungi(look)
	_moss(look)
	embers.lay(LookProbeCave.lava_centre(),LookProbeCave.LAVA_RADIUS,look,FROZEN_TIME)
	CaveMemory.show(stage.memory,float(look.memory))
	figure.apply(look)
	_halos(look)
	twins.lay(stage.casters(),pooled,(app.camera as Camera3D).global_transform.basis.x,look)
	return look

## Every light at the variant's strength; the probe's soft islands and its
## pool, or today's falloffs with every light the game has.
func _lights(look: Dictionary, today: bool) -> void:
	var soft := bool(look.soft)
	var moss_glow := float(look.moss_glow) if bool(look.moss) else 0.0
	LookProbeLook.set_global("probe_light",Vector4(1.0 if soft else 0.0,float(look.soft_exponent),moss_glow,0.0))
	var decay := 0.0 if soft else LookProbeCave.FIND_DECAY
	for light: OmniLight3D in stage.crystal_lights: _shine(light,light.light_color,float(look.crystal_energy),float(look.crystal_range),decay)
	# Today a cave's fungi shine in the finds' teal (CaveFindLook); the probe's
	# in its tint or in the catalogue fungi's own warm glow.
	var fungus_colour: Color = CaveFindLook.KIND_LOOKS[CaveFinds.FUNGUS].mid if today \
		else (look.fungus_colour if str(look.fungus)=="teal" else LookProbeCave.FUNGUS_OWN_LIGHT)
	for light: OmniLight3D in stage.fungus_lights: _shine(light,fungus_colour,float(look.fungus_energy),float(look.fungus_range),decay)
	for i in range(stage.moss_lights.size()):
		var patch: Vector3 = LookProbeCave.MOSS[i]
		_shine(stage.moss_lights[i],look.moss_colour,float(look.moss_energy) if bool(look.moss) else 0.0,patch.z+float(look.moss_reach),decay)
	# The pool's light as the cave-waters package sets it (CaveLavaLight: the
	# mockup's colour, energy and lift over the pool's floor the user chose,
	# reaching the pool's radius and 4 m beyond).
	var reach := LookProbeCave.LAVA_RADIUS+float(look.lava_reach)
	stage.lava_light.global_position = LookProbeCave.lava_floor()+Vector3.UP*float(look.lava_lift)
	_shine(stage.lava_light,look.lava_colour,float(look.lava_energy),reach,decay)
	_shine(stage.ember_light,look.ember_colour,float(look.ember_light_energy) if int(look.embers)>0 else 0.0,float(look.ember_light_range),decay)
	_shine(stage.moth_light,Entity.ELEMENT_TINTS[LookProbeCave.ELEMENT],float(look.moth_energy),float(look.moth_range),decay)
	for key: String in stage.gates:
		var gate: OmniLight3D = (stage.gates[key] as Dictionary).light
		_shine(gate,gate.light_color,float(look.gate_energy) if key==stage.gate_shown else 0.0,gate.omni_range,0.0 if soft else LookProbeCave.FIND_DECAY)
	# The figure's light: its range underground came with set_depth.
	var rift: OmniLight3D = stage.player.glow.light
	if rift!=null:
		rift.omni_attenuation = 0.0 if soft else LookProbeLights.RIFT_DECAY
		if soft: rift.omni_range = float(look.rift_range)
	if today:
		# Today every light shines as the game sets it; the engine keeps its own 8 per mesh.
		pooled.clear()
		return
	# One pool for every light (§16.11), or the budget per terrain chunk (the
	# engine's own limit is per mesh).
	var world := stage.world_lights()
	var managed: Array[OmniLight3D] = [rift]
	managed.append_array(world)
	var fixed := LookProbeLights.unmanaged(get_tree().root,stage.get_world_3d(),managed)
	if str(look.pool)=="mesh": pooled = LookProbeLights.pool_by_mesh(rift,world,_focus_now(),stage.chunks,fixed)
	else: pooled = LookProbeLights.pool(rift,world,_focus_now(),fixed)

static func _shine(light: OmniLight3D, colour: Color, energy: float, reach: float, decay: float) -> void:
	light.light_color = colour
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = decay
	light.visible = energy>0.0

## Where the camera looks now (the shot's focus), for the pool.
func _focus_now() -> Vector3:
	return app.focus if "focus" in app else LookProbeCave.CENTRE

## The fungi glow in their own warm colour (the catalogue's glow mask) or
## recoloured to the variant's tint (the crystal texels' path of
## world_prop_wind: the mask's texels take the tint), on their own material.
func _fungi(look: Dictionary) -> void:
	var teal := str(look.fungus)=="teal"
	for i in range(stage.props.size()):
		if stage.prop_roles[i]!=LookProbeCave.FUNGUS: continue
		var sprite := stage.props[i].get_child(0) as MeshInstance3D
		if not _fungus_own.has(i): _fungus_own[i] = sprite.material_override
		if not teal:
			sprite.material_override = _fungus_own[i]
			continue
		if not _fungus_tinted.has(i):
			var tinted := (_fungus_own[i] as ShaderMaterial).duplicate() as ShaderMaterial
			tinted.set_shader_parameter("crystal_tex",stage.prop_data[i].get("glow_mask"))
			tinted.set_shader_parameter("has_crystal",true)
			tinted.set_shader_parameter("has_glow",false)
			_fungus_tinted[i] = tinted
		var material: ShaderMaterial = _fungus_tinted[i]
		material.set_shader_parameter("crystal_tint",look.fungus_colour)
		material.set_shader_parameter("crystal_glow",float(look.fungus_glow))
		sprite.material_override = material

## The glowing moss in the light mask (its own glow on the ground).
func _moss(look: Dictionary) -> void:
	mask.clear()
	var on := bool(look.moss)
	if on:
		var patches: Array[Vector3] = []
		for patch: Vector3 in LookProbeCave.MOSS:
			var at := LookProbeCave.ground_at(Vector2(patch.x,patch.y))
			patches.append(Vector3(at.x,at.z,patch.z))
		mask.moss(patches,look.moss_colour,MOSS_SEED)
	mask.show(on)

func _halo_keys() -> Array[String]:
	var keys: Array[String] = ["lava","moth","gate_wall","gate_floor"]
	for i in range(stage.crystal_lights.size()): keys.append("crystal_%d" % i)
	for i in range(stage.fungus_lights.size()): keys.append("fungus_%d" % i)
	return keys

## A soft halo round each light that glows (none on the moss and the embers).
func _halos(look: Dictionary) -> void:
	var on := bool(look.halos)
	# The lava's halo glows over its surface wherever its light hangs (a halo
	# above the cave view's cut would go with it).
	LookProbeLights.show_halo(halos.lava,on and stage.lava_light.visible,LookProbeCave.lava_centre(),look.lava_colour,look,float(look.halo_lava))
	LookProbeLights.show_halo(halos.moth,on and stage.moth_light.visible,stage.moth_light.global_position,stage.moth_light.light_color,look,float(look.halo_moth))
	for key: String in stage.gates:
		var gate: OmniLight3D = (stage.gates[key] as Dictionary).light
		LookProbeLights.show_halo(halos["gate_"+key],on and key==stage.gate_shown,gate.global_position,gate.light_color,look,float(look.halo_gate))
	for i in range(stage.crystal_lights.size()):
		var light := stage.crystal_lights[i]
		LookProbeLights.show_halo(halos["crystal_%d" % i],on,light.global_position+Vector3.UP*CRYSTAL_HALO_LIFT,light.light_color,look,float(look.halo_crystal))
	for i in range(stage.fungus_lights.size()):
		var light := stage.fungus_lights[i]
		LookProbeLights.show_halo(halos["fungus_%d" % i],on,light.global_position,light.light_color,look,float(look.halo_fungus))
