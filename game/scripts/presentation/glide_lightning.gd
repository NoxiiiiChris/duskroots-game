class_name GlideLightning
extends SpellLightning
## The glide's rift lightning (PlayerGlide; movement package II, user
## 2026-10-24: both looks built as high as the lightning and the
## Dragon-Storm, with real light, on the spells' lightning, no copy; user
## 2026-10-27: rift turquoise, it grows in beats, tears into sparks when it
## ends, a soft light, sparks trickling from its edges, a soft veil, an
## after-image of its edges; the umbrella is the glide's, the wings the
## flight's: PlayerFlight, user 2026-10-29). It hangs under the player and
## draws the shape of the look the glide or the flight shows (GlideCanopy for "threads", GlideWings for "wings")
## as SpellLightning's fractal bolts with their forks and fibrils,
## anew on every beat (the world's 100 ms), built over the frames before the
## beat shows (LightningBeat) and posed for that moment: the figure's facing
## and its hands where the clip shown then has them (the export's
## hands.json; PlayerCast.frame_hands). Between beats its lines move with
## the figure. It never flickers dark (a glide lasts: no flash moments of
## FlashLimiter's budget are spent). Its light goes with it (EffectLights);
## its edges drip sparks and leave an after-image in the world a beat
## behind; when the glide ends its lines tear into pieces left in the air,
## falling and fading over CLOSE_BEATS. It goes with the cave and home cuts,
## the depth views and the Riss-Sog by the figure's feet. It stands where the
## figure is drawn (its interpolated place between physics ticks), so it
## places itself and is never interpolated on its own; tearing, it stays
## where it tore, its light with it (Codex 2026-10-27). It is heard at the
## figure (user 2026-10-27: rift electric and air): opening, a loop while it
## lasts, tearing.
## Presentation only: it reads the glide, never steers it.

enum Phase {IDLE, OPENING, HOLDING, CLOSING}

const NODE_NAME := "GlideLightning"
## The beats it grows over and tears over (user 2026-10-27: two or three
## beats; about 0.3 s).
const OPEN_BEATS := 3
const CLOSE_BEATS := 3
## Its light (user 2026-10-27: soft, about 4 m).
const GLIDE_LIGHT_RANGE := 4.0
const GLIDE_LIGHT_ENERGY := 1.1
## A structural bolt forks from the first depth on, an edge from the second,
## a thread and a web bolt never; how far an edge and a thread taper.
const BOLT_DEPTH := 0
const EDGE_DEPTH := 1
const BARE_DEPTH := FORK_DEPTH
const EDGE_TIP := 0.8
const THREAD_TIP := 0.7
## A beat drips a spark from an edge with this chance (PixelParticles
## preset); the closing bursts TEAR_BURSTS times along its lines.
const DRIP := "glide_drip"
const DRIP_CHANCE := 0.5
const TEAR := "glide_tear"
const TEAR_BURSTS := 5
## Its sounds (user 2026-10-27: positional at the figure) and the loop's
## key's start (the player's id follows: one loop each gliding figure).
const OPEN_SOUND := &"sfx_ply_glide_open"
const LOOP_SOUND := &"sfx_ply_glide_loop"
const CLOSE_SOUND := &"sfx_ply_glide_close"
## The rift wings' own when the flight opens them (user 2026-10-29); their fold
## and landing sound from the poses (PlayerAirPoses), so the closing is silent
## then.
const WINGS_OPEN_SOUND := &"sfx_ply_wings_open"
const WINGS_LOOP_SOUND := &"sfx_ply_wings_loop"
const WINGS_CLOSE_SOUND := &"sfx_ply_wings_close"
const LOOP_KEY := "glide:"
## The after-image of its edges, one beat where they were (user 2026-10-27).
const TRAIL_BRIGHT := 0.4
## The closing: its lines cut into pieces (m) with gaps between (m), each
## falling TEAR_FALL_M and drifting out TEAR_DRIFT of its way from the
## look's middle a beat, TEAR_THIN as wide as its line and TORN bright on
## each of its beats.
const TEAR_PIECE := Vector2(0.1,0.25)
const TEAR_GAP := Vector2(0.04,0.14)
const TEAR_FALL_M := 0.12
const TEAR_DRIFT := 0.12
const TEAR_THIN := 0.6
const TORN: Array[float] = [0.85,0.5,0.25]

