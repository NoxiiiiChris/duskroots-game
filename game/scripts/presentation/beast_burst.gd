class_name BeastBurst
extends SpellLightning
## A beast ult's impact after its bite (ults, Documentation/plan/ults.md;
## user 2026-10-18: no cheap ring, something really made for it, the spells'
## detailed lightning). The head has drawn itself into the bite; from there:
##   the flash: a star of short white bolts breaks from the bite (first beat);
##   the dome: detailed bolts strike out from the bite over a half sphere on
##     the strike's STROBE (a flash, dark, a new flash on new paths, dying);
##   the cracks: branching bolts laid flat on the ground race out from under
##     the bite to the burst's radius, one to each spot a bolt will rise from
##     and more between, then glow and die away; a crack flares again when its
##     bolt rises;
##   the pillar: a column of bolts shoots from the bite straight up into the
##     sky on the strike's STROBE (user 2026-10-18: epic), its light washing
##     everything violet and dying away smoothly (never more than three
##     flashes a second: visual-finish §16.5 W3);
##   the shockwave: crackling arcs race out along the ground past the burst's
##     radius at its front (the dust and debris are particles of the world);
##   the burn: the cracks smoulder for seconds after they glowed (a burn mark
##     of light; the charred ground under it belongs to the world, W7);
##   the rising bolts: at each spot the run names (`rise`) a SpellLightning
##     strike stands from the ground (no ring), in the rift look;
##   the chain: from a rising bolt lightning leaps to creatures near it
##     (`chain`, the run's blows decide who).
## The cracks keep their shape while they glow (fissures, not flicker); the
## dome and the flash take new paths on their bright beats. One mesh
## (LightningRibbons) and one light; its first beat shows at once (`at`) or
## is built over the frames before its burst (`ahead`, `burst_now`), every later
## one over the frames before it (LightningBeat), posed for the moment it
## shows. It goes with the cave's and a home's
## cut, the depth views and the Riss-Sog by the ground under the bite (`foot`,
## the rift lightning shader's piece cut). Its flash and the dome's and the
## pillar's re-flash take their share of the shared flash budget (FlashGate:
## past it they stay steady, dimmed, without their dark beat, while the cracks
## and the shockwave keep their glow; visual-finish §16.5, at most three
## flashes a second). Presentation only: its random draws
## never decide a hit; the blows are the run's.

## Its look (the figure's).
const LOOK := FigureLightning.LOOK
## The flash: rays, their length (m) and width.
const FLASH_RAYS := 14
const FLASH_LENGTH := Vector2(0.5,1.7)
const FLASH_WIDTH := 0.3
## The dome: bolts, how far they reach (share of the radius), their width,
## how high and how low over the ground they leave (sine of their angle).
const DOME_BOLTS := 14
const DOME_REACH := Vector2(0.7,1.05)
const DOME_WIDTH := 0.24
const DOME_RISE := Vector2(0.05,0.6)
## The cracks: extra ones between the rising bolts' spots, their reach
## (share of the radius), width, how far over the ground (m); they race out
## in CRACK_RUN_S and glow for CRACK_GLOW_S after, flickering by up to
## CRACK_FLICKER; a rising bolt makes its crack flare for CRACK_FLARE_S.
const EXTRA_CRACKS := 5
const CRACK_REACH := Vector2(0.6,1.0)
const CRACK_WIDTH := 0.2
const CRACK_LIFT := 0.04
const CRACK_RUN_S := 0.25
const CRACK_GLOW_S := 1.4
const CRACK_FLICKER := 0.25
const CRACK_FLARE_S := 0.2
## The burn: after glowing the cracks smoulder this long (s), this bright at
## most, pulsing at SMOULDER_RATE (1/s).
const SMOULDER_S := 3.0
const SMOULDER := 0.35
const SMOULDER_RATE := 5.0
## The pillar: bolts, how high (m), how far they stray from straight up (m),
## their width (m).
const PILLAR_BOLTS := 7
const PILLAR_HEIGHT_M := 22.0
const PILLAR_STRAY_M := 1.6
const PILLAR_WIDTH := 0.42
## The shockwave: arcs a beat at its front, their length (m) and width (m);
## its front runs out to SHOCK_REACH of the radius in SHOCK_S.
const SHOCK_ARCS := 16
const SHOCK_ARC_LENGTH := Vector2(0.6,1.3)
const SHOCK_WIDTH := 0.18
const SHOCK_REACH := 1.5
const SHOCK_S := 0.45
## A rising bolt reaches this high (m).
const RISE_HEIGHT_M := 6.0
## Its light: range (m), its energy at the burst, dying away smoothly over
## LIGHT_FADE_S (no strobe: at most three flashes a second), then what the
## cracks keep of it.
const BURST_LIGHT_RANGE := 14.0
const BURST_LIGHT_ENERGY := 5.0
const LIGHT_FADE_S := 0.8
## It goes after this long whatever happens (s).
const MAX_SECONDS := 8.0
## A beat that shows the dome again on its paths copies this many of its strips a job.
const DOME_STRIPS_A_JOB := 40

