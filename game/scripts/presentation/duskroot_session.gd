class_name DuskrootSession
extends Node

const World = preload("res://scripts/gameplay/duskroot_world.gd")
const Saves = preload("res://scripts/persistence/save_system.gd")
const Clock = preload("res://scripts/gameplay/time_system.gd")

## A player's emote was accepted (EmoteEvent): the presentation shows it over
## that actor (speech-bubbles.md §4).
signal emoted(event: EmoteEvent)
## The open world's authority state; null while no world is open.
var world: World = null
var saver: RefCounted = null
## Local play statistics of the open catalogue world (A4.95); null for an
## unsaved test world. Written with every verified save.
var stats: WorldStats = null
var _stats_path := ""
var app: Node3D
var save_enabled := false
var request_id := 0
## The authority's work over time (clock, day change, stamina, effects,
## the respawn wait, when a save is due); the session feeds it.
var tick: AuthorityPlayerTick
var time_frozen := false
var save_status := "Local Duskroot session · no autosave"
var save_failed := false
## The top of the local figure's head above its feet (m): its damage
## numbers rise from there.
const HEAD_METRES := 2.3
## The actor of this machine at the world authority. A single player's is
## SOLO_ACTOR; A5 sets it from the authenticated session binding.
const SOLO_ACTOR := "local"
var actor_id := SOLO_ACTOR
## The climate whose water and open air chill (TerracedWorldGenerator.BIOMES).
const COLD_CLIMATE := "snow"
## The notes for an edge the pull-up did not grab (PlayerLedge.refused) and
## for wings the flight did not open (PlayerFlight.refused).
const LEDGE_NOTES := {PlayerLedge.NO_ROOM:"LEDGE_NO_ROOM",PlayerLedge.TOO_HIGH:"LEDGE_TOO_HIGH",PlayerLedge.NO_ENERGY:"TOOL_NO_ENERGY",PlayerFlight.UNDERGROUND:"FLIGHT_UNDERGROUND"}
## The wind shown here (WorldWind): eased towards what the authority's seed,
## minute and weather ask for; scripts that move with the air read it here.
var wind := WorldWind.new()
## Burn embers, rime and slag flecks on the player figure (fragment mobs).
var status_feedback := StatusFeedback.new()
## The developer switch for spells before A6 (SpellsDevSettingsAdapter): this
## host hands it to the authority of the open world and of every world it
## opens; with it spells cost no rift energy (user 2026-10-18).
var spells_unlocked := false:
	set(value):
		spells_unlocked = value
		if world!=null: _hand_spells(world)
## The tick of each actor's last accepted emote (EmoteEvent.accept).
var _emote_ticks := {}
## The local player's voice (VoiceSettingsAdapter); it goes with the player's
## identity, so the others hear it in co-op (A5).
var player_voice := VoiceChoice.new()
## Where the local player's ears are for the ambience: a cave's depth, deep
## ground (A4.8 phase end, user 2026-10-29).
var _place := AmbiencePlace.new()
## The rush of air of a long fall (A4.8, user 2026-10-08): it sets in after
## FALL_WIND_AFTER_S of falling and ends when the body is held (ground, a
## glide, a climb, water, spread rift wings) or the fall is over.
const FALL_WIND_KEY := &"fall_wind"
const FALL_WIND := &"sfx_ply_fall_wind_loop"
const FALL_WIND_AFTER_S := 1.0
var _falling_s := 0.0

## Hands the developer switch to `target`'s spells: unlocked and free.
func _hand_spells(target: World) -> void:
	target.spells.unlocked = spells_unlocked
	target.spells.free = spells_unlocked

func configure(owner_app: Node3D) -> void:
	app = owner_app

## The player's voice from now on, the figure's at once.
func set_player_voice(choice: VoiceChoice) -> void:
	player_voice = choice if choice!=null else VoiceChoice.new()
	var body: Variant = app.get("player") if app!=null else null
	if body is Node3D: voice_player(body)

## Gives the local player's figure `body` its voice (heard without position).
func voice_player(body: Node3D) -> void:
	VoiceSpeaker.of(body).configure(player_voice.voice,player_voice.pitch)

