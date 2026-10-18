class_name SpellLightning
extends MeshInstance3D
## Procedural rift lightning (spells v1, Documentation/plan/spells.md §5; user
## 2026-10-17: the Rissentladung as dynamic lightning, built from shaders and
## particles, as cheap as it can be). One mesh holds every bolt: a main bolt
## from `from` to `to` and its branches, each a jagged polyline drawn as a
## camera-facing ribbon (dr_fx_rift_lightning). On every beat of the world
## (100 ms) the path jumps anew, sparks fly where it strikes and its light
## flickers; it thins out over its life and frees itself. A strike is a thick
## bolt (user 2026-10-18, after the user's pixel-art references): a white
## heart in a see-through glow halo, two swirl streaks winding round it, and
## where it strikes a ring running out over the ground and a puff of dust
## rising. A crackle (the
## charge at the hands) is the same with short arcs round one point, held
## until it is told to go. Presentation only: its random draws never decide
## a hit (the blow is the authority's line).

const SHADER := preload("res://art/shaders/fx/dr_fx_rift_lightning.gdshader")
const BEAT_S := 0.1
## A strike: how long it shows (s), how many branches, how far its path may
## stray from the straight line (share of its length) and how many kinks a metre.
const STRIKE_SECONDS := 0.5
const BRANCHES := 3
const STRAY := 0.08
const KINKS_PER_M := 3.0
const MIN_KINKS := 4
## A branch leaves the main bolt somewhere along it, this long (share of the
## main bolt) and turned off it by up to this much (radians).
const BRANCH_LENGTH := Vector2(0.15,0.35)
const BRANCH_TURN := 0.9
## Ribbon widths (m, halo included): the main bolt, a branch, a crackle's arc;
## the texel the shader counts its bands in (the spell clips' texel).
const MAIN_WIDTH := 0.5
const BRANCH_WIDTH := 0.18
const ARC_WIDTH := 0.08
const TEXEL := 0.0158
## What a strip is to the shader (UV2.x).
enum Strip {BOLT, STREAK, RING}
## Swirl streaks round the main bolt, crescents of every other half turn of a
## winding round it: how many windings, how far from it (m), turns a metre, a
## point every STREAK_STEP_M, their width (m) and how far they turn on a beat
## (radians).
const STREAKS := 2
const STREAK_RADIUS := 0.3
const STREAK_TURNS_PER_M := 0.45
const STREAK_STEP_M := 0.12
const STREAK_WIDTH := 0.07
const STREAK_TURN_PER_BEAT := 0.9
## The ring on the ground where it strikes: its radius from start to end of
## the strike (m; a strike may run it further), its band (m), its segments,
## how far over the ground (m).
const RING_RADIUS := Vector2(0.25,1.4)
const RING_WIDTH := 0.14
const RING_SEGMENTS := 28
const RING_LIFT := 0.03
## The ring is out at its full radius after this (s): two beats before the
## strike ends, while its band still shows.
const RING_RUN_S := STRIKE_SECONDS-2.0*BEAT_S
## A crackle: arcs round its point, their length (m) by the charge's share.
const ARCS := 2
const ARC_LENGTH := Vector2(0.18,0.5)
## Its light: range (m) and energy, flickering by beat between these shares.
const LIGHT_RANGE := 3.2
const LIGHT_ENERGY := 1.6
const FLICKER := Vector2(0.55,1.0)
## Sparks where it strikes (PixelParticles preset, scale, strength) and the
## dust rising there once (preset, scale, strength: its puffs' size and life).
const SPARKS := "sparks"
const SPARK_SCALE := 2.0
const SPARK_STRENGTH := 2.0
const DUST := "dust"
const DUST_SCALE := 3.0
const DUST_STRENGTH := 1.5

var element := ""
var from := Vector3.ZERO
var to := Vector3.ZERO
var crackle := false
var share := 0.0
## The ground's height under the strike's end (NAN: no ring, no dust) and how
## far its ring runs out (m).
var ground_y := NAN
var ring_to := RING_RADIUS.y
var light: OmniLight3D
var _left := STRIKE_SECONDS
var _beat_left := 0.0
var _turn := 0.0
var _random := RandomNumberGenerator.new()
var _material := ShaderMaterial.new()

