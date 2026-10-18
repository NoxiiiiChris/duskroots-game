class_name SpellLightning
extends MeshInstance3D
## Procedural rift lightning (spells v1, Documentation/plan/spells.md §5; user
## 2026-10-17: the Rissentladung as dynamic lightning, built from shaders and
## particles, as cheap as it can be; 2026-10-18: "real lightning" after the
## user's references). Every bolt is a fractal path: its line halved again and
## again, each middle pushed aside across the view by a share of its piece
## (gently while the pieces are long, so it keeps its way; sharply once they
## are short, so it is jagged). Forks branch off it and fork again, dimmer and
## thinner each time and tapering to their tips; hair-thin fibrils bristle
## from it; its width wavers along the way. One mesh holds them all as
## camera-facing ribbons (dr_fx_rift_lightning): a narrow white heart in a
## glow and a halo that adds its light, whole texels across. A strike flickers
## on the world's 100 ms beat after STROBE (a flash, dark, a new flash on a
## new path, dying away); on its flashes sparks fly where it ends, and where
## it strikes the ground a ring runs out and dust rises. A crackle (a charge at the hand, the
## Rissschild's skin) is the same with short arcs from one point or from a
## sphere's surface, flickering on the beat until it is told to go. The path
## is built from a polyline, so later shapes (a variant's figure of
## lightning) can follow any outline. Presentation only: its random draws
## never decide a hit (the blow is the authority's line).

const SHADER := preload("res://art/shaders/fx/dr_fx_rift_lightning.gdshader")
const BEAT_S := 0.1
## A strike shows for STRIKE_SECONDS; STROBE is its brightness on each beat
## (0: dark); a flash after a dark beat takes a new path.
const STRIKE_SECONDS := 0.5
const STROBE: Array[float] = [1.0,0.0,1.0,0.65,0.35]
## The fractal path: no piece longer than SEGMENT_M (FINE_SEGMENT_M on a
## fibril, so a short hair still zigzags), at most MAX_LEVELS halvings; a
## middle strays up to ROUGHNESS of its piece, ROUGHNESS_LONG while the piece
## is longer than LONG_M.
const SEGMENT_M := 0.25
const FINE_SEGMENT_M := 0.07
const MAX_LEVELS := 9
const ROUGHNESS := 0.3
const ROUGHNESS_LONG := 0.07
const LONG_M := 1.0
## Forks: about FORKS_PER_M along a bolt (at most MAX_FORKS on one), turned
## off its way by an angle in FORK_TURN (radians) across the view, a share in
## FORK_LENGTH of what is left of the bolt long, FORK_THIN as wide and
## FORK_DIM as bright as the bolt where they leave it; they fork again down to
## FORK_DEPTH.
const FORKS_PER_M := 0.9
const MAX_FORKS := 5
const FORK_TURN := Vector2(0.35,0.95)
const FORK_LENGTH := Vector2(0.18,0.4)
const FORK_THIN := 0.6
const FORK_DIM := 0.7
const FORK_DEPTH := 2
## Fibrils: about FIBRILS_PER_M short hairs on a bolt and its first forks,
## FIBRIL_LENGTH long (m), turned off its way by FIBRIL_TURN (radians),
## FIBRIL_WIDTH wide (m) and FIBRIL_DIM as bright.
const FIBRILS_PER_M := 1.5
const FIBRIL_LENGTH := Vector2(0.15,0.5)
const FIBRIL_TURN := Vector2(0.5,1.3)
const FIBRIL_WIDTH := 0.06
const FIBRIL_DIM := 0.55
## Ribbon widths (m, halo included) of a strike and a crackle's arc, how wide
## a bolt still is at its tip (share) and a fork at its tip, how much a bolt's
## width wavers from point to point (share); the texel the shader counts its
## bands in (the spell clips' texel).
const MAIN_WIDTH := 0.24
const ARC_WIDTH := 0.1
const TIP := 0.55
const FORK_TIP := 0.15
const WAVER := 0.35
const TEXEL := 0.0158
## What a strip is to the shader (UV2.x).
enum Strip {BOLT, RING = 2}
## The ring on the ground where it strikes: its radius from start to end of
## the strike (m; a strike may run it further), its band (m), its segments,
## how far over the ground (m), how much thinner it is by the strike's end.
const RING_RADIUS := Vector2(0.25,1.4)
const RING_WIDTH := 0.14
const RING_SEGMENTS := 28
const RING_LIFT := 0.03
const RING_THIN := 0.75
## The ring is out at its full radius after this (s): two beats before the
## strike ends, while its band still shows.
const RING_RUN_S := STRIKE_SECONDS-2.0*BEAT_S
## A crackle: arcs on a beat, their length (m) by the charge's share, how
## bright it is (share, plus the charge's share times CRACKLE_GROW), how often
## a beat is dark; from a sphere's surface the arcs leave this much outward
## (the rest along it).
const ARCS := 3
const ARC_LENGTH := Vector2(0.18,0.5)
## How far a crackle's arc leans down or up (its way's height, before it is
## made a unit: arcs from a hand rise more often than they fall).
const ARC_RISE := Vector2(-0.4,1.0)
const CRACKLE_BRIGHT := 0.6
const CRACKLE_GROW := 0.4
const CRACKLE_DARK := 0.25
const SHELL_OUT := 0.6
## Its light: range (m) and energy at a full flash.
const LIGHT_RANGE := 3.2
const LIGHT_ENERGY := 1.6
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
## A crackle from a sphere's surface: its radius round `from` (0: from the point).
var shell := 0.0
## The ground's height under the strike's end (NAN: no ring, no dust) and how
## far its ring runs out (m).
var ground_y := NAN
var ring_to := RING_RADIUS.y
## Its own light (none for the many small ones: the light budget).
var light: OmniLight3D
## How many bright beats a crackle has shown (its sound pulses with them).
var flashes := 0
## The ground it goes with in the cave and home cuts, the depth views and
## the Riss-Sog (its shader's piece cut; user 2026-10-16): a strike's ground
## under its end, a crackle's under its point until its owner says where it
## stands (the caster's feet).
var foot := Vector3.ZERO
var _left := STRIKE_SECONDS
var _beat_left := 0.0
var _beat := 0
var _was_bright := 0.0
var _bolts: Array = []
var _random := RandomNumberGenerator.new()
var _material := ShaderMaterial.new()

