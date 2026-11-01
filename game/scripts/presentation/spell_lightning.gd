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
##
## Its `look` (LightningLook; spells improvement plan, package 3) shapes what
## the constants leave open: uneven kinks and fine jags, a living width, a
## leader growing at the start of a strike's first beat before its return
## stroke, forks crawling on its later flashes, an after-image of a flash, and
## the shader's pixel bands with a soft halo. Its default is the approved
## lightning. Every flash of a strike asks the shared FlashLimiter (at most
## three flash moments a second on screen, whatever its size or light) before
## it shows, a flash after a dark beat before that dark beat: past the budget
## it stays steady, dimmed and without dark beats, never on and off. A
## crackle's small arcs never count (user 2026-10-23). Each beat is planned for the
## moment it shows and built over the frames before it (LightningBeat,
## LightningRibbons; the performance contact 2026-10-21: no frame carries a
## whole rebuild): one made in play shows its first beat in the frame after.

const SHADER := preload("res://art/shaders/fx/dr_fx_rift_lightning.gdshader")
const BEAT_S := 0.1
## A strike shows for STRIKE_SECONDS; STROBE is its brightness on each beat
## (0: dark); a flash after a dark beat takes a new path.
const STRIKE_SECONDS := 0.5
const STROBE: Array[float] = [1.0,0.0,1.0,0.65,0.35]
## The fractal path: no piece longer than SEGMENT_M (FINE_SEGMENT_M on a
## fibril, so a short hair still zigzags), at most MAX_LEVELS halvings; a
## middle strays by the look's roughness of its piece, its roughness_long
## while the piece is longer than LONG_M.
const SEGMENT_M := 0.25
const FINE_SEGMENT_M := 0.07
## Enough halvings for an 8 m strike split unevenly (LightningLook.split_spread).
const MAX_LEVELS := 14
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
## What a strip is to the shader (UV2.x): an after-image shows only its soft glow.
enum Strip {BOLT, RING = 2, AFTER = 3}
## A leader is this bright and this thin (shares of its strike); an
## after-image starts this bright and fades over its beats. A leader this
## close to its end (s) is over (a frame landing on its end).
const LEADER_BRIGHT := 0.55
const LEADER_THIN := 0.6
const AFTER_BRIGHT := 0.35
const LEAD_SLACK_S := 0.0005
## The ring on the ground where it strikes: its radius from start to end of
## the strike (m; a strike may run it further), its band (m), its segments,
## how far over the ground (m), how much thinner it is by the strike's end.
const RING_RADIUS := Vector2(0.25,1.4)
const RING_WIDTH := 0.14
const RING_SEGMENTS := 28
const RING_LIFT := 0.03
const RING_THIN := 0.75
## The ring is out at its full radius after this (s) of the strike's own time:
## two beats before the strike ends, while its band still shows.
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
## How it looks beyond the constants (the approved lightning by default).
var look := LightningLook.standard()
## A strike's return stroke shows (its first bright beat after its leader; a
## late first frame on its dark beat waits for the next flash, Codex): its
## strike's sound goes with it (user 2026-10-23).
signal struck
var _struck := false
var _left := STRIKE_SECONDS
var _beat_left := 0.0
var _beat := 0
var _was_bright := 0.0
var _bolts: Array = []
var _random := RandomNumberGenerator.new()
var _material := ShaderMaterial.new()
## The strike's leader step shown last (0: none yet), its trunk's length (for
## crawling forks), and the after-image: the last flash's trunk and its beats
## left.
var _lead_step := 0
var _trunk_length := 0.0
var _after: Dictionary = {}
var _after_left := 0
## Whether the last beat was a flash (a leader is none), and its share of the
## shared flash budget (steady past it).
var _flashing := false
var _gate := FlashGate.new()
## The coming beat (built over the frames before it shows) and what it does as
## it shows: its brightness, its intensity (FlashLimiter.DIMMED when steady),
## whether it is a leader's step or starts a flash, its light's place, its
## ring's brightness (negative: none) and, for a strike, the time left
## (`_left`) at which its own time is over.
var _coming := LightningBeat.new()
var _coming_bright := 0.0
var _coming_dim := 1.0
var _coming_lead := false
var _coming_starts := false
var _coming_light := Vector3.ZERO
var _coming_ring := -1.0
var _coming_until := 0.0

