class_name LookProbeStorm
extends Node3D
## A thunderstorm for the look probe (visual-finish.md §16.5 W2-W4,
## §16.11): the storm's sky comes from its sky keys (LookProbeSky
## storm_day, storm_night) and the clouds, wind and rain of the variant;
## this node adds the lightning on a fixed timeline: a near strike (a
## stepped, branching pixel bolt on the far bank for a few frames, then its
## soft after-image; a strong omni light at the strike for the burst, in the
## light pool, so the shadow twins snap away from it and the water mirrors
## it; the sun or moon turning white-blue for the burst frames) and a far
## one (sheet lightning: the clouds in the sky mirror and the ambient light
## flicker for a few frames, no bolt). No full-screen flash: every burst is
## world light. The timeline keeps to at most three flashes a second (WCAG
## 2.3.1); "flash off" (A9's accessibility toggle) turns every burst into a
## soft light change.

## A strike's light came or went (the pool and the shadow twins follow it).
signal burst_changed

const BOLT_SHADER := preload("res://art/shaders/probe/dr_probe_bolt.gdshader")
## The bolt's pixels per metre (the props'), its size (texels) and seed; its
## core's width (texels), the glow's reach (texels); branches: their chance
## per row, their length (rows) and how far down the bolt they may start.
const BOLT_PX_PER_METRE := 24.0
const BOLT_SIZE := Vector2i(96,420)
const BOLT_SEED := 11
const CORE_TEXELS := 2
const GLOW_TEXELS := 7
const BRANCH_CHANCE := 0.035
const BRANCH_ROWS := Vector2i(18,60)
const BRANCH_DOWN := 0.75
## A zigzag run: rows between turns, and its sideways drift per row
## (texels, either way). In its last third (HOMING) the bolt drifts back
## toward the strike under it (texels per row, blended in at this rate).
const RUN_ROWS := Vector2i(5,16)
const RUN_DRIFT := 1.2
const HOMING := 0.66
const HOMING_DRIFT := 0.8
const HOMING_RATE := 0.25
## A branch's sideways step per row (texels).
const BRANCH_STEP := Vector2(0.3,1.6)
## The timeline (s from the storm's start): the near strike's frames (on,
## off, on again), its after-image's end, and the sheet lightning's frames.
## Near strike: two flashes within 0.2 s; sheet lightning a second later:
## never more than three flashes in any second.
const STRIKE := [Vector2(0.6,0.65),Vector2(0.7,0.8)]
const AFTER_END := 1.5
const SHEET := [Vector2(2.0,2.05),Vector2(2.1,2.15)]
## How long the timeline runs before it starts over (s).
const CYCLE := 3.0
## "Flash off": the burst rises and falls softly over these (s) at this share.
const SOFT_RISE := 0.3
const SOFT_FALL := 0.7
const SOFT_SHARE := 0.3
## The strike light stands this high over the strike (m).
const LIGHT_LIFT := 2.0
## The mirror twin shows the glow above this and in this colour.
const MIRROR_GLOW := 0.25
const MIRROR_TINT := Color(0.62,0.66,1.0)

var bolt_card: MeshInstance3D
var bolt_material: ShaderMaterial
var bolt_texture: ImageTexture
## The bolt as its mirror twin draws it: its core and glow in colour, the
## rest empty.
var mirror_texture: ImageTexture
## The twin LookProbeMirrors laid for the bolt (null: none); its strength
## follows the strike.
var mirror_twin: MeshInstance3D
var strike_light: OmniLight3D
## The probe's clock (s); pinned while `pinned` (the stills).
var clock := 0.0
var pinned := false
var on := false
var look: Dictionary = {}
var _sun: DirectionalLight3D
var _environment: Environment
var _clouds: LookProbeClouds
var _sun_colour := Color.WHITE
var _sun_energy := 0.0
var _ambient_energy := 0.0
var _bursting := false

func setup() -> void:
	var image := bolt(BOLT_SEED)
	bolt_texture = ImageTexture.create_from_image(image)
	mirror_texture = ImageTexture.create_from_image(mirror_image(image))
	bolt_material = ShaderMaterial.new()
	bolt_material.shader = BOLT_SHADER
	bolt_material.set_shader_parameter("bolt",bolt_texture)
	bolt_card = MeshInstance3D.new()
	bolt_card.name = "Bolt"
	var quad := QuadMesh.new()
	quad.size = Vector2(BOLT_SIZE)/BOLT_PX_PER_METRE
	quad.center_offset = Vector3(0.0,quad.size.y*0.5,0.0)
	bolt_card.mesh = quad
	bolt_card.material_override = bolt_material
	bolt_card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bolt_card.visible = false
	add_child(bolt_card)
	strike_light = OmniLight3D.new()
	strike_light.name = "StrikeLight"
	strike_light.shadow_enabled = false
	strike_light.omni_attenuation = 0.0
	strike_light.visible = false
	add_child(strike_light)

