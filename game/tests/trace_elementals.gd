extends RefCounted
## The Elementals' cases of the golden trace (tests/trace_creatures.gd;
## Documentation/plan/creature-architecture.md 10.2.8): the earth and the
## flame warden on a small physical world (a floor and the test stage's
## pillars round its home), spawned as CaveResidents spawns a warden, led by a
## player stub through every state: at rest, woken, a stretch of its own
## choices with the player in every distance band, then each attack once more
## in each phase (the blow with its free fist: flight, strike, sticking, a hit
## on it, pull, return, catch; slam; rush; throw; its element's two), a
## flinch, its shell hit (earth), the second phase, the player leaving (home,
## fall apart, whole again), woken again, slain, its heap, and a slain one
## restored from its data. Blows are recorded (TraceImpacts answers whether
## the player stood in reach); its cues, states, blows and drops are logged
## as they happen.
##
## A tick records its mind, its body and what it shows: each sprite (clip,
## frame, place, drawn rectangle and the frame's strip and region), every pass
## by its shader with its effective values (a pass string equal to the tick
## before is logged as "same"), its sun twin, its chest light; each hand's
## piece; every effect actor under the world (columns, splinters, embers,
## puddles, the ground fire). Each case fails the run unless what it is for
## happened (MISSING in the log).

const FloorLayer := PhysicsLayers.GROUND
const GroundTrace := preload("res://tests/trace_ground_effects.gd")
const CASES: Array[String] = ["elemental_earth","elemental_flame"]
const SECONDS_LIMIT := 150.0
## The player's distance from the warden by band (m): its near, middle and far
## attacks (ElementalFight.NEAR_M / FAR_M), outside its chamber, and woken.
const NEAR_M := 2.0
const MID_M := 4.0
const FAR_M := 6.4
const OUTSIDE_M := 12.0
const WAKE_M := 3.5
## The stretch of its own choices: how long, each band how long, and how fast
## the player walks round it (rad/s).
const OWN_CHOICES_S := 16.0
const BAND_S := 4.0
const ORBIT_RATE := 0.35
const AT_REST_S := 1.0
const DEAD_S := 1.5
const RESTORED_TICKS := 30
## The player's blows: a flinch, the stuck fist, the shell.
const HIT_DAMAGE := 6.0
const KILL := 1.0e6
## The distance band each attack is drawn out at.
const BAND_OF := {"blow":MID_M,"slam":NEAR_M,"rush":MID_M,"throw":FAR_M,"columns":FAR_M,"shell":NEAR_M,"ember_rain":FAR_M,"trail":NEAR_M}
const WARDEN_ID := "trace@warden_%s"
const SAVED_AT := Vector3(30.0,0.0,0.0)
## The values a pass is logged by (where its shader declares them).
const PASS_KEYS: Array[String] = ["crack_colour","crack_glow","crack_white","element_tint","depth_radius","ground_depth","depth_bias","column_scan","texel_world",
	"texel_size","halo_radius","halo_strength","halo_steps","fire_count","fire_heats","fire_glow","fire_fringe","fire_alive","frame_reader"]
const CARD_KEYS: Array[StringName] = [&"stage",&"cooling",&"wall",&"seg_a",&"seg_b",&"arc_a",&"arc_b",&"seed",&"reach",&"burst",&"layer",&"card_rect"]
const RUNTIME_ROOT := "res://assets/runtime/creatures/"

## The name every Elemental's blow carries (ElementalActor.strike).
const BLOW_PREFIX := "elemental_"
## The tail is processed after every look, the hands and the light budget
## (EffectLights.PRIORITY) of a frame: the lines are taken there.
const TAIL_PRIORITY := 2000

## Stands in for the app a warden is spawned by.
class TraceApp extends Node:
	var player: CharacterBody3D
	var world_root: Node3D

## Processed last in a frame; the trace takes its lines when it was.
class TraceTail extends Node:
	signal processed
	func _process(_delta: float) -> void:
		processed.emit()

var tree: SceneTree
var log: Array[String]
var foe: CharacterBody3D
var failed := false
var _app: TraceApp
var _tail: TraceTail
var _floor: StaticBody3D
var _last := {}
var _seen := {}
var _step_logged := ""

func _init(on_tree: SceneTree, into: Array[String], player: CharacterBody3D) -> void:
	tree = on_tree
	log = into
	foe = player

