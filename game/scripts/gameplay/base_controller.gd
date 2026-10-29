class_name BaseController
extends Node
## A4 base gameplay of the local host (alpha-plan §7.1): feeds the structure
## authority the player's matter memory, level and the game clock; E at a
## door, rift core or chest (the interact input's icon over the nearest one); a fallen
## player leaves a matter echo and respawns at their core (else a core they
## are trusted on, else the world spawn); expired echoes decay; the room
## the player stands in is recognised as a home (HP and rift regeneration,
## no rain, a short "Zuhause" note, roof and front walls cut away).
## A4.5 (user decisions 2026-09-28): E at a bed sleeps in the evening and at
## night (lie down, the screen fades in hard steps, the morning comes, get up
## "rested") and by day only makes it the respawn point; a fallen player wakes
## at their bed before their core. E at a rope ladder (bottom or top) hooks
## on: W/S or the stick climb at CLIMB_SPEED, the top climbs out onto the
## edge, the bottom steps off, jump or E lets go. Rooms get a comfort step
## from the variety of their decoration, which strengthens the home bonus.
## E at a chair sits down on it (user 2026-09-30): down, a held sit, and up
## again with E or movement; the body stands in front of the chair after it.

const INTERACT_RADIUS := 1.5
const CORE_RADIUS := 2.0
const PRUNE_SECONDS := 5.0
const TOAST_SECONDS := 2.4
## Respawn beside the core: this many columns in front of it (toward +z).
const RESPAWN_OFFSET := Vector2i(0,3)
const Typography = preload("res://scripts/presentation/duskroot_typography.gd")
## A4.5 bed and ladder.
const BED_RADIUS := 1.7
const EVENING := 1200
const BED_DEPTH_RADIUS := 0.9
const FADE_STEPS := 6
const FADE_STEP_SECONDS := 0.1
const CLIMB_SPEED := 1.0
## One rung sound per this much climbed (A8).
const RUNG_METRES := 0.35
## Hands reach the edge this far below the ladder top: the climb ends there.
const CLIMB_REACH := 0.85
## Ladder and bed facing per rotation (the world-axis diagonals on screen).
const FACINGS := ["south-east","south-west","north-west","north-east"]
## Where the body stands after getting up: this far in front of the chair.
const CHAIR_STAND_OFF := 0.6

var app: Node
var world: GeneratedWorld
## Nearest interactable: {kind, id, position} or {}.
var focus := {}
## The home room around the player ({} outside): see HousingRooms.room_at.
var room := {}
var at_home := false
var toast := ""
var toast_time := 0.0
var prompt: InteractPrompt
var _room_key := ""
var _prune := 0.0
var _respawn_at: Variant = null
## A bed respawn keeps its floor height (an upper floor is no terrain).
var _respawn_on_floor := false
## A4.5: the bed sequence {id, phase, timer, foot, rested} and the ladder
## climb {id, centre, bottom, top, edge, facing, phase, step, timer}.
var _bed := {}
var _ladder := {}
## The chair sit {id, phase, stand}.
var _chair := {}
var _fade: ColorRect
## Set right before a slept-through morning: the new day keeps the player at
## the bed (DuskrootSession.day_transition).
var woke_in_bed := false