## A strike from `from` to `to` in `element`'s colours, under `parent`; with a
## `ground` height under `to` its ring runs out there to `ring` m and dust
## rises; `lit` gives it a light; `with_look` how it looks (the standard one
## without).
static func strike(parent: Node3D, from_point: Vector3, to_point: Vector3, element_id: String, ground: float = NAN, ring: float = RING_RADIUS.y, lit: bool = true, with_look: LightningLook = null) -> SpellLightning:
	var bolt := SpellLightning.new()
	bolt._setup(element_id,lit)
	if with_look!=null: bolt.look = with_look
	bolt._apply_look()
	bolt.from = from_point
	bolt.to = to_point
	bolt.ground_y = ground
	bolt.ring_to = ring
	bolt.foot = Vector3(to_point.x,ground,to_point.z) if not is_nan(ground) else to_point
	parent.add_child(bolt)
	bolt._plan_beat(0.0)
	if not is_nan(ground): bolt._puff(Vector3(to_point.x,ground,to_point.z),DUST,DUST_SCALE,DUST_STRENGTH)
	return bolt

## A crackle round `at` (from a sphere of `shell_radius` round it, when given)
## in `element`'s colours, until `stop`; `lit` gives it a light; `with_look`
## how it looks.
static func crackling(parent: Node3D, at: Vector3, element_id: String, shell_radius: float = 0.0, lit: bool = true, with_look: LightningLook = null) -> SpellLightning:
	var arcs := SpellLightning.new()
	arcs._setup(element_id,lit)
	if with_look!=null: arcs.look = with_look
	arcs._apply_look()
	arcs.crackle = true
	arcs.from = at
	arcs.shell = shell_radius
	arcs.foot = at-Vector3.UP*shell_radius
	parent.add_child(arcs)
	arcs._plan_beat(0.0)
	return arcs

## When a strike's ring is out at its full radius after the strike was made
## (s): its leader first, then RING_RUN_S (Bruchwelle cuts its rim and its
## dust bursts then).
static func ring_out_s(with_look: LightningLook = null) -> float:
	return (with_look if with_look!=null else LightningLook.standard()).lead_s()+RING_RUN_S

## The look's part in the shader: the soft halo and how far it reaches.
func _apply_look() -> void:
	_material.set_shader_parameter("halo_soft",look.halo_soft)
	_material.set_shader_parameter("halo_reach",maxf(look.halo_reach,1.0))

## The crackle follows its point and grows with the charge (0..1).
func hold(at: Vector3, charge_share: float) -> void:
	from = at
	share = clampf(charge_share,0.0,1.0)

## It goes at once (a crackle let go, a strike cleared).
func stop() -> void:
	if light!=null: EffectLights.want(light,0.0)
	_gate.drop(self)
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
	# A strong hit's picture holds in co-op (PictureHold).
	if PictureHold.held(self): return
	_beat_left -= delta
	if not crackle:
		_left -= delta
		if _left<=0.0:
			stop()
			return
	# A strike plans no beat it will not live to show.
	if not _coming.planned and (crackle or _left>_beat_left): _plan_beat(maxf(_beat_left,0.0))
	if _beat_left<=0.0:
		_show_beat()
		return
	_coming.work_frame(_beat_left,delta)

## One beat at once: planned, built and shown (a capture's first; one made in
## play shows its first beat in the frame after, built there).
func _jump() -> void:
	_plan_beat(0.0)
	_show_beat()