func run(kind: String) -> void:
	log.append("scenario %s" % kind)
	var element := kind.trim_prefix("elemental_")
	_seen = {}
	_last = {}
	_world()
	var actor := ElementalActor.spawn(_app,element,Vector3.ZERO,"south","medium",WARDEN_ID % element)
	if actor==null:
		log.append("MISSING spawn")
		push_error("TRACE_CREATURES: no %s to trace" % kind)
		failed = true
		_clear()
		return
	_wire(actor)
	var queue: Array[String] = []
	var step := "rest"
	var step_from := 0
	var shell_hit := false
	var fist_hit := false
	var flinched := false
	var saved: ElementalActor = null
	var saved_ticks := 0
	var ticks := int(SECONDS_LIMIT*Engine.physics_ticks_per_second)
	for tick in range(ticks):
		var seconds := float(tick)/float(Engine.physics_ticks_per_second)
		var since := float(tick-step_from)/float(Engine.physics_ticks_per_second)
		var alive := is_instance_valid(actor)
		# The player: where the step wants it, round the warden's home.
		match step:
			"rest": _place(actor,OUTSIDE_M,0.0)
			"wake","rewake": _place(actor,WAKE_M,seconds*ORBIT_RATE)
			"own": _place(actor,[NEAR_M,MID_M,FAR_M][int(since/BAND_S)%3],seconds*ORBIT_RATE)
			"leave": _place(actor,OUTSIDE_M,0.0)
		# The player's blows where they are due.
		if alive and actor.state!="dead":
			var arts := actor.fight.arts
			if not flinched and step=="own" and since>=BAND_S and actor.state in ElementalActor.FLINCH_STATES and float(actor.get("_flinch_wait"))<=0.0:
				flinched = true
				log.append("flinch hit %s" % str(actor.take_hit(HIT_DAMAGE,foe.global_position,"",0.0,foe)))
			if not shell_hit and arts is ElementalArtsEarth and actor.state=="shell" and (arts as ElementalArtsEarth).shelled(actor.plain(),actor.pose):
				shell_hit = true
				_seen["shell_hit"] = true
				log.append("shell hit %s" % str(actor.take_hit(HIT_DAMAGE,foe.global_position,"",0.0,foe)))
			if not fist_hit:
				for fist: ElementalFist in actor.hands.fists:
					if fist.hand.exposed():
						fist_hit = true
						var dealt := fist.take_hit(HIT_DAMAGE,foe.global_position,"",0.0,foe)
						if dealt>0.0: _seen["fist_struck_by_player"] = true
						log.append("fist hit %s %s" % [fist.hand.side,str(dealt)])
						break
		# The steps.
		match step:
			"rest":
				if since>=AT_REST_S: step = "wake"
			"wake":
				if alive and actor.state=="ready": step = "own"
			"own":
				if since>=OWN_CHOICES_S:
					step = "attacks"
					queue = _attacks(actor)
			"attacks","attacks_p2":
				if queue.is_empty() and _ready(actor):
					if step=="attacks":
						log.append("phase hit %s" % str(actor.take_hit(actor.entity.health-actor.entity.health_max*ElementalActor.PHASE_TWO_SHARE+1.0,foe.global_position,"",0.0,foe)))
						step = "phase"
					else: step = "leave"
				elif not queue.is_empty() and _ready(actor) and _faces(actor):
					var attack: String = queue.pop_front()
					_place_ahead(actor,float(BAND_OF[attack]))
					log.append("force %s" % attack)
					actor.set_state(attack)
			"phase":
				if actor.phase==2 and actor.state=="ready":
					step = "attacks_p2"
					queue = _attacks(actor)
			"leave":
				if actor.state=="rest" and _seen.has("fall_apart"):
					if is_equal_approx(actor.entity.health,actor.entity.health_max) and actor.phase==1: _seen["healed"] = true
					step = "rewake"
			"rewake":
				if actor.state=="ready":
					log.append("death hit %s" % str(actor.take_hit(KILL,foe.global_position,"",0.0,foe)))
					step = "dead"
			"dead":
				if actor.state=="dead" and since>=DEAD_S:
					saved = ElementalActor.spawn(_app,element,SAVED_AT,"south","medium",WARDEN_ID % element+"_saved")
					if saved!=null:
						saved.restore(actor.as_data())
						log.append("restored %s" % saved.state)
					step = "restored"
			"restored":
				saved_ticks += 1
				if saved_ticks>RESTORED_TICKS: break
		if step!=_step_logged:
			_step_logged = step
			step_from = tick
			log.append("step %s" % step)
		await tree.physics_frame
		await _tail.processed
		log.append("etick %d foe=%s" % [tick,str(foe.global_position)])
		if is_instance_valid(actor): _actor_lines(actor,"warden")
		if saved!=null and is_instance_valid(saved):
			_actor_lines(saved,"saved")
			if saved.state=="dead": _seen["restored"] = true
		_effect_lines()
		log.append("lights %d" % EffectLights.shown())
	if step!="restored": log.append("STUCK %s" % step)
	var wanted: Array[String] = ["rest","assemble","ready","turn","glide","glide_stop","blow","fist_fly","fist_hit","fist_pull","hand_return","catch",
		"fist_struck_by_player","slam","rush","throw","splinter","hit","phase_change","p2","fall_apart","healed","death","dead","restored"]
	wanted.append_array(["columns","column","shell","shell_hit"] if element=="earth" else ["ember_rain","ember","puddle","trail","ground_fire"])
	for name: String in wanted:
		if _seen.has(name): continue
		log.append("MISSING %s" % name)
		push_error("TRACE_CREATURES: %s never showed %s" % [kind,name])
		failed = true
	_clear()
	await tree.process_frame
	await tree.process_frame
	log.append("left after %s: %d under the root" % [kind,tree.root.get_child_count()])