func configure(owner_app: Node) -> void:
	app = owner_app
	world = app.world_root
	var builds := world.builds
	builds.charge = func(actor: String, costs: Dictionary) -> bool: return app.session.world.spend_matter(actor,costs)
	builds.credit = func(actor: String, gains: Dictionary) -> void: app.session.world.credit_matter(actor,gains)
	builds.amount_of = func(actor: String, id: String) -> int:
		var memory: MatterMemory = app.session.world.player_matter(actor)
		return memory.amount(id) if memory!=null else 0
	builds.level_of = func(actor: String) -> int:
		var record: Entity = app.session.world.player_entity(actor)
		return record.level if record!=null else 1
	builds.minutes = func() -> int: return app.session.world.total_minutes()
	# A4.5 furniture: learned special pieces, the builder's element.
	builds.knows_piece = func(actor: String, piece: String) -> bool:
		var memory: MatterMemory = app.session.world.player_matter(actor)
		return memory!=null and memory.has_piece(piece)
	builds.element_of = func(actor: String) -> String:
		var record: Entity = app.session.world.player_entity(actor)
		return record.primary_element if record!=null else "nature"
	# A4.5: dissolving plate steps costs rift energy like terrain steps.
	builds.energy = func(actor: String, steps: int) -> bool:
		var vitals: PlayerVitalsState = app.session.world.player_vitals(actor)
		if vitals==null: return false
		var cost := float(steps)*vitals.rift_energy_max/MaterialRegistry.DISSOLVE_STEPS_PER_POOL
		return cost<=0.0 or app.session.world.spend_rift_energy(actor,cost)
	prompt = InteractPrompt.new()
	prompt.name = "BasePrompt"
	prompt.visible = false
	world.add_child(prompt)
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.01,0.015,0.04,0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)

func _process(delta: float) -> void:
	if app==null or world==null or app.player==null: return
	toast_time = maxf(0.0,toast_time-delta)
	if toast_time<=0.0: toast = ""
	_wait_for_respawn_ground()
	if not app.started or app.menu_open or world.status!="READY":
		prompt.visible = false
		return
	if not _bed.is_empty(): _update_bed(delta)
	elif not _ladder.is_empty(): _update_ladder(delta)
	elif not _chair.is_empty(): _update_chair()
	_focus_nearest()
	_update_home(delta)
	_prune += delta
	if _prune>=PRUNE_SECONDS:
		_prune = 0.0
		var gone := world.builds.supply.prune_echoes()
		if not gone.is_empty(): world.structures_changed.emit({"removed_pieces":gone})

func say(text: String) -> void:
	toast = text
	toast_time = TOAST_SECONDS

# --- E: doors, cores, chests ---------------------------------------------------------

func _focus_nearest() -> void:
	var feet: Vector3 = app.player.global_position
	var home := TerrainEdits.column_at(feet.x,feet.z)
	var best := {}
	var best_distance := INF
	var seen := {}
	for dy in range(-4,5):
		for dx in range(-4,5):
			for value: Dictionary in world.structures.pieces_at(home+Vector2i(dx,dy)):
				if seen.has(value.id) or not value.kind in ["door","core","chest","bed","ladder","chair"]: continue
				seen[value.id] = true
				var ground := StructureLayer.centre_of(value)
				var centre := Vector3(ground.x,int(value.level)*TerrainEdits.STEP_METRES,ground.y)
				var entry := {"kind":value.kind,"id":value.id}
				if value.kind=="bed": centre = floor_centre(value)
				if value.kind=="ladder":
					# From the bottom, or from the edge at its top.
					var top := float(int(value.level)+int(value.data.rise))*TerrainEdits.STEP_METRES
					var exit := StructureLayer.exit_of(value)
					if absf(feet.y-top)<0.6:
						centre = Vector3((exit.column.x+0.5)*TerrainEdits.COLUMN_METRES,top,(exit.column.y+0.5)*TerrainEdits.COLUMN_METRES)
						entry["top"] = true
					elif absf(feet.y-centre.y)>0.6: continue
				var radius := CORE_RADIUS if value.kind=="core" else (BED_RADIUS if value.kind=="bed" else INTERACT_RADIUS)
				var distance := Vector2(centre.x-feet.x,centre.z-feet.z).length()
				if distance>radius or distance>=best_distance: continue
				best_distance = distance
				entry["position"] = centre
				best = entry
	focus = best
	prompt.visible = not focus.is_empty() and not _panel_open() and _bed.is_empty() and _ladder.is_empty() and _chair.is_empty()
	if prompt.visible:
		var lift: float = {"door":2.3,"core":2.2,"chest":0.75,"bed":0.9,"ladder":1.9,"chair":1.1}[focus.kind]
		prompt.global_position = (focus.position as Vector3)+Vector3.UP*lift

func _panel_open() -> bool:
	for panel: Variant in [app.get("core_panel"),app.get("chest_panel"),app.get("riftweave")]:
		if panel!=null and is_instance_valid(panel) and panel.is_open(): return true
	return false

