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
##   * the plaque keeps the top right corner and steps aside for the panel;
##   * the panel grows with the screen in whole pixels per texel (user
##     2026-10-14: 1080p 4, 1664 rows 6, 2160p 8) and steps down to fit;
##     the player's sizes (user 2026-10-16) take half steps, the panel and
##     the plaque each its own, never below a pixel per texel;
##   * each vial's liquid (B, user 2026-10-14) knows its kind and etches its
##     symbol in the glass; the art draws no symbol over it.
## `-- --capture PATH` (run with a window, not headless) also saves what is
## drawn, for the eye; `--screen WxH` sets the window's size for it.

const WORLD := "res://scripts/gameplay/duskroot_world.gd"
const ACTOR := "local"
const FIGURE := "rifthollow"
const ASSETS := "res://scripts/assets/asset_loader.gd"
const SEED := 11
const CAPTURE_FLAG := "--capture"
const SCREEN_FLAG := "--screen"
const SCREEN := Vector2i(1280,720)
const SETTLE_FRAMES := 12
## Screen sizes and the HUD's pixels per unit they get.
const SCALES := {Vector2i(1280,720):2,Vector2i(1920,1080):4,Vector2i(2880,1664):6,Vector2i(3840,2160):8,Vector2i(800,1080):2}
## The player's sizes at 1080p and the panel's pixels per unit they get.
const SIZED := {0.5:2,0.75:3,1.0:4,1.25:5,1.5:6}
## [screen rows, size, least] -> a segment's steps (half steps, a floor).
const SEGMENT_STEPS := [[1080,0.5,1.0,1.0],[1080,0.75,1.0,1.5],[1080,1.25,1.0,2.5],[720,0.5,1.0,1.0],[1080,0.5,2.0,2.0],[2160,0.75,2.0,3.0]]
const VIAL_UNIFORMS := ["liquid","level","agitation","phase","low","kind","symbol","has_symbol"]
## Shares of health, rift energy and stamina the capture takes away.
const CAPTURE_LOSS := Vector3(0.35,0.55,0.75)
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

## The window's size: SCREEN, or the one `--screen WxH` asks for.
func _screen() -> Vector2i:
	var args := OS.get_cmdline_user_args()
	var at := args.find(SCREEN_FLAG)
	if at<0 or at+1>=args.size(): return SCREEN
	var parts := args[at+1].split("x")
	if parts.size()!=2 or not parts[0].is_valid_int() or not parts[1].is_valid_int(): return SCREEN
	return Vector2i(parts[0].to_int(),parts[1].to_int()).clamp(SCREEN/4,SCREEN*4)

func run() -> void:
	root.size = _screen()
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
	_scale(hud)
	hud.refresh(world,app)
	for frame in range(SETTLE_FRAMES): await process_frame
	await _vitals(hud,world,app)
	await _effects(hud,world,app)
	_layout(hud)
	var args := OS.get_cmdline_user_args()
	if args.has(CAPTURE_FLAG) and args.find(CAPTURE_FLAG)+1<args.size():
		world.apply_effect(ACTOR,"chilled",BURN_SECONDS,0.3,"capture")
		world.apply_effect(ACTOR,"fire_ward",60.0,0.5,"capture")
		# Part-filled vials show the surface, the swirls and the bubbles.
		var vitals: PlayerVitalsState = world.player_vitals(ACTOR)
		vitals.take_damage(vitals.health_max*CAPTURE_LOSS.x)
		vitals.try_spend_rift(vitals.rift_energy_max*CAPTURE_LOSS.y)
		vitals.try_spend_stamina(vitals.stamina_max*CAPTURE_LOSS.z)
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

