class_name MeetSteam
extends CPUParticles3D
## Steam where lava meets water (A4.8, user 2026-10-03: crust and steam
## where the liquids meet): pixel puffs that rise from the meeting point
## (TerrainWater.meets), swell and thin out in steps. One emitter per
## meeting column of a chunk, a child of its chunk body, so it goes with the
## chunk; WindParticles switches emitting on near the view focus. The puffs
## are lit like the ground (grey at night); the lava's crust there is drawn
## by terrain_lava.gdshader.

const GROUP := "meet_steam"
const ACTIVE_METRES := 26.0
## Puffs alive at once, their lifetime (s), rise speed (m/s), spread
## (degrees), drift (m/s² up: they rise faster as they warm the air) and the
## emitter's radius and lift above the surface (m).
const AMOUNT := 14
const LIFETIME := 1.8
const SPEED := Vector2(0.35,0.7)
const SPREAD := 25.0
const BUOYANCY := 0.25
const RADIUS := 0.45
const LIFT := 0.05
## One puff: texels at 24 px per metre, swelling to GROWTH times its size.
const PX_PER_METRE := 24.0
const TEXELS := 4.0
const GROWTH := 2.5
## Tones over a puff's life (white steam turning grey and thin), in steps.
const TONES := [Color(0.96,0.97,0.98,0.85),Color(0.88,0.9,0.92,0.6),Color(0.8,0.82,0.85,0.35)]
const TONE_STEPS := [0.0,0.35,0.7]

static var _mesh: QuadMesh
static var _tones: Gradient
static var _growth: Curve

## One emitter per meeting column of `meets` (column -> surface height in
## steps) inside the chunk whose first column is `origin`.
static func create_all(meets: Dictionary, origin: Vector2i) -> Array[MeetSteam]:
	var result: Array[MeetSteam] = []
	var columns := meets.keys()
	columns.sort()
	for column: Vector2i in columns:
		var local := column-origin
		if local.x<0 or local.y<0 or local.x>=TerrainEdits.CHUNK_COLUMNS or local.y>=TerrainEdits.CHUNK_COLUMNS: continue
		var at := Vector3((float(column.x)+0.5)*TerrainEdits.COLUMN_METRES,float(meets[column])*TerrainEdits.STEP_METRES+LIFT,(float(column.y)+0.5)*TerrainEdits.COLUMN_METRES)
		result.append(_create(at))
	return result

static func _create(at: Vector3) -> MeetSteam:
	var emitter := MeetSteam.new()
	emitter.name = "Steam"
	emitter.add_to_group(GROUP)
	emitter.mesh = _quad()
	emitter.amount = AMOUNT
	emitter.lifetime = LIFETIME
	emitter.randomness = 1.0
	emitter.local_coords = false
	emitter.emitting = false
	emitter.position = at
	emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	emitter.emission_sphere_radius = RADIUS
	emitter.direction = Vector3.UP
	emitter.spread = SPREAD
	emitter.initial_velocity_min = SPEED.x
	emitter.initial_velocity_max = SPEED.y
	emitter.gravity = Vector3(0.0,BUOYANCY,0.0)
	emitter.color_ramp = _ramp()
	emitter.scale_amount_curve = _curve()
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return emitter

static func _quad() -> QuadMesh:
	if _mesh!=null: return _mesh
	_mesh = QuadMesh.new()
	_mesh.size = Vector2.ONE*TEXELS/PX_PER_METRE
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh.material = material
	return _mesh

static func _ramp() -> Gradient:
	if _tones!=null: return _tones
	_tones = Gradient.new()
	_tones.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	_tones.offsets = PackedFloat32Array(TONE_STEPS)
	_tones.colors = PackedColorArray(TONES)
	return _tones

static func _curve() -> Curve:
	if _growth!=null: return _growth
	_growth = Curve.new()
	_growth.max_value = GROWTH
	_growth.add_point(Vector2(0.0,1.0))
	_growth.add_point(Vector2(1.0,GROWTH))
	return _growth