## Opens the authority state for `target` (null: an unsaved developer/test
## world). A catalogue world loads its own save; a new one takes `element`
## and is saved at once so it never exists without a verified save.
func open(target: WorldDescriptor, catalogue: WorldCatalogue, element: String = "") -> Dictionary:
	close()
	if target==null:
		world = World.new()
		_hand_spells(world)
		save_status = DuskrootLocale.t("MSG_TEST_WORLD")
		tick = AuthorityPlayerTick.new(world)
		return {"ok":true,"message":save_status}
	var candidate := World.new(target.gameplay_seed())
	var candidate_saver := Saves.new(catalogue.save_path(target))
	if candidate_saver.has_save():
		var response: Dictionary = candidate_saver.load_game()
		if not response.ok: return {"ok":false,"message":SaveMessages.text(response)}
		# Local ownership is explicit. Future co-op snapshots require identity design.
		if response.state.players.size()!=1 or not response.state.players.has("local"):
			return {"ok":false,"message":DuskrootLocale.t("MSG_COOP_SAVE")}
		if int(response.state.seed)!=target.gameplay_seed():
			return {"ok":false,"message":DuskrootLocale.t("MSG_FOREIGN_SAVE")}
		candidate.state = response.state
		candidate.reset_runtime()
		save_status = SaveMessages.text(response)
	else:
		if element!="" and not candidate.choose_player_element(actor_id,element):
			return {"ok":false,"message":DuskrootLocale.t("MSG_ELEMENT_UNAVAILABLE")}
		var first: Dictionary = candidate_saver.save_game(candidate.state)
		if not first.ok: return {"ok":false,"message":DuskrootLocale.t("MSG_NEW_WORLD_UNSAVED")+SaveMessages.text(first)}
		var keys := InputIcons.action_inputs("save_session",false)
		save_status = DuskrootLocale.t("MSG_NEW_WORLD_SAVED") % SettingsSchema.input_label(keys[0] if not keys.is_empty() else "")
	world = candidate
	_hand_spells(world)
	saver = candidate_saver
	_stats_path = catalogue.stats_path(target)
	stats = WorldStats.read(_stats_path)
	save_enabled = true
	save_failed = false
	request_id = 0
	tick = AuthorityPlayerTick.new(world)
	return {"ok":true,"message":save_status}

func close() -> void:
	world = null
	tick = null
	status_feedback.reset()
	saver = null
	stats = null
	_stats_path = ""
	save_enabled = false
	save_failed = false
	time_frozen = false

func _process(delta: float) -> void:
	if app==null or world==null or app.player==null:
		return
	if app.started:
		# Play time counts only while the world runs: this node stands still
		# in the single-player pause and nothing has started while loading.
		if stats!=null: stats.add_play(delta)
		# The authority's frame: the position, the clock, a new day. The
		# development panel can hold the clock still without freezing
		# movement or presentation.
		if tick.advance_clock(delta,{actor_id:app.player.position},not time_frozen)==AuthorityPlayerTick.DAY_CHANGED:
			day_transition()
		if save_enabled and not app.menu_open and tick.autosave_due(delta): save_session()
	# The PlayerEntity owns the element; presentation follows it.
	var record: Entity = world.player_entity(actor_id)
	if record!=null and app.player!=null: app.player.apply_element(record.primary_element)
	if app.hud != null:
		app.hud.refresh(world,self)
	status_feedback.update(world.player_effects(actor_id),app.player,app.particles,delta)
	# Authority clock drives presentation. Neither lighting nor UI owns time.
	var minute := int(world.state.minute)
	app.apply_atmosphere(Clock.night_factor(minute))
	app.music.set_day_minute(minute)
	_watch_health()
	_watch_fall(delta)
	var biome := _biome_here()
	var night := Clock.night_factor(minute)
	var sheltered: bool = app.base!=null and app.base.at_home
	var feet: Vector3 = app.player.global_position
	var cave := AmbiencePlace.cave_depth(app.spaces,feet)
	var gorge := 0.0 if cave>=0.0 else _place.update(app.world_root,feet,delta)
	app.ambience.update_state(biome,night,str(world.state.weather),sheltered,feet,delta,cave,gorge)
	# Idle variants and the rest follow the weather, biome and time (user 2026-09-30).
	app.player.clips.set_surroundings(biome,night,str(world.state.weather),sheltered)
	app.player.seat.night = night
	_blow(str(world.state.weather),delta)

