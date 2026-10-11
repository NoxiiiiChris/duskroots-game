extends SceneTree
## The player HUD (DuskrootHud, layout C of 2026-10-11) on a stage of its own:
## a real world authority, a stand-in body with the figure's real frames, no
## game scene.
##   * every part of the HUD's art is there and the status atlas holds an
##     icon for every effect that shows one;
##   * the vials follow the vitals (level, amount, the low flash) and are
##     stirred by a change;
##   * the portrait shows the figure's idle and flinches when health drops;
##   * the status row shows the running effects with their veil and stacks,
##     an unknown id as the rune stone;
##   * the plaque keeps the top right corner and steps aside for the panel.
## `-- --capture PATH` (run with a window, not headless) also saves what is
## drawn, for the eye.

const WORLD := "res://scripts/gameplay/duskroot_world.gd"
const ACTOR := "local"
const FIGURE := "rifthollow"
const ASSETS := "res://scripts/assets/asset_loader.gd"
const SEED := 11
const CAPTURE_FLAG := "--capture"
const SCREEN := Vector2i(1280,720)
const SETTLE_FRAMES := 12
## Frames before the picture is taken: the portrait's flinch has passed.
const CAPTURE_FRAMES := 90
const HURT := 30.0
const BURN_SECONDS := 4.0
const BURN_DPS := 1.0

class StandInGlow extends RefCounted:
	var pulse := 1.0
	var tuning := {}

class StandInBody extends CharacterBody3D:
	var actor_id := "local"
	var facing := "south-east"
	var visual: AnimatedSprite3D
	var glow := StandInGlow.new()