## Attacks drawn out once more in this phase: the shared four and its element's two.
func _attacks(actor: ElementalActor) -> Array[String]:
	var queue: Array[String] = ["blow","slam","rush","throw"]
	queue.append_array([actor.fight.arts.near(),actor.fight.arts.far()])
	return queue

## It would choose an attack now (ElementalActor._tick_ready, ElementalFight.choose).
func _ready(actor: ElementalActor) -> bool:
	return actor.state=="ready" and actor.fight.pause_left<=0.0 and actor.hands.home() and actor.hands.waiting()==null and not bool(actor.get("_phase_due"))

func _faces(actor: ElementalActor) -> bool:
	var to := foe.global_position-actor.global_position
	to.y = 0.0
	return OctantFacing.from_world(to,actor.facing)==actor.facing

func _place(actor: ElementalActor, distance: float, angle: float) -> void:
	if not is_instance_valid(actor): return
	foe.global_position = actor.home+Vector3(sin(angle),0.0,cos(angle))*distance

## The player straight ahead of it at `distance` (the attack's band).
func _place_ahead(actor: ElementalActor, distance: float) -> void:
	foe.global_position = Vector3(actor.global_position.x,actor.home.y,actor.global_position.z)+actor.ahead()*distance

## The floor, the stage's pillars round the warden's home and the app it is spawned by.
func _world() -> void:
	_app = TraceApp.new()
	_app.name = "TraceApp"
	_app.player = foe
	_app.world_root = Node3D.new()
	_app.world_root.name = "TraceWorldRoot"
	tree.root.add_child(_app)
	tree.root.add_child(_app.world_root)
	_tail = TraceTail.new()
	_tail.name = "TraceTail"
	_tail.process_priority = TAIL_PRIORITY
	tree.root.add_child(_tail)
	_floor = StaticBody3D.new()
	_floor.name = "TraceFloor"
	_floor.collision_layer = FloorLayer
	_floor.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(160.0,2.0,160.0)
	shape.shape = box
	shape.position.y = -1.0
	_floor.add_child(shape)
	_app.world_root.add_child(_floor)
	for index in range(ElementalStage.PILLARS):
		var around := (CardinalFacing.screen_to_world(Vector2(0.0,1.0))*ElementalStage.PILLAR_RING_M).rotated(Vector3.UP,TAU*(float(index)+0.5)/float(ElementalStage.PILLARS))
		_app.world_root.add_child(ElementalStage._pillar(Vector3(around.x,0.0,around.z)))

## Everything the case made goes at the frame's end (its lines are taken
## while the tail is processed, which cannot be freed then).
func _clear() -> void:
	if is_instance_valid(_app):
		_app.world_root.queue_free()
		_app.queue_free()
	if is_instance_valid(_tail): _tail.queue_free()