## The bite (world), the burst's radius (m).
var centre := Vector3.ZERO
var radius := 1.0
## Made ahead of its moment (`ahead`), it waits for its burst (`burst_now`),
## nothing shown yet; how long it has waited (s).
var waiting := false
var _waited := 0.0
var _age := 0.0
var _closing := false
var _hold_until_ms := 0
var _dome_was_bright := 0.0
## Its share of the flash budget, whether it showed bright last, whether the
## beat being built starts a flash, that beat's brightness and the gate's
## intensity it was built with.
var _flash_gate := FlashGate.new()
var _burst_flashing := false
var _burst_starts := false
var _coming_flash := 0.0
var _planned_dim := 1.0
var _dome: Array = []
## The next beat being built and the moment it shows (its age then), the view then.
var _next_beat := LightningBeat.new()
var _pose_age := 0.0
var _pose_facing := Vector3.BACK
## The cracks: {strips (head of the list the main one), spot (its rising
## bolt's ground point, or none), flare (its age when it last flared)}.
var _cracks: Array[Dictionary] = []

## The burst at the bite `bite` (world) over the ground at `ground_y`, out to
## `burst_radius` m, its cracks running to `spots` (the rising bolts' ground
## points, world), under `parent`; `lit` gives it a light.
static func at(parent: Node3D, bite: Vector3, ground_y: float, burst_radius: float, spots: PackedVector3Array, lit: bool = true) -> BeastBurst:
	var burst := BeastBurst.new()
	burst._setup("",lit)
	burst.name = "BeastBurst"
	burst.centre = bite
	burst.radius = burst_radius
	burst.foot = Vector3(bite.x,ground_y,bite.z)
	parent.add_child(burst)
	burst.global_position = burst.foot
	burst._lay_cracks(spots)
	burst._jump()
	return burst

## A burst made ahead of its moment (spells count run 2026-10-25: built at
## once its first beat cost the burst's frame its time): at the bite `bite`
## (world) over the ground at `ground_y`, out to `burst_radius` m, under
## `parent`, hidden and dark, its first beat built over the frames of the
## `lead_s` s before it bursts (`burst_now`); `lit` gives it a light.
static func ahead(parent: Node3D, bite: Vector3, ground_y: float, burst_radius: float, lead_s: float, lit: bool = true) -> BeastBurst:
	var burst := BeastBurst.new()
	burst._setup("",lit)
	burst.name = "BeastBurst"
	burst.centre = bite
	burst.radius = burst_radius
	burst.foot = Vector3(bite.x,ground_y,bite.z)
	burst.waiting = true
	burst.visible = false
	parent.add_child(burst)
	burst.global_position = burst.foot
	if burst.light!=null: EffectLights.want(burst.light,0.0)
	# Its clock reaches 0 as it bursts: the first beat is posed for then.
	burst._beat_left = maxf(lead_s,0.0)
	burst._age = -burst._beat_left
	burst._plan(burst._beat_left)
	return burst

## The burst made ahead bursts now, its cracks running to `spots` (the rising
## bolts' ground points, world): what is left of its first beat is built and
## it shows as `at` shows one (its cracks, still under the bite in that beat,
## join from the next).
func burst_now(spots: PackedVector3Array) -> void:
	waiting = false
	visible = true
	_age = 0.0
	_beat_left = 0.0
	_lay_cracks(spots)
	_show()

## A bolt rises from the ground at `spot` (world): a strike in the rift look,
## and the crack running there flares.
func rise(spot: Vector3) -> SpellLightning:
	for crack: Dictionary in _cracks:
		var to: Variant = crack.spot
		if to is Vector3 and (to as Vector3).distance_squared_to(spot)<0.01: crack.flare = _age
	return FigureLightning.rift_strike(get_parent() as Node3D,spot+Vector3.UP*RISE_HEIGHT_M,spot,false)

## Lightning leaps from `from` to `to` (world): a strike in the rift look.
func chain(from: Vector3, to: Vector3) -> SpellLightning:
	return FigureLightning.rift_strike(get_parent() as Node3D,from,to,false)

