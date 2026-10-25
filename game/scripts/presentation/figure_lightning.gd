class_name FigureLightning
extends SpellLightning
## A figure built of lightning (ults, Documentation/plan/ults.md; user
## 2026-10-18: the Dragon-Storm's western horned head as an outline of many
## jagged bolts, rift white-violet, its height the spell's (four caster
## heights since 2026-10-20); perspectively right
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
## Forming, its storm (FigureStorm) tears a rift open in the air behind it
## and strikes bolts down from the sky into it while its lines light up one
## after another from the horns to the jaws; arcs crackle up from the hand and
## the ground round the caster, its body rises from the caster's hand to its
## neck, and its jaw opens. Then it roars: its jaws gape wider, bolts burst
## from them, the rift closes.
## Rushing, its serpent's body (SerpentBody) snakes behind it along the way it
## flew, a fine strand runs on to the caster's hand, a light pool goes with it
## over the ground and a trail of cracks glows out behind it. At its target it
## dives and bites shut in stepped beats, drawing itself into the bite in the
## last one; BeastBurst takes over from there and the figure goes once its
## trail has glowed out (`release`).
##
## Every beat (the world's 100 ms) takes new paths; the head moves with its
## anchor between beats, the body and the trail are a second mesh in the world
## (LightningRibbons). A beat's head is built over the frames of the beat
## before it, a part at a time, posed for the moment it will show
## (LightningBeat); the body and the trail are built when it shows, so they
## never lag behind the head; a new phase (the forming, the roar, the bite)
## shows PHASE_LEAD_S later, built over the frames between. It goes with the cave's and a home's cut, the depth
## views and the Riss-Sog by the ground under its head (`foot`, the rift
## lightning shader's piece cut, as every spell visual does). Presentation
## only: its random draws never decide a hit.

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
## next one starts a little later); the body rises from BODY_FROM of the
## forming on; the figure is FORMING_SHADE bright at its start, full when it
## is done.
const LINE_FORM := 0.35
const FORMING_SHADE := 0.7
const BODY_FROM := 0.2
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
## A new phase shows this long after it began (s; built over the frames
## between); the end shows at once (it builds next to nothing).
const PHASE_LEAD_S := 0.05
## How often a beat is planned anew at most as it shows, a sky bolt refused
## each time (each time one more stays steady; one is all a refusal needs).
const REPLANS := 3

var figure: BeastFigure
## The figure's height (m), where its origin is (the anchor, world) and the
## way it faces (level); SpellLightning's `foot` is the ground under it.
var size_m := 1.0
var anchor := Vector3.ZERO
var heading := Vector3.RIGHT
var phase := Phase.FORMING
## The forming's share (0..1), the caster's hand and feet.
var forming := 0.0
var hand := Vector3.ZERO
var feet := Vector3.ZERO
## The way behind the head back to the hand (world, head first, the hand
## last) and the ground's height under each of its points (NAN: none).
var trail := PackedVector3Array()
var trail_ground := PackedFloat32Array()
## Its body and trail, its storm while it forms.
var serpent := SerpentBody.new()
var storm := FigureStorm.new()
var _body := MeshInstance3D.new()
var _age := 0.0
var _roar_age := 0.0
var _bite_age := 0.0
var _hold_until_ms := 0
var _shade := 1.0
## The next beat's head being built, the lines built for it so far (the web
## runs between them), and the pose it is built for (the clocks at the moment
## it shows, the frame and the view then).
var _next_beat := LightningBeat.new()
var _next_lines: Array[PackedVector3Array] = []
var _pose_age := 0.0
var _pose_roar := 0.0
var _pose_bite := 0.0
var _pose_forming := 0.0
var _pose_frame: Array[Vector3] = []
var _pose_facing := Vector3.BACK
var _pose_right := Vector3.RIGHT

## A figure of `beast_figure`, `height_m` tall, under `parent`, forming at
## `at` facing `toward`; `lit` gives it a light. Its first beat shows
## PHASE_LEAD_S later, built over the frames between (spells count run
## 2026-10-25: built at once it cost the cast's first frame; user 2026-10-25),
## its light dark until then.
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
	if shown.light!=null: EffectLights.want(shown.light,0.0)
	shown._show_now(PHASE_LEAD_S)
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

