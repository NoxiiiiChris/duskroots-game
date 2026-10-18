class_name FigureLightning
extends SpellLightning
## A figure built of lightning (ults, Documentation/plan/ults.md; user
## 2026-10-18: the Dragon-Storm's western horned head as an outline of many
## jagged bolts, rift white-violet, five caster heights; perspectively right
## for the way it faces, built only of lightning, organic, its bolts the
## spells' detailed lightning; epic: a storm while it forms, a roar before it
## rushes, a serpent's body, a glowing trail, its jaw biting shut at the
## impact).
##
## The BeastFigure is three-dimensional: its lines (jaws, teeth, horns and
## eyes on both sides, the crest on the middle, arches across) stand in the
## world along the heading, so the camera sees the head from the side, the
## front or behind as it turns. Each line is SpellLightning's fractal bolt
## with all its forks and fibrils (the Rissentladung's lightning), and a few
## thin bolts cross the head between them; the eyes are white-hot almonds.
## It lives: it breathes and bobs, a slow wave runs back along it so the horn
## tips, the mane and the neck sway more than the snout.
##
## Forming, a rift tears open in the air behind it and bolts strike down from
## the sky into it while its lines light up one after another from the horns
## to the jaws; arcs crackle up from the hand and the ground round the caster,
## its body rises from the caster's hand to its neck, and its jaw opens. Then
## it roars: its jaws gape wider, bolts burst from them, the rift closes.
## Rushing, its serpent's body (SerpentBody) snakes behind it along the way it
## flew, a fine strand runs on to the caster's hand, a light pool goes with it
## over the ground and a trail of cracks glows out behind it. At its target it
## dives and bites shut in stepped beats, drawing itself into the bite in the
## last one; BeastBurst takes over from there and the figure goes once its
## trail has glowed out (`release`).
##
## Every beat (the world's 100 ms) takes new paths; the head moves with its
## anchor between beats, the body and the trail are a second mesh in the world
## (LightningRibbons). The rift lightning shader's Riss-Sog cut reads each
## node's place; the cave's and a home's cut hide it whole by the ground under
## it (CutawayPieces). Presentation only: its random draws never decide a hit.

enum Phase {FORMING, ROAR, RUSH, BITE, GONE}

