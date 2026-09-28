extends MeshInstance3D
## World overlays (neurobiological-ai.md §13): sight cone at the current light,
## the line of sight to the player (green seen, red not), live noise rings,
## scent trail points and learned place valence (red avoid, green approach).

const Arena := preload("res://prototype/neuro/sensors/neuro_arena.gd")
const PlaceMemory := preload("res://prototype/neuro/neural/place_memory.gd")
const LIFT := 0.04
const ARC_STEPS := 24
const RING_STEPS := 32
const VALENCE_GRID := 4
const SEEN := Color(0.35, 1.0, 0.55)
const HIDDEN := Color(1.0, 0.35, 0.3)
const CONE := Color(0.45, 0.95, 0.95, 0.9)
const NOISE := Color(1.0, 0.85, 0.35)
const SCENT := Color(0.85, 0.55, 1.0)

var lines := ImmediateMesh.new()

func _ready() -> void:
	mesh = lines
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	material_override = material

func _v(p: Vector2) -> Vector3:
	return Vector3(p.x, LIFT, p.y)

func _line(a: Vector2, b: Vector2, colour: Color) -> void:
	lines.surface_set_color(colour)
	lines.surface_add_vertex(_v(a))
	lines.surface_set_color(colour)
	lines.surface_add_vertex(_v(b))

func _ring(center: Vector2, radius: float, colour: Color) -> void:
	for i in range(RING_STEPS):
		_line(center+Vector2.RIGHT.rotated(TAU*i/RING_STEPS)*radius, center+Vector2.RIGHT.rotated(TAU*(i+1)/RING_STEPS)*radius, colour)

func redraw(sim: RefCounted, fox: Dictionary, profile: Dictionary) -> void:
	lines.clear_surfaces()
	lines.surface_begin(Mesh.PRIMITIVE_LINES)
	var arena: RefCounted = sim.arena
	var pos: Vector2 = fox.pos
	# Sight cone (omniscient classic brain: none).
	if fox.brain.kind!="classic":
		var reach: float = float(profile.sight_range_day)*lerpf(float(profile.sight_range_min), 1.0, arena.light_at(pos))
		var half := deg_to_rad(float(profile.sight_half_angle_deg))
		var base: float = (fox.heading as Vector2).angle()
		var previous := pos
		for i in range(ARC_STEPS+1):
			var point := pos+Vector2.RIGHT.rotated(base-half+2.0*half*i/ARC_STEPS)*reach
			_line(previous, point, CONE)
			previous = point
		_line(previous, pos, CONE)
	# Line of sight to each player.
	for id: String in arena.players:
		var p: Vector2 = arena.players[id].pos
		_line(pos, p, SEEN if arena.los(pos, p) else HIDDEN)
		for point: Array in arena.players[id].trail:
			_ring(point[0], 0.08, SCENT)
	# Live noise events: ring = hearing reach of that sound.
	for n: Dictionary in arena.noises:
		_ring(n.pos, Arena.NOISE_RANGE*float(n.loudness), NOISE)
	# Learned place valence around home.
	_valence(fox, profile, arena.total_minutes)
	lines.surface_end()

func _valence(fox: Dictionary, profile: Dictionary, now: float) -> void:
	var brain: RefCounted = fox.brain
	if brain.kind=="classic": return
	var cell: float = profile.place_cell
	var home: Vector2 = fox.home
	for gy in range(-VALENCE_GRID, VALENCE_GRID):
		for gx in range(-VALENCE_GRID, VALENCE_GRID):
			var corner := Vector2(floor(home.x/cell)+gx, floor(home.y/cell)+gy)*cell
			var v: float = brain._valence_at(corner+Vector2(cell, cell)*0.5, home, {}, now)
			if absf(v)<0.05: continue
			var colour := Color(1.0, 0.25, 0.2, absf(v)) if v<0.0 else Color(0.3, 1.0, 0.4, absf(v))
			var inset := Vector2(0.1, 0.1)
			var a := corner+inset
			var b := corner+Vector2(cell, cell)-inset
			_line(a, Vector2(b.x, a.y), colour)
			_line(Vector2(b.x, a.y), b, colour)
			_line(b, Vector2(a.x, b.y), colour)
			_line(Vector2(a.x, b.y), a, colour)