## A strike from `from` to `to` in `element`'s colours, under `parent`; with a
## `ground` height under `to` its ring runs out there to `ring` m and dust
## rises; `lit` gives it a light.
static func strike(parent: Node3D, from_point: Vector3, to_point: Vector3, element_id: String, ground: float = NAN, ring: float = RING_RADIUS.y, lit: bool = true) -> SpellLightning:
	var bolt := SpellLightning.new()
	bolt._setup(element_id,lit)
	bolt.from = from_point
	bolt.to = to_point
	bolt.ground_y = ground
	bolt.ring_to = ring
	bolt.foot = Vector3(to_point.x,ground,to_point.z) if not is_nan(ground) else to_point
	parent.add_child(bolt)
	bolt._jump()
	if not is_nan(ground): bolt._puff(Vector3(to_point.x,ground,to_point.z),DUST,DUST_SCALE,DUST_STRENGTH)
	return bolt

## A crackle round `at` (from a sphere of `shell_radius` round it, when given)
## in `element`'s colours, until `stop`; `lit` gives it a light.
static func crackling(parent: Node3D, at: Vector3, element_id: String, shell_radius: float = 0.0, lit: bool = true) -> SpellLightning:
	var arcs := SpellLightning.new()
	arcs._setup(element_id,lit)
	arcs.crackle = true
	arcs.from = at
	arcs.shell = shell_radius
	arcs.foot = at-Vector3.UP*shell_radius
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

func _setup(element_id: String, lit: bool) -> void:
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
	if not lit: return
	light = OmniLight3D.new()
	light.omni_range = LIGHT_RANGE
	light.light_color = look.mid
	light.shadow_enabled = false
	add_child(light)

func _process(delta: float) -> void:
	_beat_left -= delta
	if not crackle:
		_left -= delta
		if _left<=0.0:
			stop()
			return
	if _beat_left<=0.0: _jump()