## The next beat, planned for the moment it shows (`ahead` s from now): what it
## shows goes to the coming LightningBeat as jobs, built over the frames
## before it. Its random draws are made here and in its jobs, never as it
## shows. The beats keep their cadence; a long hitch drops the beats it
## missed, and a strike's leader step, beat and ring follow the time it will
## have shown, never the count of beats drawn.
func _plan_beat(ahead: float) -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var facing: Vector3 = camera.global_basis.z if camera!=null else Vector3.BACK
	if look.band_px>0.0 and camera!=null: _band_texel()
	# A crackle is built round its point and shown where its point is then.
	_coming.start(facing,from if crackle else Vector3.ZERO,_random)
	_coming_lead = false
	_coming_ring = -1.0
	if crackle: _plan_crackle(facing)
	elif not _plan_lead(facing,ahead): _plan_strike(facing,ahead)
	_coming_dim = _gate.dim()

## A crackle's beat: dark now and then, else brighter with the charge; new
## arcs from its point or its sphere every beat.
func _plan_crackle(facing: Vector3) -> void:
	# Its small arcs never ask the flash budget (user 2026-10-23).
	_coming_bright = 0.0 if _random.randf()<CRACKLE_DARK else CRACKLE_BRIGHT+CRACKLE_GROW*share
	_coming_starts = false
	_bolts.clear()
	for arc in range(ARCS):
		var way := Vector3(_random.randf_range(-1.0,1.0),_random.randf_range(ARC_RISE.x,ARC_RISE.y),_random.randf_range(-1.0,1.0)).normalized()
		var start := from
		if shell>0.0:
			start = from+way*shell
			var along := way.cross(Vector3(_random.randf_range(-1.0,1.0),_random.randf_range(-1.0,1.0),_random.randf_range(-1.0,1.0))).normalized()
			way = (way*SHELL_OUT+along*(1.0-SHELL_OUT)).normalized()
		_bolt(PackedVector3Array([start,start+way*lerpf(ARC_LENGTH.x,ARC_LENGTH.y,share)]),ARC_WIDTH,1.0,facing,FORK_DEPTH-1,_bolts,TIP)
	_add_jobs(_bolts)

## A strike's leader (the look's leader_steps of leader_step_s): before the
## strike its way grows step by step, dim and thin; then the return stroke
## flashes along the same way as the strike's first beat (its time, its ring
## and its strobe start there). The leader's time is added to the strike's on
## its first step, and its steps follow the time shown, as the beats do. True
## when the coming beat is a step of it.
func _plan_lead(facing: Vector3, ahead: float) -> bool:
	if look.lead_s()<=0.0: return false
	if _lead_step==0:
		_left = STRIKE_SECONDS+look.lead_s()
		_bolts.clear()
		_bolt(PackedVector3Array([from,to]),MAIN_WIDTH,1.0,facing,0,_bolts,TIP)
		_trunk_length = from.distance_to(to)
		# Its first flash is reserved for its return stroke as it starts to grow
		# (dimmed with it).
		_gate.ask_ahead(self,_left-STRIKE_SECONDS)
	var lead_left := _left-ahead-STRIKE_SECONDS
	if lead_left<=LEAD_SLACK_S: return false
	var grown := look.lead_s()-lead_left
	_lead_step = mini(floori(grown/look.leader_step_s+0.001)+1,look.leader_steps)
	_coming_until = STRIKE_SECONDS+look.lead_s()-look.leader_step_s*float(_lead_step)
	var reach := float(_lead_step)/float(look.leader_steps+1)
	_coming_lead = true
	_coming_bright = LEADER_BRIGHT
	_coming_starts = false
	_coming_light = from.lerp(to,0.5*reach)
	_add_jobs(_lead(_bolts,reach))
	return true