## The corners of the box round its figure as it stands (world), for framing it.
func corners() -> PackedVector3Array:
	var frame := axes(heading,size_m)
	var box := figure.bounds
	var result := PackedVector3Array()
	for corner in range(8):
		var point := box.get_endpoint(corner)
		result.append(anchor+_local(frame,point))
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
	_show_now(PHASE_LEAD_S)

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
	_show_now(PHASE_LEAD_S)

## The head and its body are gone (the burst has taken over); the trail
## glows out, then the figure goes.
func release() -> void:
	phase = Phase.GONE
	_show_now(0.0)

## How open the jaw is now (0 shut .. 1 wide open as traced, beyond: gaping).
func jaw_open() -> float:
	match phase:
		Phase.FORMING: return smoothstep(JAW_FROM,1.0,_pose_forming)
		Phase.ROAR: return ROAR_OPEN
		Phase.RUSH: return 1.0-JAW_BREATH*(0.5+0.5*sin(_pose_age*JAW_BREATH_RATE))
		Phase.BITE: return 1.0-clampf(float(_bite_beat()+1)/float(BITE_BEATS),0.0,1.0)
	return 0.0

## Whether its roar is over.
func roared() -> bool:
	return phase==Phase.ROAR and _roar_age>=ROAR_BEATS*BEAT_S

## It goes: its sky's bolts give back what they held of the flash budget.
func stop() -> void:
	storm.drop(self)
	super.stop()

## The picture holds for `seconds` of real time (a hit stop while the world
## runs on: co-op, user 2026-10-18).
func freeze(seconds: float) -> void:
	_hold_until_ms = Time.get_ticks_msec()+int(seconds*1000.0)

func _setup(element_id: String, lit: bool) -> void:
	super._setup(element_id,lit)
	_apply_look()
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
	if is_inside_tree(): global_position = at

func _bite_beat() -> int:
	return mini(floori(_pose_bite/BEAT_S+0.001),BITE_BEATS-1)

func _process(delta: float) -> void:
	if Time.get_ticks_msec()<_hold_until_ms: return
	_advance(delta)
	if _age>=MAX_SECONDS or (phase==Phase.GONE and not serpent.glowing(_age)):
		stop()
		return
	if not _next_beat.planned: _plan()
	if _beat_left<=0.0:
		_show()
		return
	_next_beat.work_frame(_beat_left,delta)

## Its clocks run on by `delta` s (its own and its phase's, the storm's).
func _advance(delta: float) -> void:
	_age += delta
	_beat_left -= delta
	if phase==Phase.ROAR: _roar_age += delta
	if phase==Phase.BITE: _bite_age += delta
	storm.advance(delta)

## One beat at once: planned, built and shown (its first, a capture's).
func _jump() -> void:
	_plan(0.0)
	_show()

## A new phase shows `lead` s from now (its beat planned anew).
func _show_now(lead: float) -> void:
	_next_beat.planned = false
	_beat_left = lead

## The next beat is planned for the moment it shows (`lead` s from now,
## the rest of this beat by default): its pose, its brightness, its head's
## parts as jobs.
func _plan(lead: float = -1.0) -> void:
	var ahead := maxf(_beat_left,0.0) if lead<0.0 else lead
	_pose_age = _age+ahead
	_pose_roar = _roar_age+(ahead if phase==Phase.ROAR else 0.0)
	_pose_bite = _bite_age+(ahead if phase==Phase.BITE else 0.0)
	_pose_forming = forming
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	_pose_facing = camera.global_basis.z if camera!=null else Vector3.BACK
	_pose_right = camera.global_basis.x if camera!=null else Vector3.RIGHT
	_pose_frame = axes(heading,size_m)
	_next_beat.start(_pose_facing,Vector3.ZERO,_random)
	_next_lines = []
	match phase:
		Phase.FORMING: _shade = lerpf(FORMING_SHADE,1.0,_pose_forming)
		Phase.RUSH: _shade = DIM if _random.randf()<DIM_CHANCE else 1.0
		_: _shade = 1.0
	if phase==Phase.GONE:
		_next_beat.add(_sky_job)
		return
	var share := _pose_forming if phase==Phase.FORMING else 1.0
	for index in range(figure.lines.size()):
		if _line_lit(index,share)>0.0: _next_beat.add(_line_job.bind(index,share))
	_next_beat.add(_web_job.bind(share))
	if phase==Phase.FORMING:
		_next_beat.add(_arcs_job)
		_next_beat.add(_storm_job.bind(FigureStorm.opening(_pose_forming)))
	elif phase==Phase.ROAR:
		_next_beat.add(_roar_job)
		_next_beat.add(_storm_job.bind(1.0-clampf(_pose_roar/(ROAR_BEATS*BEAT_S),0.0,1.0)))
	_next_beat.add(_sky_job)