func _scale(hud: DuskrootHud) -> void:
	var wrong: Array[String] = []
	for screen: Vector2i in SCALES:
		var scale := DuskrootUiScale.vitals_scale(screen,HudVitalsArt.SIZE.x,DuskrootHud.MARGIN)
		if scale!=int(SCALES[screen]): wrong.append("%s:%d" % [screen,scale])
	check(wrong.is_empty(),"the panel's scale follows the screen's height and fits its width %s" % [wrong])
	wrong.clear()
	for size: float in SIZED:
		var scale := DuskrootUiScale.vitals_scale(Vector2i(1920,1080),HudVitalsArt.SIZE.x,DuskrootHud.MARGIN,size)
		if scale!=int(SIZED[size]): wrong.append("%.2f:%d" % [size,scale])
	check(wrong.is_empty(),"the player's size takes the panel in half texels at 1080p %s" % [wrong])
	wrong.clear()
	for row: Array in SEGMENT_STEPS:
		var steps := DuskrootUiScale.segment_scale(Vector2i(1920,int(row[0])),float(row[1]),float(row[2]))
		if not is_equal_approx(steps,float(row[3])): wrong.append("%s:%.2f" % [row,steps])
	check(wrong.is_empty(),"a segment's steps: half steps of the screen's, never below its floor %s" % [wrong])
	hud.vitals_size = 1.5
	hud.apply_layout()
	check(hud.pixel_scale==DuskrootUiScale.vitals_scale(DuskrootUiScale.render_size(hud.get_viewport()),HudVitalsArt.SIZE.x,DuskrootHud.MARGIN,1.5)
		and hud.plaque_scale==DuskrootUiScale.vitals_scale(DuskrootUiScale.render_size(hud.get_viewport()),HudClockPlaque.SIZE.x,DuskrootHud.MARGIN)
		and hud.plaque.pixel==hud.plaque_scale,"the panel takes its size, the plaque keeps its own (%d, %d)" % [hud.pixel_scale,hud.plaque_scale])
	hud.vitals_size = 1.0
	hud.apply_layout()
	var texel := hud.pixel_scale*WheelChain.TEXEL
	check(is_equal_approx(texel,roundf(texel)) and texel>=1.0,"a texel of the art is a whole number of pixels (%.2f)" % texel)
	var uniforms := DuskrootHud.VIAL_SHADER.get_shader_uniform_list().map(func(entry: Dictionary) -> String: return str(entry.name))
	var lacking := VIAL_UNIFORMS.filter(func(name: String) -> bool: return not name in uniforms)
	check(lacking.is_empty(),"the vial shader compiles with its uniforms %s" % [lacking])
	var etched := true
	for index in hud.vials.size():
		var liquid := hud.vials[index].material as ShaderMaterial
		var symbol := HudParts.part(HudParts.VITALS[index])
		etched = etched and int(liquid.get_shader_parameter("kind"))==index and liquid.get_shader_parameter("symbol")==symbol and bool(liquid.get_shader_parameter("has_symbol"))
		etched = etched and symbol.get_width()<=HudVitalsArt.VIAL/WheelChain.TEXEL and symbol.get_height()<=HudVitalsArt.VIAL/WheelChain.TEXEL
	check(etched,"each vial knows its kind and etches its symbol, which fits its glass")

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
	for id: String in ["chilled","slag","webbed","poisoned","stagger","fire_ward"]: world.apply_effect(ACTOR,id,BURN_SECONDS,0.3,"row")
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
	_experience(hud)

## The experience bar (bars/v1, user 2026-10-15): its liquid stands in the
## frame's track on whole pixels, follows the share and takes the element's colour.
func _experience(hud: DuskrootHud) -> void:
	var rect := HudVitalsArt.xp_fill_rect()
	var p := float(hud.pixel_scale)
	check(rect.has_area() and hud.xp_fill.visible and hud.xp_fill.position.is_equal_approx(rect.position*p) and hud.xp_fill.size.is_equal_approx(rect.size*p),"the experience liquid stands in its frame's track")
	check(is_equal_approx(fmod(rect.position.x*p,1.0),0.0) and is_equal_approx(fmod(rect.size.x*p,1.0),0.0),"on whole screen pixels")
	check(rect.end.x<=HudVitalsArt.STATUS_AT.x and rect.end.y<=HudVitalsArt.SIZE.y,"the bar stays clear of the status icons, inside the panel")
	var accent := Color("6ece5c")
	hud.apply_entity_projection({"level":3,"xp":30,"xp_next":120,"palette":{"hud":accent}})
	var liquid := hud.xp_fill.material as ShaderMaterial
	check(is_equal_approx(hud.xp_share(),0.25) and is_equal_approx(float(liquid.get_shader_parameter("level")),0.25),"the liquid stands at the share of the next level")
	check((liquid.get_shader_parameter("tint") as Color).is_equal_approx(accent) and liquid.shader==BarParts.LIQUID_SHADER,"tinted by the element, the shared bar liquid")
	hud.apply_entity_projection({"level":3,"xp":60,"xp_next":120,"palette":{"hud":accent}})
	check(is_equal_approx(hud.xp_share(),0.5),"experience gained raises it")