class StandInApp extends Node:
	var started := true
	var menu_open := false
	var audio: AudioDirector = null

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
	root.size = SCREEN
	var world: DuskrootWorld = load(WORLD).new(SEED)
	world.add_player(ACTOR)
	var app := StandInApp.new()
	root.add_child(app)
	var body := StandInBody.new()
	body.visual = AnimatedSprite3D.new()
	body.visual.sprite_frames = load(ASSETS).sprite_frames("characters",FIGURE)
	body.add_child(body.visual)
	app.add_child(body)
	body.position = Vector3(12.5,3.0,-48.2)
	var hud := DuskrootHud.new()
	hud.configure(app,body)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	app.add_child(hud)
	for frame in range(SETTLE_FRAMES): await process_frame
	_parts()
	hud.refresh(world,app)
	for frame in range(SETTLE_FRAMES): await process_frame
	await _vitals(hud,world,app)
	await _effects(hud,world,app)
	_layout(hud)
	var args := OS.get_cmdline_user_args()
	if args.has(CAPTURE_FLAG) and args.find(CAPTURE_FLAG)+1<args.size():
		world.apply_effect(ACTOR,"chilled",BURN_SECONDS,0.3,"capture")
		world.apply_effect(ACTOR,"fire_ward",60.0,0.5,"capture")
		hud.refresh(world,app)
		for frame in range(CAPTURE_FRAMES): await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[args.find(CAPTURE_FLAG)+1])
	print("HUD VITALS TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _parts() -> void:
	var missing: Array[String] = []
	for name: String in [HudParts.STATUS_ATLAS,HudParts.PLAQUE,HudParts.SYMBOL_CLOCK,HudParts.SYMBOL_COMPASS,HudParts.SYMBOL_PLACE]+HudParts.VITALS:
		if HudParts.part(name)==null: missing.append(name)
	check(missing.is_empty(),"every HUD part is there %s" % [missing])
	var atlas := HudParts.part(HudParts.STATUS_ATLAS)
	@warning_ignore("integer_division")
	check(atlas!=null and Vector2i(atlas.get_size())==Vector2i(HudParts.COLUMNS,HudParts.STATUS.size()/HudParts.COLUMNS)*HudParts.CELL,"the status atlas has a cell per icon")
	var without: Array[String] = []
	for id: String in StatusEffects.DEFS:
		if StatusEffects.kind(id)!="push" and not HudParts.STATUS.has(id): without.append(id)
	check(without.is_empty(),"every effect that shows has its icon %s" % [without])
	check(HudParts.status_region("no_such_effect")==HudParts.status_region(HudParts.UNKNOWN),"an effect without an icon shows the rune stone")

func _vitals(hud: DuskrootHud, world: DuskrootWorld, app: Node) -> void:
	var vitals: PlayerVitalsState = world.player_vitals(ACTOR)
	var liquid := hud.vials[0].material as ShaderMaterial
	check(is_equal_approx(float(liquid.get_shader_parameter("level")),vitals.health/vitals.health_max),"the health vial stands at the health's share")
	check(hud.art.amounts[0]=="%d/%d" % [ceili(vitals.health),roundi(vitals.health_max)],"its amount is written (%s)" % hud.art.amounts[0])
	check(hud.face.visible and hud._clip==DuskrootHud.PORTRAIT_CLIP,"the portrait shows the figure's idle")
	world.damage_player(ACTOR,HURT)
	hud.refresh(world,app)
	check(is_equal_approx(float(liquid.get_shader_parameter("level")),vitals.health/vitals.health_max),"the vial follows a hit")
	check(hud._agitation[0]>0.0 and is_zero_approx(hud._agitation[1]),"the hit stirs the health vial only")
	check(hud._clip==DuskrootHud.HURT_CLIP,"the portrait flinches")
	world.damage_player(ACTOR,vitals.health-vitals.health_max*DuskrootHud.LOW_FRACTION*0.5)
	hud.refresh(world,app)
	check(is_equal_approx(float(liquid.get_shader_parameter("low")),1.0),"low health flashes")
	var waited := 0
	while hud._clip!=DuskrootHud.PORTRAIT_CLIP and waited<600:
		await process_frame
		waited += 1
	check(hud._clip==DuskrootHud.PORTRAIT_CLIP,"the flinch returns to the idle")

func _effects(hud: DuskrootHud, world: DuskrootWorld, app: Node) -> void:
	world.apply_effect(ACTOR,"burn",BURN_SECONDS,BURN_DPS,"bite",Vector2.ZERO,true)
	world.apply_effect(ACTOR,"burn",BURN_SECONDS,BURN_DPS,"bite",Vector2.ZERO,true)
	hud.refresh(world,app)
	var shown := hud.art.shown_effects()
	check(shown.size()==1 and shown[0].id=="burn" and int(shown[0].stacks)==2 and int(shown[0].rows)==0,"a fresh burn of two stacks shows unveiled")
	for step in range(120): world.tick_effects(ACTOR,1.0/60.0)
	hud.refresh(world,app)
	shown = hud.art.shown_effects()
	@warning_ignore("integer_division")
	check(shown.size()==1 and absi(int(shown[0].rows)-HudParts.CELL/2)<=1,"half its time gone veils half the icon (%s rows)" % [shown[0].rows if shown.size()==1 else -1])
	for id: String in ["chilled","slag","snared","poisoned","stagger","fire_ward"]: world.apply_effect(ACTOR,id,BURN_SECONDS,0.3,"row")
	hud.refresh(world,app)
	check(hud.art.shown_effects().size()==HudVitalsArt.STATUS_SHOWN and hud.art.hidden_effects()==7-HudVitalsArt.STATUS_SHOWN,
		"effects beyond the row are counted behind it (%d shown, %d more)" % [hud.art.shown_effects().size(),hud.art.hidden_effects()])
	world.rest(ACTOR)
	hud.forget_progress()
	hud.refresh(world,app)
	check(hud.art.amounts[0]=="%d/%d" % [ceili(world.player_vitals(ACTOR).health),roundi(world.player_vitals(ACTOR).health_max)],"a forgotten world's values are read anew")
	await process_frame

func _layout(hud: DuskrootHud) -> void:
	var screen := Vector2(DuskrootUiScale.render_size(root))
	check(hud.output.position.is_equal_approx(Vector2(DuskrootHud.MARGIN,screen.y-hud.output.size.y-DuskrootHud.MARGIN)),"the panel stands bottom left")
	check(is_equal_approx(hud.plaque.position.x+hud.plaque.size.x,screen.x-DuskrootHud.MARGIN) and is_equal_approx(hud.plaque.position.y,DuskrootHud.MARGIN),"the plaque stands top right")
	hud.set_corner(DuskrootHud.Corner.TOP_RIGHT)
	hud.apply_layout()
	check(is_equal_approx(hud.plaque.position.x,DuskrootHud.MARGIN),"the plaque steps to the left when the panel takes its corner")
	hud.set_corner(DuskrootHud.Corner.BOTTOM_LEFT)
	hud.apply_layout()