## The bolt's pixels: R its core (a stepped zigzag from the top down to the
## strike, with branches), G a soft glow round it.
static func bolt(seed: int) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var size := BOLT_SIZE
	var core := PackedByteArray()
	core.resize(size.x*size.y)
	var x := float(size.x)*0.5
	var drift := 0.0
	var run := 0
	for y in range(size.y):
		if run<=0:
			drift = rng.randf_range(-RUN_DRIFT,RUN_DRIFT)
			run = rng.randi_range(RUN_ROWS.x,RUN_ROWS.y)
		run -= 1
		# Toward the strike in the bolt's last third.
		var share := float(y)/float(size.y)
		if share>HOMING: drift = lerpf(drift,signf(float(size.x)*0.5-x)*HOMING_DRIFT,HOMING_RATE)
		x = clampf(x+drift,float(GLOW_TEXELS),float(size.x-GLOW_TEXELS-CORE_TEXELS))
		for w in range(CORE_TEXELS): core[y*size.x+int(x)+w] = 2
		if share<BRANCH_DOWN and rng.randf()<BRANCH_CHANCE: _branch(core,size,rng,int(x),y)
	var glow := PackedFloat32Array()
	glow.resize(size.x*size.y)
	for y in range(size.y):
		for x2 in range(size.x):
			if core[y*size.x+x2]==0: continue
			var reach := GLOW_TEXELS if core[y*size.x+x2]==2 else int(GLOW_TEXELS*0.5)
			for dy in range(-reach,reach+1):
				for dx in range(-reach,reach+1):
					var gx := x2+dx
					var gy := y+dy
					if gx<0 or gy<0 or gx>=size.x or gy>=size.y: continue
					var d := sqrt(float(dx*dx+dy*dy))/float(reach+1)
					var value := pow(clampf(1.0-d,0.0,1.0),2.0)
					var i := gy*size.x+gx
					if value>glow[i]: glow[i] = value
	var image := Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
	for y in range(size.y):
		for x2 in range(size.x):
			var i := y*size.x+x2
			image.set_pixel(x2,y,Color(1.0 if core[i]>0 else 0.0,glow[i],0.0,1.0))
	return image

## The bolt in colour for its mirror twin: the core white, the glow in the
## glow's colour where it is strong enough, the rest empty.
static func mirror_image(source: Image) -> Image:
	var image := Image.create(source.get_width(),source.get_height(),false,Image.FORMAT_RGBA8)
	for y in range(source.get_height()):
		for x in range(source.get_width()):
			var texel := source.get_pixel(x,y)
			if texel.r>0.5: image.set_pixel(x,y,Color.WHITE)
			elif texel.g>MIRROR_GLOW: image.set_pixel(x,y,Color(MIRROR_TINT.r*texel.g,MIRROR_TINT.g*texel.g,MIRROR_TINT.b*texel.g,1.0))
	return image

## A thinner branch from (x, y) running down and aside.
static func _branch(core: PackedByteArray, size: Vector2i, rng: RandomNumberGenerator, x: int, y: int) -> void:
	var side := -1.0 if rng.randf()<0.5 else 1.0
	var at := float(x)
	for row in range(rng.randi_range(BRANCH_ROWS.x,BRANCH_ROWS.y)):
		var by := y+row
		if by>=size.y: return
		at += side*rng.randf_range(BRANCH_STEP.x,BRANCH_STEP.y)
		if at<1.0 or at>=float(size.x-1): return
		core[by*size.x+int(at)] = maxi(core[by*size.x+int(at)],1)