## A strike's beat after its leader: its strobe's brightness, a new path on a
## flash after a dark beat (the leader's path stays for its return stroke) or
## the trunk with its forks crawling on a flash after a flash, the after-image
## of a flash just gone, and its ring on the ground under its end.
func _plan_strike(facing: Vector3, ahead: float) -> void:
	var shown := maxf(STRIKE_SECONDS-(_left-ahead),0.0)
	_beat = mini(floori(shown/BEAT_S+0.001),STROBE.size()-1)
	_coming_until = STRIKE_SECONDS-BEAT_S*float(_beat+1)
	var bright := _gate.strobe_at(STROBE,_beat)
	# The flash after a dark beat is reserved before it, for the beat it shows
	# on: past the budget the dark beat goes and the strike stays steady.
	var again := FlashGate.next_flash(STROBE,_beat)
	if bright<=0.0 and _flashing and not _gate.steady and again>=0:
		_gate.ask_ahead(self,BEAT_S*float(again)-(STRIKE_SECONDS-_left))
		bright = _gate.strobe_at(STROBE,_beat)
	if bright>0.0 and not _flashing: _gate.ask_start(self,ahead)
	if bright>0.0 and (_bolts.is_empty() or _was_bright<=0.0):
		_after_left = 0
		_bolts.clear()
		_bolt(PackedVector3Array([from,to]),MAIN_WIDTH,1.0,facing,0,_bolts,TIP)
		_trunk_length = from.distance_to(to)
	elif bright>0.0 and _flashing and look.crawl: _crawl(facing)
	if bright<=0.0 and _flashing: _keep_after()
	_coming_bright = bright
	_coming_starts = bright>0.0 and not _flashing
	_coming_light = from.lerp(to,0.5)
	if bright>0.0: _add_jobs(_bolts)
	_add_jobs(_after_strips())
	if is_nan(ground_y): return
	_coming_ring = 1.0-RING_THIN*float(_beat)/float(STROBE.size())
	var ring := _ring_strip(Vector3(to.x,ground_y+RING_LIFT,to.z),lerpf(RING_RADIUS.x,ring_to,clampf(shown/RING_RUN_S,0.0,1.0)))
	_coming.add(func() -> Array: return [ring])

## The coming beat shows: its mesh (what is left of it built now); a strike's
## flash starting sparks where it strikes; its brightness and intensity
## (steady past the flash budget: FlashGate, asked as the beat was planned),
## light and ground. A crackle's next beat comes a beat later; a strike's at
## the next step of its own time (its leader's step, then its beat), so no
## frame's rounding shifts it.
func _show_beat() -> void:
	# A strike's beat whose time a hitch let pass is planned anew for now (its
	# strobe and ring as its time has them; Codex 2026-10-23).
	if not crackle and _left<=_coming_until: _plan_beat(0.0)
	mesh = _coming.finish()
	if crackle: global_position = from
	if _coming_starts:
		# Its reservation confirmed as it really shows (steady past the budget).
		_gate.shows(self)
		_coming_dim = _gate.dim()
		if not crackle: _puff(to,SPARKS,SPARK_SCALE,SPARK_STRENGTH)
	var bright := _coming_bright
	if crackle and bright>0.0: flashes += 1
	_material.set_shader_parameter("life",1.0 if _coming_lead else bright)
	_material.set_shader_parameter("dim",_coming_dim)
	_material.set_shader_parameter("piece_foot",foot)
	if _coming_ring>=0.0: _material.set_shader_parameter("ring_life",_coming_ring)
	if light!=null:
		light.global_position = from if crackle else _coming_light
		EffectLights.want(light,LIGHT_ENERGY*bright*_coming_dim)
	if not crackle and not _coming_lead and not _struck and bright>0.0:
		_struck = true
		struck.emit()
	_was_bright = bright
	if crackle:
		_beat_left += BEAT_S
		if _beat_left<=0.0: _beat_left = BEAT_S
		return
	_flashing = bright>0.0 and not _coming_lead
	if _coming_lead: _beat_left = look.leader_step_s*float(_lead_step)-(look.lead_s()-(_left-STRIKE_SECONDS))
	else: _beat_left = BEAT_S*float(_beat+1)-(STRIKE_SECONDS-_left)