## The weather moves the wind (user 2026-10-08: props answer the weather):
## the shown wind eases to what the world's seed, the minute and the day's
## weather ask for (WorldWind.target) and goes to the global shader uniforms
## (wind_gusts.gdshaderinc: cover, props and floating leaves sway by them);
## in a cave it is still at once (its cover never sways on), back outside it
## eases in.
func _blow(weather: String, delta: float) -> void:
	var in_cave: bool = app.spaces!=null and app.spaces.in_cave()
	wind.follow(WorldWind.target(int(world.state.seed),float(world.state.minute),weather,in_cave),delta)
	wind.publish()

## Heartbeat loop while health is low (the HUD bar pulses from the same line).
func _watch_health() -> void:
	var vitals: PlayerVitalsState = world.player_vitals(actor_id)
	var low := vitals!=null and vitals.alive() and vitals.health<=vitals.health_max*DuskrootHud.LOW_FRACTION
	if low and not app.audio.is_looping(&"low_health"): app.audio.start_loop(&"low_health",&"sfx_ply_low_hp_loop")
	elif not low and app.audio.is_looping(&"low_health"): app.audio.stop_loop(&"low_health")

## The fall wind's loop while the local player falls freely (the rift
## wings' flight is not on every branch yet: read where it is).
func _watch_fall(delta: float) -> void:
	var player = app.player
	var flyer: Variant = player.get("flight")
	var falling: bool = not player.grounded() and player.velocity.y<0.0 and not player.glide.active and not player.swim.active \
		and not player.ledge.active() and not player.fate.active() and not (flyer!=null and flyer.spread())
	_falling_s = _falling_s+delta if falling else 0.0
	var wind_on := _falling_s>=FALL_WIND_AFTER_S
	if wind_on==app.audio.is_looping(FALL_WIND_KEY): return
	if wind_on: app.audio.start_loop(FALL_WIND_KEY,FALL_WIND,player)
	else: app.audio.stop_loop(FALL_WIND_KEY)

## Surface biome at the local player ("" while its chunk is not resident).
func _biome_here() -> String:
	if not app.world_root is GeneratedWorld: return ""
	var feet: Vector3 = app.player.global_position
	return str(app.world_root.cell_at(feet.x,feet.z).get("biome",""))

## Whether the local player stands in the snow climate (its ground, or its
## open water, whose cells name their climate beside the biome "water").
func _snow_here() -> bool:
	if not app.world_root is GeneratedWorld: return false
	var feet: Vector3 = app.player.global_position
	var cell: Dictionary = app.world_root.cell_at(feet.x,feet.z)
	return str(cell.get("climate",cell.get("biome","")))==COLD_CLIMATE

## Whether the cold air cannot reach the local player: inside a home, under
## a tunnel's roof, or beside a lamp or a cave's light (StructureAuthority).
func _sheltered_here() -> bool:
	if app.base!=null and app.base.at_home: return true
	var world_here := app.world_root as GeneratedWorld
	if world_here==null: return true
	var feet: Vector3 = app.player.global_position
	return world_here.ground.roofed(feet) or world_here.near_built_light(feet)