## A strike from `from` to `to` in `element`'s colours, under `parent`; with a
## `ground` height under `to` its ring runs out there to `ring` m and dust
## rises.
static func strike(parent: Node3D, from_point: Vector3, to_point: Vector3, element_id: String, ground: float = NAN, ring: float = RING_RADIUS.y) -> SpellLightning:
	var bolt := SpellLightning.new()
	bolt._setup(element_id)
	bolt.from = from_point
	bolt.to = to_point
	bolt.ground_y = ground
	bolt.ring_to = ring
	parent.add_child(bolt)
	bolt._jump()
	if not is_nan(ground): bolt._puff(Vector3(to_point.x,ground,to_point.z),DUST,DUST_SCALE,DUST_STRENGTH)
	return bolt

## A crackle round `at` in `element`'s colours, until `stop` (the charge).
static func crackling(parent: Node3D, at: Vector3, element_id: String) -> SpellLightning:
	var arcs := SpellLightning.new()
	arcs._setup(element_id)
	arcs.crackle = true
	arcs.from = at
	parent.add_child(arcs)
	arcs._jump()
	return arcs

## The crackle follows its point and grows with the charge (0..1).
func hold(at: Vector3, charge_share: float) -> void:
	from = at
	share = clampf(charge_share,0.0,1.0)

## It goes at once (a crackle let go, a strike cleared).
func stop() -> void:
	if light!=null: EffectLights.want(light,0.0)
	queue_free()

func _setup(element_id: String) -> void:
	element = element_id
	name = "SpellLightning"
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shader = SHADER
	_material.set_shader_parameter("texel",TEXEL)
	var look := RiftFx.style(element_id)
	for key: String in ["core","mid","edge"]: _material.set_shader_parameter(key,look[key])
	material_override = _material
	_random.randomize()
	light = OmniLight3D.new()
	light.omni_range = LIGHT_RANGE
	light.light_color = look.mid
	light.shadow_enabled = false
	add_child(light)

func _process(delta: float) -> void:
	_beat_left -= delta
	if not crackle:
		_left -= delta
		_material.set_shader_parameter("life",clampf(_left/STRIKE_SECONDS,0.0,1.0))
		if _left<=0.0:
			EffectLights.want(light,0.0)
			queue_free()
			return
	if _beat_left<=0.0: _jump()

## A new path for every bolt, sparks and the light's flicker (one beat). The
## beats keep their cadence; a long hitch drops the beats it missed.
func _jump() -> void:
	_beat_left += BEAT_S
	if _beat_left<=0.0: _beat_left = BEAT_S
	var flick := _random.randf_range(FLICKER.x,FLICKER.y)
	_material.set_shader_parameter("flick",flick)
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var facing: Vector3 = camera.global_basis.z if camera!=null else Vector3.BACK
	var strips: Array = []
	if crackle:
		for arc in range(ARCS):
			var turn := _random.randf_range(0.0,TAU)
			var reach := lerpf(ARC_LENGTH.x,ARC_LENGTH.y,share)
			var end := from+Vector3(cos(turn),_random.randf_range(-0.4,0.6),sin(turn)).normalized()*reach
			strips.append([_path(from,end,MIN_KINKS),ARC_WIDTH,Strip.BOLT])
		light.global_position = from
	else:
		var main := _path(from,to,maxi(MIN_KINKS,roundi(from.distance_to(to)*KINKS_PER_M)))
		strips.append([main,MAIN_WIDTH,Strip.BOLT])
		for branch in range(BRANCHES):
			var start: Vector3 = main[_random.randi_range(1,main.size()-2)]
			var way := (to-from)
			var turned := way.rotated(Vector3.UP,_random.randf_range(-BRANCH_TURN,BRANCH_TURN))*_random.randf_range(BRANCH_LENGTH.x,BRANCH_LENGTH.y)
			strips.append([_path(start,start+turned,MIN_KINKS),BRANCH_WIDTH,Strip.BOLT])
		_turn += STREAK_TURN_PER_BEAT
		for streak in range(STREAKS):
			for crescent: Array in _swirl(from,to,_turn+TAU*streak/STREAKS):
				strips.append([crescent,STREAK_WIDTH,Strip.STREAK])
		light.global_position = from.lerp(to,0.5)
		_puff(to,SPARKS,SPARK_SCALE,SPARK_STRENGTH)
	EffectLights.want(light,LIGHT_ENERGY*flick*((0.5+0.5*share) if crackle else 1.0))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ribbons(tool,strips,facing)
	if not crackle and not is_nan(ground_y):
		var age := clampf((STRIKE_SECONDS-_left)/RING_RUN_S,0.0,1.0)
		_ring(tool,Vector3(to.x,ground_y+RING_LIFT,to.z),lerpf(RING_RADIUS.x,ring_to,age))
	mesh = tool.commit()