## Nothing more comes: it goes once what shows has run out.
func close() -> void:
	_closing = true

## It goes: its reserved flash gives its place back.
func stop() -> void:
	_flash_gate.drop(self)
	super.stop()

## Whether anything still shows or may come.
func showing() -> bool:
	return not _closing or _age<CRACK_RUN_S+CRACK_GLOW_S+SMOULDER_S

## The picture holds for `seconds` of real time (a hit stop while the world
## runs on: co-op).
func freeze(seconds: float) -> void:
	_hold_until_ms = Time.get_ticks_msec()+int(seconds*1000.0)

func _setup(element_id: String, lit: bool) -> void:
	super._setup(element_id,lit)
	_apply_look()
	top_level = true
	for key: String in ["core","mid","edge"]: _material.set_shader_parameter(key,LOOK[key])
	if light!=null:
		light.omni_range = BURST_LIGHT_RANGE
		light.light_color = LOOK.mid

func _process(delta: float) -> void:
	if waiting:
		# Made ahead: its first beat is built until it bursts; one never let
		# burst goes after MAX_SECONDS.
		_waited += delta
		if _waited>=MAX_SECONDS:
			stop()
			return
		_beat_left = maxf(_beat_left-delta,0.0)
		_next_beat.work_frame(_beat_left,delta)
		return
	if Time.get_ticks_msec()<_hold_until_ms: return
	_age += delta
	_beat_left -= delta
	if _age>=MAX_SECONDS or not showing():
		stop()
		return
	if not _next_beat.planned: _plan()
	if _beat_left<=0.0:
		_show()
		return
	_next_beat.work_frame(_beat_left,delta)

## The cracks, laid once: from under the bite to each spot, and more between,
## each a branching bolt flat on the ground (head-local).
func _lay_cracks(spots: PackedVector3Array) -> void:
	var start := Vector3(0.0,CRACK_LIFT,0.0)
	var ends: Array = []
	for spot: Vector3 in spots: ends.append([spot-global_position,spot])
	var turn := _random.randf()*TAU
	for extra in range(EXTRA_CRACKS):
		var out := Vector3.RIGHT.rotated(Vector3.UP,turn+TAU*(float(extra)+_random.randf_range(0.2,0.8))/EXTRA_CRACKS)
		ends.append([out*radius*_random.randf_range(CRACK_REACH.x,CRACK_REACH.y),null])
	for end: Array in ends:
		var to: Vector3 = end[0]
		to.y = CRACK_LIFT
		if Vector2(to.x,to.z).length()<0.2: continue
		var strips: Array = []
		_bolt(PackedVector3Array([start,to]),CRACK_WIDTH,1.0,Vector3.UP,1,strips,TIP)
		for strip: Dictionary in strips:
			strip[LightningRibbons.FLAT] = true
			var points: PackedVector3Array = strip.points
			for index in range(points.size()): points[index] = Vector3(points[index].x,CRACK_LIFT,points[index].z)
			strip.points = points
		# A crack keeps its width as it keeps its shape (a fissure, no flicker).
		_cracks.append({"strips":FigureLightning.looked(self,strips),"spot":end[1],"flare":-1.0})

## One beat at once: planned, built and shown (its first, a capture's).
func _jump() -> void:
	_plan(0.0)
	_show()

## The next beat is planned for the moment it shows (`lead` s from now, the
## rest of this beat by default): the flash on the first, the dome on its
## strobe (new paths on a bright beat after a dark one), the shockwave, the
## cracks as far out as they ran by then and as bright as they still glow.
func _plan(lead: float = -1.0) -> void:
	_pose_age = _age+(maxf(_beat_left,0.0) if lead<0.0 else lead)
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	_pose_facing = camera.global_basis.z if camera!=null else Vector3.BACK
	_next_beat.start(_pose_facing,Vector3.ZERO,_random)
	var bite := centre-global_position
	var beat := mini(floori(_pose_age/BEAT_S+0.001),STROBE.size()-1)
	var ahead := maxf(_pose_age-_age,0.0)
	var bright := _flash_gate.strobe_at(STROBE,beat) if _pose_age<STRIKE_SECONDS else 0.0
	# The re-flash after the dark beat is reserved before it; past the budget
	# the dark beat goes and the burst stays steady.
	var again := FlashGate.next_flash(STROBE,beat)
	if _pose_age<STRIKE_SECONDS and bright<=0.0 and _burst_flashing and not _flash_gate.steady and again>=0:
		_flash_gate.ask_ahead(self,BEAT_S*float(again)-_pose_age+ahead)
		bright = _flash_gate.strobe_at(STROBE,beat)
	_burst_starts = bright>0.0 and not _burst_flashing
	if _burst_starts: _flash_gate.ask_start(self,ahead)
	_coming_flash = bright
	# Past the budget only what flashes is dimmed.
	var dim := _flash_gate.dim()
	_planned_dim = dim
	if beat==0:
		for ray in range(FLASH_RAYS): _next_beat.add(_flash_job.bind(ray,bite,dim))
	if bright>0.0:
		if _dome.is_empty() or _dome_was_bright<=0.0:
			_dome = []
			var turn := _random.randf()*TAU
			for index in range(DOME_BOLTS): _next_beat.add(_dome_job.bind(index,turn,bite,bright*dim))
			for index in range(PILLAR_BOLTS): _next_beat.add(_pillar_job.bind(index,bite,bright*dim))
		else:
			for first in range(0,_dome.size(),DOME_STRIPS_A_JOB): _next_beat.add(_shown_dome_job.bind(first,bright*dim))
	_dome_was_bright = bright
	if _pose_age<SHOCK_S: _next_beat.add(_shock_job.bind(clampf(_pose_age/SHOCK_S,0.0,1.0)))
	for index in range(_cracks.size()): _next_beat.add(_crack_job.bind(index))