## The owning player (player.gd has no class_name, so it stays untyped).
var player
var phase := Phase.IDLE
## Its look's shapes; the one the glide shows is posed on each beat.
var canopy := GlideCanopy.new()
var wings := GlideWings.new()
## The flight opened what shows now (its own sounds).
var _flown := false
## Beats shown in the running phase.
var _phase_beats := 0
## The coming beat's lines (their kind, width and points relative to the
## figure's anchor) as its jobs build them, and its light's spot; the shown
## beat's lines, where the anchor stood then and its light's spot; the torn
## lines (world) and the look's middle while it closes.
var _coming_lines: Array[Dictionary] = []
var _coming_spot := Vector3.UP
var _shown_lines: Array[Dictionary] = []
var _shown_anchor := Vector3.ZERO
var _light_spot := Vector3.UP
var _torn: Array[Dictionary] = []
var _torn_middle := Vector3.ZERO
## The after-image and the torn pieces: a second mesh, in the world.
var _world := MeshInstance3D.new()
var _loop_key := &""

## The glide's lightning under `owner` (the player), dark until it glides.
static func attach(owner: Node3D) -> GlideLightning:
	var shown := GlideLightning.new()
	shown.player = owner
	shown._loop_key = StringName(LOOP_KEY+str(owner.get_instance_id()))
	shown._setup("",true)
	owner.add_child(shown)
	EffectLights.want(shown.light,0.0)
	return shown

func _setup(element_id: String, lit: bool) -> void:
	super._setup(element_id,lit)
	_apply_look()
	name = NODE_NAME
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	canopy.random = _random
	wings.random = _random
	_material.set_shader_parameter("life",1.0)
	_material.set_shader_parameter("dim",1.0)
	_world.name = "Trail"
	_world.top_level = true
	_world.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_world.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.material_override = _material
	add_child(_world)
	if light!=null: light.omni_range = GLIDE_LIGHT_RANGE

## The shape of the look the glide or the flight shows.
func shape() -> GlideShape:
	return wings if _air().look=="wings" else canopy

## The air part whose look shows: the flight while it flies or catches a
## fall, else the glide (both have look, elapsed, clip(), opening() and
## spread()); a figure without a flight shows its glide.
func _air():
	var flyer = player.get("flight")
	return flyer if flyer!=null and (flyer.active or flyer.catching) else player.glide

func _process(delta: float) -> void:
	if PictureHold.held(self): return
	var gliding: bool = _air().spread() and player.visual!=null and player.visual.visible
	match phase:
		Phase.IDLE:
			if not gliding: return
			_begin(Phase.OPENING)
		Phase.OPENING, Phase.HOLDING:
			if not gliding: _begin(Phase.CLOSING)
			# The other air part took over between two frames (a glide into a
			# flight): its look opens anew with its own sounds (Codex 2026-10-29).
			elif (_air()==player.get("flight"))!=_flown: _begin(Phase.OPENING)
		Phase.CLOSING:
			if gliding: _begin(Phase.OPENING)
	if phase!=Phase.CLOSING:
		global_position = _anchor()
		if light!=null: light.global_position = global_position+_light_spot
	_beat_left -= delta
	if not _coming.planned: _plan_glide(maxf(_beat_left,0.0))
	if _beat_left<=0.0:
		_show_glide()
		return
	_coming.work_frame(_beat_left,delta)

## One beat at once: planned, built and shown (a capture's).
func _jump() -> void:
	_plan_glide(0.0)
	_show_glide()

## A new phase; its first beat shows FigureLightning.PHASE_LEAD_S later,
## built over the frames between. Closing, the shown lines are torn where
## they are drawn now and sparks burst along them; the lightning and its
## light stay there while it tears.
func _begin(next: Phase) -> void:
	if next==Phase.CLOSING: _tear_open()
	# Which part opened it, also without a sound director (tests, tools; Codex
	# 2026-10-29).
	if next==Phase.OPENING: _flown = _air()==player.get("flight")
	_sound(next)
	phase = next
	_phase_beats = 0
	_coming.planned = false
	_beat_left = FigureLightning.PHASE_LEAD_S

## The sounds of phase `next` at the figure: the opening and the loop
## following the figure as it opens, the tearing where it tears.
func _sound(next: Phase) -> void:
	var audio := AudioDirector.of(self)
	if audio==null: return
	var flyer = player.get("flight")
	if next==Phase.OPENING:
		audio.stop_loop(_loop_key)
		audio.play(WINGS_OPEN_SOUND if _flown else OPEN_SOUND,_anchor())
		audio.start_loop(_loop_key,WINGS_LOOP_SOUND if _flown else LOOP_SOUND,player)
	elif next==Phase.CLOSING:
		audio.stop_loop(_loop_key)
		if not _flown: audio.play(CLOSE_SOUND,_torn_middle)
		# Folded or landed, the poses sound it (fold, landing).
		elif not (flyer!=null and (flyer.active or flyer.landing>=0.0)): audio.play(WINGS_CLOSE_SOUND,_torn_middle)