## A jagged line from `a` to `b` with `kinks` bends that stray off it.
func _path(a: Vector3, b: Vector3, kinks: int) -> Array:
	var points := [a]
	var length := a.distance_to(b)
	var way := (b-a).normalized() if length>0.0001 else Vector3.RIGHT
	var side := way.cross(Vector3.UP)
	if side.length_squared()<0.0001: side = Vector3.RIGHT
	side = side.normalized()
	var lift := side.cross(way).normalized()
	for kink in range(1,kinks):
		var t := float(kink)/float(kinks)
		var stray := length*STRAY*sin(t*PI)
		points.append(a.lerp(b,t)+side*_random.randf_range(-stray,stray)+lift*_random.randf_range(-stray,stray)*0.5)
	points.append(b)
	return points

## The crescents of a winding round the straight line from `a` to `b` that
## starts at the angle `phase` (radians): every other half turn of it.
func _swirl(a: Vector3, b: Vector3, phase: float) -> Array:
	var length := a.distance_to(b)
	var way := (b-a).normalized() if length>0.0001 else Vector3.RIGHT
	var side := way.cross(Vector3.UP)
	if side.length_squared()<0.0001: side = Vector3.RIGHT
	side = side.normalized()
	var lift := side.cross(way).normalized()
	var crescents := []
	var points := []
	var count := maxi(2,ceili(length/STREAK_STEP_M))
	for step in range(count+1):
		var along := length*step/count
		var angle := phase+along*STREAK_TURNS_PER_M*TAU
		if posmod(floori(angle/PI),2)==0:
			points.append(a+way*along+(side*cos(angle)+lift*sin(angle))*STREAK_RADIUS)
		elif not points.is_empty():
			if points.size()>1: crescents.append(points)
			points = []
	if points.size()>1: crescents.append(points)
	return crescents

## Every strip [points, width, Strip] as a camera-facing ribbon (UV.y across,
## UV2 = its kind and half width for the shader).
func _ribbons(tool: SurfaceTool, strips: Array, facing: Vector3) -> void:
	for strip: Array in strips:
		var points: Array = strip[0]
		var half := float(strip[1])*0.5
		var kind := Vector2(float(strip[2]),half)
		for index in range(points.size()-1):
			var a: Vector3 = points[index]
			var b: Vector3 = points[index+1]
			var across := (b-a).cross(facing).normalized()*half
			var u0 := float(index)/float(points.size()-1)
			var u1 := float(index+1)/float(points.size()-1)
			for corner: Array in [[u0,0.0,a-across],[u1,0.0,b-across],[u1,1.0,b+across],[u0,0.0,a-across],[u1,1.0,b+across],[u0,1.0,a+across]]:
				tool.set_uv(Vector2(float(corner[0]),float(corner[1])))
				tool.set_uv2(kind)
				tool.add_vertex(corner[2])

## The ring flat on the ground round `centre`, `radius` m to its band's middle.
func _ring(tool: SurfaceTool, centre: Vector3, radius: float) -> void:
	var half := RING_WIDTH*0.5
	var kind := Vector2(float(Strip.RING),half)
	for segment in range(RING_SEGMENTS):
		var a := Vector3.RIGHT.rotated(Vector3.UP,TAU*segment/RING_SEGMENTS)
		var b := Vector3.RIGHT.rotated(Vector3.UP,TAU*(segment+1)/RING_SEGMENTS)
		var corners := [[0.0,centre+a*(radius-half)],[0.0,centre+b*(radius-half)],[1.0,centre+b*(radius+half)],
			[0.0,centre+a*(radius-half)],[1.0,centre+b*(radius+half)],[1.0,centre+a*(radius+half)]]
		for corner: Array in corners:
			tool.set_uv(Vector2(0.0,float(corner[0])))
			tool.set_uv2(kind)
			tool.add_vertex(corner[1])

## A burst of `preset` in its colours at `at` (sparks where it strikes, dust).
func _puff(at: Vector3, preset: String, scale: float, strength: float) -> void:
	var footfalls := Footfalls.of(self)
	if footfalls==null or footfalls.particles==null: return
	var look := RiftFx.style(element)
	footfalls.particles.emit(preset,at,[look.core,look.mid,look.edge],scale,Vector3.ZERO,strength)
