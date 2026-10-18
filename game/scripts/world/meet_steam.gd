class_name MeetSteam
extends CPUParticles3D
## Steam where lava meets water (A4.8, user 2026-10-03: crust and steam
## where the liquids meet): pixel puffs that rise from the meeting point
## (TerrainWater.meets), swell and thin out in steps. One emitter per 2 m
## cell with meeting columns in a chunk (`points`), a child of its chunk
## body, so it goes with the chunk; WindParticles switches emitting on near
## the view focus. The puffs are lit like the ground (grey at night); the
## lava's crust there is drawn by terrain_lava.gdshader. Particle quad and
## scale are the waterfall spray's (WaterfallSpray).

const GROUP := "meet_steam"
const ACTIVE_METRES := WaterfallSpray.ACTIVE_METRES
## Emitters one chunk carries at most (the first in cell order).
const MAX_EMITTERS := 12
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
## One puff: texels, swelling to GROWTH times its size.
const TEXELS := 4.0
const GROWTH := 2.5
## Tones over a puff's life (white steam turning grey and thin), in steps.
const TONES := [Color(0.96,0.97,0.98,0.85),Color(0.88,0.9,0.92,0.6),Color(0.8,0.82,0.85,0.35)]
const TONE_STEPS := [0.0,0.35,0.7]

static var _mesh: QuadMesh
static var _tones: Gradient
static var _growth: Curve

## The meeting points of `meets` (column -> surface height in steps), one
## per 2 m cell in cell order: the middle of the cell's meeting columns at
## their highest surface (m).
static func points(meets: Dictionary) -> Array[Vector3]:
	var cells := {}
	for column: Vector2i in meets:
		var cell := TerrainWater.cell_of(column)
		var sum: Vector4 = cells.get(cell,Vector4(0.0,-INF,0.0,0.0))
		cells[cell] = Vector4(sum.x+float(column.x)+0.5,maxf(sum.y,float(meets[column])),sum.z+float(column.y)+0.5,sum.w+1.0)
	var keys := cells.keys()
	keys.sort()
	var result: Array[Vector3] = []
	for cell: Vector2i in keys:
		var sum: Vector4 = cells[cell]
		result.append(Vector3(sum.x/sum.w*TerrainEdits.COLUMN_METRES,sum.y*TerrainEdits.STEP_METRES,sum.z/sum.w*TerrainEdits.COLUMN_METRES))
	return result

## One emitter per meeting point of `meets` (points) inside the chunk whose
## first column is `origin`, MAX_EMITTERS at most.
static func create_all(meets: Dictionary, origin: Vector2i) -> Array[MeetSteam]:
	var result: Array[MeetSteam] = []
	var low := Vector2(origin)*TerrainEdits.COLUMN_METRES
	var high := low+Vector2.ONE*ChunkRuntimeCoordinator.CHUNK_METRES
	for at: Vector3 in points(meets):
		if at.x<low.x or at.z<low.y or at.x>=high.x or at.z>=high.y: continue
		if result.size()>=MAX_EMITTERS: break
		result.append(_create(at+Vector3.UP*LIFT))
	return result

static func _create(at: Vector3) -> MeetSteam:
	var emitter := MeetSteam.new()
	emitter.name = "Steam"
	emitter.add_to_group(GROUP)
	# Its engine material cannot cut it: it goes whole with the views (CutawayPieces).
	CutawayPieces.follow(emitter)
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
	if _mesh==null: _mesh = WaterfallSpray.particle(TEXELS,true)
	return _mesh

static func _ramp() -> Gradient:
	if _tones==null: _tones = WaterfallSpray.stepped_ramp(TONES,TONE_STEPS)
	return _tones

static func _curve() -> Curve:
	if _growth!=null: return _growth
	_growth = Curve.new()
	_growth.max_value = GROWTH
	_growth.add_point(Vector2(0.0,1.0))
	_growth.add_point(Vector2(1.0,GROWTH))
	return _growth