## The beat shows: what is left of its head is built, its body and trail are
## built now, its light and meshes are set.
func _show() -> void:
	if not _next_beat.planned: _plan(0.0)
	# A sky bolt built bright and refused as it shows (a hitch past the
	# budget's room, A9's "flash off"): the beat is planned anew for now, the
	# bolt steady and dimmed (never more than REPLANS times).
	_next_beat.work(-1)
	for replan in range(REPLANS):
		if storm.confirm(self): break
		_plan(0.0)
		_next_beat.work(-1)
	mesh = _next_beat.finish()
	storm.shown(self)
	_beat_left += BEAT_S
	if _beat_left<=0.0: _beat_left = BEAT_S
	var frame := _pose_frame
	var facing := _pose_facing
	var side := frame[2].normalized()
	var body: Array = []
	var glow := FIGURE_LIGHT_ENERGY
	var pool := frame[1]*0.5
	var neck := anchor+_local(frame,_alive(figure.neck))
	match phase:
		Phase.FORMING:
			serpent.forming_into(self,body,neck,hand,side,facing,_pose_age,clampf((_pose_forming-BODY_FROM)/(1.0-BODY_FROM),0.0,1.0),_shade)
		Phase.ROAR:
			serpent.forming_into(self,body,neck,hand,side,facing,_pose_age,1.0,_shade)
			glow = LOUD_LIGHT_ENERGY
		Phase.RUSH:
			serpent.rush_into(self,body,neck,trail,trail_ground,side,facing,_pose_age,_shade)
			pool = foot-anchor+Vector3.UP*LIGHT_POOL_LIFT
		Phase.BITE:
			if _bite_beat()<BITE_BEATS-1: serpent.rush_into(self,body,neck,trail,trail_ground,side,facing,_pose_age,_shade)
			glow = LOUD_LIGHT_ENERGY
		Phase.GONE:
			glow = 0.0
	serpent.trail_into(body,_age)
	if light!=null:
		light.global_position = anchor+pool
		EffectLights.want(light,glow*_shade)
	_material.set_shader_parameter("piece_foot",foot)
	if body.is_empty():
		_body.mesh = null
	else:
		var origin: Vector3 = (body[0].points as PackedVector3Array)[0]
		_body.global_position = origin
		_body.mesh = LightningRibbons.build(looked(self,body),facing,origin,_random)

## How much of line `index` is lit at `share` of the forming (0..1; they
## light up in their order, both sides of a line together).
func _line_lit(index: int, share: float) -> float:
	if share>=1.0: return 1.0
	var start := (1.0-LINE_FORM)*float(figure.order[index])/float(maxi(figure.traced-1,1))
	return clampf((share-start)/LINE_FORM,0.0,1.0)

## A job: line `index` as a detailed bolt, lit by `share` of the forming.
func _line_job(index: int, share: float) -> Array:
	var strips: Array = []
	_figure_line(strips,_pose_frame,_pose_facing,index,_line_lit(index,share),jaw_open())
	return looked(self,strips)

## A job: the web across the head and the eyes.
func _web_job(share: float) -> Array:
	var strips: Array = []
	_web(strips,_next_lines,_pose_facing)
	if share>=1.0-LINE_FORM*0.5: _eyes(strips,_pose_frame)
	return looked(self,strips)

## Jobs: the forming's arcs, the storm's beat with its tear `open` (0..1),
## the roar's bolts, the sky's bolts.
func _arcs_job() -> Array:
	var strips: Array = []
	storm.arcs_into(self,strips,_pose_frame,_pose_facing,_pose_forming)
	return looked(self,strips)

func _storm_job(open: float) -> Array:
	var strips: Array = []
	storm.storm_into(self,strips,_pose_frame,_pose_facing,_pose_right,open,phase==Phase.FORMING,_pose_forming)
	return looked(self,strips)

func _roar_job() -> Array:
	var strips: Array = []
	_roar_into(strips,_pose_frame,_pose_facing)
	return looked(self,strips)