## One beat: how bright it is, a new path after a dark beat (every beat for a
## crackle), its sparks, ring and light. The beats keep their cadence; a long
## hitch drops the beats it missed, and a strike's beat and ring follow the
## time it has shown, never the count of beats drawn.
func _jump() -> void:
	_beat_left += BEAT_S
	if _beat_left<=0.0: _beat_left = BEAT_S
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var facing: Vector3 = camera.global_basis.z if camera!=null else Vector3.BACK
	var bright := 0.0
	var strips: Array = []
	if crackle:
		bright = 0.0 if _random.randf()<CRACKLE_DARK else CRACKLE_BRIGHT+CRACKLE_GROW*share
		if bright>0.0: flashes += 1
		_bolts.clear()
		for arc in range(ARCS):
			var way := Vector3(_random.randf_range(-1.0,1.0),_random.randf_range(ARC_RISE.x,ARC_RISE.y),_random.randf_range(-1.0,1.0)).normalized()
			var start := from
			if shell>0.0:
				start = from+way*shell
				var along := way.cross(Vector3(_random.randf_range(-1.0,1.0),_random.randf_range(-1.0,1.0),_random.randf_range(-1.0,1.0))).normalized()
				way = (way*SHELL_OUT+along*(1.0-SHELL_OUT)).normalized()
			_bolt(PackedVector3Array([start,start+way*lerpf(ARC_LENGTH.x,ARC_LENGTH.y,share)]),ARC_WIDTH,1.0,facing,FORK_DEPTH-1,_bolts,TIP)
		strips.append_array(_bolts)
		if light!=null: light.global_position = from
	else:
		var shown := STRIKE_SECONDS-_left
		_beat = mini(floori(shown/BEAT_S+0.001),STROBE.size()-1)
		bright = STROBE[_beat]
		if bright>0.0 and (_bolts.is_empty() or _was_bright<=0.0):
			_bolts.clear()
			_bolt(PackedVector3Array([from,to]),MAIN_WIDTH,1.0,facing,0,_bolts,TIP)
			_puff(to,SPARKS,SPARK_SCALE,SPARK_STRENGTH)
		if bright>0.0: strips.append_array(_bolts)
		if light!=null: light.global_position = from.lerp(to,0.5)
		_was_bright = bright
	_material.set_shader_parameter("life",bright)
	_material.set_shader_parameter("piece_foot",foot)
	if light!=null: EffectLights.want(light,LIGHT_ENERGY*bright)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ribbons(tool,strips,facing)
	if not crackle and not is_nan(ground_y):
		var age := clampf((STRIKE_SECONDS-_left)/RING_RUN_S,0.0,1.0)
		_material.set_shader_parameter("ring_life",1.0-RING_THIN*float(_beat)/float(STROBE.size()))
		_ring(tool,Vector3(to.x,ground_y+RING_LIFT,to.z),lerpf(RING_RADIUS.x,ring_to,age))
	mesh = tool.commit()

## A strip for the ribbons: its points, its width at its start and its end,
## its Strip kind, its brightness and whether its width wavers.
func _strip(points: PackedVector3Array, width_from: float, width_to: float, kind: Strip, brightness: float, wavers: bool) -> Dictionary:
	return {"points":points,"from":width_from,"to":width_to,"kind":kind,"bright":brightness,"wavers":wavers}

## A bolt along the polyline `path`, `width` m wide where it leaves and `tip`
## of that at its end, `brightness` bright, with its forks (from `depth` on)
## and fibrils, into `strips`.
func _bolt(path: PackedVector3Array, width: float, brightness: float, facing: Vector3, depth: int, strips: Array, tip: float) -> void:
	var points := _fractal(path,facing,SEGMENT_M)
	strips.append(_strip(points,width,width*tip,Strip.BOLT,brightness,true))
	if points.size()<3: return
	var length := 0.0
	for index in range(path.size()-1): length += path[index].distance_to(path[index+1])
	var spots := float(points.size()-2)
	if depth<FORK_DEPTH:
		var forks := 0
		var chance := FORKS_PER_M*length/spots
		for index in range(1,points.size()-1):
			if forks>=MAX_FORKS: break
			if _random.randf()>=chance: continue
			var along := float(index)/float(points.size()-1)
			var reach := length*(1.0-along)*_random.randf_range(FORK_LENGTH.x,FORK_LENGTH.y)
			var start := points[index]
			_bolt(PackedVector3Array([start,start+_turned(points,index,facing,FORK_TURN)*reach]),lerpf(width,width*tip,along)*FORK_THIN,
				brightness*FORK_DIM,facing,depth+1,strips,FORK_TIP)
			forks += 1
	if depth<FORK_DEPTH:
		var chance := FIBRILS_PER_M*length/spots
		for index in range(1,points.size()-1):
			if _random.randf()>=chance: continue
			var start := points[index]
			var hair := PackedVector3Array([start,start+_turned(points,index,facing,FIBRIL_TURN)*_random.randf_range(FIBRIL_LENGTH.x,FIBRIL_LENGTH.y)])
			strips.append(_strip(_fractal(hair,facing,FINE_SEGMENT_M),FIBRIL_WIDTH,FIBRIL_WIDTH*FORK_TIP,Strip.BOLT,brightness*FIBRIL_DIM,false))

## The way at `points[index]`, turned off it across the view by an angle in
## `turns` (radians) to either side.
func _turned(points: PackedVector3Array, index: int, facing: Vector3, turns: Vector2) -> Vector3:
	var way := (points[index+1]-points[index-1]).normalized()
	return way.rotated(facing.normalized(),_random.randf_range(turns.x,turns.y)*(1.0 if _random.randf()<0.5 else -1.0))