## Its look: rift energy, white-violet after the picked mockup (user
## 2026-10-18), whatever the element its blows carry.
const LOOK := {"core":Color("fbf8ff"),"mid":Color("a98bff"),"edge":Color("5a3fc0")}
## The element whose colours a rift strike's sparks take (the nearest to the look).
const SPARK_LOOK := "star"
## An outline line of width 1 (m; a line's width is a share of it): the
## spells' main bolt width; it tapers to SpellLightning's TIP.
const OUTLINE_WIDTH := 0.28
## Thin bolts a beat across the head between points of two lines at most
## WEB_REACH_M apart, their width (m) and brightness.
const WEB_BOLTS := 10
const WEB_REACH_M := 1.8
const WEB_WIDTH := 0.1
const WEB_DIM := 0.7
## The eyes: an almond of light, its length and width (m) and how wide it
## still is at its points (share).
const EYE_LENGTH := 0.65
const EYE_WIDTH := 0.5
const EYE_POINT := 0.2
## Forming: the lines light up over this share of the forming each (the
## next one starts a little later), arcs per beat from the hand and from the
## ground round the caster (within GROUND_ARC_SPREAD m of it); the body rises
## from BODY_FROM of the forming on.
const LINE_FORM := 0.35
const HAND_ARCS := 2
const GROUND_ARCS := 3
const GROUND_ARC_SPREAD := 1.6
const FORMING_ARC_WIDTH := 0.14
## How bright the forming's arcs are, and the figure while it forms: from
## FORMING_SHADE at its start to full when it is done.
const FORMING_ARC_DIM := 0.85
const FORMING_SHADE := 0.7
const BODY_FROM := 0.2
## The storm while it forms: a bolt strikes down from SKY_HEIGHT_M above into
## the figure (or the ground round the caster) on a beat with SKY_CHANCE, each
## on the strike's STROBE, SKY_WIDTH wide.
const SKY_HEIGHT_M := 18.0
const SKY_STRAY_M := 2.0
const SKY_CHANCE := 0.5
const SKY_WIDTH := 0.34
const SKY_TO_GROUND := 0.3
## The rift torn in the air behind the head: its top and bottom (figure
## heights over the anchor), how far behind the anchor (figure heights), how
## wide it opens (figure heights), how early in the forming it is open
## (share), its lips' width (m), the bolts flickering across it (how many,
## how wide (m), where along it) and the points its lips are drawn through.
const TEAR_TOP := 1.55
const TEAR_BOTTOM := 0.45
const TEAR_BACK := 1.15
const TEAR_WIDTH := 0.18
const TEAR_OPEN_BY := 0.35
const TEAR_LIP_WIDTH := 0.3
const TEAR_INNER := 3
const TEAR_INNER_WIDTH := 0.15
const TEAR_INNER_SPAN := Vector2(0.2,0.8)
const TEAR_POINTS := 7
## The jaw: shut while the head forms until this share of the forming, then
## opening to wide open when it is done; roaring it gapes ROAR_OPEN (beyond
## the trace); a bite shuts it in BITE_BEATS stepped beats, the head drawing
## itself toward the bite by IMPLODE in the last of them.
const JAW_FROM := 0.6
const BITE_BEATS := 2
const IMPLODE := 0.6
## Where the shut jaws meet (figure heights): the bite's point. Biting, the
## head dives by BITE_DIVE_M (m) over its beats, so its jaws shut round its
## target's middle rather than over its head.
const BITE_POINT := Vector3(0.1,0.32,0.0)
const BITE_DIVE_M := 1.6
## The roar: ROAR_BEATS beats, the jaw gaping ROAR_OPEN, the head rearing
## ROAR_LIFT_M; bolts burst from the jaws (ROAR_BOLTS a beat) ROAR_REACH long
## (m), spreading ROAR_SPREAD (radians) round the heading, ROAR_WIDTH wide.
const ROAR_BEATS := 3
const ROAR_OPEN := 1.3
const ROAR_LIFT_M := 0.6
const ROAR_BOLTS := 9
const ROAR_REACH := Vector2(3.0,6.5)
const ROAR_SPREAD := 0.6
const ROAR_WIDTH := 0.3
const ROAR_MOUTH := Vector3(0.18,0.36,0.0)
## How far the roar's bolts tilt down and up (share of its spread).
const ROAR_TILT := Vector2(0.5,0.7)
## Its life: the sway at the back of the head (figure heights) and from how
## far behind the snout it is whole (figure heights), the wave's rate (1/s)
## and how fast it runs back along the head (radians per figure height); the
## head's bob (m) and rate (1/s); the open jaw's breath (share it closes) and
## rate (1/s).
const SWAY := 0.03
const SWAY_BACK := 1.0
const SWAY_RATE := 4.0
const SWAY_WAVE := 6.0
const BOB_M := 0.15
const BOB_RATE := 2.6
const JAW_BREATH := 0.15
const JAW_BREATH_RATE := 5.0
## Rushing: how often a beat is dim (share) and how dim.
const DIM_CHANCE := 0.15
const DIM := 0.65
## Its light: the pool it casts round itself (range m, energy), low over the
## ground while it rushes (m), brighter while it roars and bites.
const FIGURE_LIGHT_RANGE := 8.0
const FIGURE_LIGHT_ENERGY := 1.9
const LIGHT_POOL_LIFT := 0.9
const LOUD_LIGHT_ENERGY := 2.6
## It goes after this long whatever happens (s; it never outstays a run that
## lost its driver).
const MAX_SECONDS := 14.0