## E pressed: acts on the focused door, core or chest. True when handled.
func interact() -> bool:
	# E again: get up from the bed, let go of the ladder.
	if not _bed.is_empty():
		_wake(false)
		return true
	if not _ladder.is_empty():
		_let_go()
		return true
	if not _chair.is_empty():
		_rise_from_chair()
		return true
	if focus.is_empty() or _panel_open(): return false
	# Doors, cores and chests are reached for (the interact gesture).
	if str(focus.kind) in ["door","core","chest"]: app.player.clips.play_gesture("interact")
	match str(focus.kind):
		"bed":
			_use_bed(str(focus.id))
		"ladder":
			_grab_ladder(str(focus.id),bool(focus.get("top",false)))
		"chair":
			_sit_on_chair(str(focus.id))
		"door":
			submit("door",{"id":focus.id})
		"core":
			if app.get("core_panel")!=null: app.core_panel.open(str(focus.id))
		"chest":
			if app.get("chest_panel")!=null: app.chest_panel.open(str(focus.id))
	return true

var _serial := 0
func _intent(op: String, fields: Dictionary) -> Dictionary:
	_serial += 1
	var intent := {"intent_id":"%s:base:%d:%d" % [app.player.actor_id,Time.get_ticks_msec(),_serial],"actor":app.player.actor_id,"op":op,"base_revision":world.builds.revision()}
	intent.merge(fields)
	return intent

## Submits a structure intent for the panels (core upgrade/trust, chest moves).
func submit(op: String, fields: Dictionary) -> Dictionary:
	var result := world.submit_structure(_intent(op,fields))
	var reason := RiftTool.reason_text(str(result.reason)) if not result.ok else ""
	if not reason.is_empty(): say(reason)
	return result

# --- Defeat and respawn -------------------------------------------------------------------

## A fallen player (called by the session instead of the old reset): the
## echo stays where they fell, they respawn at their core.
func defeated() -> void:
	var feet: Vector3 = app.player.global_position
	var share: Dictionary = app.session.world.defeat(app.player.actor_id)
	var echo := world.builds.supply.drop_echo(app.player.actor_id,feet,share)
	if not echo.is_empty(): world.structures_changed.emit({"placed":[echo.id]})
	# A4.5: the bed last slept in comes before the core.
	var bed := world.structures.bed_of(app.player.actor_id)
	_bed = {}
	_ladder = {}
	_chair = {}
	_fade.color.a = 0.0
	if not bed.is_empty():
		var foot := bed_foot(bed)+Vector3.UP*0.1
		app.player.reset_local_animation_state()
		app.player.velocity = Vector3.ZERO
		app.player.position = foot
		app.player.reset_physics_interpolation()
		app.player.safe_spawn = foot
		world.set_focus(foot)
		_respawn_at = foot
		_respawn_on_floor = true
		app.player.stillness.hold_physics(PlayerStillness.RESPAWN)
		say(DuskrootLocale.t("BASE_RESPAWN_ECHO") if not echo.is_empty() else DuskrootLocale.t("MSG_COLLAPSED"))
		return
	var core := world.builds.respawn_core(app.player.actor_id)
	if core.is_empty():
		app.reset_position()
	else:
		var column: Vector2i = (core.column as Vector2i)+RESPAWN_OFFSET
		var ground := float(world.authority.height(column))*TerrainEdits.STEP_METRES
		var spot := Vector3((column.x+0.5)*TerrainEdits.COLUMN_METRES,ground+0.1,(column.y+0.5)*TerrainEdits.COLUMN_METRES)
		app.player.reset_local_animation_state()
		app.player.velocity = Vector3.ZERO
		app.player.position = spot
		app.player.reset_physics_interpolation()
		app.player.safe_spawn = spot
		world.set_focus(spot)
		# Hold the body until the core's ground is resident and collides.
		_respawn_at = spot
		app.player.stillness.hold_physics(PlayerStillness.RESPAWN)
	say(DuskrootLocale.t("BASE_RESPAWN_ECHO") if not echo.is_empty() else DuskrootLocale.t("MSG_COLLAPSED"))