## The storm of the variant (`look`: storm, strike_at given as a ground
## point, strike_* values, flash_off) under the App's `sun` and
## `environment`, its sheet lightning on `clouds`; off without `look.storm`.
## The strike light's peak is set first, so the pool keeps it.
func apply(variant_look: Dictionary, strike_at: Vector3, sun: DirectionalLight3D, environment: Environment, clouds: LookProbeClouds) -> void:
	look = variant_look
	on = bool(look.storm)
	_sun = sun
	_environment = environment
	_clouds = clouds
	_sun_colour = sun.light_color
	_sun_energy = sun.light_energy
	_ambient_energy = environment.ambient_light_energy
	bolt_card.visible = false
	strike_light.visible = false
	_bursting = false
	if not on: return
	bolt_card.global_position = strike_at
	strike_light.global_position = strike_at+Vector3.UP*LIGHT_LIFT
	strike_light.light_color = look.strike_colour
	strike_light.omni_range = float(look.strike_range)
	bolt_material.set_shader_parameter("core_colour",look.bolt_colour)
	bolt_material.set_shader_parameter("glow_colour",look.bolt_glow)

## The strike light as the timeline has it at the clock, before the pool is
## laid (the pool keeps a light only while it shines).
func prepare() -> void:
	if not on: return
	var burst := float(state(fmod(clock,CYCLE)).burst)
	strike_light.light_energy = float(look.strike_energy)*burst
	strike_light.visible = burst>0.0
	_bursting = burst>0.0

## Shows the timeline at the clock (after the pool and the twins were laid).
func show_now() -> void:
	if on: _show(fmod(clock,CYCLE))

func _process(delta: float) -> void:
	if pinned or not on: return
	clock += delta
	_show(fmod(clock,CYCLE))

## The strike's light (0..1), the bolt's core and after-image, the sun's
## burst and the sheet lightning at `t`.
func state(t: float) -> Dictionary:
	var soft := bool(look.get("flash_off",false))
	var burst := 0.0
	var core := 0.0
	for frame: Vector2 in STRIKE:
		if t>=frame.x and t<frame.y:
			burst = 1.0 if frame==STRIKE[0] else float(look.restrike)
			core = 1.0
	var first: Vector2 = STRIKE[0]
	var last: Vector2 = STRIKE[STRIKE.size()-1]
	var after := 0.0
	if t>=last.y and t<AFTER_END: after = pow(1.0-(t-last.y)/(AFTER_END-last.y),2.0)
	elif t>=first.x and t<last.y and core==0.0: after = 1.0
	var sheet := 0.0
	for frame: Vector2 in SHEET:
		if t>=frame.x and t<frame.y: sheet = 1.0
	if soft:
		var rise := clampf((t-first.x)/SOFT_RISE,0.0,1.0)
		var fall := 1.0-clampf((t-first.x-SOFT_RISE)/SOFT_FALL,0.0,1.0)
		burst = SOFT_SHARE*minf(rise,fall)
		core = burst
		after = 0.0
		sheet = 0.0
	return {"burst":burst,"core":core,"after":after*float(look.after_image),"sheet":sheet}

func _show(t: float) -> void:
	var now := state(t)
	var burst := float(now.burst)
	strike_light.light_energy = float(look.strike_energy)*burst
	strike_light.visible = burst>0.0
	if (burst>0.0)!=_bursting:
		_bursting = burst>0.0
		burst_changed.emit()
	bolt_material.set_shader_parameter("core",float(now.core)*float(look.bolt_strength))
	bolt_material.set_shader_parameter("after",float(now.after))
	bolt_card.visible = float(now.core)>0.0 or float(now.after)>0.0
	var sun_burst := burst*float(look.sun_burst)
	_sun.light_color = _sun_colour.lerp(look.strike_colour,clampf(sun_burst,0.0,1.0))
	_sun.light_energy = _sun_energy*(1.0+sun_burst)
	var sheet := float(now.sheet)
	_environment.ambient_light_energy = _ambient_energy*(1.0+sheet*float(look.sheet_ambient))
	if _clouds!=null: _clouds.flash(sheet*float(look.sheet_clouds)+burst*float(look.strike_clouds))
	if mirror_twin!=null:
		mirror_twin.visible = bolt_card.visible
		var material := mirror_twin.material_override as ShaderMaterial
		material.set_shader_parameter("strength",float(look.mirror_strength)*maxf(float(now.core),float(now.after))*float(look.bolt_strength))

## The bolt as a mirror-twin caster (LookProbeMirrors): its texture, size
## and feet (figure lighting: its own light).
func caster() -> Dictionary:
	if not on: return {}
	var size := Vector2(BOLT_SIZE)/BOLT_PX_PER_METRE
	return {"foot":bolt_card.global_position,"texture":mirror_texture,"flip":false,"size_m":size,"anchor_uv":Vector2(0.5,1.0),
		"height_m":size.y,"radius_m":0.5,"figure":true,"bolt":true}