func _wire(actor: ElementalActor) -> void:
	actor.state_changed.connect(func(state: String) -> void:
		_seen[state] = true
		log.append("state %s" % state))
	actor.cue.connect(func(id: String, at: Vector3) -> void: log.append("cue %s %s" % [id,str(at)]))
	actor.struck.connect(func(blow: Dictionary, report: Dictionary) -> void:
		log.append("struck %s player=%s hit=%d" % [str(blow.get("attack","")),str(report.get("player",false)),(report.get("hit",[]) as Array).size()]))
	actor.defeated.connect(func(_by: ElementalActor, drops: Dictionary) -> void: log.append("defeated %s" % str(drops)))

# --- what is logged ----------------------------------------------------------------

## Its whirl's way since its last footfall: the actor's own before the split
## of 2026-10-24, its ElementalWay's after (one trace for both commits).
static func _whirl(actor: ElementalActor) -> Variant:
	var way: Variant = actor.get("way")
	return way.get("whirl_way") if way is Object else actor.get("_whirl_way")

func _actor_lines(actor: ElementalActor, label: String) -> void:
	var plain := actor.plain()
	if plain=="glide_stop": _seen["glide_stop"] = true
	if actor.clip.begins_with(ElementalActor.PHASE_TWO): _seen["p2"] = true
	if plain.begins_with("blow_catch"): _seen["catch"] = true
	for hand: ElementalHand in actor.hands.list:
		for clip: String in ["fist_fly","fist_hit","fist_pull","hand_return"]:
			if hand.clip.begins_with(clip): _seen[clip] = true
	log.append("%s %s p=%s v=%s state=%s t=%s phase=%d clip=%s pose=%d pms=%s done=%s due=%s flinch=%s leaving=%s stop=%s turn=%d whirl=%s facing=%s hp=%s mask=%d air=%d lift=%s home=%s clock=%s fight=%s hands=%s" % [
		label,actor.entity.entity_id,str(actor.global_position),str(actor.velocity),actor.state,str(actor.state_time),actor.phase,actor.clip,actor.pose,str(actor.get("_pose_ms")),
		str(actor.get("_done")),str(actor.get("_phase_due")),str(actor.get("_flinch_wait")),str(actor.get("_leaving")),str(actor.get("_stop_wanted")),int(actor.get("_turn_way")),
		str(_whirl(actor)),actor.facing,str(actor.entity.health),actor.collision_mask,actor.contact.air,str(actor.contact.lift()),str(actor.home),str(actor.fight.clock),
		str(actor.fight.as_data()),str(actor.hands.as_data())])
	var figure: Node3D = actor.get("look")
	log.append("%s look at=%s light=[%s]" % [label,str(figure.position),_light_line(figure.get("light"))])
	for part: String in ["visual","fx_visual"]: log.append("%s %s %s" % [label,part,_sprite_line(figure.get(part))])
	var pieces: Array = actor.hands.get("_pieces")
	for index in range(pieces.size()):
		log.append("%s %s" % [label,_piece_line(pieces[index],"hand_"+str(index))])

## The effect actors under the world in tree order. A ground effect is read
## by its label (GroundTrace: the old classes or the specs) and the fields
## both have; what package 6b added follows on "+ " lines (the group's
## state, a puddle's rule).
func _effect_lines() -> void:
	if not is_instance_valid(_app): return
	for child: Node in _app.world_root.get_children():
		if child.is_queued_for_deletion(): continue
		var label := GroundTrace.label_of(child)
		if not label.is_empty():
			_seen[label] = true
			_ground_lines(child as Node3D,label)
		elif child is MobProjectile:
			# A thrown splinter: a mob's projectile of its spec (package 6, step B).
			var thing := child as MobProjectile
			if thing.spec!=null and thing.spec.id==ElementalFight.SPLINTER_SPEC: _seen["splinter"] = true
			log.append("flung %s at=%s v=%s heading=%s flown=%s height=%s picture=%s age=%s hits=%d dmg=%s status=%s el=%s physics=%s light=[%s] visual=[%s]" % [
				thing.spec.id if thing.spec!=null else "-",str(thing.global_position),str(thing.velocity),str(thing.heading),str(thing.flown),str(thing.height),str(thing.picture),
				str(thing.age),thing.hits,str(thing.damage),str(thing.effects),thing.element,str(thing.is_physics_processing()),_light_line(thing.light),_sprite_line(thing.visual)])