func _physics_process(delta: float) -> void:
	if app==null or app.player==null or world==null:
		return
	if app.player.stamina_spender.is_null():
		app.player.stamina_spender = func(cost: float) -> bool: return world.spend_stamina(actor_id,cost)
	if app.player.rift_spender.is_null():
		# The pull-up and the glide spend rift energy through the authority;
		# until A6 only the test switch unlocks them (MovementUnlocks).
		app.player.rift_spender = func(cost: float) -> bool: return world.spend_rift_energy(actor_id,cost)
		app.player.rift_reader = func() -> float:
			var vitals := world.player_vitals(actor_id)
			return vitals.rift_energy if vitals!=null else 0.0
		app.player.unlocks = MovementUnlocks.from_switch()
		app.player.ledge.refused.connect(_on_ledge_refused)
		# The flight's wings stay shut under ground (user 2026-10-29).
		app.player.flight.refused.connect(_on_ledge_refused)
		app.player.flight.underground = func() -> bool: return PlayerFlight.below_ground(app.spaces!=null and app.spaces.in_cave(),app.world_root,app.player.global_position)
	if not app.player.fell.is_connected(_on_player_fell): app.player.fell.connect(_on_player_fell)
	if not world.player_hurt.is_connected(_on_player_hurt):
		world.player_hurt.connect(_on_player_hurt)
		world.player_healed.connect(_on_player_healed)
	var wants: bool = app.started and app.world_ready and not app.menu_open and app.player.wants_sprint()
	# The authority's tick for this actor, before its body moves: the sprint
	# charge, then the status effects (fragment mobs; damage over time) and
	# the lava. The body reads movement factor, stagger and shove from them.
	var in_lava: bool = app.started and app.world_root!=null and app.player.grounded() and app.world_root.lava_at(app.player.global_position)
	# Lava walks like a pond (WorldGait) but never wets.
	var in_water: bool = app.started and app.world_root!=null and str(app.player.gait) in WorldGait.WATER and not app.world_root.lava_at(app.player.global_position)
	# Cold (user 2026-10-11): the snow climate's water, and its open air away
	# from every shelter; the authority adds the weather and the hour.
	var snow: bool = app.started and _snow_here()
	app.player.sprint_allowed = tick.advance_actor(actor_id,delta,wants,app.started,in_lava,in_water,snow and in_water,snow and not in_water and not _sheltered_here(),
		app.player.swim.active)
	app.player.status.read(world.player_effects(actor_id))
	match tick.fate_step(actor_id,delta):
		AuthorityPlayerTick.Fate.FELL:
			app.audio.play(&"sfx_ply_death")
			app.audio.play(&"sfx_vox_death")
			app.player.fate.die()
		AuthorityPlayerTick.Fate.RESPAWN:
			_respawn()
			app.player.fate.arrive()

## The local player came down after `height` m of falling (FallDamage): the
## landing jolts the camera, the authority takes the health and the figure
## shows what it cost: the hurt gesture, from STAGGER_SHARE of its health a
## stagger, from TUMBLE_SHARE it goes down and gets up again. A fall that
## kills is taken over by the death above.
func _on_player_fell(height: float) -> void:
	if not app.started or not app.world_ready: return
	var vitals: PlayerVitalsState = world.player_vitals(actor_id)
	if vitals==null or not vitals.alive(): return
	var feet: Vector3 = app.player.global_position
	var falls := Footfalls.of(app.player)
	if falls!=null: falls.fall(feet,height)
	var ground := FallDamage.ground_at(app.world_root,feet)
	if ground!=FallDamage.Ground.WATER: app.tremor.kick(feet,FallDamage.kick(height))
	var share := FallDamage.share(height,ground)
	if share<=0.0 or not world.damage_player(actor_id,share*vitals.health_max): return
	app.player.show_hurt(feet)
	if not vitals.alive(): return
	if share>=FallDamage.TUMBLE_SHARE: app.player.tumble.begin()
	elif share>=FallDamage.STAGGER_SHARE: world.apply_effect(actor_id,"stagger",FallDamage.STAGGER_SECONDS,1.0,"fall")
	# The landing pose owns the sprite: the hurt gesture follows it.
	else: app.player.clips.play_gesture_after("hurt")

## What the local player loses and gains rises over the figure's head.
func _on_player_hurt(player_id: String, amount: float, element: String, steady: bool) -> void:
	var numbers := DamageNumbers.of(app)
	if player_id==actor_id and numbers!=null: numbers.hurt(app.player,HEAD_METRES,amount,element,true,steady)
	# A blow (not damage over time) makes a body at an edge let go.
	if player_id==actor_id and not steady and app.player!=null: app.player.ledge.hit()

## The pull-up did not grab an edge: the note the rift tool shows.
func _on_ledge_refused(reason: StringName) -> void:
	if app.tool==null: return
	app.tool.say(DuskrootLocale.t(LEDGE_NOTES.get(reason,"LEDGE_NO_ROOM")))

