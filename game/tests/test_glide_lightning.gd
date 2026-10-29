extends SceneTree
## The glide's rift lightning (GlideLightning, GlideCanopy, GlideWings; user
## 2026-10-24/27), headless without the app, on a stand-in figure with runtime
## v7's glide frames and hands.json:
##   * the glide clips carry both hands' anchors in all eight directions and
##     every frame (measured on the master 2026-10-27);
##   * the threads look: a rib, a thread to the nearer hand, a scalloped rim
##     piece and a veil per rib; the dome stands over the hands, its leading
##     edge lower than its trailing one; opening, the threads grow first and
##     the rim comes last;
##   * the wings look: a leading edge, three spars, four trailing scallops,
##     four veils and web bolts on each side, all behind the figure, mirrored;
##     raised hands lift the wings, opening they unfurl from swept back;
##   * the frame shown a moment ahead: the opening by the time glided, then
##     the loop;
##   * its life: dark until the glide, it opens in OPEN_BEATS beats, holds
##     lit on every beat (never a dark one) with its light, tears when the
##     glide ends (its pieces in the world, its light fading) and rests dark
##     after CLOSE_BEATS; a glide taken up while it tears opens it again;
##   * let go between two beats after the figure moved on, it tears where it
##     is drawn, and it and its light stay there while the figure falls on
##     (Codex 2026-10-27);
##   * its sounds (user 2026-10-27): the three are in the catalogue with their
##     takes; it plays the opening and starts its loop at the figure when it
##     opens, stops the loop and plays the tearing when it tears.

const AssetCatalog := preload("res://scripts/assets/asset_loader.gd")
const CHARACTER := "rifthollow"
const FRAMES := "res://assets/runtime/characters/rifthollow/v8/animations/%s/%s/frame_%02d.png"
const DIRECTIONS := ["north","north-east","east","south-east","south","south-west","west","north-west"]
const LOOKS := ["threads","wings"]
## The frames of the opening and the loop, their seconds, and the sprite's fps.
const OPENING_FRAMES := 2
const HELD_FRAMES := 4
const OPENING_FRAME_S := 0.1
const HELD_FRAME_S := 0.2
const FPS := 10.0
## The stand-in's camera: this far along CardinalFacing.CAMERA_BACK.
const CAMERA_M := 20.0
## A tick of the lightning (s) and how long the hold is watched (s).
const TICK := 0.05
const HOLD_S := 2.0
const EPS := 0.001
## How far the figure moves between two beats, and on while the look tears (m).
const MOVE := Vector3(0.8,-0.3,0.4)
const CATALOGUE := "res://data/audio/sfx_catalogue.json"

## An audio director that only notes what it is asked to play.
class StubAudio extends AudioDirector:
	var played: Array[StringName] = []
	var running := {}
	func _ready() -> void:
		add_to_group(GROUP)
	func play(id: StringName, _position: Variant = null, _volume_db: float = 0.0, _pitch: float = 1.0, _bus: StringName = &"") -> void:
		played.append(id)
	func start_loop(key: StringName, id: StringName, _anchor: Node3D = null, _volume_db: float = 0.0, _fade_in_s: float = AudioDirector.LOOP_FADE_IN_S, _from_s: float = 0.0) -> void:
		running[key] = id
	func stop_loop(key: StringName) -> void:
		running.erase(key)