func _wait_for_respawn_ground() -> void:
	if _respawn_at==null: return
	var spot: Vector3 = _respawn_at
	var hit := world.terrain_ray(spot.x,spot.z,app.player.get_rid(),spot.y+MobFooting.HEADROOM)
	if hit.is_empty() or not world.has_ground(spot): return
	app.player.position = spot if _respawn_on_floor else (hit.position as Vector3)+Vector3.UP*0.1
	app.player.reset_physics_interpolation()
	_respawn_on_floor = false
	app.player.stillness.release_physics(PlayerStillness.RESPAWN)
	_respawn_at = null
	_sfx(&"sfx_ply_respawn")

# --- Home ----------------------------------------------------------------------------------

func _update_home(delta: float) -> void:
	var feet: Vector3 = app.player.global_position
	var column := TerrainEdits.column_at(feet.x,feet.z)
	# The floor under the feet: the terrain or a plate top (A4.5 floors).
	var floor := HousingRooms.floor_at(world.builds,feet)
	var key := "%s|%d|%d" % [column,floor,world.builds.revision()]
	if key!=_room_key:
		_room_key = key
		var inside := false
		if not room.is_empty() and int(room.floor)==floor and (room.cells as Array).has(column) and room.get("revision",-1)==world.builds.revision(): inside = true
		if not inside:
			room = HousingRooms.room_at(world.builds,column,floor)
			if not room.is_empty(): room["revision"] = world.builds.revision()
		var home := not room.is_empty()
		if home: room["comfort"] = comfort_of(world.builds,room)
		if home and not at_home: say(DuskrootLocale.t("BASE_HOME"))
		at_home = home
		if world.structure_view!=null: world.structure_view.cutaway.set_room(room)
	# The depth view looks out of gorges, craters and pits (A4.8); a home's
	# own cutaway shows its rooms. In water its surface is the floor (a lake
	# in a crater is seen whole, its banks hidden only where they rise).
	if world.structure_view!=null:
		var water := world.water_level_at(feet)
		var view_floor := floor if is_nan(water) else maxi(floor,floori(water/TerrainEdits.STEP_METRES))
		world.structure_view.depth_view.follow(column,view_floor,not room.is_empty(),feet,delta)
	if at_home: app.session.world.home_regen(app.player.actor_id,delta,int(room.get("comfort",0)))

## Comfort step of a room (user 2026-09-28): the number of different
## decoration kinds on its floor (table, chair, shelf, rug, plant, picture,
## light): 0-1 bare, 2-3 simple, 4-5 cosy, 6+ snug.
static func comfort_of(builds: StructureAuthority, room: Dictionary) -> int:
	var kinds := {}
	var seen := {}
	for cell: Vector2i in room.cells:
		for value: Dictionary in builds.layer.pieces_at(cell):
			if seen.has(value.id) or int(value.level)!=int(room.floor): continue
			seen[value.id] = true
			if StructureLayer.DECORATION.has(value.kind): kinds[StructureLayer.DECORATION[value.kind]] = true
	return clampi(kinds.size()>>1,0,3)

# --- A4.5 bed ------------------------------------------------------------------------