var figure: BeastFigure
## The figure's height (m), where its origin is (the anchor, world), the way
## it faces (level) and the ground under it (its cut follows that ground).
var size_m := 1.0
var anchor := Vector3.ZERO
var heading := Vector3.RIGHT
var foot := Vector3.ZERO
var phase := Phase.FORMING
## The forming's share (0..1), the caster's hand and feet.
var forming := 0.0
var hand := Vector3.ZERO
var feet := Vector3.ZERO
## The way behind the head back to the hand (world, head first, the hand
## last) and the ground's height under each of its points (NAN: none).
var trail := PackedVector3Array()
var trail_ground := PackedFloat32Array()
## Its body and trail.
var serpent := SerpentBody.new()
var _body := MeshInstance3D.new()
var _age := 0.0
var _roar_age := 0.0
var _bite_age := 0.0
var _hold_until_ms := 0
var _shade := 1.0
## Bolts from the sky while it forms: {to (head-local), age, path, was_bright}.
var _sky: Array[Dictionary] = []

## A figure of `beast_figure`, `height_m` tall, under `parent`, forming at
## `at` facing `toward`; `lit` gives it a light. It goes with the cave's and
## a home's cut by the ground under it.
static func forming_at(parent: Node3D, beast_figure: BeastFigure, height_m: float, at: Vector3, toward: Vector3, lit: bool = true) -> FigureLightning:
	var shown := FigureLightning.new()
	shown.figure = beast_figure
	shown.size_m = height_m
	shown._setup("",lit)
	shown.anchor = at
	shown.foot = at
	shown._face(toward)
	parent.add_child(shown)
	shown.global_position = at
	CutawayPieces.follow(shown)
	CutawayPieces.place(shown,at)
	shown._jump()
	return shown

## A SpellLightning strike from `from` to `to` in the rift look (no ring, no
## dust), under `parent`; `lit` gives it a light.
static func rift_strike(parent: Node3D, from: Vector3, to: Vector3, lit: bool) -> SpellLightning:
	var bolt := SpellLightning.strike(parent,from,to,SPARK_LOOK,NAN,0.0,lit)
	for key: String in ["core","mid","edge"]: bolt._material.set_shader_parameter(key,LOOK[key])
	if bolt.light!=null: bolt.light.light_color = LOOK.mid
	return bolt

## The figure's axes in the world for a figure facing `way` (level), `size`
## m tall: [toward the snout, up, its side (+z)].
static func axes(way: Vector3, size: float) -> Array[Vector3]:
	var forward := Vector3(way.x,0.0,way.z)
	forward = forward.normalized() if forward.length_squared()>0.000001 else Vector3.RIGHT
	return [forward*size,Vector3.UP*size,forward.cross(Vector3.UP).normalized()*size]

## The first `share` of the polyline `line` (by its length).
static func prefix(line: PackedVector3Array, share: float) -> PackedVector3Array:
	if share>=1.0: return line
	var result := PackedVector3Array()
	if share<=0.0 or line.size()<2: return result
	var total := 0.0
	for index in range(line.size()-1): total += line[index].distance_to(line[index+1])
	var left := total*share
	result.append(line[0])
	for index in range(line.size()-1):
		var piece := line[index].distance_to(line[index+1])
		if piece>=left:
			result.append(line[index].lerp(line[index+1],left/piece if piece>0.0 else 1.0))
			return result
		left -= piece
		result.append(line[index+1])
	return result

## `path` with pieces of at most `step` m.
static func split(path: PackedVector3Array, step: float) -> PackedVector3Array:
	var result := PackedVector3Array([path[0]])
	for index in range(1,path.size()):
		var from := path[index-1]
		var to := path[index]
		var pieces := maxi(1,ceili(from.distance_to(to)/step))
		for piece in range(1,pieces+1): result.append(from.lerp(to,float(piece)/pieces))
	return result

## The bite's point (world): the front of the shut jaws after the dive.
func bite_point() -> Vector3:
	return anchor+_local(axes(heading,size_m),BITE_POINT)+Vector3.DOWN*BITE_DIVE_M

## The figure shows `share` of its forming at `at` facing `toward`; arcs
## leave the caster's `hand_point` and the ground round `feet_point`.
func show_forming(at: Vector3, toward: Vector3, share: float, hand_point: Vector3, feet_point: Vector3) -> void:
	phase = Phase.FORMING
	forming = clampf(share,0.0,1.0)
	hand = hand_point
	feet = feet_point
	_place(at,toward,feet_point)

