class_name BaseController
extends Node
## A4 base gameplay of the local host (alpha-plan §7.1): feeds the structure
## authority the player's matter memory, level and the game clock; E at a
## door, rift core or chest (an "[E]" prompt over the nearest one); a fallen
## player leaves a matter echo and respawns at their core (else a core they
## are trusted on, else the world spawn); expired echoes decay; the room
## the player stands in is recognised as a home (HP and rift regeneration,
## no rain, a short "Zuhause" note, roof and front walls cut away).

const INTERACT_RADIUS := 1.5
const CORE_RADIUS := 2.0
const PRUNE_SECONDS := 5.0
const TOAST_SECONDS := 2.4
## Respawn beside the core: this many columns in front of it (toward +z).
const RESPAWN_OFFSET := Vector2i(0,3)
const Typography = preload("res://scripts/presentation/duskroot_typography.gd")

var app: Node
var world: GeneratedWorld
## Nearest interactable: {kind, id, position} or {}.
var focus := {}
## The home room around the player ({} outside): see HousingRooms.room_at.
var room := {}
var at_home := false
var toast := ""
var toast_time := 0.0
var prompt: Label3D
var _room_key := ""
var _prune := 0.0
var _respawn_at: Variant = null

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
	# A4.5: dissolving plate steps costs rift energy like terrain steps.
	builds.energy = func(actor: String, steps: int) -> bool:
		var vitals: PlayerVitalsState = app.session.world.player_vitals(actor)
		if vitals==null: return false
		var cost := float(steps)*vitals.rift_energy_max/MaterialRegistry.DISSOLVE_STEPS_PER_POOL
		return cost<=0.0 or app.session.world.spend_rift_energy(actor,cost)
	prompt = Label3D.new()
	prompt.name = "BasePrompt"
	prompt.font = Typography.LORE_BOLD
	prompt.font_size = 64
	prompt.pixel_size = 0.008
	prompt.outline_size = 12
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.no_depth_test = true
	prompt.text = "[E]"
	prompt.visible = false
	world.add_child(prompt)

func _process(delta: float) -> void:
	if app==null or world==null or app.player==null: return
	toast_time = maxf(0.0,toast_time-delta)
	if toast_time<=0.0: toast = ""
	_wait_for_respawn_ground()
	if not app.started or app.menu_open or world.status!="READY":
		prompt.visible = false
		return
	_focus_nearest()
	_update_home(delta)
	_prune += delta
	if _prune>=PRUNE_SECONDS:
		_prune = 0.0
		var gone := world.builds.prune_echoes()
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
				if seen.has(value.id) or not value.kind in ["door","core","chest"]: continue
				seen[value.id] = true
				var centre := Vector3((value.column.x+0.5)*TerrainEdits.COLUMN_METRES,int(value.level)*TerrainEdits.STEP_METRES,(value.column.y+0.5)*TerrainEdits.COLUMN_METRES)
				var distance := Vector2(centre.x-feet.x,centre.z-feet.z).length()
				if distance>(CORE_RADIUS if value.kind=="core" else INTERACT_RADIUS) or distance>=best_distance: continue
				best_distance = distance
				best = {"kind":value.kind,"id":value.id,"position":centre}
	focus = best
	prompt.visible = not focus.is_empty() and not _panel_open()
	if prompt.visible:
		var lift: float = {"door":2.3,"core":2.2,"chest":0.75}[focus.kind]
		prompt.global_position = (focus.position as Vector3)+Vector3.UP*lift

func _panel_open() -> bool:
	for panel: Variant in [app.get("core_panel"),app.get("chest_panel")]:
		if panel!=null and is_instance_valid(panel) and panel.is_open(): return true
	return false

## E pressed: acts on the focused door, core or chest. True when handled.
func interact() -> bool:
	if focus.is_empty() or _panel_open(): return false
	match str(focus.kind):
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
	var intent := {"intent_id":"local:base:%d:%d" % [Time.get_ticks_msec(),_serial],"actor":"local","op":op,"base_revision":world.builds.revision()}
	intent.merge(fields)
	return intent

## Submits a structure intent for the panels (core upgrade/trust, chest moves).
func submit(op: String, fields: Dictionary) -> Dictionary:
	var result := world.submit_structure(_intent(op,fields))
	if not result.ok: say(RiftTool.reason_text(str(result.reason)))
	return result

# --- Defeat and respawn -------------------------------------------------------------------

## A fallen player (called by the session instead of the old reset): the
## echo stays where they fell, they respawn at their core.
func defeated() -> void:
	var feet: Vector3 = app.player.global_position
	var share: Dictionary = app.session.world.defeat("local")
	var echo := world.builds.drop_echo("local",feet,share)
	if not echo.is_empty(): world.structures_changed.emit({"placed":[echo.id]})
	var core := world.builds.respawn_core("local")
	if core.is_empty():
		app.reset_position()
	else:
		var column: Vector2i = (core.column as Vector2i)+RESPAWN_OFFSET
		var ground := float(world.authority.height(column))*TerrainEdits.STEP_METRES
		var spot := Vector3((column.x+0.5)*TerrainEdits.COLUMN_METRES,ground+0.1,(column.y+0.5)*TerrainEdits.COLUMN_METRES)
		app.player.reset_local_animation_state()
		app.player.velocity = Vector3.ZERO
		app.player.position = spot
		app.player.safe_spawn = spot
		world.set_focus(spot)
		# Hold the body until the core's ground is resident and collides.
		_respawn_at = spot
		app.player.set_physics_process(false)
	say(DuskrootLocale.t("BASE_RESPAWN_ECHO") if not echo.is_empty() else DuskrootLocale.t("MSG_COLLAPSED"))

func _wait_for_respawn_ground() -> void:
	if _respawn_at==null: return
	var spot: Vector3 = _respawn_at
	var hit := world.terrain_ray(spot.x,spot.z,app.player.get_rid())
	if hit.is_empty() or not world.has_ground(spot): return
	app.player.position = (hit.position as Vector3)+Vector3.UP*0.1
	app.player.set_physics_process(true)
	_respawn_at = null

# --- Home ----------------------------------------------------------------------------------

func _update_home(delta: float) -> void:
	var feet: Vector3 = app.player.global_position
	var column := TerrainEdits.column_at(feet.x,feet.z)
	var floor := world.authority.height(column)
	# Standing on a floor plate: that is the floor.
	if feet.y>float(floor)*TerrainEdits.STEP_METRES+0.4: floor = roundi(feet.y/TerrainEdits.STEP_METRES)
	var key := "%s|%d|%d" % [column,floor,world.builds.revision()]
	if key!=_room_key:
		_room_key = key
		var inside := false
		if not room.is_empty() and int(room.floor)==floor and (room.cells as Array).has(column) and room.get("revision",-1)==world.builds.revision(): inside = true
		if not inside:
			room = HousingRooms.room_at(world.builds,column,floor)
			if not room.is_empty(): room["revision"] = world.builds.revision()
		var home := not room.is_empty()
		if home and not at_home: say(DuskrootLocale.t("BASE_HOME"))
		at_home = home
		if world.structure_view!=null: world.structure_view.set_cutaway(room)
	if at_home: app.session.world.home_regen("local",delta)
