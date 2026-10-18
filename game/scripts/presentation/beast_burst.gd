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
## (LightningRibbons) and one light; it goes with the cave's and a home's
## cut, the depth views and the Riss-Sog by the ground under the bite (`foot`,
## the rift lightning shader's piece cut). Presentation only: its random draws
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

## The bite (world), the burst's radius (m).
var centre := Vector3.ZERO
var radius := 1.0
var _age := 0.0
var _closing := false
var _hold_until_ms := 0
var _dome_was_bright := 0.0
var _dome: Array = []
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

## Whether anything still shows or may come.
func showing() -> bool:
	return not _closing or _age<CRACK_RUN_S+CRACK_GLOW_S+SMOULDER_S

## The picture holds for `seconds` of real time (a hit stop while the world
## runs on: co-op).
func freeze(seconds: float) -> void:
	_hold_until_ms = Time.get_ticks_msec()+int(seconds*1000.0)

func _setup(element_id: String, lit: bool) -> void:
	super._setup(element_id,lit)
	top_level = true
	for key: String in ["core","mid","edge"]: _material.set_shader_parameter(key,LOOK[key])
	if light!=null:
		light.omni_range = BURST_LIGHT_RANGE
		light.light_color = LOOK.mid

func _process(delta: float) -> void:
	if Time.get_ticks_msec()<_hold_until_ms: return
	_age += delta
	_beat_left -= delta
	if _age>=MAX_SECONDS or not showing():
		stop()
		return
	if _beat_left<=0.0: _jump()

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
		_cracks.append({"strips":strips,"spot":end[1],"flare":-1.0})

## One beat: the flash, the dome on its strobe, the cracks as far out as they
## ran and as bright as they still glow, the light.
func _jump() -> void:
	_beat_left += BEAT_S
	if _beat_left<=0.0: _beat_left = BEAT_S
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var facing := camera.global_basis.z if camera!=null else Vector3.BACK
	var bite := centre-global_position
	var strips: Array = []
	var beat := mini(floori(_age/BEAT_S+0.001),STROBE.size()-1)
	var bright := STROBE[beat] if _age<STRIKE_SECONDS else 0.0
	if beat==0:
		for ray in range(FLASH_RAYS):
			var out := Vector3.RIGHT.rotated(facing.normalized(),TAU*(float(ray)+_random.randf())/FLASH_RAYS)
			_bolt(PackedVector3Array([bite,bite+out*_random.randf_range(FLASH_LENGTH.x,FLASH_LENGTH.y)]),FLASH_WIDTH,1.0,facing,FORK_DEPTH-1,strips,FORK_TIP)
	if bright>0.0:
		if _dome.is_empty() or _dome_was_bright<=0.0: _dome = _dome_bolts(bite,facing)+_pillar_bolts(bite,facing)
		for strip: Dictionary in _dome:
			var shown := strip.duplicate()
			shown.bright = float(strip.bright)*bright
			strips.append(shown)
	_dome_was_bright = bright
	if _age<SHOCK_S: _shock_into(strips,facing,clampf(_age/SHOCK_S,0.0,1.0))
	var reach := radius*CRACK_REACH.y*clampf(_age/CRACK_RUN_S,0.0,1.0)
	var glow := 1.0-clampf((_age-CRACK_RUN_S)/CRACK_GLOW_S,0.0,1.0)
	var smoulder := SMOULDER*(1.0-clampf((_age-CRACK_RUN_S-CRACK_GLOW_S)/SMOULDER_S,0.0,1.0))
	for index in range(_cracks.size()):
		var crack := _cracks[index]
		var flare := float(crack.flare)>=0.0 and _age-float(crack.flare)<CRACK_FLARE_S
		var ember := smoulder*(0.7+0.3*sin(_age*SMOULDER_RATE+float(index)*1.3))
		var shine := (1.0 if flare else maxf(glow*glow,ember))*(1.0-_random.randf()*CRACK_FLICKER)
		if shine<=0.02: continue
		for strip: Dictionary in crack.strips:
			var points := _within(strip.points,reach)
			if points.size()<2: continue
			var shown := strip.duplicate()
			shown.points = points
			shown.bright = float(strip.bright)*shine
			strips.append(shown)
	if light!=null:
		light.global_position = centre+Vector3.UP
		var wash := 1.0-clampf(_age/LIGHT_FADE_S,0.0,1.0)
		EffectLights.want(light,BURST_LIGHT_ENERGY*maxf(wash*wash,glow*0.15))
	_material.set_shader_parameter("piece_foot",foot)
	mesh = LightningRibbons.build(strips,facing,Vector3.ZERO,_random)

## The dome's bolts (head-local) from `bite` over a half sphere (a golden
## spiral of ways), each reaching a share of the radius.
func _dome_bolts(bite: Vector3, facing: Vector3) -> Array:
	var result: Array = []
	var turn := _random.randf()*TAU
	for index in range(DOME_BOLTS):
		var share := (float(index)+0.5)/float(DOME_BOLTS)
		var rise := lerpf(DOME_RISE.x,DOME_RISE.y,share)
		var flat := sqrt(1.0-rise*rise)
		var angle := turn+float(index)*2.39996323
		var way := Vector3(cos(angle)*flat,rise,sin(angle)*flat)
		_bolt(PackedVector3Array([bite,bite+way*radius*_random.randf_range(DOME_REACH.x,DOME_REACH.y)]),DOME_WIDTH,1.0,facing,0,result,TIP)
	return result

## The pillar's bolts (head-local) from `bite` straight up into the sky.
func _pillar_bolts(bite: Vector3, facing: Vector3) -> Array:
	var result: Array = []
	for index in range(PILLAR_BOLTS):
		var stray := Vector3(_random.randf_range(-1.0,1.0),0.0,_random.randf_range(-1.0,1.0))*PILLAR_STRAY_M
		_bolt(PackedVector3Array([bite,bite+Vector3.UP*PILLAR_HEIGHT_M*0.5+stray*0.5,bite+Vector3.UP*PILLAR_HEIGHT_M+stray]),
			PILLAR_WIDTH*(1.0 if index==0 else 0.6),1.0,facing,0,result,TIP)
	return result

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