## The figure is done and roars where it formed.
func roar() -> void:
	if phase!=Phase.FORMING: return
	phase = Phase.ROAR
	forming = 1.0
	_roar_age = 0.0
	_beat_left = 0.0

## The figure rushes at `at` facing `toward` over the ground point `ground`;
## `way` is the way behind it back to the hand (world, head first, the hand
## last), `way_ground` the ground's height under each point of it (NAN:
## none found). It lays its trail as it passes.
func show_rush(at: Vector3, toward: Vector3, ground: Vector3, way: PackedVector3Array, way_ground: PackedFloat32Array) -> void:
	phase = Phase.RUSH
	trail = way
	trail_ground = way_ground
	if not way.is_empty(): hand = way[way.size()-1]
	_place(at,toward,ground)
	serpent.pass_over(self,ground,heading,_age)

## The figure bites shut where it is (its target reached): it dives, the jaw
## closes in BITE_BEATS stepped beats and the head draws itself into the bite.
func bite() -> void:
	if phase==Phase.BITE or phase==Phase.GONE: return
	phase = Phase.BITE
	_bite_age = 0.0
	_beat_left = 0.0

## The head and its body are gone (the burst has taken over); the trail
## glows out, then the figure goes.
func release() -> void:
	phase = Phase.GONE
	_beat_left = 0.0

## How open the jaw is now (0 shut .. 1 wide open as traced, beyond: gaping).
func jaw_open() -> float:
	match phase:
		Phase.FORMING: return smoothstep(JAW_FROM,1.0,forming)
		Phase.ROAR: return ROAR_OPEN
		Phase.RUSH: return 1.0-JAW_BREATH*(0.5+0.5*sin(_age*JAW_BREATH_RATE))
		Phase.BITE: return 1.0-clampf(float(_bite_beat()+1)/float(BITE_BEATS),0.0,1.0)
	return 0.0

## Whether its roar is over.
func roared() -> bool:
	return phase==Phase.ROAR and _roar_age>=ROAR_BEATS*BEAT_S

## The picture holds for `seconds` of real time (a hit stop while the world
## runs on: co-op, user 2026-10-18).
func freeze(seconds: float) -> void:
	_hold_until_ms = Time.get_ticks_msec()+int(seconds*1000.0)

func _setup(element_id: String, lit: bool) -> void:
	super._setup(element_id,lit)
	name = "FigureLightning"
	top_level = true
	for key: String in ["core","mid","edge"]: _material.set_shader_parameter(key,LOOK[key])
	_body.name = "Body"
	_body.top_level = true
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.material_override = _material
	add_child(_body)
	if light!=null:
		light.omni_range = FIGURE_LIGHT_RANGE
		light.light_color = LOOK.mid

func _face(toward: Vector3) -> void:
	if Vector2(toward.x,toward.z).length_squared()>0.0001: heading = Vector3(toward.x,0.0,toward.z).normalized()

func _place(at: Vector3, toward: Vector3, ground: Vector3) -> void:
	anchor = at
	foot = ground
	_face(toward)
	if is_inside_tree():
		global_position = at
		CutawayPieces.place(self,ground)

func _bite_beat() -> int:
	return mini(floori(_bite_age/BEAT_S+0.001),BITE_BEATS-1)

func _process(delta: float) -> void:
	if Time.get_ticks_msec()<_hold_until_ms: return
	_advance(delta)
	if _age>=MAX_SECONDS or (phase==Phase.GONE and not serpent.glowing(_age)):
		stop()
		return
	if _beat_left<=0.0: _jump()

## Its clocks run on by `delta` s (its own and its phase's, the sky's bolts).
func _advance(delta: float) -> void:
	_age += delta
	_beat_left -= delta
	if phase==Phase.ROAR: _roar_age += delta
	if phase==Phase.BITE: _bite_age += delta
	for bolt: Dictionary in _sky: bolt.age = float(bolt.age)+delta
	_sky = _sky.filter(func(bolt: Dictionary) -> bool: return float(bolt.age)<STRIKE_SECONDS)