## A figure that goes while it glides takes its loop along.
func _exit_tree() -> void:
	var audio := AudioDirector.of(self)
	if audio!=null: audio.stop_loop(_loop_key)

## The figure's anchor: its sprite's pivot, the feet, where it is drawn
## (world).
func _anchor() -> Vector3:
	var figure: Node3D = player.visual if player.visual!=null else player
	return figure.get_global_transform_interpolated().origin

## The coming beat, planned for the moment it shows (`ahead` s from now):
## the shape posed for it, each part a job.
func _plan_glide(ahead: float) -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var facing: Vector3 = camera.global_basis.z if camera!=null else Vector3.BACK
	if look.band_px>0.0 and camera!=null: _band_texel()
	_coming.start(facing,Vector3.ZERO,_random)
	_coming_lines = []
	if phase!=Phase.OPENING and phase!=Phase.HOLDING: return
	var posed := _pose(ahead,camera)
	_coming_spot = posed.light_spot()
	for each: Dictionary in posed.parts(): _coming.add(_part_job.bind(each,facing))

## The look's shape posed for the moment `ahead` s from now.
func _pose(ahead: float, camera: Camera3D) -> GlideShape:
	var posed := shape()
	var heading := CardinalFacing.screen_to_world(OctantFacing.screen_vector(player.facing))
	heading.y = 0.0
	posed.forward = heading.normalized() if heading.length_squared()>0.000001 else Vector3.FORWARD
	posed.up = Vector3.UP
	posed.side = posed.forward.cross(Vector3.UP).normalized()
	posed.age = _air().elapsed+ahead
	posed.share = clampf(float(_phase_beats+1)/float(OPEN_BEATS),0.0,1.0) if phase==Phase.OPENING else 1.0
	var shown := _frame_ahead(ahead)
	posed.hands = _hands(shown,camera)
	posed.lift = _lift(shown)
	return posed

## The animation and frame the figure shows `ahead` s from now: the glide's
## or the wings' opening by the time since it opened, then its loop.
func _frame_ahead(ahead: float) -> Array:
	var glider = _air()
	if glider==player.get("flight"): return _flight_ahead(ahead)
	var frames: SpriteFrames = player.visual.sprite_frames if player.visual!=null else null
	var opening: String = glider.opening()+"_"+player.facing
	var held: String = glider.clip()+"_"+player.facing
	var time: float = glider.elapsed+ahead
	var opened := 0.0
	if frames!=null and frames.has_animation(opening):
		var count := frames.get_frame_count(opening)
		var shown: Array = player.air_poses.timed_frame(opening,[0,count-1],time)
		if not shown[1]: return [opening,int(shown[0])]
		for index in range(count): opened += player.clip_frame_seconds(opening,index)
	if frames==null or not frames.has_animation(held): return [held,0]
	var count := frames.get_frame_count(held)
	var frame := 0
	var into := maxf(time-opened,0.0)
	if player.visual.animation==held and player.visual.is_playing():
		frame = player.visual.frame
		into = player.visual.frame_progress*player.clip_frame_seconds(held,frame)+ahead
	for step in range(count*2):
		var seconds: float = player.clip_frame_seconds(held,frame)
		if seconds<=0.0 or into<seconds: break
		into -= seconds
		frame = (frame+1)%count
	return [held,frame]

## The flight's frame `ahead` s from now (PlayerFlight; user 2026-10-29: its
## own clips): the clip the figure shows now, a beat or the opening by their
## time, a playing loop run on, a held pose kept.
func _flight_ahead(ahead: float) -> Array:
	var flyer: PlayerFlight = player.flight
	var visual: AnimatedSprite3D = player.visual
	var name := String(visual.animation) if visual!=null else ""
	if visual==null or visual.sprite_frames==null or not visual.sprite_frames.has_animation(name): return [flyer.clip()+"_"+player.facing,0]
	var count := visual.sprite_frames.get_frame_count(name)
	var state := name.trim_suffix("_"+player.facing)
	if state==PlayerFlight.BEAT_CLIP or state==PlayerFlight.OPEN_CLIP:
		var time: float = flyer.since_beat if state==PlayerFlight.BEAT_CLIP else flyer.elapsed
		return [name,int(player.air_poses.timed_frame(name,[0,count-1],time+ahead)[0])]
	var frame := visual.frame
	if not visual.is_playing(): return [name,frame]
	var into: float = visual.frame_progress*player.clip_frame_seconds(name,frame)+ahead
	for step in range(count*2):
		var seconds: float = player.clip_frame_seconds(name,frame)
		if seconds<=0.0 or into<seconds: break
		into -= seconds
		frame = (frame+1)%count
	return [name,frame]