func _sky_job() -> Array:
	var strips: Array = []
	storm.sky_into(self,strips,_pose_facing,maxf(_pose_age-_age,0.0))
	return looked(self,strips)

## `strips` as the lightning's look draws them (SpellLightning.look: a living
## width and the soft halo's reach, spells improvement package 3): each gets
## its half widths by `owner` unless it carries its own already.
static func looked(owner: SpellLightning, strips: Array) -> Array:
	var reach := maxf(owner.look.halo_reach,1.0)
	var result: Array = []
	for strip: Dictionary in strips:
		if strip.has(LightningRibbons.HALVES):
			result.append(strip)
			continue
		var ribbon := strip.duplicate()
		ribbon[LightningRibbons.HALVES] = owner.half_widths(strip,reach)
		result.append(ribbon)
	return result

## A figure point (figure heights) in the head's frame, relative to its anchor.
static func _local(frame: Array[Vector3], point: Vector3) -> Vector3:
	return frame[0]*point.x+frame[1]*point.y+frame[2]*point.z

## `point` (figure heights) as the living head has it now: bobbing, and
## swaying by a wave that runs back along the head, more the further it lies
## behind the snout; roaring, rearing; biting, diving, and in the bite's
## last beat drawn toward the bite.
func _alive(point: Vector3) -> Vector3:
	var back := clampf(-point.x/SWAY_BACK,0.0,1.0)
	var wave := _pose_age*SWAY_RATE-point.x*SWAY_WAVE
	var bob := sin(_pose_age*BOB_RATE)*BOB_M/size_m
	var living := point+Vector3(0.0,sin(wave)*SWAY*back+bob,cos(wave*0.8+point.y*SWAY_WAVE)*SWAY*0.7*back)
	if phase==Phase.ROAR: living.y += sin(PI*clampf(_pose_roar/(ROAR_BEATS*BEAT_S),0.0,1.0))*ROAR_LIFT_M/size_m
	if phase==Phase.BITE:
		var dive := BITE_DIVE_M*float(_bite_beat()+1)/float(BITE_BEATS)/size_m
		living.y -= dive
		if _bite_beat()==BITE_BEATS-1: living = living.lerp(BITE_POINT+Vector3.DOWN*dive,IMPLODE)
	return living

## Line `index` into `strips` (head-local) as a detailed bolt, `lit` of it
## shown, its jaw `open` as the phase has it; the path joins the lines the
## web runs between.
func _figure_line(strips: Array, frame: Array[Vector3], facing: Vector3, index: int, lit: float, open: float) -> void:
	var points := PackedVector3Array()
	var of_jaw := figure.jaw[index]
	for point: Vector3 in figure.lines[index]: points.append(_local(frame,_alive(figure.jaw_point(point,open) if of_jaw else point)))
	var path := prefix(points,lit)
	if path.size()<2: return
	_next_lines.append(path)
	# A line that keeps its shape (teeth) is split ahead into pieces the
	# lightning's fractal halves less often: roughness 0 splits it down to
	# SEGMENT_M, so it stays straight between its points.
	var rough := figure.roughness[index]
	if rough<1.0: path = split(path,SEGMENT_M/maxf(1.0-rough,0.001))
	_bolt(path,OUTLINE_WIDTH*figure.widths[index],_shade,facing,0,strips,TIP)

## The eyes into `strips` (head-local): almonds, two strips from the middle
## out, each narrowing to its point.
func _eyes(strips: Array, frame: Array[Vector3]) -> void:
	for eye: Vector3 in figure.eyes:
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

## The roar's bolts bursting from the jaws (head-local).
func _roar_into(strips: Array, frame: Array[Vector3], facing: Vector3) -> void:
	var mouth := _local(frame,_alive(ROAR_MOUTH))
	var forward := frame[0].normalized()
	for bolt in range(ROAR_BOLTS):
		var way := forward.rotated(Vector3.UP,_random.randf_range(-ROAR_SPREAD,ROAR_SPREAD))
		way = way.rotated(way.cross(Vector3.UP).normalized(),_random.randf_range(-ROAR_SPREAD*ROAR_TILT.x,ROAR_SPREAD*ROAR_TILT.y))
		_bolt(PackedVector3Array([mouth,mouth+way*_random.randf_range(ROAR_REACH.x,ROAR_REACH.y)]),ROAR_WIDTH,1.0,facing,0,strips,FORK_TIP)