## One beat: new paths for what shows, its brightness and light.
func _jump() -> void:
	_beat_left += BEAT_S
	if _beat_left<=0.0: _beat_left = BEAT_S
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var facing := camera.global_basis.z if camera!=null else Vector3.BACK
	var right := camera.global_basis.x if camera!=null else Vector3.RIGHT
	var frame := axes(heading,size_m)
	var side := frame[2].normalized()
	var head: Array = []
	var body: Array = []
	var glow := FIGURE_LIGHT_ENERGY
	var pool := frame[1]*0.5
	match phase:
		Phase.FORMING:
			_shade = lerpf(FORMING_SHADE,1.0,forming)
			_figure(head,frame,facing,forming)
			_forming_arcs(head,frame,facing)
			_storm(head,frame,facing,right,smoothstep(0.0,TEAR_OPEN_BY,forming))
			serpent.forming_into(self,body,anchor+_local(frame,_alive(figure.neck)),hand,side,facing,_age,clampf((forming-BODY_FROM)/(1.0-BODY_FROM),0.0,1.0),_shade)
		Phase.ROAR:
			_shade = 1.0
			var roared_share := clampf(_roar_age/(ROAR_BEATS*BEAT_S),0.0,1.0)
			_figure(head,frame,facing,1.0)
			_roar_into(head,frame,facing)
			_storm(head,frame,facing,right,1.0-roared_share)
			serpent.forming_into(self,body,anchor+_local(frame,_alive(figure.neck)),hand,side,facing,_age,1.0,_shade)
			glow = LOUD_LIGHT_ENERGY
		Phase.RUSH:
			_shade = DIM if _random.randf()<DIM_CHANCE else 1.0
			_figure(head,frame,facing,1.0)
			serpent.rush_into(self,body,anchor+_local(frame,_alive(figure.neck)),trail,trail_ground,side,facing,_age,_shade)
			pool = foot-anchor+Vector3.UP*LIGHT_POOL_LIFT
		Phase.BITE:
			_shade = 1.0
			_figure(head,frame,facing,1.0)
			if _bite_beat()<BITE_BEATS-1: serpent.rush_into(self,body,anchor+_local(frame,_alive(figure.neck)),trail,trail_ground,side,facing,_age,_shade)
			glow = LOUD_LIGHT_ENERGY
		Phase.GONE:
			glow = 0.0
	_sky_into(head,facing)
	serpent.trail_into(body,_age)
	if light!=null:
		light.global_position = anchor+pool
		EffectLights.want(light,glow*_shade)
	mesh = LightningRibbons.build(head,facing,Vector3.ZERO,_random)
	if body.is_empty():
		_body.mesh = null
	else:
		var origin: Vector3 = (body[0].points as PackedVector3Array)[0]
		_body.global_position = origin
		_body.mesh = LightningRibbons.build(body,facing,origin,_random)

## A figure point (figure heights) in the head's frame, relative to its anchor.
static func _local(frame: Array[Vector3], point: Vector3) -> Vector3:
	return frame[0]*point.x+frame[1]*point.y+frame[2]*point.z

## `point` (figure heights) as the living head has it now: bobbing, and
## swaying by a wave that runs back along the head, more the further it lies
## behind the snout; roaring, rearing; biting, diving, and in the bite's
## last beat drawn toward the bite.
func _alive(point: Vector3) -> Vector3:
	var back := clampf(-point.x/SWAY_BACK,0.0,1.0)
	var wave := _age*SWAY_RATE-point.x*SWAY_WAVE
	var bob := sin(_age*BOB_RATE)*BOB_M/size_m
	var living := point+Vector3(0.0,sin(wave)*SWAY*back+bob,cos(wave*0.8+point.y*SWAY_WAVE)*SWAY*0.7*back)
	if phase==Phase.ROAR: living.y += sin(PI*clampf(_roar_age/(ROAR_BEATS*BEAT_S),0.0,1.0))*ROAR_LIFT_M/size_m
	if phase==Phase.BITE:
		var dive := BITE_DIVE_M*float(_bite_beat()+1)/float(BITE_BEATS)/size_m
		living.y -= dive
		if _bite_beat()==BITE_BEATS-1: living = living.lerp(BITE_POINT+Vector3.DOWN*dive,IMPLODE)
	return living