## Both hands in `shown` ([animation, frame]) relative to the anchor, as the
## camera sees them on the billboard ([] without anchors or a camera).
func _hands(shown: Array, camera: Camera3D) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var data := PlayerCast.character_hands(player.CHARACTER_ID)
	var both := PlayerCast.frame_hands(data,str(shown[0]),int(shown[1]))
	if both.is_empty() or camera==null or player.visual==null: return result
	for hand: String in ["left","right"]:
		var pixel: Variant = both.get(hand)
		if not pixel is Array or (pixel as Array).size()<3: return []
		result.append(PlayerCast.on_billboard(data,player.visual,camera,pixel)-player.visual.global_position)
	return result

## How far the hands in `shown` stand over their middle in the glide's loop
## for the facing shown (m on the billboard; 0 without anchors).
func _lift(shown: Array) -> float:
	var data := PlayerCast.character_hands(player.CHARACTER_ID)
	var now := _hands_height(PlayerCast.frame_hands(data,str(shown[0]),int(shown[1])))
	if is_nan(now) or player.visual==null: return 0.0
	var held: String = _air().clip()+"_"+player.facing
	var sum := 0.0
	var count := 0
	while true:
		var height := _hands_height(PlayerCast.frame_hands(data,held,count))
		if is_nan(height): break
		sum += height
		count += 1
	if count==0: return 0.0
	return (now-sum/float(count))*player.visual.pixel_size

## Both hands' mean height in a frame (px up from the frame's top as pixels
## down; NAN without both).
static func _hands_height(both: Dictionary) -> float:
	var left: Variant = both.get("left")
	var right: Variant = both.get("right")
	if not left is Array or not right is Array or (left as Array).size()<2 or (right as Array).size()<2: return NAN
	return -(float(left[1])+float(right[1]))*0.5

## A job: `part` as lightning (strips relative to the anchor); its trunk
## goes to the coming beat's lines.
func _part_job(part: Dictionary, facing: Vector3) -> Array:
	var path := FigureLightning.prefix(part.points,float(part.lit))
	if path.size()<2: return []
	var strips: Array = []
	var kind: int = part.kind
	if kind==GlideShape.Part.VEIL:
		strips.append(_strip(path,float(part.width),float(part.width_to),Strip.AFTER,float(part.bright),false))
		return FigureLightning.looked(self,strips)
	path = FigureLightning.split(path,SEGMENT_M/maxf(float(part.keep),0.001))
	var width := float(part.width)
	match kind:
		GlideShape.Part.BOLT: _bolt(path,width,float(part.bright),facing,BOLT_DEPTH,strips,TIP)
		GlideShape.Part.EDGE: _bolt(path,width,float(part.bright),facing,EDGE_DEPTH,strips,EDGE_TIP)
		GlideShape.Part.THREAD: _bolt(path,width,float(part.bright),facing,BARE_DEPTH,strips,THREAD_TIP)
		_: _bolt(path,width,float(part.bright),facing,BARE_DEPTH,strips,TIP)
	_coming_lines.append({"kind":kind,"width":width,"points":strips[0].points})
	return FigureLightning.looked(self,strips)

## The beat shows: the look's lines (relative to the anchor), the
## after-image of the last beat's edges or the torn pieces (in the world),
## its light; the phase moves on by its beats.
func _show_glide() -> void:
	if not _coming.planned: _plan_glide(0.0)
	var anchor := _anchor() if phase!=Phase.CLOSING else global_position
	global_position = anchor
	mesh = _coming.finish()
	var world: Array = []
	var glow := 0.0
	match phase:
		Phase.OPENING, Phase.HOLDING:
			world = _trail_strips()
			_shown_lines = _coming_lines
			_shown_anchor = anchor
			_light_spot = _coming_spot
			_drip()
			glow = GLIDE_LIGHT_ENERGY*(clampf(float(_phase_beats+1)/float(OPEN_BEATS),0.0,1.0) if phase==Phase.OPENING else 1.0)
		Phase.CLOSING:
			world = _tear_strips(_phase_beats)
			glow = GLIDE_LIGHT_ENERGY*TORN[mini(_phase_beats,TORN.size()-1)]
	_material.set_shader_parameter("piece_foot",(player as Node3D).get_global_transform_interpolated().origin)
	_show_world(world)
	if light!=null:
		if phase!=Phase.CLOSING: light.global_position = anchor+_light_spot
		EffectLights.want(light,glow)
	_phase_beats += 1
	_beat_left += BEAT_S
	if _beat_left<=0.0: _beat_left = BEAT_S
	if phase==Phase.OPENING and _phase_beats>=OPEN_BEATS: phase = Phase.HOLDING
	elif phase==Phase.CLOSING and _phase_beats>=CLOSE_BEATS: _rest()