## The middle of a piece's columns at its floor level (a bed's 2 x 3, a
## chair's one) and where a bed's sleeper stands after getting up (the
## get_up clip ends 0.92 m toward the foot).
static func floor_centre(piece: Dictionary) -> Vector3:
	var sum := Vector2.ZERO
	var columns := StructureLayer.piece_footprint(piece)
	for column: Vector2i in columns: sum += (Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
	sum /= float(columns.size())
	return Vector3(sum.x,int(piece.level)*TerrainEdits.STEP_METRES,sum.y)

static func bed_foot(bed: Dictionary) -> Vector3:
	var dir: Vector2i = StructureLayer.DIRS[int(bed.rot)%4]
	return floor_centre(bed)+Vector3(dir.x,0,dir.y)*0.92

func _use_bed(id: String) -> void:
	var bed := world.structures.piece(id)
	if bed.is_empty(): return
	# Sleeping there also makes it the respawn point.
	var made := submit("bed",{"id":id})
	_sfx(&"sfx_bld_bed_use")
	if int(app.session.world.state.minute)<EVENING:
		if made.ok: say(DuskrootLocale.t("BASE_BED_SET"))
		return
	app.player.moves.begin(floor_centre(bed),FACINGS[int(bed.rot)%4])
	app.player.figure.set_depth_radius(BED_DEPTH_RADIUS)
	app.player.moves.play("lie_down")
	_bed = {"id":id,"phase":"lie","timer":0.0,"foot":bed_foot(bed)}

func _update_bed(delta: float) -> void:
	_bed.timer = float(_bed.timer)+delta
	var moving: bool = app.player_input.move().length()>0.3
	match str(_bed.phase):
		"lie":
			if moving: _wake(false)
			elif app.player.moves.clip_done():
				app.player.moves.play("sleep")
				_sfx(&"sfx_vox_yawn")
				_bed.phase = "asleep"
				_bed.timer = 0.0
		"asleep":
			if moving:
				_wake(false)
				return
			# In co-op the morning comes once every player lies in a bed.
			if not _all_asleep():
				if float(_bed.timer)>=1.0 and toast.is_empty(): say(DuskrootLocale.t("BASE_SLEEP_WAIT"))
				return
			if float(_bed.timer)>=0.6:
				_bed.phase = "dark"
				_bed.timer = 0.0
		"dark":
			if _step_fade(1.0):
				woke_in_bed = true
				app.session.world.next_day()
				app.session.world.rest(app.player.actor_id)
				_bed.phase = "light"
				_bed.timer = -0.4
		"light":
			if _step_fade(0.0): _wake(true)
		"wake":
			if app.player.moves.clip_done():
				app.player.moves.end(_bed.foot)
				if bool(_bed.get("rested",false)):
					say(DuskrootLocale.t("BASE_RESTED"))
					_sfx(&"sfx_ply_rested")
				_bed = {}

## Every player of the world lies in a bed (single player: only this machine's actor).
func _all_asleep() -> bool:
	for player_id: String in app.session.world.state.players:
		if player_id!=app.player.actor_id: return false
	return true

## The fade toward `goal` alpha in hard steps (no interpolation); true when reached.
func _step_fade(goal: float) -> bool:
	if float(_bed.timer)<FADE_STEP_SECONDS: return false
	_bed.timer = 0.0
	_fade.color.a = move_toward(_fade.color.a,goal,1.0/FADE_STEPS)
	return is_equal_approx(_fade.color.a,goal)

func _wake(rested: bool) -> void:
	if _bed.is_empty(): return
	_fade.color.a = 0.0
	app.player.moves.play("get_up")
	_bed.phase = "wake"
	_bed.rested = rested

# --- Chair ----------------------------------------------------------------------------

func _sit_on_chair(id: String) -> void:
	var chair := world.structures.piece(id)
	if chair.is_empty(): return
	var facing: String = FACINGS[int(chair.rot)%4]
	if not app.player.visual.sprite_frames.has_animation("sit_chair_down_"+facing): return
	var seat := floor_centre(chair)
	app.player.moves.begin(seat,facing)
	app.player.moves.play("sit_chair_down")
	_sfx(&"sfx_bld_chair_sit")
	var ahead := OctantFacing.screen_vector(facing)
	var forward: Vector3 = app.player.movement_vector(ahead,false).normalized()
	_chair = {"id":id,"phase":"down","stand":seat+forward*CHAIR_STAND_OFF}

func _update_chair() -> void:
	var moving: bool = app.player_input.move().length()>0.3
	match str(_chair.phase):
		"down":
			if app.player.moves.clip_done():
				app.player.moves.play("sit_chair")
				_chair.phase = "sit"
		"sit":
			if moving: _rise_from_chair()
		"up":
			if app.player.moves.clip_done():
				app.player.moves.end(_chair.stand)
				_chair = {}

func _rise_from_chair() -> void:
	if str(_chair.get("phase",""))=="up": return
	app.player.moves.play("sit_chair_up")
	_chair.phase = "up"
	_sfx(&"sfx_bld_chair_rise")

# --- A4.5 rope ladder ----------------------------------------------------------------

func _grab_ladder(id: String, from_top: bool) -> void:
	var ladder := world.structures.piece(id)
	if ladder.is_empty(): return
	var dir: Vector2i = StructureLayer.DIRS[int(ladder.rot)%4]
	var column: Vector2i = ladder.column
	var centre := Vector3((column.x+0.5)*TerrainEdits.COLUMN_METRES,0.0,(column.y+0.5)*TerrainEdits.COLUMN_METRES)+Vector3(dir.x,0,dir.y)*0.05
	var bottom := int(ladder.level)*TerrainEdits.STEP_METRES
	var top := (int(ladder.level)+int(ladder.data.rise))*TerrainEdits.STEP_METRES
	var exit := StructureLayer.exit_of(ladder)
	_ladder = {"id":id,"centre":centre,"bottom":bottom,"top":top,"facing":FACINGS[int(ladder.rot)%4],"phase":"climb","step":-1,"timer":0.0,
		"edge":Vector3((exit.column.x+0.5)*TerrainEdits.COLUMN_METRES,top,(exit.column.y+0.5)*TerrainEdits.COLUMN_METRES)}
	var height := top-CLIMB_REACH if from_top else bottom+0.05
	app.player.moves.begin(Vector3(centre.x,height,centre.z),str(_ladder.facing))
	app.player.moves.play("climb",0.0)

func _update_ladder(delta: float) -> void:
	if world.structures.piece(str(_ladder.id)).is_empty() or app.player_input.jump_just_pressed():
		_let_go()
		return
	var player: Node3D = app.player
	var centre: Vector3 = _ladder.centre
	var top: float = _ladder.top
	var bottom: float = _ladder.bottom
	if _ladder.phase=="exit":
		# Four held poses carry the body over the edge (hard steps).
		_ladder.timer = float(_ladder.timer)+delta
		var step := mini(int(float(_ladder.timer)/0.2),3)
		if step!=int(_ladder.step):
			_ladder.step = step
			var edge: Vector3 = _ladder.edge
			var spots: Array[Vector3] = [Vector3(centre.x,top-0.55,centre.z),Vector3(centre.x,top-0.3,centre.z),
				Vector3((centre.x+edge.x)*0.5,top-0.05,(centre.z+edge.z)*0.5),edge]
			player.position = spots[step]
			player.reset_physics_interpolation()
		if float(_ladder.timer)>=0.8:
			app.player.moves.end((_ladder.edge as Vector3)+Vector3.UP*0.05)
			_ladder = {}
		return
	var axis: float = -app.player_input.move().y
	var y := player.position.y+axis*CLIMB_SPEED*delta
	if axis>0.2 and y>=top-CLIMB_REACH:
		_ladder.phase = "exit"
		_ladder.timer = 0.0
		app.player.moves.play("climb_exit")
		return
	if axis<-0.2 and y<=bottom:
		app.player.moves.end(Vector3(centre.x,bottom+0.05,centre.z))
		_ladder = {}
		return
	var climbed := clampf(y,bottom,top-CLIMB_REACH)
	_ladder.travel = float(_ladder.get("travel",0.0))+absf(climbed-player.position.y)
	if float(_ladder.travel)>=RUNG_METRES:
		_ladder.travel = 0.0
		if app.audio!=null: app.audio.play(&"sfx_step_ladder",player.global_position)
	player.position.y = climbed
	# Climbed each frame, drawn as placed (PhysicsRate).
	player.reset_physics_interpolation()
	# Up plays the loop forward, down backwards; holding still keeps the pose.
	if absf(axis)>0.2: app.player.moves.play("climb",1.0,axis<0.0)
	else: app.player.moves.play("climb",0.0)

func _sfx(id: StringName) -> void:
	if app.audio!=null: app.audio.play(id)

func _let_go() -> void:
	if _ladder.is_empty(): return
	app.player.moves.end(app.player.position)
	_ladder = {}