## A fractal path along the polyline `path`: its pieces halved again and
## again, each middle pushed aside across the view by up to ROUGHNESS of its
## piece (ROUGHNESS_LONG while the piece is long), until no piece is longer
## than `segment` m.
func _fractal(path: PackedVector3Array, facing: Vector3, segment: float) -> PackedVector3Array:
	var points := path
	for level in range(MAX_LEVELS):
		var split := PackedVector3Array()
		var longest := 0.0
		for index in range(points.size()-1):
			var p := points[index]
			var q := points[index+1]
			var piece := p.distance_to(q)
			split.append(p)
			if piece<=segment: continue
			var side := (q-p).cross(facing)
			side = side.normalized() if side.length_squared()>0.0000001 else Vector3.UP
			var roughness := ROUGHNESS_LONG if piece>LONG_M else ROUGHNESS
			var middle := (p+q)*0.5+side*_random.randf_range(-roughness,roughness)*piece
			split.append(middle)
			longest = maxf(longest,maxf(p.distance_to(middle),middle.distance_to(q)))
		split.append(points[points.size()-1])
		points = split
		if longest<=segment: break
	return points

## Every strip as one camera-facing ribbon without gaps at its kinks (each
## point turns across the mean of its two pieces); UV.y is how far across its
## middle a corner lies (m, signed: the middle stays where it is however the
## width changes from point to point), UV2 its kind and the half width there,
## COLOR.a its brightness, for the shader.
func _ribbons(tool: SurfaceTool, strips: Array, facing: Vector3) -> void:
	for strip: Dictionary in strips:
		var points: PackedVector3Array = strip.points
		var count := points.size()
		if count<2: continue
		var kind := float(strip.kind)
		var shade := Color(1.0,1.0,1.0,float(strip.bright))
		var sides := PackedVector3Array()
		var halves := PackedFloat32Array()
		for index in range(count):
			var across := (points[mini(index+1,count-1)]-points[maxi(index-1,0)]).cross(facing)
			across = across.normalized() if across.length_squared()>0.0000001 else Vector3.UP
			var half := lerpf(float(strip.from),float(strip.to),float(index)/float(count-1))*0.5
			if bool(strip.wavers): half *= 1.0+_random.randf_range(-WAVER,WAVER)
			sides.append(across*half)
			halves.append(half)
		for index in range(count-1):
			var u0 := float(index)/float(count-1)
			var u1 := float(index+1)/float(count-1)
			var a := points[index]
			var b := points[index+1]
			for corner: Array in [[u0,-1.0,a-sides[index],halves[index]],[u1,-1.0,b-sides[index+1],halves[index+1]],[u1,1.0,b+sides[index+1],halves[index+1]],
				[u0,-1.0,a-sides[index],halves[index]],[u1,1.0,b+sides[index+1],halves[index+1]],[u0,1.0,a+sides[index],halves[index]]]:
				tool.set_color(shade)
				tool.set_uv(Vector2(float(corner[0]),float(corner[1])*float(corner[3])))
				tool.set_uv2(Vector2(kind,float(corner[3])))
				tool.add_vertex(corner[2])

## The ring flat on the ground round `centre`, `radius` m to its band's middle.
func _ring(tool: SurfaceTool, centre: Vector3, radius: float) -> void:
	var half := RING_WIDTH*0.5
	var kind := Vector2(float(Strip.RING),half)
	for segment in range(RING_SEGMENTS):
		var a := Vector3.RIGHT.rotated(Vector3.UP,TAU*segment/RING_SEGMENTS)
		var b := Vector3.RIGHT.rotated(Vector3.UP,TAU*(segment+1)/RING_SEGMENTS)
		var corners := [[-1.0,centre+a*(radius-half)],[-1.0,centre+b*(radius-half)],[1.0,centre+b*(radius+half)],
			[-1.0,centre+a*(radius-half)],[1.0,centre+b*(radius+half)],[1.0,centre+a*(radius+half)]]
		for corner: Array in corners:
			tool.set_color(Color.WHITE)
			tool.set_uv(Vector2(0.0,float(corner[0])*half))
			tool.set_uv2(kind)
			tool.add_vertex(corner[1])

## A burst of `preset` in its colours at `at` (sparks where it strikes, dust).
func _puff(at: Vector3, preset: String, scale: float, strength: float) -> void:
	var footfalls := Footfalls.of(self)
	if footfalls==null or footfalls.particles==null: return
	var look := RiftFx.style(element)
	footfalls.particles.emit(preset,at,[look.core,look.mid,look.edge],scale,Vector3.ZERO,strength)
