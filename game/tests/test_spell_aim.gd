class_name SpellAimTests
extends SceneTree
## Release-time aiming, shared impact queries and the chosen spell's preview
## (user 2026-10-18). Built here for the user's Godot run.

## The authority's local actor, one physics beat and the fixture's hand lift.
const ACTOR := "local"
const FRAME := 1.0/60.0
const HAND_M := 0.55
## Ground and wall fixtures (m): a wall's front at x=3, beyond a half charge.
const FLOOR_SIZE := Vector3(40.0,0.2,40.0)
const FLOOR_AT := Vector3(0.0,-0.1,0.0)
const WALL_SIZE := Vector3(0.5,2.0,4.0)
const WALL_AT := Vector3(3.25,0.0,0.0)
const WALL_FRONT_M := 3.0
## A cursor beyond both spells' reach, its replacement, and a creature's radius.
const FAR_AIM := Vector3(20.0,0.0,0.0)
const NEW_AIM := Vector3(0.0,0.0,4.0)
const MOB_RADIUS_M := 0.4
## A partial charge kept below the wall and a longer charge before contact (s).
const PART_SHARE := 0.25
const CHARGE_S := 0.6
## The shown pose and sub-frame progress kept while turning a timed clip.
const POSE_COUNT := 3
const POSE_INDEX := 1
const POSE_PROGRESS := 0.4
const CONTACT_S := 1.0

class PlotTool extends RiftTool:
	func on_own_plot() -> bool:
		return true

class FakeSession extends RefCounted:
	var world: DuskrootWorld = DuskrootWorld.new()
	var actor_id: String = ACTOR

class FakeApp extends Node:
	var session: FakeSession = FakeSession.new()
	var player: Node3D
	var audio: Node
	var tremor: CameraTremor

class FakeCast extends RefCounted:
	var active: bool = false
	var heading: Vector3 = Vector3.RIGHT
	var callback: Callable = Callable()
	var aims: int = 0
	func hand_point() -> Vector3:
		return Vector3.UP*HAND_M
	func ready_for(_spec: SpellSpec, _toward: Vector3) -> String:
		return ""
	func begin(_spec: SpellSpec, toward: Vector3, release: Callable = Callable()) -> bool:
		active = true
		heading = toward.normalized()
		callback = release
		return true
	func aim(toward: Vector3) -> void:
		heading = Vector3(toward.x,0.0,toward.z).normalized()
		aims += 1
	func let_go(release: Callable) -> void:
		callback = release
	func finish() -> void:
		active = false
		callback = Callable()

class FakeBody extends Node3D:
	var cast: FakeCast = FakeCast.new()

## Only the fields PlayerCast.aim reads; no movement or physics is stepped.
class TurningBody extends CharacterBody3D:
	var visual: AnimatedSprite3D = AnimatedSprite3D.new()
	var facing: String = "east"
	var action_locked: bool = false
	func facing_for_world_direction(toward: Vector3) -> String:
		return "north" if toward.z<0.0 else "east"

## Uses a small scene world, avoiding GeneratedWorld's generation and libraries.
class TestMagic extends RiftToolMagic:
	var scene: Node3D
	func prepare() -> void:
		pass
	func queries() -> SpellQueries:
		return SpellQueries.new(scene.get_world_3d(),tool.app.player)
	func sprites() -> SpellSprites:
		return null

class ReleaseLog extends Spell:
	var left: Dictionary = {}
	func tracks_release_aim() -> bool:
		return true
	func release(_magic: RiftToolMagic, _cast: Dictionary, event: Dictionary) -> void:
		left = event

class LineLog extends LineSpell:
	var hit: Dictionary = {}
	func strike(_magic: RiftToolMagic, fields: Dictionary) -> Dictionary:
		hit = fields
		return {}