## The figure into `strips` (head-local): every line as a detailed bolt (the
## jaw's as open as the phase has it), each lit by `share` of the forming
## (they light up in their order, both sides of a line together), thin bolts
## across the head between them and the eyes.
func _figure(strips: Array, frame: Array[Vector3], facing: Vector3, share: float) -> void:
	var lit_lines: Array[PackedVector3Array] = []
	var open := jaw_open()
	for index in range(figure.lines.size()):
		var start := (1.0-LINE_FORM)*float(figure.order[index])/float(maxi(figure.traced-1,1))
		var lit := clampf((share-start)/LINE_FORM,0.0,1.0) if share<1.0 else 1.0
		if lit<=0.0: continue
		var points := PackedVector3Array()
		var of_jaw := figure.jaw[index]
		for point: Vector3 in figure.lines[index]: points.append(_local(frame,_alive(figure.jaw_point(point,open) if of_jaw else point)))
		var path := prefix(points,lit)
		if path.size()<2: continue
		lit_lines.append(path)
		# A line that keeps its shape (teeth) is split ahead into pieces the
		# lightning's fractal halves less often: roughness 0 splits it down to
		# SEGMENT_M, so it stays straight between its points.
		var rough := figure.roughness[index]
		if rough<1.0: path = split(path,SEGMENT_M/maxf(1.0-rough,0.001))
		_bolt(path,OUTLINE_WIDTH*figure.widths[index],_shade,facing,0,strips,TIP)
	_web(strips,lit_lines,facing)
	if share<1.0-LINE_FORM*0.5: return
	for eye: Vector3 in figure.eyes:
		# An almond: two strips from its middle out, each narrowing to its point.
		var at := _local(frame,_alive(eye))
		var along := frame[0].normalized()*EYE_LENGTH*0.5
		for way: Vector3 in [along,-along]:
			strips.append(_strip(PackedVector3Array([at,at+way]),EYE_WIDTH,EYE_WIDTH*EYE_POINT,Strip.BOLT,_shade,false))

## Thin bolts between points of two lines close enough, across the head.
func _web(strips: Array, lines: Array[PackedVector3Array], facing: Vector3) -> void:
	if lines.size()<2: return
	var reach := WEB_REACH_M*WEB_REACH_M
	for bolt in range(WEB_BOLTS):
		var first := _random.randi_range(0,lines.size()-1)
		var second := _random.randi_range(0,lines.size()-1)
		if first==second: continue
		var from := lines[first][_random.randi_range(0,lines[first].size()-1)]
		var to := lines[second][_random.randi_range(0,lines[second].size()-1)]
		var apart := from.distance_squared_to(to)
		if apart>reach or apart<0.04: continue
		_bolt(PackedVector3Array([from,to]),WEB_WIDTH,WEB_DIM*_shade,facing,FORK_DEPTH,strips,TIP)

## The forming's arcs (head-local): from the hand and from the ground round
## the caster up to points of the figure lit so far.
func _forming_arcs(strips: Array, frame: Array[Vector3], facing: Vector3) -> void:
	var lines := _lit_lines()
	for arc in range(HAND_ARCS+GROUND_ARCS):
		var line := figure.lines[lines[_random.randi_range(0,lines.size()-1)]]
		var end := _local(frame,_alive(line[_random.randi_range(0,line.size()-1)]))
		var start := hand-anchor
		if arc>=HAND_ARCS: start = _round_caster()-anchor
		_bolt(PackedVector3Array([start,end]),FORMING_ARC_WIDTH,FORMING_ARC_DIM,facing,1,strips,TIP)

## The lines lit so far by the forming (at least the first).
func _lit_lines() -> Array[int]:
	var lit := maxi(ceili(float(figure.traced)*forming),1)
	var lines: Array[int] = []
	for index in range(figure.lines.size()):
		if figure.order[index]<lit: lines.append(index)
	return lines