## Each of `strips` as a job of the coming beat: its ribbon as wide as the
## look has it (one strip a job, so a job stays small).
func _add_jobs(strips: Array) -> void:
	var reach := maxf(look.halo_reach,1.0)
	for strip: Dictionary in strips:
		_coming.add(func() -> Array:
			var ribbon := strip.duplicate()
			ribbon[LightningRibbons.HALVES] = half_widths(strip,reach)
			return [ribbon])

## The leader of `bolts` grown to `reach` (share of its trunk's points): the
## trunk's first part and the forks leaving it there, dim and thin.
func _lead(bolts: Array, reach: float) -> Array:
	var trunk: Dictionary = bolts[0]
	var points: PackedVector3Array = trunk.points
	var shown := points.slice(0,clampi(ceili(float(points.size())*reach),2,points.size()))
	var strips: Array = [_strip(shown,float(trunk.from)*LEADER_THIN,lerpf(float(trunk.from),float(trunk.to),reach)*LEADER_THIN,Strip.BOLT,LEADER_BRIGHT,true)]
	for index in range(1,bolts.size()):
		var strip: Dictionary = bolts[index]
		if shown.has((strip.points as PackedVector3Array)[0]):
			strips.append(_strip(strip.points,float(strip.from)*LEADER_THIN,float(strip.to)*LEADER_THIN,Strip.BOLT,float(strip.bright)*LEADER_BRIGHT,bool(strip.wavers)))
	return strips

## Forks and fibrils drawn anew off the trunk that stays (the look's crawl).
func _crawl(facing: Vector3) -> void:
	if _bolts.is_empty(): return
	var trunk: Dictionary = _bolts[0]
	_bolts = [trunk]
	_offshoots(trunk.points,_trunk_length,MAIN_WIDTH,1.0,facing,0,_bolts,TIP)

## The flash that just ended lingers as an after-image of its trunk (the
## look's after_beats).
func _keep_after() -> void:
	if look.after_beats<=0 or _bolts.is_empty(): return
	var trunk: Dictionary = _bolts[0]
	_after = _strip(trunk.points,float(trunk.from),float(trunk.to),Strip.AFTER,AFTER_BRIGHT,false)
	_after_left = look.after_beats

## This beat's after-image, fading over its beats (none without one).
func _after_strips() -> Array:
	if _after_left<=0 or _after.is_empty(): return []
	var fading := _after.duplicate()
	fading.bright = AFTER_BRIGHT*float(_after_left)/float(look.after_beats)
	_after_left -= 1
	return [fading]

## The shader's bands at least the look's band_px screen pixels wide.
func _band_texel() -> void:
	var pixels := DamageNumbers.pixels_per_metre(get_viewport())
	if pixels>0.0: _material.set_shader_parameter("texel",maxf(TEXEL,look.band_px/pixels))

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
	var length := 0.0
	for index in range(path.size()-1): length += path[index].distance_to(path[index+1])
	_offshoots(points,length,width,brightness,facing,depth,strips,tip)

## The forks and fibrils off a bolt's `points` (its way `length` m long, as
## `_bolt` makes them; a crawling flash draws them anew off the same trunk).
func _offshoots(points: PackedVector3Array, length: float, width: float, brightness: float, facing: Vector3, depth: int, strips: Array, tip: float) -> void:
	if points.size()<3: return
	var spots := float(points.size()-2)
	if depth<FORK_DEPTH:
		var forks := 0
		var chance := look.forks_per_m*length/spots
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