## A figure with what GlideLightning reads of the player.
class StandIn extends CharacterBody3D:
	const CHARACTER_ID := "rifthollow"
	var glide: PlayerGlide
	var air_poses: PlayerAirPoses
	var visual: AnimatedSprite3D
	var facing := "south"

	func clip_frame_seconds(clip: String, index: int) -> float:
		return visual.sprite_frames.get_frame_duration(clip,index)/visual.sprite_frames.get_animation_speed(clip)

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_check_anchors()
	_check_canopy()
	_check_wings()
	var figure := _stand_in()
	_check_frame_ahead(figure)
	_check_life(figure,"threads",GlideCanopy.RIBS)
	_check_life(figure,"wings",GlideWings.TIPS.size()*2)
	_check_reopen(figure)
	_check_tear_moving(figure)
	_check_sounds(figure)
	figure.queue_free()
	await process_frame
	print("GLIDE LIGHTNING TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _check_anchors() -> void:
	var data := PlayerCast.character_hands(CHARACTER)
	check(not data.is_empty(),"the Rifthollow's hands.json is read")
	for look: String in LOOKS:
		for direction: String in DIRECTIONS:
			for clip: Array in [["glide_%s_in" % look,OPENING_FRAMES],["glide_%s" % look,HELD_FRAMES]]:
				var whole := true
				for frame in range(int(clip[1])):
					var both := PlayerCast.frame_hands(data,"%s_%s" % [clip[0],direction],frame)
					whole = whole and both.has("left") and both.has("right")
				check(whole,"%s %s: both hands anchored in every frame" % [clip[0],direction])
				check(PlayerCast.frame_hands(data,"%s_%s" % [clip[0],direction],int(clip[1])).is_empty(),"%s %s: no frame past its last" % [clip[0],direction])

## A shape posed facing +x, its hands `hands`, opened `share`, at `age`.
func _posed(shape: GlideShape, hands: Array[Vector3], share: float, age: float, lift: float = 0.0) -> GlideShape:
	shape.forward = Vector3.RIGHT
	shape.up = Vector3.UP
	shape.side = Vector3.RIGHT.cross(Vector3.UP)
	shape.hands = hands
	shape.share = share
	shape.age = age
	shape.lift = lift
	return shape

func _of(parts: Array[Dictionary], kind: GlideShape.Part) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for part: Dictionary in parts:
		if int(part.kind)==kind: found.append(part)
	return found

func _check_canopy() -> void:
	var hands: Array[Vector3] = [Vector3(0.0,0.95,-0.45),Vector3(0.0,0.95,0.45)]
	var parts := _posed(GlideCanopy.new(),hands,1.0,0.0).parts()
	var ribs := _of(parts,GlideShape.Part.BOLT)
	var threads := _of(parts,GlideShape.Part.THREAD)
	check(ribs.size()==GlideCanopy.RIBS and threads.size()==GlideCanopy.RIBS,"a rib and a thread per rib")
	check(_of(parts,GlideShape.Part.EDGE).size()==GlideCanopy.RIBS and _of(parts,GlideShape.Part.VEIL).size()==GlideCanopy.RIBS,"a rim scallop and a veil per rib")
	var hanging := true
	for index in range(threads.size()):
		var thread: PackedVector3Array = threads[index].points
		var rib: PackedVector3Array = ribs[index].points
		var nearer := hands[0] if hands[0].distance_to(thread[1])<=hands[1].distance_to(thread[1]) else hands[1]
		hanging = hanging and thread[0].is_equal_approx(nearer) and thread[1].is_equal_approx(rib[rib.size()-1])
	check(hanging,"each thread runs from the nearer hand to its rib's end")
	var lowest := INF
	for rib: Dictionary in ribs:
		for point: Vector3 in (rib.points as PackedVector3Array): lowest = minf(lowest,point.y)
	check(lowest>hands[0].y+GlideCanopy.RIM_OVER_HANDS_M*0.5,"the dome stands over the hands")
	# Rib 0 points ahead (+x), rib RIBS/2 behind.
	var ahead: PackedVector3Array = ribs[0].points
	var behind: PackedVector3Array = ribs[GlideCanopy.RIBS>>1].points
	check(ahead[ahead.size()-1].y<behind[behind.size()-1].y-0.1,"its leading edge tips down into the glide")
	var opening := _posed(GlideCanopy.new(),hands,1.0/3.0,0.0).parts()
	check(float(_of(opening,GlideShape.Part.THREAD)[0].lit)>float(_of(opening,GlideShape.Part.BOLT)[0].lit),"opening, the threads grow ahead of the ribs")
	check(float(_of(opening,GlideShape.Part.EDGE)[0].lit)==0.0 and _of(opening,GlideShape.Part.VEIL).is_empty(),"the rim and the veil come last")
	check(float(_of(opening,GlideShape.Part.BOLT)[0].lit)>0.0,"the ribs have begun on the first beat")

func _check_wings() -> void:
	var none: Array[Vector3] = []
	var hands: Array[Vector3] = [Vector3(0.0,0.85,-0.6),Vector3(0.0,0.85,0.6)]
	var parts := _posed(GlideWings.new(),hands,1.0,0.0).parts()
	var bones := _of(parts,GlideShape.Part.BOLT)
	var tips := GlideWings.TIPS.size()
	check(bones.size()==2*tips,"a leading edge and %d spars a wing" % (tips-1))
	check(_of(parts,GlideShape.Part.EDGE).size()==2*tips and _of(parts,GlideShape.Part.VEIL).size()==2*tips,"%d trailing scallops and veils a wing" % tips)
	check(_of(parts,GlideShape.Part.WEB).size()==2*GlideWings.WEB_BOLTS,"web bolts across both wings")
	var behind := true
	for part: Dictionary in parts:
		for point: Vector3 in (part.points as PackedVector3Array): behind = behind and point.x<0.0
	check(behind,"the wings stand behind the figure")
	var left: PackedVector3Array = bones[0].points
	var right: PackedVector3Array = bones[tips].points
	check(is_equal_approx(left[2].z,-right[2].z) and is_equal_approx(left[2].y,right[2].y),"the wings mirror each other")
	var raised: PackedVector3Array = _of(_posed(GlideWings.new(),hands,1.0,0.0,0.03).parts(),GlideShape.Part.BOLT)[0].points
	var lowered: PackedVector3Array = _of(_posed(GlideWings.new(),hands,1.0,0.0,-0.03).parts(),GlideShape.Part.BOLT)[0].points
	check(raised[2].y>lowered[2].y+0.1,"raised hands lift the wings")
	var still: PackedVector3Array = _of(_posed(GlideWings.new(),none,1.0,0.0).parts(),GlideShape.Part.BOLT)[0].points
	var later: PackedVector3Array = _of(_posed(GlideWings.new(),none,1.0,GlideWings.FLAP_S*0.25).parts(),GlideShape.Part.BOLT)[0].points
	check(absf(still[2].y-later[2].y)>0.05,"without hands they beat by themselves")
	var folded: PackedVector3Array = _of(_posed(GlideWings.new(),hands,1.0/3.0,0.0).parts(),GlideShape.Part.BOLT)[0].points
	check(folded[2].x<left[2].x-0.2,"opening, they unfurl from swept back")
	check(_of(_posed(GlideWings.new(),hands,1.0/3.0,0.0).parts(),GlideShape.Part.EDGE).is_empty(),"the skin comes last")

## The stand-in in the tree with its camera, its glide unlocked in neither
## look yet, the lightning's own processing off (the test ticks it).
func _stand_in() -> StandIn:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.look_at_from_position(CardinalFacing.CAMERA_BACK*CAMERA_M,Vector3.ZERO)
	camera.current = true
	var figure := StandIn.new()
	figure.visual = AnimatedSprite3D.new()
	figure.visual.sprite_frames = _frames()
	figure.visual.pixel_size = AssetCatalog.render_pixel_size("characters",CHARACTER,3.4)
	figure.visual.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	figure.add_child(figure.visual)
	figure.glide = PlayerGlide.new(figure)
	figure.air_poses = PlayerAirPoses.new(figure,CHARACTER)
	root.add_child(figure)
	return figure

func _frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	for look: String in LOOKS:
		for direction: String in ["south","east"]:
			for clip: Array in [["glide_%s_in" % look,OPENING_FRAMES,OPENING_FRAME_S],["glide_%s" % look,HELD_FRAMES,HELD_FRAME_S]]:
				var name := "%s_%s" % [clip[0],direction]
				frames.add_animation(name)
				frames.set_animation_speed(name,FPS)
				frames.set_animation_loop(name,int(clip[1])==HELD_FRAMES)
				for frame in range(int(clip[1])):
					frames.add_frame(name,load(FRAMES % [clip[0],direction,frame]) as Texture2D,float(clip[2])*FPS)
	return frames

func _check_frame_ahead(figure: StandIn) -> void:
	var shown := GlideLightning.attach(figure)
	shown.set_process(false)
	figure.glide.look = "threads"
	figure.glide.elapsed = 0.0
	check(shown._frame_ahead(0.05)==["glide_threads_in_south",0],"the opening's first frame first")
	check(shown._frame_ahead(0.15)==["glide_threads_in_south",1],"then its second")
	check(shown._frame_ahead(0.25)==["glide_threads_south",0],"then the loop")
	check(shown._frame_ahead(0.25+HELD_FRAME_S)==["glide_threads_south",1],"the loop by its frames' seconds")
	check(shown._frame_ahead(0.25+HELD_FRAME_S*HELD_FRAMES)==["glide_threads_south",0],"round again")
	var camera := figure.get_viewport().get_camera_3d()
	var hands := shown._hands(["glide_threads_south",0],camera)
	check(hands.size()==2,"both hands found on the billboard")
	if hands.size()==2:
		check(hands[0].y>0.6 and hands[1].y<1.4 and hands[0].distance_to(hands[1])>0.4,"the threads pose holds them apart beside the head (%s)" % [hands])
	shown.free()

## A whole glide in `look`: dark, opening, holding, tearing, at rest.
func _check_life(figure: StandIn, look: String, edges: int) -> void:
	var shown := GlideLightning.attach(figure)
	shown.set_process(false)
	figure.glide.look = look
	figure.glide.active = false
	figure.glide.elapsed = 0.0
	_tick(shown,figure,0.3)
	check(shown.phase==GlideLightning.Phase.IDLE and shown.mesh==null and not shown.light.visible,"%s: dark until it glides" % look)
	figure.glide.active = true
	_tick(shown,figure,TICK)
	check(shown.phase==GlideLightning.Phase.OPENING,"%s: the glide opens it" % look)
	_tick(shown,figure,FigureLightning.PHASE_LEAD_S+SpellLightning.BEAT_S*float(GlideLightning.OPEN_BEATS))
	check(shown.phase==GlideLightning.Phase.HOLDING,"%s: open after %d beats" % [look,GlideLightning.OPEN_BEATS])
	var lit := true
	var time := 0.0
	while time<HOLD_S:
		_tick(shown,figure,TICK)
		time += TICK
		lit = lit and shown.mesh!=null
	check(lit,"%s: lit on every beat while it holds" % look)
	check(is_equal_approx(shown.light.light_energy,GlideLightning.GLIDE_LIGHT_ENERGY),"%s: its light shines" % look)
	var shown_edges := 0
	for line: Dictionary in shown._shown_lines:
		if int(line.kind)==GlideShape.Part.EDGE: shown_edges += 1
	check(shown_edges==edges,"%s: %d edges shown (%d)" % [look,edges,shown_edges])
	check(shown._world.mesh!=null,"%s: its edges leave an after-image" % look)
	figure.glide.active = false
	_tick(shown,figure,TICK)
	check(shown.phase==GlideLightning.Phase.CLOSING,"%s: the glide's end tears it" % look)
	_tick(shown,figure,FigureLightning.PHASE_LEAD_S)
	check(shown.mesh==null and shown._world.mesh!=null,"%s: torn pieces stay in the world" % look)
	check(shown.light.light_energy<GlideLightning.GLIDE_LIGHT_ENERGY,"%s: its light fades" % look)
	_tick(shown,figure,SpellLightning.BEAT_S*float(GlideLightning.CLOSE_BEATS))
	check(shown.phase==GlideLightning.Phase.IDLE and shown.mesh==null and shown._world.mesh==null and not shown.light.visible,"%s: at rest, dark" % look)
	shown.free()

func _check_reopen(figure: StandIn) -> void:
	var shown := GlideLightning.attach(figure)
	shown.set_process(false)
	figure.glide.look = "threads"
	figure.glide.active = true
	figure.glide.elapsed = 0.0
	_tick(shown,figure,1.0)
	figure.glide.active = false
	_tick(shown,figure,TICK)
	figure.glide.active = true
	_tick(shown,figure,TICK)
	check(shown.phase==GlideLightning.Phase.OPENING,"a glide taken up while it tears opens it again")
	shown.free()

func _check_tear_moving(figure: StandIn) -> void:
	var shown := GlideLightning.attach(figure)
	shown.set_process(false)
	figure.glide.look = "threads"
	figure.glide.active = true
	figure.glide.elapsed = 0.0
	figure.position = Vector3.ZERO
	_tick(shown,figure,1.0)
	# On by MOVE within the beat: no new beat shows, the lightning follows.
	figure.position += MOVE
	var step := shown._beat_left*0.5
	figure.glide.elapsed += step
	shown._process(step)
	var drawn := shown.global_position
	check(drawn.is_equal_approx(figure.visual.global_position),"between beats the lightning goes with the figure")
	figure.glide.active = false
	shown._process(0.0)
	check(shown.phase==GlideLightning.Phase.CLOSING and not shown._torn.is_empty(),"let go, it tears")
	if shown._torn.is_empty():
		shown.free()
		return
	var first: PackedVector3Array = shown._torn[0].points
	var local: PackedVector3Array = shown._shown_lines[0].points
	check(first[0].is_equal_approx(drawn+local[0]),"it tears where it is drawn, not where its beat began")
	var lit_at := shown.light.global_position
	figure.position += MOVE
	_tick(shown,figure,SpellLightning.BEAT_S)
	check(shown.global_position.is_equal_approx(drawn),"tearing, it stays where it tore while the figure falls on")
	check(shown.light.global_position.is_equal_approx(lit_at),"and its light stays with it")
	shown.free()
	figure.position = Vector3.ZERO

func _check_sounds(figure: StandIn) -> void:
	var catalogue: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOGUE))
	for id: StringName in [GlideLightning.OPEN_SOUND,GlideLightning.LOOP_SOUND,GlideLightning.CLOSE_SOUND]:
		var entry: Variant = (catalogue as Dictionary).get(str(id)) if catalogue is Dictionary else null
		var files: Array = (entry as Dictionary).get("files",[]) if entry is Dictionary else []
		var whole := not files.is_empty()
		for file: Variant in files: whole = whole and ResourceLoader.exists(str(file)) and load(str(file)) is AudioStream
		check(whole,"%s is in the catalogue with its takes" % id)
	var audio := StubAudio.new()
	root.add_child(audio)
	var shown := GlideLightning.attach(figure)
	shown.set_process(false)
	figure.glide.look = "threads"
	figure.glide.active = true
	figure.glide.elapsed = 0.0
	_tick(shown,figure,TICK)
	check(audio.played==[GlideLightning.OPEN_SOUND],"opening, it sounds (%s)" % [audio.played])
	check(audio.running.size()==1 and audio.running.values()[0]==GlideLightning.LOOP_SOUND,"and its loop runs while it glides")
	_tick(shown,figure,1.0)
	check(audio.played.size()==1 and audio.running.size()==1,"holding, nothing more starts")
	figure.glide.active = false
	_tick(shown,figure,TICK)
	check(audio.running.is_empty() and audio.played.back()==GlideLightning.CLOSE_SOUND,"tearing, the loop stops and the tearing sounds")
	shown.free()
	audio.free()

## The lightning ticked for `seconds`, the glide's clock with it.
func _tick(shown: GlideLightning, figure: StandIn, seconds: float) -> void:
	var left := seconds
	while left>EPS:
		var step := minf(TICK,left)
		if figure.glide.active: figure.glide.elapsed += step
		shown._process(step)
		left -= step