## Dark and empty until the next glide.
func _rest() -> void:
	phase = Phase.IDLE
	mesh = null
	_world.mesh = null
	_shown_lines = []
	_torn = []
	_coming.planned = false
	if light!=null: EffectLights.want(light,0.0)

## `strips` (world points) as the second mesh, seen from the camera now.
func _show_world(strips: Array) -> void:
	if strips.is_empty():
		_world.mesh = null
		return
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var facing: Vector3 = camera.global_basis.z if camera!=null else Vector3.BACK
	var origin: Vector3 = (strips[0].points as PackedVector3Array)[0]
	_world.global_position = origin
	_world.mesh = LightningRibbons.build(FigureLightning.looked(self,strips),facing,origin,_random)

## The last beat's edges where they stood, a soft after-image (world).
func _trail_strips() -> Array:
	var strips: Array = []
	for line: Dictionary in _shown_lines:
		if int(line.kind)!=GlideShape.Part.EDGE: continue
		var points := _moved(line.points,_shown_anchor)
		strips.append(_strip(points,float(line.width),float(line.width),Strip.AFTER,TRAIL_BRIGHT,false))
	return strips

## A spark trickles from a point of a shown edge, now and then.
func _drip() -> void:
	if _random.randf()>=DRIP_CHANCE: return
	var edges: Array[Dictionary] = []
	for line: Dictionary in _shown_lines:
		if int(line.kind)==GlideShape.Part.EDGE: edges.append(line)
	if edges.is_empty(): return
	var points: PackedVector3Array = edges[_random.randi_range(0,edges.size()-1)].points
	_puff(_shown_anchor+points[_random.randi_range(0,points.size()-1)],DRIP,1.0,1.0)

## The shown lines torn where they are drawn now (the lightning has moved
## with the figure since they were shown: world), sparks bursting along them.
func _tear_open() -> void:
	_torn = []
	for line: Dictionary in _shown_lines:
		_torn.append({"width":float(line.width),"points":_moved(line.points,global_position)})
	_torn_middle = global_position+_light_spot
	if _torn.is_empty(): return
	for burst in range(TEAR_BURSTS):
		var points: PackedVector3Array = _torn[_random.randi_range(0,_torn.size()-1)].points
		_puff(points[_random.randi_range(0,points.size()-1)],TEAR,1.0,1.0)
	mesh = null

## The torn pieces on closing beat `beat`: each line cut anew into pieces
## with gaps, fallen and drifted out by the beats gone, dimmer each beat.
func _tear_strips(beat: int) -> Array:
	var strips: Array = []
	var bright := TORN[mini(beat,TORN.size()-1)]
	var gone := float(beat+1)
	for line: Dictionary in _torn:
		var points: PackedVector3Array = line.points
		var index := 0
		while index<points.size()-1:
			var piece := PackedVector3Array([points[index]])
			var length := _random.randf_range(TEAR_PIECE.x,TEAR_PIECE.y)
			while index<points.size()-1 and length>0.0:
				length -= points[index].distance_to(points[index+1])
				index += 1
				piece.append(points[index])
			if piece.size()>=2:
				var middle := piece[piece.size()>>1]
				var shift := Vector3.DOWN*TEAR_FALL_M*gone+(middle-_torn_middle)*TEAR_DRIFT*gone
				var width := float(line.width)*TEAR_THIN
				strips.append(_strip(_moved(piece,shift),width,width*TIP,Strip.BOLT,bright,true))
			var gap := _random.randf_range(TEAR_GAP.x,TEAR_GAP.y)
			while index<points.size()-1 and gap>0.0:
				gap -= points[index].distance_to(points[index+1])
				index += 1
	return strips

## `points` moved by `by`.
static func _moved(points: PackedVector3Array, by: Vector3) -> PackedVector3Array:
	var moved := PackedVector3Array()
	moved.resize(points.size())
	for index in range(points.size()): moved[index] = points[index]+by
	return moved