func _on_player_healed(player_id: String, amount: float) -> void:
	var numbers := DamageNumbers.of(app)
	if player_id==actor_id and numbers!=null: numbers.heal(app.player,HEAD_METRES,amount)

## A4: an echo stays behind, the player respawns at their core.
func _respawn() -> void:
	if app.base!=null:
		app.base.defeated()
	else:
		world.rest(actor_id)
		app.reset_position()
		app.audio.play(&"sfx_ply_respawn")
	save_status = DuskrootLocale.t("MSG_COLLAPSED")

func handle_input(event: InputEvent) -> bool:
	if not app.started or app.menu_open or world==null:
		return false
	if event.is_action_pressed("save_session"):
		save_session()
		return true
	return false

## The local player emotes `emote_id`: one EmoteEvent of this actor at this
## physics tick through the session. Applied here today; A5 sends it to the
## server reliably and applies what comes back. False when it is refused.
func send_emote(emote_id: String) -> bool:
	return apply_emote(EmoteEvent.make(actor_id,emote_id,Engine.get_physics_frames()).to_dict())

## An emote event from anyone (this machine today, the network in A5): only
## a well-formed known emote, an actor's emotes EmoteEvent.REPEAT_SECONDS
## apart, is told to the presentation (emoted). False when refused.
func apply_emote(data: Variant) -> bool:
	var event := EmoteEvent.from_dict(data)
	if not EmoteEvent.accept(event,_emote_ticks): return false
	emoted.emit(event)
	return true

## Whether it is night by the open world's clock (a greeting shows its moon).
func night_now() -> bool:
	return world!=null and Clock.night_factor(int(world.state.minute))>=OverheadBubbles.NIGHT_FROM

## A new day began (the authority has rested its actors): the body's place
## and the day's save.
func day_transition() -> void:
	# A4.5: a morning slept through in a bed keeps the player there.
	if app.base!=null and app.base.woke_in_bed: app.base.woke_in_bed = false
	else: app.reset_position()
	if save_enabled:
		save_session()

func save_session() -> bool:
	if not save_enabled or saver==null or world==null:
		# The bottom hint bar is gone, so this has to reach the clock panel
		# instead of a transient line nobody would see.
		save_status = DuskrootLocale.t("MSG_TEST_WORLD_UNSAVED")
		return false
	tick.note_save()
	# Terrain edits first: a failed edit write keeps the previous save intact.
	if app.world_root is GeneratedWorld:
		var flushed: Dictionary = app.spaces.flush_all()
		if not flushed.ok:
			save_failed = true
			save_status = flushed.message
			return false
	world.sync_effects()
	var response: Dictionary = saver.save_game(world.state)
	save_failed = not response.ok
	save_status = SaveMessages.text(response)
	if response.ok: _store_stats()
	return response.ok

## The play statistics follow every verified save. They are presentation
## data: a failed write never fails the save, and a stats file this version
## cannot read stays as it is.
func _store_stats() -> void:
	if stats==null or _stats_path=="": return
	var error := stats.store(_stats_path)
	if error!=OK and error!=ERR_FILE_UNRECOGNIZED:
		push_warning("World statistics not written: "+error_string(error))

## Reloads the open world's last verified save (menu, after confirmation).
func load_session() -> void:
	if saver==null or world==null:
		return
	var response: Dictionary = saver.load_game()
	if not response.ok:
		save_status = SaveMessages.text(response)
		return
	# Local Duskroot ownership is explicit. Future co-op snapshots require identity design.
	if response.state.players.size()!=1 or not response.state.players.has("local"):
		save_status = DuskrootLocale.t("MSG_COOP_SAVE")
		return
	if app.world_root is GeneratedWorld:
		var reloaded: Dictionary = app.spaces.reload_all()
		if not reloaded.ok:
			save_status = reloaded.message
			return
	world.state = response.state
	world.reset_runtime()
	if app.mobs!=null: app.mobs.reload_from_authority()
	request_id = 0
	tick.note_loaded()
	save_enabled = true
	save_status = SaveMessages.text(response)
	app.reset_position()
	app.begin()