## A point on the ground round the caster.
func _round_caster() -> Vector3:
	var spot := Vector2(_random.randf_range(-1.0,1.0),_random.randf_range(-1.0,1.0)).normalized()*_random.randf_range(0.3,GROUND_ARC_SPREAD)
	return Vector3(feet.x+spot.x,feet.y,feet.z+spot.y)

## The storm while it forms (head-local): now and then a bolt from the sky
## (into the figure, or the ground round the caster) and the rift torn in the
## air behind the head, `open` (0..1) as wide as it is now.
func _storm(strips: Array, frame: Array[Vector3], facing: Vector3, right: Vector3, open: float) -> void:
	if phase==Phase.FORMING and _random.randf()<SKY_CHANCE:
		var to := _round_caster()-anchor
		if _random.randf()>=SKY_TO_GROUND:
			var line := figure.lines[_lit_lines()[_random.randi_range(0,_lit_lines().size()-1)]]
			to = _local(frame,_alive(line[_random.randi_range(0,line.size()-1)]))
		_sky.append({"to":to,"age":0.0,"path":PackedVector3Array(),"was_bright":0.0})
	if open<=0.0: return
	var top := frame[1]*TEAR_TOP-frame[0]*TEAR_BACK
	var bottom := frame[1]*TEAR_BOTTOM-frame[0]*TEAR_BACK
	var width := right.normalized()*size_m*TEAR_WIDTH*open
	for lip: float in [-1.0,1.0]:
		var path := PackedVector3Array()
		for step in range(TEAR_POINTS):
			var t := float(step)/float(TEAR_POINTS-1)
			path.append(top.lerp(bottom,t)+width*lip*sin(PI*t))
		_bolt(path,TEAR_LIP_WIDTH,open,facing,1,strips,TIP)
	for inner in range(TEAR_INNER):
		var t := _random.randf_range(TEAR_INNER_SPAN.x,TEAR_INNER_SPAN.y)
		var at := top.lerp(bottom,t)
		_bolt(PackedVector3Array([at-width*sin(PI*t),at+width*sin(PI*t)]),TEAR_INNER_WIDTH,open,facing,1,strips,TIP)

## The sky's bolts into `strips` (head-local), each on its own strobe.
func _sky_into(strips: Array, facing: Vector3) -> void:
	for bolt: Dictionary in _sky:
		var beat := mini(floori(float(bolt.age)/BEAT_S+0.001),STROBE.size()-1)
		var bright := STROBE[beat]
		var to: Vector3 = bolt.to
		if bright>0.0 and ((bolt.path as PackedVector3Array).is_empty() or float(bolt.was_bright)<=0.0):
			var from := to+Vector3(_random.randf_range(-SKY_STRAY_M,SKY_STRAY_M),SKY_HEIGHT_M,_random.randf_range(-SKY_STRAY_M,SKY_STRAY_M))
			bolt.path = PackedVector3Array([from,to])
		bolt.was_bright = bright
		if bright>0.0: _bolt(bolt.path,SKY_WIDTH,bright,facing,0,strips,TIP)

## The roar's bolts bursting from the jaws (head-local).
func _roar_into(strips: Array, frame: Array[Vector3], facing: Vector3) -> void:
	var mouth := _local(frame,_alive(ROAR_MOUTH))
	var forward := frame[0].normalized()
	for bolt in range(ROAR_BOLTS):
		var way := forward.rotated(Vector3.UP,_random.randf_range(-ROAR_SPREAD,ROAR_SPREAD))
		way = way.rotated(way.cross(Vector3.UP).normalized(),_random.randf_range(-ROAR_SPREAD*ROAR_TILT.x,ROAR_SPREAD*ROAR_TILT.y))
		_bolt(PackedVector3Array([mouth,mouth+way*_random.randf_range(ROAR_REACH.x,ROAR_REACH.y)]),ROAR_WIDTH,1.0,facing,0,strips,FORK_TIP)