## A fractal path along the polyline `path`: its pieces split again and
## again (at their middle, or off it by the look's split_spread), each split
## point pushed aside across the view by up to the look's roughness of its
## piece (roughness_long while the piece is long), until no piece is longer
## than `segment` m; then the points it added are nudged by the look's fine
## jags. The polyline's own points never move.
func _fractal(path: PackedVector3Array, facing: Vector3, segment: float) -> PackedVector3Array:
	var points := path
	var added := PackedByteArray()
	added.resize(points.size())
	for level in range(MAX_LEVELS):
		var split := PackedVector3Array()
		var split_added := PackedByteArray()
		var longest := 0.0
		for index in range(points.size()-1):
			var p := points[index]
			var q := points[index+1]
			var piece := p.distance_to(q)
			split.append(p)
			split_added.append(added[index])
			if piece<=segment: continue
			var side := (q-p).cross(facing)
			side = side.normalized() if side.length_squared()>0.0000001 else Vector3.UP
			var roughness := look.roughness_long if piece>LONG_M else look.roughness
			var at := 0.5+(_random.randf_range(-look.split_spread,look.split_spread) if look.split_spread>0.0 else 0.0)
			var middle := p.lerp(q,at)+side*_random.randf_range(-roughness,roughness)*piece
			split.append(middle)
			split_added.append(1)
			longest = maxf(longest,maxf(p.distance_to(middle),middle.distance_to(q)))
		split.append(points[points.size()-1])
		split_added.append(added[added.size()-1])
		points = split
		added = split_added
		if longest<=segment: break
	if look.micro_jag_m>0.0:
		for index in range(1,points.size()-1):
			if added[index]==0: continue
			var side := (points[index+1]-points[index-1]).cross(facing)
			if side.length_squared()>0.0000001: points[index] += side.normalized()*_random.randf_range(-look.micro_jag_m,look.micro_jag_m)
	return points

## The half widths along `strip` by the look, `reach` times wider (its
## ribbon with the soft halo's reach; the shader keeps its bands' size): from
## its start's width to its end's by the share of its travelled length (or of
## its points), curved by taper_power, swelling and pinching in soft waves
## (pinch), each point wavering when the strip wavers.
func half_widths(strip: Dictionary, reach: float = 1.0) -> PackedFloat32Array:
	var points: PackedVector3Array = strip.points
	var count := points.size()
	var halves := PackedFloat32Array()
	halves.resize(count)
	var lengths := PackedFloat32Array()
	var total := 0.0
	if look.by_length:
		lengths.resize(count)
		for index in range(1,count):
			total += points[index-1].distance_to(points[index])
			lengths[index] = total
	var waves := _random.randf_range(look.pinch_waves.x,look.pinch_waves.y) if look.pinch>0.0 else 0.0
	var phase := _random.randf() if look.pinch>0.0 else 0.0
	var wavers := bool(strip.wavers)
	for index in range(count):
		var u := lengths[index]/total if look.by_length and total>0.0 else float(index)/float(maxi(count-1,1))
		var half := lerpf(float(strip.from),float(strip.to),pow(u,look.taper_power))*0.5
		if look.pinch>0.0: half *= 1.0+look.pinch*sin(TAU*(waves*u+phase))
		if wavers: half *= 1.0+_random.randf_range(-look.waver,look.waver)
		halves[index] = half*reach
	return halves

## The ring flat on the ground round `centre`, `radius` m to its band's
## middle: a closed strip (LightningRibbons lays a ring's strip flat).
func _ring_strip(centre: Vector3, radius: float) -> Dictionary:
	var points := PackedVector3Array()
	for segment in range(RING_SEGMENTS+1): points.append(centre+Vector3.RIGHT.rotated(Vector3.UP,TAU*segment/RING_SEGMENTS)*radius)
	return _strip(points,RING_WIDTH,RING_WIDTH,Strip.RING,1.0,false)

## A burst of `preset` in its colours at `at` (sparks where it strikes, dust).
func _puff(at: Vector3, preset: String, scale: float, strength: float) -> void:
	var footfalls := Footfalls.of(self)
	if footfalls==null or footfalls.particles==null: return
	var look := RiftFx.style(element)
	footfalls.particles.emit(preset,at,[look.core,look.mid,look.edge],scale,Vector3.ZERO,strength)