func _ground_lines(effect: Node3D, label: String) -> void:
	var group := GroundTrace.group_of(effect)
	var card := GroundTrace.part_of(effect,"card") as ElementalFireCard
	match label:
		"column":
			var volley: Array = group.get("volley",[])
			log.append("column at=%s pose=%d pms=%s volley=%d %s" % [str(effect.global_position),int(effect.get("pose")),str(effect.get("pose_ms")),volley.size(),
				_piece_line(GroundTrace.part_of(effect,"piece") as Node3D,"piece")])
			log.append("+ volley [%s]" % GroundTrace.ids_of(volley,foe))
		"ember":
			log.append("ember at=%s pose=%d pms=%s %s" % [str(effect.global_position),int(effect.get("pose")),str(effect.get("pose_ms")),_card_line(card)])
		"puddle":
			log.append("puddle at=%s age=%s seconds=%s %s" % [str(effect.global_position),str(effect.get("age")),str(effect.get("seconds")),_card_line(card)])
			log.append("+ rule radius=%s share=%s refresh=%s" % [str(effect.get("radius")),str(effect.get("strength")),str(effect.get("refresh_in"))])
		"ground_fire":
			log.append("ground_fire at=%s age=%s lit=%s %s" % [str(effect.global_position),str(effect.get("age")),str(effect.get("lit")),_card_line(card)])
			log.append("+ ring until=%s laid=%s last=%s arc=%s seed=%s" % [str(group.get("until")),str(group.get("laid")),str(group.get("last")),str(group.get("arc")),
				str(group.get("seed"))])
		_:
			log.append("+ "+GroundTrace.slag_line(effect))

func _piece_line(piece: Node3D, label: String) -> String:
	if piece==null or not is_instance_valid(piece): return label+" none"
	return "%s at=%s light=[%s] visual=[%s] fx=[%s]" % [label,str(piece.global_position),_light_line(piece.get("light")),_sprite_line(piece.get("visual")),_sprite_line(piece.get("fx_visual"))]

func _light_line(light: OmniLight3D) -> String:
	if light==null or not is_instance_valid(light): return "-"
	return "%s %s %s %s %s att=%s shadow=%s" % [str(light.visible),str(light.light_energy),str(light.omni_range),str(light.global_position),str(light.light_color),
		str(light.omni_attenuation),str(light.shadow_enabled)]

func _card_line(card: ElementalFireCard) -> String:
	if card==null or not is_instance_valid(card): return "card none"
	var values := PackedStringArray()
	for key: StringName in CARD_KEYS: values.append("%s=%s" % [key,str(card.heart.get_shader_parameter(key))])
	return "card at=%s visible=%s light=[%s] %s" % [str(card.global_position),str(card.is_visible_in_tree()),_light_line(card.light)," ".join(values)]

## A sprite: what it plays and where it is drawn, the frame shown, its passes
## ("same" when equal to its tick before) and its sun twin.
func _sprite_line(sprite: AnimatedSprite3D) -> String:
	# A piece of an effect alone has no part sprite (once a hidden one): it shows nothing.
	if sprite==null or not is_instance_valid(sprite): return "hidden"
	# A hidden sprite shows nothing (its values are logged once it shows again).
	if not sprite.is_visible_in_tree(): return "hidden"
	var shown := FrameReader.shown_by(sprite)
	# Nor does an empty pose (an atlas-less cell or none): what it plays only.
	if _frame_id(shown)=="empty": return "anim=%s frame=%d visible=true shown=empty" % [sprite.animation,sprite.frame]
	var line := "anim=%s frame=%d visible=%s at=%s rect=%s offset=%s px=%s scale=%s billboard=%d filter=%d shaded=%s alpha_cut=%d cast=%d shown=%s" % [sprite.animation,sprite.frame,
		str(sprite.is_visible_in_tree()),str(sprite.global_position),str(sprite.get_item_rect()),str(sprite.offset),str(sprite.pixel_size),str(sprite.scale),sprite.billboard,
		sprite.texture_filter,str(sprite.shaded),sprite.alpha_cut,sprite.cast_shadow,_frame_id(shown)]
	var passes := PackedStringArray()
	var material := sprite.material_override as ShaderMaterial
	while material!=null:
		var values := PackedStringArray([material.shader.resource_path.get_file()])
		for key: String in PASS_KEYS:
			if FrameReader.takes(material.shader,key): values.append("%s=%s" % [key,str(_effective(material,key))])
			# A shader without the texel reader samples its frame as the reader does when off.
			elif key==FrameReader.READER_UNIFORM: values.append("%s=false" % key)
		values.append("frame=%s" % _handed_id(material))
		passes.append(" ".join(values))
		material = material.next_pass as ShaderMaterial
	var text := " | ".join(passes)
	var key := sprite.get_instance_id()
	var same: bool = _last.get(key,"")==text
	_last[key] = text
	return "%s look=[%s] twin=[%s]" % [line,"same" if same else text,_twin_line(sprite)]