## Keeps the real preview owner but records a line's visible endpoint.
class FxLog extends SpellFx:
	var end: Vector3 = Vector3.ZERO
	var ground_y: float = NAN
	func lightning(_from: Vector3, to: Vector3, _element: String, ground: float = NAN) -> Signal:
		end = to
		ground_y = ground
		return Signal()
	func line_smoke(_sprites: SpellSprites, _to: Vector3, _ground: float, _heading: Vector3) -> void:
		pass

class FakeMob extends Node3D:
	var altitude: float = 0.0
	var spared: bool = false
	func spared_by(_source: Node3D) -> bool:
		return spared

var checks: int = 0
var failures: int = 0
var scene: Node3D
var floor_body: StaticBody3D
var app: FakeApp
var tool: PlotTool
var hero: FakeBody
var magic: TestMagic
var fx: FxLog

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_setup()
	await physics_frame
	_check_authority()
	_check_turning()
	await _check_impacts()
	_check_impact_cache()
	_check_cursor()
	await _check_preview()
	magic.drop()
	app.free()
	scene.free()
	await process_frame
	print("SPELL AIM TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _setup() -> void:
	scene = Node3D.new()
	root.add_child(scene)
	floor_body = _solid(FLOOR_SIZE,FLOOR_AT,PhysicsLayers.GROUND)
	app = FakeApp.new()
	root.add_child(app)
	hero = FakeBody.new()
	scene.add_child(hero)
	app.player = hero
	tool = PlotTool.new()
	tool.app = app
	tool.set_process(false)
	tool.set_process_input(false)
	app.add_child(tool)
	magic = TestMagic.new()
	magic.tool = tool
	magic.scene = scene
	fx = FxLog.new()
	fx.world = scene
	magic.fx = fx
	tool.magic = magic
	tool.dial.tool = tool
	app.session.world.spells.unlocked = true
	app.session.world.spells.free = true
	tool.dial.sync()
	tool.wheel.set_mode(ModeWheel.MODES.find(ModeWheel.MAGIC))
	tool.target_column = Vector2i.ZERO
	tool.target_point = FAR_AIM

func _solid(size: Vector3, at: Vector3, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	scene.add_child(body)
	body.global_position = at
	return body

func _check_authority() -> void:
	var spells := app.session.world.spells
	var from := hero.cast.hand_point()
	var cast := spells.begin(ACTOR,"discharge","",Vector3.ZERO,FAR_AIM)
	var left := spells.release(ACTOR,int(cast.cast.id),from,Vector3.RIGHT,NEW_AIM)
	check(left.ok and left.release.aim==NEW_AIM,"a release carries its current aim")
	spells.clear()
	cast = spells.begin(ACTOR,"discharge","",Vector3.ZERO,FAR_AIM)
	left = spells.release(ACTOR,int(cast.cast.id),from,Vector3.RIGHT)
	check(left.ok and left.release.aim==FAR_AIM,"an omitted aim falls back to the begin target")
	spells.clear()
	cast = spells.begin(ACTOR,"discharge","",Vector3.ZERO,FAR_AIM)
	for invalid: Variant in [Vector3(INF,0.0,0.0),Vector3(0.0,NAN,0.0),"cursor",Vector2.ZERO]:
		left = spells.release(ACTOR,int(cast.cast.id),from,Vector3.RIGHT,invalid)
		check(not left.ok and left.reason==SpellAuthority.REFUSED_INVALID and spells.holding(ACTOR,int(cast.cast.id)),
			"an invalid aim is refused and leaves the cast pending (%s)" % str(invalid))
	check(is_equal_approx(spells.charge_share(ACTOR),SpellBook.spec("discharge").value("min_share")),"a fresh charge previews its least share")
	spells.tick(ACTOR,CHARGE_S)
	var share := spells.charge_share(ACTOR)
	spells.freeze(ACTOR,int(cast.cast.id))
	spells.tick(ACTOR,CHARGE_S)
	left = spells.release(ACTOR,int(cast.cast.id),from,Vector3.RIGHT,NEW_AIM)
	check(left.ok and is_equal_approx(share,float(left.release.share)),"the read-only share follows the kind and freezes at let-go")
	spells.clear()
	cast = spells.begin(ACTOR,"break_wave","",Vector3.ZERO,FAR_AIM)
	left = spells.release(ACTOR,int(cast.cast.id),from,Vector3.RIGHT,NEW_AIM)
	check(left.ok and left.release.aim==NEW_AIM and (left.release.target as Vector3).is_equal_approx(NEW_AIM),"Bruchwelle settles the release aim, not its begin target")
	spells.clear()

func _check_impacts() -> void:
	var queries := magic.queries()
	var from := hero.cast.hand_point()
	var line := LineLog.new(SpellBook.spec("discharge"))
	var bolt := BoltSpell.new(SpellBook.spec("element_bolt"))
	var wall := _solid(WALL_SIZE,WALL_AT,PhysicsLayers.STRUCTURES)
	await physics_frame
	var event := {"from":from,"heading":Vector3.RIGHT,"aim":FAR_AIM,"share":1.0,"element":"star"}
	line.release(magic,{"target":NEW_AIM},event)
	check(is_equal_approx(fx.end.x,WALL_FRONT_M),"the visible discharge stops at the first STRUCTURES wall")
	check(is_equal_approx((line.hit.line_to as Vector3).x,WALL_FRONT_M) and is_equal_approx(float(line.hit.falloff),line.spec.value("pierce_falloff")),
		"its piercing blow ends at the same wall and keeps its falloff")
	var point: Variant = line.impact(queries,from,FAR_AIM,Vector3.RIGHT,1.0,"star").point
	check(point is Vector3 and (point as Vector3).is_equal_approx(fx.end),"line preview equals the release's end, on the wall it meets")
	event.share = PART_SHARE
	line.release(magic,{},event)
	check(is_equal_approx(fx.end.x,line.spec.value("length_m")*PART_SHARE),"the discharge's length scales with its share before the wall")
	point = line.impact(queries,from,FAR_AIM,Vector3.RIGHT,PART_SHARE,"star").point
	check(point is Vector3 and (point as Vector3).is_equal_approx(Vector3(fx.end.x,fx.ground_y,fx.end.z)),"the partial charge's preview and release agree")
	wall.free()
	await physics_frame
	event.share = 1.0
	line.release(magic,{},event)
	check(is_equal_approx(from.distance_to(fx.end),line.spec.value("length_m")),"without a wall the line reaches its full length")
	point = line.impact(queries,from,FAR_AIM,Vector3.RIGHT,1.0,"star").point
	check(point is Vector3 and (point as Vector3).is_equal_approx(Vector3(fx.end.x,0.0,fx.end.z)),"the unobstructed preview and release agree too")
	# The bolt's real solid mask includes PIECES; STRUCTURES alone is not
	# in that mask. Real structure pieces wear both bits.
	wall = _solid(WALL_SIZE,WALL_AT,PhysicsLayers.STRUCTURES|PhysicsLayers.PIECES)
	await physics_frame
	var on_wall := bolt.impact(queries,from,Vector3(WALL_FRONT_M,0.5,0.0),Vector3.RIGHT,1.0,"star")
	point = on_wall.point
	check(point is Vector3 and is_equal_approx((point as Vector3).x,WALL_FRONT_M) and (point as Vector3).y>0.1 and (on_wall.normal as Vector3).is_equal_approx(Vector3.LEFT),
		"aimed at a wall the bolt predicts its impact on the wall, the ring on its face (user 2026-10-24: no jump to its foot)")
	var wall_basis := SpellAimPreview.box_basis(on_wall.normal)
	check(wall_basis.y.normalized().is_equal_approx(Vector3.LEFT) and is_zero_approx(wall_basis.x.normalized().y) and absf(wall_basis.determinant())>0.0,
		"on a wall its box's up axis is the wall's, its across axis level")
	# User 2026-10-25: the ring ran onto a ledge before the wall and onto the ground as stripes. The box
	# reaches less than a step each side of the face, so a step's face beside it stays bare.
	check(is_equal_approx(wall_basis.y.length(),SpellAimPreview.FACE_BAND_M*2.0) and SpellAimPreview.FACE_BAND_M<TerrainEdits.STEP_METRES,
		"the projection box reaches under a step each side of the face")
	# 0.25 m before the floor's edge (x = 20) the translucent ring's outer edge would reach 0.03 m past it: the
	# sectors that would are let go (user 2026-10-24: nothing stands over; Codex 2026-10-24).
	var near_edge := SpellAimPreview.held_sectors(scene.get_world_3d().direct_space_state,Vector3(FLOOR_SIZE.x*0.5-0.25,0.0,0.0),SpellAimPreview.face_axes(Vector3.UP))
	check(near_edge==0b0011111111111100,"near an edge the sectors whose rim would pass it are let go (%s)" % String.num_int64(near_edge,2))
	check(SpellAimPreview.held_sectors(scene.get_world_3d().direct_space_state,Vector3(0.0,0.0,2.0),SpellAimPreview.face_axes(Vector3.UP))==SpellAimPreview.ALL_HELD,
		"on open ground every sector is held")
	var line_wall := line.impact(queries,from,FAR_AIM,Vector3.RIGHT,1.0,"star")
	check(line_wall.point is Vector3 and is_equal_approx((line_wall.point as Vector3).x,WALL_FRONT_M) and (line_wall.normal as Vector3).is_equal_approx(Vector3.LEFT),
		"the discharge ending on a wall rings on its face too")
	point = bolt.impact(queries,from,FAR_AIM,Vector3.RIGHT,1.0,"star").point
	check(point is Vector3 and (point as Vector3).x>WALL_FRONT_M+1.0,"aimed past a wall its arc lifts over it (user 2026-10-24; %s)" % str(point))
	wall.free()
	await physics_frame
	var preview := bolt.impact(queries,from,NEW_AIM,Vector3.RIGHT,1.0,"star")
	point = preview.point
	var path: PackedVector3Array = preview.path
	check(point is Vector3 and (point as Vector3).distance_to(NEW_AIM)<0.01,"aimed at the ground it predicts that point (%s)" % str(point))
	check(path.size()>2 and path[0]==from and path[path.size()-1].distance_to(NEW_AIM)<0.01,"with its way there from the hand, a point a step")
	var straight := PackedVector3Array([Vector3.ZERO,Vector3(1.5,0.0,0.0),Vector3(3.0,0.0,0.0)])
	var dots := SpellArcPreview.dots(straight)
	check(dots.size()==8 and dots[0].is_equal_approx(Vector3(SpellArcPreview.DOT_START_M,0.0,0.0)) and dots[7].is_equal_approx(Vector3(2.5,0.0,0.0)),
		"its dots lie every 0.3 m of the way, 0.4 m past the hand to 0.3 m short of the end (%s)" % str(dots))
	point = bolt.impact(queries,from,FAR_AIM,Vector3.RIGHT,1.0,"earth").point
	check(point is Vector3 and is_equal_approx((point as Vector3).x,bolt.spec.value("range_m")) and is_zero_approx((point as Vector3).y),
		"aimed beyond its range it predicts the ground under its range along the aim")
	# It pierces: a creature on its way never ends it, and the preview lands where the live bolt does.
	var mob := FakeMob.new()
	scene.add_child(mob)
	mob.global_position = NEW_AIM.length()*Vector3.RIGHT
	mob.add_to_group(ActorContact.GROUP)
	mob.set_meta(ActorContact.RADIUS_META,MOB_RADIUS_M)
	var aim := Vector3(6.0,0.0,0.0)
	var predicted: Vector3 = queries.bolt_way(from,aim,Vector3.RIGHT,bolt.spec,"star").end
	var live := MobProjectile.made(BoltSpell.bolt_spec())
	scene.add_child(live)
	var pierced: Array = []
	live.pierced.connect(func(_which: MobProjectile, body: Node3D) -> void: pierced.append(body))
	live.fly(BoltSpell.launch_for(bolt.spec,hero,from,Vector3.RIGHT,aim,"star"))
	live.set_physics_process(false)
	while live.visible: live._physics_process(1.0/float(Engine.physics_ticks_per_second))
	check(pierced==[mob] and predicted.is_equal_approx(live.global_position) and predicted.distance_to(aim)<0.05,
		"the live bolt pierces the creature and breaks where the preview said (%s, %s)" % [str(predicted),str(live.global_position)])
	live.free()
	mob.free()

## The preview's impact is kept while what it was asked with stays (spells
## count run 2026-10-25: the bolt's way was traced again every frame with the
## pointer still), asked anew when it moves, changes element or grows old.
func _check_impact_cache() -> void:
	var cache := SpellImpactCache.new()
	var kind := SpellKinds.of(SpellBook.spec("element_bolt"))
	var queries := SpellQueries.new(scene.get_world_3d())
	var from := Vector3.UP*HAND_M
	var first := cache.impact(kind,queries,from,NEW_AIM,Vector3.RIGHT,1.0,"star",0.0)
	check(first.has("point") and is_same(cache.impact(kind,queries,from+Vector3(0.001,0.0,0.0),NEW_AIM,Vector3.RIGHT,1.0,"star",0.1),first),
		"a still pointer keeps its predicted impact (a hand a millimetre off is the same)")
	var moved := cache.impact(kind,queries,from,NEW_AIM+Vector3(0.05,0.0,0.0),Vector3.RIGHT,1.0,"star",0.1)
	check(not is_same(moved,first),"a moved aim asks again")
	check(not is_same(cache.impact(kind,queries,from,NEW_AIM+Vector3(0.05,0.0,0.0),Vector3.RIGHT,1.0,"frost",0.1),moved),"another element asks again")
	var kept := cache.impact(kind,queries,from,NEW_AIM,Vector3.RIGHT,1.0,"frost",0.15)
	check(not is_same(cache.impact(kind,queries,from,NEW_AIM,Vector3.RIGHT,1.0,"frost",0.15+SpellImpactCache.REFRESH_S),kept),
		"a kept impact is asked again once it is REFRESH_S old (the world may have changed under it)")
	kept = cache.impact(kind,queries,from,NEW_AIM,Vector3.RIGHT,0.5,"frost",0.4)
	cache.clear()
	check(not is_same(cache.impact(kind,queries,from,NEW_AIM,Vector3.RIGHT,0.5,"frost",0.4),kept),"cleared, it asks again")

func _check_turning() -> void:
	var player := TurningBody.new()
	player.add_child(player.visual)
	scene.add_child(player)
	var cast := PlayerCast.new(player,"")
	var frames := SpriteFrames.new()
	for state: String in [PlayerCast.SLAM,PlayerCast.CHARGE_RELEASE]:
		for direction: String in ["east","north"]:
			var clip := state+"_"+direction
			frames.add_animation(clip)
			for _frame: int in range(POSE_COUNT): frames.add_frame(clip,PlaceholderTexture2D.new())
	player.visual.sprite_frames = frames
	for phase: PlayerCast.Phase in [PlayerCast.Phase.ONCE,PlayerCast.Phase.RELEASE]:
		cast.active = true
		cast.phase = phase
		cast._state = PlayerCast.SLAM if phase==PlayerCast.Phase.ONCE else PlayerCast.CHARGE_RELEASE
		cast.direction = "east"
		cast._elapsed = 0.0
		cast._contact_at = CONTACT_S
		cast._release = func(_hand: String) -> void: pass
		player.visual.play(cast.clip())
		player.visual.set_frame_and_progress(POSE_INDEX,POSE_PROGRESS)
		cast.aim(Vector3.FORWARD)
		check(cast.direction=="north" and cast.heading==Vector3.FORWARD and player.visual.animation==cast.clip()
			and player.visual.frame==POSE_INDEX and is_equal_approx(player.visual.frame_progress,POSE_PROGRESS) and cast._elapsed==0.0,
			"a timed phase turns the current clip, preserving its pose and time (%s)" % phase)
		cast._release = Callable()
		cast.aim(Vector3.RIGHT)
		check(cast.direction=="north","the timed phase stops turning after contact (%s)" % phase)
		cast._contacting = true
		cast.aim(Vector3.RIGHT)
		cast._contacting = false
		check(cast.direction=="east","the contact callback may sample the final cursor (%s)" % phase)
	cast.finish()
	player.free()

func _check_cursor() -> void:
	var spells := app.session.world.spells
	spells.clear()
	tool.target_point = FAR_AIM
	tool.wheel.choose(ModeWheel.SPELLS,"break_wave")
	magic.press()
	check(not magic._running.is_empty(),"a non-held slam is tracked from its press")
	tool.target_point = NEW_AIM
	magic.tick(FRAME,ModeWheel.MAGIC)
	check(hero.cast.heading.is_equal_approx(NEW_AIM.normalized()),"the running slam follows a moved cursor")
	var log := ReleaseLog.new(SpellBook.spec("break_wave"))
	var cast: Dictionary = magic._running.cast
	magic._release("right",log,cast)
	check(log.left.get("aim")==NEW_AIM and (log.left.heading as Vector3).is_equal_approx(NEW_AIM.normalized()) and magic._running.is_empty(),
		"RiftToolMagic._release passes the current cursor and heading and stops tracking at contact")
	hero.cast.finish()
	spells.clear()
	tool.wheel.choose(ModeWheel.SPELLS,"discharge")
	magic.press()
	spells.tick(ACTOR,CHARGE_S)
	magic.let_go()
	tool.target_point = FAR_AIM
	var aims := hero.cast.aims
	magic.tick(FRAME,ModeWheel.MAGIC)
	check(hero.cast.aims>aims and hero.cast.heading==Vector3.RIGHT,"a charge keeps aiming after let-go until its callback")
	check(_shown() and is_equal_approx(fx._aim_preview.quad.global_position.x,SpellBook.spec("discharge").value("length_m")*spells.charge_share(ACTOR)),
		"the release lead-in still previews its frozen charge share")
	tool.wheel.choose(ModeWheel.SPELLS,"element_bolt")
	magic.tick(FRAME,ModeWheel.MAGIC)
	check(not _shown(),"choosing another spell hides the running cast's preview")
	tool.wheel.choose(ModeWheel.SPELLS,"discharge")
	magic.tick(FRAME,ModeWheel.MAGIC)
	log = ReleaseLog.new(SpellBook.spec("discharge"))
	cast = magic._held.cast
	magic._release("",log,cast)
	magic.tick(FRAME,ModeWheel.MAGIC)
	check(not _shown() and magic.aim_hidden and magic.aim_point==null,"contact hides the preview and the build crystal through the body's recovery")
	hero.cast.finish()
	magic.drop()
	check(magic._held.is_empty() and not hero.cast.active,"drop cancels the tracked charge")
	spells.clear()

func _shown() -> bool:
	return fx._aim_preview!=null and is_instance_valid(fx._aim_preview.quad) and fx._aim_preview.quad.visible

## Whether the dotted arc shows (SpellArcPreview).
func _arc_shown() -> bool:
	return fx._arc_preview!=null and is_instance_valid(fx._arc_preview.node) and fx._arc_preview.node.visible

func _check_preview() -> void:
	tool.target_point = FAR_AIM
	for id: String in ["element_bolt","discharge"]:
		tool.wheel.choose(ModeWheel.SPELLS,id)
		magic.tick(FRAME,ModeWheel.MAGIC)
		check(_shown(),"%s shows its impact in Magie" % id)
		var quad := fx._aim_preview.quad
		magic.tick(FRAME,ModeWheel.MAGIC)
		check(quad==fx._aim_preview.quad,"a caster reuses one preview quad")
		var material := quad.material_override as ShaderMaterial
		check(material.shader==SpellAimPreview.SHADER and float(material.get_shader_parameter("lit"))==float(LineSpellFx.RUNES)
			and float(material.get_shader_parameter("full"))==0.0 and material.next_pass==null,"the preview projects the charge runes, every segment lit, in one pass")
		# User 2026-10-24: projected onto the surface it meets (on the ground here), the build crystal over it.
		check(quad.mesh is BoxMesh and quad.global_basis.y.normalized().is_equal_approx(Vector3.UP) and is_equal_approx(quad.global_basis.x.length(),SpellAimPreview.QUAD_M),
			"its box stands on the ground, its up axis the ground's")
		var ghost := fx._aim_preview.ghost.material_override as ShaderMaterial
		check(ghost.shader==SpellAimPreview.GHOST_SHADER and ghost.render_priority<material.render_priority
			and int(ghost.get_shader_parameter("sectors_held"))==SpellAimPreview.ALL_HELD,
			"a translucent ring shows it through what covers it, drawn first, every sector held on open ground")
		check(magic.aim_point is Vector3 and (magic.aim_point as Vector3).is_equal_approx(quad.global_position)
			and not magic.aim_hidden,"the build crystal floats over the same point")
		# The bolt's way is a dotted arc (spells improvement plan, user 2026-10-21); the discharge has none.
		var points := fx._arc_preview._path.size() if id=="element_bolt" and _arc_shown() else 0
		check(_arc_shown()==(id=="element_bolt") and (id!="element_bolt" or (points>2 and fx._arc_preview._mesh.get_surface_count()==1
			and (fx._arc_preview._mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()==SpellArcPreview.dots(fx._arc_preview._path).size()*SpellArcPreview.CORNERS.size())),
			"%s %s" % [id,"shows its dotted arc, a quad a dot" if id=="element_bolt" else "shows no arc"])
		magic.tick(FRAME,ModeWheel.BUILD)
		check(not _shown() and not _arc_shown() and magic.aim_point==null and not magic.aim_hidden,"%s hides outside Magie, the crystal back at the hand" % id)
	for id: String in ["rift_shield","ember_breath","earth_thrust","break_wave"]:
		tool.wheel.choose(ModeWheel.SPELLS,id)
		magic.tick(FRAME,ModeWheel.MAGIC)
		check(not _shown(),"%s has no impact preview" % id)
	tool.wheel.choose(ModeWheel.SPELLS,"element_bolt")
	tool.target_column = null
	magic.tick(FRAME,ModeWheel.MAGIC)
	check(not _shown(),"no valid cursor hides the preview")
	tool.target_column = Vector2i.ZERO
	magic.tick(FRAME,ModeWheel.MAGIC)
	var look := RiftFx.style(magic.cast_element())
	var tone_material := fx._aim_preview.quad.material_override as ShaderMaterial
	check((tone_material.get_shader_parameter("mid") as Color).is_equal_approx(look.mid),"the preview carries the cast element's tones")
	magic.drop()
	check(not _shown() and not _arc_shown(),"drop clears the preview and its arc")
	magic.tick(FRAME,ModeWheel.MAGIC)
	fx.clear()
	check(not _shown(),"SpellFx.clear clears the preview")
	floor_body.free()
	await physics_frame
	# The preview keeps its impact while its inputs stay (SpellImpactCache); the scene changed under it.
	magic.impacts.clear()
	magic.tick(FRAME,ModeWheel.MAGIC)
	check(not _shown(),"no ground under the impact hides the preview")
	check(SpellKinds.of(SpellBook.spec("element_bolt")).impact(SpellQueries.new(null),Vector3.UP*HAND_M,FAR_AIM,Vector3.RIGHT,1.0,"star").point==null,
		"queries without a world give no preview point")
