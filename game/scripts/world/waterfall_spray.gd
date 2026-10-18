class_name WaterfallSpray
extends CPUParticles3D
## Spray at the foot of a waterfall (A4.7, user 2026-09-29: "curtain, spray
## and plunge pool"): pixel droplets thrown up and out over the plunge pool,
## falling back into it. One emitter per foot (the sheet pieces the mesher
## notes in its pieces' "falls", TerrainContourStream, joined along the
## foot); a child of its chunk body, so it goes with the chunk. WindParticles
## switches emitting on near the view focus. The droplets are unshaded (the
## foot usually lies in the cliff's shadow): white by day, dimmed toward
## NIGHT_TINT at night, where they shimmer faintly (user 2026-09-29).
## A lava fall (fragment mobs) throws embers instead: fewer, slower, in the
## lava's hot tones, glowing the same by day and night.

const GROUP := "waterfall_spray"
const ACTIVE_METRES := 26.0
## Fall pieces whose feet lie closer than this (m, and within JOIN_HEIGHT m
## of height) belong to one foot.
const JOIN_METRES := 1.5
const JOIN_HEIGHT := 0.3
## Droplets per metre of foot width at a 1 m drop; the drop scales the count
## by its square root (DROP_REF m counts as one), within COUNT.
const PER_METRE := 18.0
const DROP_REF := 1.0
const COUNT := Vector2i(8,64)
## The emitter sits OUT metres out over the pool, LIFT above the water; its
## box is BOX_DEPTH deep.
const OUT := 0.25
const LIFT := 0.05
const BOX_DEPTH := 0.15
## Motion: lifetime (s), speed (m/s at a 1 m drop), spread (degrees), the
## launch direction (up, out), gravity (m/s²).
const LIFETIME := 0.9
const SPEED := Vector2(0.8,1.8)
const SPREAD := 35.0
const LAUNCH := Vector2(1.0,0.6)
const GRAVITY := 6.0
## One droplet: texels at 24 px per metre (TEXELS, scaled by SCALE_SPREAD
## per droplet).
const PX_PER_METRE := 24.0
const TEXELS := 2.0
const SCALE_SPREAD := Vector2(1.0,1.5)
## Droplet tones (terrain_stream.gdshader foam, glint, shallow) and the
## shares of the droplets from which each is picked.
const TONES := [Color(0.886,0.949,0.918),Color(0.847,0.957,0.933),Color(0.459,0.769,0.745)]
const TONE_STEPS := [0.0,0.5,0.8]
## At full night the droplets take NIGHT_TINT and shimmer with SHIMMER of
## their tone.
const NIGHT_TINT := Color(0.32,0.38,0.55)
const SHIMMER := 0.35
## Embers of a lava fall: their share of the droplet count, speed (m/s at a
## 1 m drop) and tones (terrain_lava.gdshader hot, bright, molten).
const EMBER_SHARE := 0.5
const EMBER_SPEED := Vector2(0.5,1.2)
const EMBER_TONES := [Color(1.0,0.85,0.45),Color(1.0,0.6,0.18),Color(0.9,0.35,0.08)]

static var _mesh: QuadMesh
static var _ember_mesh: QuadMesh
static var _ramp: Gradient
static var _ember_ramp: Gradient
static var _night := -1.0

## The falls noted in a chunk's mesh pieces, in cell order.
static func falls_of(pieces: Dictionary) -> Array:
	var result := []
	var keys := pieces.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y<b.y or (a.y==b.y and a.x<b.x))
	for at: Vector2i in keys: result.append_array((pieces[at] as Dictionary).get("falls",[]))
	return result

## One emitter per foot of `falls` (falls_of).
static func create_all(falls: Array) -> Array[WaterfallSpray]:
	var feet: Array[Dictionary] = []
	for fall: Dictionary in falls:
		var joined := false
		for foot: Dictionary in feet:
			var at_foot: Vector3 = foot.at
			var here: Vector3 = fall.at
			# Sheets facing apart (a pool between two falls) stay apart, and
			# lava never joins water.
			if (foot.normal as Vector2).dot(fall.normal)<0.0 or bool(foot.lava)!=bool(fall.lava): continue
			if Vector2(here.x-at_foot.x,here.z-at_foot.z).length()<JOIN_METRES+float(foot.width)*0.5 and absf(here.y-at_foot.y)<JOIN_HEIGHT:
				var weight := float(foot.width)
				var width := float(fall.width)
				foot.at = (at_foot*weight+here*width)/(weight+width)
				foot.normal = (foot.normal as Vector2)+(fall.normal as Vector2)*width
				foot.width = weight+width
				foot.drop = maxf(float(foot.drop),float(fall.drop))
				joined = true
				break
		if not joined: feet.append({"at":fall.at,"normal":(fall.normal as Vector2)*float(fall.width),"width":fall.width,"drop":fall.drop,
			"lava":fall.lava})
	var result: Array[WaterfallSpray] = []
	for foot: Dictionary in feet: result.append(_create(foot))
	return result