## The beat shows: what is left of it is built, its light and mesh are set.
func _show() -> void:
	if not _next_beat.planned: _plan(0.0)
	if _burst_starts: _flash_gate.shows(self)
	# Its flash built bright and refused as it shows (a hitch past the
	# budget's room, A9's "flash off"): the beat is planned anew for now,
	# steady and dimmed where it flashes (the dome on new paths).
	if _flash_gate.dim()<_planned_dim:
		_dome_was_bright = 0.0
		_plan(0.0)
	mesh = _next_beat.finish()
	_beat_left += BEAT_S
	if _beat_left<=0.0: _beat_left = BEAT_S
	_burst_starts = false
	_burst_flashing = _coming_flash>0.0
	if light!=null:
		light.global_position = centre+Vector3.UP
		var wash := 1.0-clampf(_pose_age/LIGHT_FADE_S,0.0,1.0)
		EffectLights.want(light,BURST_LIGHT_ENERGY*maxf(wash*wash*_flash_gate.dim(),_glow(_pose_age)*0.15))
	_material.set_shader_parameter("piece_foot",foot)

## How bright the cracks still glow at `age` (1 while they run, 0 once glowed out).
static func _glow(age: float) -> float:
	return 1.0-clampf((age-CRACK_RUN_S)/CRACK_GLOW_S,0.0,1.0)

## Jobs of a beat: a ray of the flash, `bright` (dimmed past the budget); a bolt of the dome or the pillar on new
## paths (kept for the dome's next beats), `bright` on this one; a part of the
## dome on its paths again; the shockwave's front at `run` (0..1); a crack.
func _flash_job(ray: int, bite: Vector3, bright: float) -> Array:
	var strips: Array = []
	var out := Vector3.RIGHT.rotated(_pose_facing.normalized(),TAU*(float(ray)+_random.randf())/FLASH_RAYS)
	_bolt(PackedVector3Array([bite,bite+out*_random.randf_range(FLASH_LENGTH.x,FLASH_LENGTH.y)]),FLASH_WIDTH,bright,_pose_facing,FORK_DEPTH-1,strips,FORK_TIP)
	return FigureLightning.looked(self,strips)

func _dome_job(index: int, turn: float, bite: Vector3, bright: float) -> Array:
	var bolts: Array = []
	_dome_bolt(bolts,index,turn,bite,_pose_facing)
	_dome.append_array(bolts)
	return FigureLightning.looked(self,_brightened(bolts,bright))

func _pillar_job(index: int, bite: Vector3, bright: float) -> Array:
	var bolts: Array = []
	_pillar_bolt(bolts,index,bite,_pose_facing)
	_dome.append_array(bolts)
	return FigureLightning.looked(self,_brightened(bolts,bright))

func _shown_dome_job(first: int, bright: float) -> Array:
	return FigureLightning.looked(self,_brightened(_dome.slice(first,first+DOME_STRIPS_A_JOB),bright))

func _shock_job(run: float) -> Array:
	var strips: Array = []
	_shock_into(strips,_pose_facing,run)
	return FigureLightning.looked(self,strips)

