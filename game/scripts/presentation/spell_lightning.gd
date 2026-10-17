class_name SpellLightning
extends MeshInstance3D
## Procedural rift lightning (spells v1, Documentation/plan/spells.md §5; user
## 2026-10-17: the Rissentladung as dynamic lightning, built from shaders and
## particles, as cheap as it can be). One mesh holds every bolt: a main bolt
## from `from` to `to` and its branches, each a jagged polyline drawn as a
## camera-facing ribbon (dr_fx_rift_lightning). On every beat of the world
## (100 ms) the path jumps anew, sparks fly where it strikes and its light
## flickers; it thins out over its life and frees itself. A crackle (the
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
## Ribbon widths (m): the main bolt, a branch, a crackle's arc.
const MAIN_WIDTH := 0.11
const BRANCH_WIDTH := 0.06
const ARC_WIDTH := 0.05
## A crackle: arcs round its point, their length (m) by the charge's share.
const ARCS := 2
const ARC_LENGTH := Vector2(0.18,0.5)
## Its light: range (m) and energy, flickering by beat between these shares.
const LIGHT_RANGE := 3.2
const LIGHT_ENERGY := 1.6
const FLICKER := Vector2(0.55,1.0)
## Sparks where it strikes (PixelParticles preset, scale, strength).
const SPARKS := "sparks"
const SPARK_SCALE := 2.0
const SPARK_STRENGTH := 2.0

var element := ""
var from := Vector3.ZERO
var to := Vector3.ZERO
var crackle := false
var share := 0.0
var light: OmniLight3D
var _left := STRIKE_SECONDS
var _beat_left := 0.0
var _random := RandomNumberGenerator.new()
var _material := ShaderMaterial.new()

## A strike from `from` to `to` in `element`'s colours, under `parent`.
static func strike(parent: Node3D, from_point: Vector3, to_point: Vector3, element_id: String) -> SpellLightning:
	var bolt := SpellLightning.new()
	bolt._setup(element_id)
	bolt.from = from_point
	bolt.to = to_point
	parent.add_child(bolt)
	bolt._jump()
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

## The crackle goes.
func stop() -> void:
	if light!=null: EffectLights.want(light,0.0)
	queue_free()

func _setup(element_id: String) -> void:
	element = element_id
	name = "SpellLightning"
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shader = SHADER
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

## A new path for every bolt, sparks and the light's flicker (one beat).
func _jump() -> void:
	_beat_left = BEAT_S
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
			strips.append([_path(from,end,MIN_KINKS),ARC_WIDTH])
		light.global_position = from
	else:
		var main := _path(from,to,maxi(MIN_KINKS,roundi(from.distance_to(to)*KINKS_PER_M)))
		strips.append([main,MAIN_WIDTH])
		for branch in range(BRANCHES):
			var start: Vector3 = main[_random.randi_range(1,main.size()-2)]
			var way := (to-from)
			var turned := way.rotated(Vector3.UP,_random.randf_range(-BRANCH_TURN,BRANCH_TURN))*_random.randf_range(BRANCH_LENGTH.x,BRANCH_LENGTH.y)
			strips.append([_path(start,start+turned,MIN_KINKS),BRANCH_WIDTH])
		light.global_position = from.lerp(to,0.5)
		_sparks(to)
	EffectLights.want(light,LIGHT_ENERGY*flick*((0.5+0.5*share) if crackle else 1.0))
	mesh = _ribbons(strips,facing)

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

## Every strip [points, width] as one camera-facing ribbon mesh (UV.y across).
func _ribbons(strips: Array, facing: Vector3) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for strip: Array in strips:
		var points: Array = strip[0]
		var half := float(strip[1])*0.5
		for index in range(points.size()-1):
			var a: Vector3 = points[index]
			var b: Vector3 = points[index+1]
			var across := (b-a).cross(facing).normalized()*half
			var u0 := float(index)/float(points.size()-1)
			var u1 := float(index+1)/float(points.size()-1)
			for corner: Array in [[u0,0.0,a-across],[u1,0.0,b-across],[u1,1.0,b+across],[u0,0.0,a-across],[u1,1.0,b+across],[u0,1.0,a+across]]:
				tool.set_uv(Vector2(float(corner[0]),float(corner[1])))
				tool.add_vertex(corner[2])
	return tool.commit()

func _sparks(at: Vector3) -> void:
	var footfalls := Footfalls.of(self)
	if footfalls==null or footfalls.particles==null: return
	var look := RiftFx.style(element)
	footfalls.particles.emit(SPARKS,at,[look.core,look.mid,look.edge],SPARK_SCALE,Vector3.ZERO,SPARK_STRENGTH)