## The droplets' shimmer at night factor `night` (0 day .. 1 night).
static func set_night(night: float) -> void:
	var dark := clampf(night,0.0,1.0)
	if dark==_night: return
	_night = dark
	var material := _quad(false).material as StandardMaterial3D
	material.albedo_color = Color.WHITE.lerp(NIGHT_TINT,dark)*(1.0+SHIMMER*dark)

static func _create(foot: Dictionary) -> WaterfallSpray:
	var normal := (foot.normal as Vector2).normalized()
	var width := float(foot.width)
	var strength := sqrt(float(foot.drop)/DROP_REF)
	var lava := bool(foot.lava)
	var emitter := WaterfallSpray.new()
	emitter.name = "Spray"
	emitter.add_to_group(GROUP)
	# Its engine material cannot cut it: it goes whole with the views (CutawayPieces).
	CutawayPieces.follow(emitter)
	emitter.mesh = _quad(lava)
	emitter.amount = clampi(roundi(width*PER_METRE*strength*(EMBER_SHARE if lava else 1.0)),COUNT.x,COUNT.y)
	emitter.lifetime = LIFETIME
	emitter.randomness = 1.0
	emitter.local_coords = false
	emitter.emitting = false
	# Local x runs along the foot, z out over the pool.
	var out := Vector3(normal.x,0.0,normal.y)
	var at: Vector3 = foot.at
	emitter.transform = Transform3D(Basis(Vector3(normal.y,0.0,-normal.x),Vector3.UP,out),at+out*OUT+Vector3.UP*LIFT)
	emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	emitter.emission_box_extents = Vector3(width*0.5,LIFT,BOX_DEPTH)
	emitter.direction = Vector3(0.0,LAUNCH.x,LAUNCH.y)
	emitter.spread = SPREAD
	var speed := EMBER_SPEED if lava else SPEED
	emitter.initial_velocity_min = speed.x*strength
	emitter.initial_velocity_max = speed.y*strength
	emitter.gravity = Vector3(0.0,-GRAVITY,0.0)
	emitter.color_initial_ramp = _ember_tones() if lava else _tones()
	emitter.scale_amount_min = SCALE_SPREAD.x
	emitter.scale_amount_max = SCALE_SPREAD.y
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return emitter

## The droplet quad, or the ember quad (its own material, so the droplets'
## night tint never dims it).
static func _quad(lava: bool) -> QuadMesh:
	if lava:
		if _ember_mesh==null: _ember_mesh = particle(TEXELS,false)
		return _ember_mesh
	if _mesh==null: _mesh = particle(TEXELS,false)
	return _mesh

## A pixel particle's billboard quad of `texels` texels with its own
## material: unshaded and opaque (droplets, embers), or as `vapour` lit like
## the ground and see-through (MeetSteam).
static func particle(texels: float, vapour: bool) -> QuadMesh:
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE*texels/PX_PER_METRE
	var material := StandardMaterial3D.new()
	if vapour: material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	else: material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = material
	return mesh

## Droplet tones, picked at random per droplet.
static func _tones() -> Gradient:
	if _ramp==null: _ramp = stepped_ramp(TONES,TONE_STEPS)
	return _ramp

static func _ember_tones() -> Gradient:
	if _ember_ramp==null: _ember_ramp = stepped_ramp(EMBER_TONES,TONE_STEPS)
	return _ember_ramp

## A gradient that steps through `tones` at `offsets` without blending.
static func stepped_ramp(tones: Array, offsets: Array) -> Gradient:
	var ramp := Gradient.new()
	ramp.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	ramp.offsets = PackedFloat32Array(offsets)
	ramp.colors = PackedColorArray(tones)
	return ramp