func _crack_job(index: int) -> Array:
	var strips: Array = []
	var crack := _cracks[index]
	var reach := radius*CRACK_REACH.y*clampf(_pose_age/CRACK_RUN_S,0.0,1.0)
	var glow := _glow(_pose_age)
	var smoulder := SMOULDER*(1.0-clampf((_pose_age-CRACK_RUN_S-CRACK_GLOW_S)/SMOULDER_S,0.0,1.0))
	var flare := float(crack.flare)>=0.0 and _pose_age-float(crack.flare)<CRACK_FLARE_S
	var ember := smoulder*(0.7+0.3*sin(_pose_age*SMOULDER_RATE+float(index)*1.3))
	var shine := (1.0 if flare else maxf(glow*glow,ember))*(1.0-_random.randf()*CRACK_FLICKER)
	if shine<=0.02: return strips
	for strip: Dictionary in crack.strips:
		var points := _within(strip.points,reach)
		if points.size()<2: continue
		var shown := strip.duplicate()
		shown.points = points
		var halves: PackedFloat32Array = strip.get(LightningRibbons.HALVES,PackedFloat32Array())
		if halves.size()>=points.size(): shown[LightningRibbons.HALVES] = halves.slice(0,points.size())
		shown.bright = float(strip.bright)*shine
		strips.append(shown)
	return FigureLightning.looked(self,strips)

## Copies of `strips` `bright` as bright as they are.
static func _brightened(strips: Array, bright: float) -> Array:
	var result: Array = []
	for strip: Dictionary in strips:
		var shown := strip.duplicate()
		shown.bright = float(strip.bright)*bright
		result.append(shown)
	return result

## Bolt `index` of the dome into `bolts` (head-local) from `bite` over a half
## sphere (a golden spiral of ways turned by `turn`), reaching a share of the radius.
func _dome_bolt(bolts: Array, index: int, turn: float, bite: Vector3, facing: Vector3) -> void:
	var share := (float(index)+0.5)/float(DOME_BOLTS)
	var rise := lerpf(DOME_RISE.x,DOME_RISE.y,share)
	var flat := sqrt(1.0-rise*rise)
	var angle := turn+float(index)*BeastFlight.GOLDEN_ANGLE
	var way := Vector3(cos(angle)*flat,rise,sin(angle)*flat)
	_bolt(PackedVector3Array([bite,bite+way*radius*_random.randf_range(DOME_REACH.x,DOME_REACH.y)]),DOME_WIDTH,1.0,facing,0,bolts,TIP)

## Bolt `index` of the pillar into `bolts` (head-local) from `bite` straight
## up into the sky (the first the widest).
func _pillar_bolt(bolts: Array, index: int, bite: Vector3, facing: Vector3) -> void:
	var stray := Vector3(_random.randf_range(-1.0,1.0),0.0,_random.randf_range(-1.0,1.0))*PILLAR_STRAY_M
	_bolt(PackedVector3Array([bite,bite+Vector3.UP*PILLAR_HEIGHT_M*0.5+stray*0.5,bite+Vector3.UP*PILLAR_HEIGHT_M+stray]),
		PILLAR_WIDTH*(1.0 if index==0 else 0.6),1.0,facing,0,bolts,TIP)

## The shockwave's front (head-local) at `run` (0..1) of its way: arcs along
## the ground at its front, new each beat, fading as it runs out.
func _shock_into(strips: Array, facing: Vector3, run: float) -> void:
	var front := radius*SHOCK_REACH*(1.0-(1.0-run)*(1.0-run))
	var fade := 1.0-run
	for arc in range(SHOCK_ARCS):
		var angle := _random.randf()*TAU
		var at := Vector3(cos(angle),0.0,sin(angle))*front+Vector3.UP*CRACK_LIFT
		var along := Vector3(-sin(angle),0.0,cos(angle))*_random.randf_range(SHOCK_ARC_LENGTH.x,SHOCK_ARC_LENGTH.y)*0.5
		var first := strips.size()
		_bolt(PackedVector3Array([at-along,at+along]),SHOCK_WIDTH,fade,Vector3.UP,1,strips,TIP)
		for index in range(first,strips.size()): strips[index][LightningRibbons.FLAT] = true

## The part of `points` within `reach` m of the burst's middle (ground plane),
## ending where it leaves it.
static func _within(points: PackedVector3Array, reach: float) -> PackedVector3Array:
	var result := PackedVector3Array()
	for index in range(points.size()):
		var point := points[index]
		if Vector2(point.x,point.z).length()<=reach:
			result.append(point)
			continue
		if index>0:
			var before := points[index-1]
			var from := Vector2(before.x,before.z).length()
			var to := Vector2(point.x,point.z).length()
			result.append(before.lerp(point,clampf((reach-from)/maxf(to-from,0.0001),0.0,1.0)))
		break
	return result