func _twin_line(sprite: AnimatedSprite3D) -> String:
	for sibling: Node in sprite.get_parent().get_children():
		var twin := sibling as SpriteSunShadow
		if twin==null or twin.source!=sprite: continue
		var material := twin.material_override as ShaderMaterial
		# What it casts: its own frame, or what its reader hands its pass.
		var casts := _handed_id(material) if material!=null else _frame_id(FrameReader.shown_by(twin))
		return "anim=%s frame=%d visible=%s xf=%s rect=%s cast=%d casts=%s" % [twin.animation,twin.frame,str(twin.visible),str(twin.global_transform),str(twin.get_item_rect()),
			twin.cast_shadow,"-" if _frame_id(FrameReader.shown_by(twin))=="empty" else casts]
	return "-"

## A frame by what it shows: a strip's cell (its strip, region and margin;
## a cropped AtlasTexture before package 7b, a SheetFrame on the strip since,
## written alike), a frame of its own (its path) or nothing.
static func _frame_id(texture: Variant) -> String:
	if texture==null or not texture is Texture2D: return "empty"
	var atlas := texture as AtlasTexture
	if atlas!=null:
		if atlas.atlas==null: return "empty"
		return "%s%s%s" % [atlas.atlas.resource_path.trim_prefix(RUNTIME_ROOT),str(atlas.region),str(atlas.margin)]
	var sheet := texture as SheetFrame
	if sheet!=null: return _cell_id(sheet.page,Rect2(sheet.region),Vector2(sheet.at),Vector2(sheet.canvas))
	return (texture as Texture2D).resource_path.trim_prefix(RUNTIME_ROOT)

## A strip's cell as a cropped AtlasTexture wrote it: its strip, region and margin.
static func _cell_id(page: Texture2D, region: Rect2, at: Vector2, canvas: Vector2) -> String:
	return "%s%s%s" % [page.resource_path.trim_prefix(RUNTIME_ROOT),str(region),str(Rect2(at,canvas-region.size))]

## The frame a pass was handed: the sampler's (its frame), or through the
## reader the cell its uniforms name on its page, written as _frame_id does.
static func _handed_id(material: ShaderMaterial) -> String:
	var texture: Variant = material.get_shader_parameter("frame_texture")
	if material.get_shader_parameter("frame_reader")!=true or not texture is Texture2D: return _frame_id(texture)
	var cell: Vector4i = material.get_shader_parameter("frame_cell")
	var origin: Vector2i = material.get_shader_parameter("frame_page_origin")
	var at := Vector2(cell.x,cell.y)
	return _cell_id(texture,Rect2(Vector2(origin)+at,Vector2(cell.z,cell.w)),at,material.get_shader_parameter("frame_canvas"))

## Its value, or the default its shader's own code gives it (as written there).
static func _effective(material: ShaderMaterial, key: String) -> Variant:
	var value: Variant = material.get_shader_parameter(key)
	if value!=null: return value
	var code := material.shader.code
	var found := RegEx.create_from_string("uniform\\s+\\w+\\s+"+key+"\\s*(?::[^=;]*)?=\\s*([^;]+);").search(code)
	if found==null:
		# Declared in an include the shader pulls in.
		for include: RegExMatch in RegEx.create_from_string("#include \"([^\"]+)\"").search_all(code):
			var included := FileAccess.get_file_as_string(include.get_string(1))
			found = RegEx.create_from_string("uniform\\s+\\w+\\s+"+key+"\\s*(?::[^=;]*)?=\\s*([^;]+);").search(included)
			if found!=null: break
	return found.get_string(1).strip_edges() if found!=null else null
