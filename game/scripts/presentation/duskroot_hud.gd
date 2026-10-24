class_name DuskrootHud
extends Control
## The player HUD (user 2026-10-11, layout C): a vitals panel in a corner of
## the player's choice and the clock plaque in the top right one. The panel is
## the portrait medallion (the face of the current figure, playing its idle
## and flinching when hurt) chained to three vials of liquid (health, rift
## energy, stamina) with their amounts, the level and experience, and the
## running status effects. HudVitalsArt and HudClockPlaque draw the pixel art
## and the text; the face and the liquid are shader surfaces here. Presentation
## only: it reads the authority's vitals, effects and entity by their revisions.

const Clock = preload("res://scripts/gameplay/time_system.gd")
const UiScale = preload("res://scripts/presentation/duskroot_ui_scale.gd")
const Fade = preload("res://scripts/presentation/duskroot_ui_fade_controller.gd")
const VIAL_SHADER = preload("res://art/shaders/ui/dr_ui_vial.gdshader")
const FACE_SHADER = preload("res://art/shaders/ui/dr_ui_hud_face.gdshader")
const MARGIN := 16
## A vital at or below this fraction flashes (and low health plays a heartbeat).
const LOW_FRACTION := 0.25
const FACING_LABELS := {
	"north":"HUD_FACING_N", "north-east":"HUD_FACING_NE", "east":"HUD_FACING_E", "south-east":"HUD_FACING_SE",
	"south":"HUD_FACING_S", "south-west":"HUD_FACING_SW", "west":"HUD_FACING_W", "north-west":"HUD_FACING_NW"
}
## Health, rift energy, stamina (also the colour of damage on the player).
const BAR_COLOURS := [Color("d93b55"),Color("26c7a3"),Color("587fff")]
enum Corner { TOP_LEFT, TOP_RIGHT, BOTTOM_LEFT, BOTTOM_RIGHT }
## The portrait's clips and where the face lies in a frame of the figure
## (texels from the frame's corner; Rifthollow runtime v6, 192 px frames).
const PORTRAIT_CLIP := "idle_south"
const HURT_CLIP := "hurt_south"
## The medallion shows FACE_TEXELS of the frame across (head and shoulders;
## user 2026-10-11: the face alone was too close to tell the figure), two
## screen pixels per texel at HUD factor 2.
const FACE_ORIGIN := Vector2(60,50)
const FACE_TEXELS := 72.0
## How the liquid is stirred (0..1): a kick per change and per share of the
## vital changed, a floor while the body moves faster than MOVE_SPEED (m/s),
## and what calms per second.
const AGITATION_KICK := 0.3
const AGITATION_PER_SHARE := 6.0
const MOVE_AGITATION := 0.3
const MOVE_SPEED := 0.5
const AGITATION_CALM := 0.9
## The liquid's shader takes an agitation in these steps.
const AGITATION_STEPS := 16.0
## The vials rock out of step with each other, and the experience bar with them.
const VIAL_PHASE := 1.3
const XP_PHASE := 4.1
## From this distance to the origin (m) the plaque shows whole coordinates.
const PLACE_DECIMAL_LIMIT := 1000.0

var owner_app: Node
var player: Node
var corner := Corner.BOTTOM_LEFT
var output_layer: CanvasLayer
## The vitals panel (its rectangle is what the mode wheel steps aside for).
var output: Control
var art: HudVitalsArt
var plaque: HudClockPlaque
var face: TextureRect
var face_material: ShaderMaterial
var vials: Array[ColorRect] = []
## The experience bar's liquid (user 2026-10-15), over the art's frame.
var xp_fill: TextureRect
var pixel_scale := 2
## The plaque's own pixels per HUD unit (its size is set apart).
var plaque_scale := 2
## The player's sizes of the panel and of the plaque (1.0 = 100 %; user
## 2026-10-16, through HudScaleSettingsAdapter).
var vitals_size: float = 1.0: set = set_vitals_size
var clock_size: float = 1.0: set = set_clock_size
var last_state: Dictionary = {}
var active_night_factor := 0.0
var fade_controller := Fade.new()
## How much of the HUD shows beside its own fades (1 whole): an ult's cinema
## bars fade it out (UltCinema, user 2026-10-18).
var veil := 1.0
var hover_rect := Rect2()
var entity_revision_seen := -1
var element_seen := ""
var layout_updates := 0
var _seen_level := -1
var _seen_xp := -1
var _shares: Array[float] = [-1.0,-1.0,-1.0]
var _agitation: Array[float] = [0.0,0.0,0.0]
var _agitation_sent: Array[float] = [-1.0,-1.0,-1.0]
var _xp_share := -1.0
var _xp_agitation := 0.0
var _xp_agitation_sent := -1.0
var _portrait_frames: SpriteFrames
var _clip := ""
var _frame := 0
var _frame_time := 0.0
var _last_night_factor := -1.0
var _last_glow_pulse := -1.0
var _last_glow_tuning: Dictionary = {}
var _layout_queued := false

func configure(app: Node, followed_player: Node) -> void:
	owner_app = app
	player = followed_player
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	build()

func build() -> void:
	# This layer opts the HUD out of the logical canvas stretch: it is drawn
	# in physical pixels times the HUD factor.
	output_layer = CanvasLayer.new()
	output_layer.name = "HudPixelOutput"
	output_layer.layer = 110
	add_child(output_layer)
	output = Control.new()
	output.name = "VitalsPanel"
	output.mouse_filter = Control.MOUSE_FILTER_IGNORE
	output.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	output_layer.add_child(output)
	face = TextureRect.new()
	face.name = "Face"
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	face.visible = false
	face_material = ShaderMaterial.new()
	face_material.shader = FACE_SHADER
	face.material = face_material
	output.add_child(face)
	for index in BAR_COLOURS.size():
		var vial := ColorRect.new()
		vial.name = ["Health","RiftEnergy","Stamina"][index]
		vial.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var liquid := ShaderMaterial.new()
		liquid.shader = VIAL_SHADER
		liquid.set_shader_parameter("liquid",BAR_COLOURS[index])
		liquid.set_shader_parameter("phase",float(index)*VIAL_PHASE)
		# Its temper (health, rift energy, stamina) and its symbol, etched in
		# the glass (user 2026-10-14); a missing symbol leaves the glass clear.
		liquid.set_shader_parameter("kind",index)
		var symbol := HudParts.part(HudParts.VITALS[index])
		liquid.set_shader_parameter("symbol",symbol)
		liquid.set_shader_parameter("has_symbol",symbol!=null)
		vial.material = liquid
		output.add_child(vial)
		vials.append(vial)
	art = HudVitalsArt.new()
	art.name = "Art"
	output.add_child(art)
	# The experience bar's liquid stands over the art's frame, tinted by the
	# element (apply_entity_projection); missing art leaves it hidden.
	xp_fill = TextureRect.new()
	xp_fill.name = "Experience"
	xp_fill.texture = BarParts.part(BarParts.XP_FILL)
	xp_fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	xp_fill.stretch_mode = TextureRect.STRETCH_SCALE
	xp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_fill.material = BarParts.liquid(HudVitalsArt.PAPER,false,XP_PHASE)
	art.add_child(xp_fill)
	plaque = HudClockPlaque.new()
	plaque.name = "ClockPlaque"
	output_layer.add_child(plaque)
	visibility_changed.connect(sync_visibility)
	connect_viewport_layout_signal()
	request_layout()
	sync_visibility()

func connect_viewport_layout_signal() -> void:
	var viewport := get_viewport()
	if viewport==null:
		call_deferred("connect_viewport_layout_signal")
		return
	if not viewport.size_changed.is_connected(request_layout):
		viewport.size_changed.connect(request_layout)
	# configure/build runs before app adds this Control to the tree. Its initial
	# request_layout was ignored; do not rely on a later window resize/corner edit.
	request_layout()

func sync_visibility() -> void:
	if output_layer == null:
		return
	output_layer.visible = is_visible_in_tree()
	fade_controller.reset_fade()
	output.modulate.a = veil
	if plaque!=null: plaque.modulate.a = veil

func update_hover(pointer: Vector2, delta: float) -> void:
	fade_controller.set_hovered(hover_rect.has_point(pointer))
	output.modulate.a = fade_controller.advance(delta)*veil
	if plaque!=null: plaque.modulate.a = veil

func _process(delta: float) -> void:
	if not is_inside_tree() or not is_visible_in_tree():
		return
	# Viewport mouse is logical; convert once into our physical HUD space.
	var pointer := get_viewport().get_stretch_transform()*get_viewport().get_mouse_position()
	update_hover(pointer,delta)
	sync_portrait_effects()
	_step_portrait(delta)
	_step_liquid(delta)

func request_layout() -> void:
	if _layout_queued or not is_inside_tree():
		return
	_layout_queued = true
	call_deferred("_flush_layout")

func _flush_layout() -> void:
	_layout_queued = false
	apply_layout()

func apply_layout() -> void:
	if output == null or not is_inside_tree():
		return
	# Invert root stretch for this CanvasLayer only: one HUD unit is a whole
	# number of physical pixels.
	UiScale.apply_layer(output_layer,get_viewport())
	var screen := Vector2(UiScale.render_size(get_viewport()))
	# The panel and the plaque grow with the screen (user 2026-10-14), each
	# at the player's size for it (user 2026-10-16).
	pixel_scale = UiScale.vitals_scale(Vector2i(screen),HudVitalsArt.SIZE.x,MARGIN,vitals_size)
	plaque_scale = UiScale.vitals_scale(Vector2i(screen),HudClockPlaque.SIZE.x,MARGIN,clock_size)
	var p := float(pixel_scale)
	var right := corner == Corner.TOP_RIGHT or corner == Corner.BOTTOM_RIGHT
	var top := corner == Corner.TOP_LEFT or corner == Corner.TOP_RIGHT
	output.size = HudVitalsArt.SIZE*p
	output.position = Vector2(screen.x-output.size.x-MARGIN if right else MARGIN, MARGIN if top else screen.y-output.size.y-MARGIN).round()
	hover_rect = Rect2(output.position,output.size)
	art.pixel = pixel_scale
	art.size = output.size
	art.queue_redraw()
	face.size = Vector2.ONE*HudVitalsArt.FACE*p
	face.position = (HudVitalsArt.HUB_CENTRE-Vector2.ONE*HudVitalsArt.FACE*0.5).floor()*p
	for index in vials.size():
		vials[index].size = Vector2.ONE*HudVitalsArt.VIAL*p
		vials[index].position = ((HudVitalsArt.VIAL_CENTRES[index] as Vector2)-Vector2.ONE*HudVitalsArt.VIAL*0.5)*p
	var xp := HudVitalsArt.xp_fill_rect()
	xp_fill.visible = xp.has_area() and xp_fill.texture!=null
	xp_fill.position = xp.position*p
	xp_fill.size = xp.size*p
	# The plaque keeps the top right corner; it steps to the left one when
	# the player moved the vitals there.
	plaque.pixel = plaque_scale
	plaque.size = HudClockPlaque.SIZE*float(plaque_scale)
	plaque.position = Vector2(MARGIN if corner==Corner.TOP_RIGHT else screen.x-plaque.size.x-MARGIN,MARGIN).round()
	# On a screen too narrow for both in one row it hangs under the panel.
	if Rect2(plaque.position,plaque.size).intersects(hover_rect):
		plaque.position = Vector2(output.position.x+(output.size.x-plaque.size.x if right else 0.0),output.position.y+output.size.y+MARGIN).round()
	plaque.queue_redraw()
	layout_updates += 1

func set_vitals_size(value: float) -> void:
	vitals_size = value
	request_layout()

func set_clock_size(value: float) -> void:
	clock_size = value
	request_layout()

func set_corner(value: int) -> void:
	corner = clampi(value,Corner.TOP_LEFT,Corner.BOTTOM_RIGHT)
	request_layout()

func refresh(world: RefCounted, session: Node) -> void:
	if world == null or session == null or player == null:
		return
	var at: Vector3 = player.position
	visible = bool(owner_app.started) and not bool(owner_app.menu_open)
	active_night_factor = Clock.night_factor(int(world.state.minute))
	plaque.show_texts("%s · %s" % [DuskrootLocale.t("HUD_DAY") % int(world.state.day),Clock.time_label(int(world.state.minute))],
		DuskrootLocale.t(str(FACING_LABELS.get(str(player.facing),"HUD_FACING_S"))),_place_text(at))
	var vitals: PlayerVitalsState = world.player_vitals(player.actor_id) if world.has_method("player_vitals") else null
	if vitals!=null and last_state.get("vitals_revision",-1)!=vitals.revision:
		_show_vital(0,vitals.health,vitals.health_max)
		_show_vital(1,vitals.rift_energy,vitals.rift_energy_max)
		_show_vital(2,vitals.stamina,vitals.stamina_max)
		art.queue_redraw()
	last_state["vitals_revision"] = vitals.revision if vitals!=null else -1
	var running: StatusEffects = world.player_effects(player.actor_id) if world.has_method("player_effects") else null
	art.show_effects(running.shown() if running!=null else [])
	var record: Entity = world.player_entity(player.actor_id) if world.has_method("player_entity") else null
	if record!=null and (record.entity_revision!=entity_revision_seen or record.primary_element!=element_seen):
		apply_entity_projection(PlayerEntity.projection(record))
		entity_revision_seen = record.entity_revision
		element_seen = record.primary_element

## The coordinates for the plaque: with a decimal while they fit, whole
## numbers far from the origin.
func _place_text(at: Vector3) -> String:
	if maxf(absf(at.x),maxf(absf(at.y),absf(at.z)))<PLACE_DECIMAL_LIMIT:
		return "%s · %s · %s" % [DuskrootLocale.decimal(at.x,1),DuskrootLocale.decimal(at.y,1),DuskrootLocale.decimal(at.z,1)]
	return "%d · %d · %d" % [roundi(at.x),roundi(at.y),roundi(at.z)]

## One vial: its level, its amount, a stir by how much it changed; a drop of
## health makes the portrait flinch.
func _show_vital(index: int, amount: float, most: float) -> void:
	var share := clampf(amount/most,0.0,1.0) if most>0.0 and is_finite(amount) else 0.0
	var before := _shares[index]
	if before>=0.0 and not is_equal_approx(before,share):
		_agitation[index] = minf(1.0,_agitation[index]+AGITATION_KICK+absf(share-before)*AGITATION_PER_SHARE)
		if index==0 and share<before: _play_portrait(HURT_CLIP)
	_shares[index] = share
	var liquid := vials[index].material as ShaderMaterial
	liquid.set_shader_parameter("level",share)
	liquid.set_shader_parameter("low",1.0 if share>0.0 and share<=LOW_FRACTION else 0.0)
	art.amounts[index] = "%d/%d" % [ceili(amount),roundi(most)]

## The liquid calms by itself and is kept stirred while the body moves.
func _step_liquid(delta: float) -> void:
	var moving: bool = player!=null and player is CharacterBody3D and (player as CharacterBody3D).velocity.length()>MOVE_SPEED
	for index in vials.size():
		_agitation[index] = maxf(MOVE_AGITATION if moving else 0.0,_agitation[index]-AGITATION_CALM*delta)
		var stepped := roundf(_agitation[index]*AGITATION_STEPS)/AGITATION_STEPS
		if is_equal_approx(stepped,_agitation_sent[index]): continue
		_agitation_sent[index] = stepped
		(vials[index].material as ShaderMaterial).set_shader_parameter("agitation",stepped)
	if xp_fill==null: return
	_xp_agitation = maxf(MOVE_AGITATION if moving else 0.0,_xp_agitation-AGITATION_CALM*delta)
	var xp_stepped := roundf(_xp_agitation*AGITATION_STEPS)/AGITATION_STEPS
	if not is_equal_approx(xp_stepped,_xp_agitation_sent):
		_xp_agitation_sent = xp_stepped
		(xp_fill.material as ShaderMaterial).set_shader_parameter("agitation",xp_stepped)

## Level, XP and the element accent (level text, XP bar).
func apply_entity_projection(view: Dictionary) -> void:
	if view.is_empty() or art==null: return
	_progress_sound(int(view.level),int(view.xp))
	art.accent = view.palette.get("hud",HudVitalsArt.PAPER)
	art.level = int(view.level)
	var next := int(view.xp_next)
	var share := 1.0 if next<=0 else clampf(float(view.xp)/float(next),0.0,1.0)
	# Experience gained stirs the bar's liquid like a vial's.
	if _xp_share>=0.0 and not is_equal_approx(share,_xp_share):
		_xp_agitation = minf(1.0,_xp_agitation+AGITATION_KICK+absf(share-_xp_share)*AGITATION_PER_SHARE)
	_xp_share = share
	var liquid := xp_fill.material as ShaderMaterial
	liquid.set_shader_parameter("level",share)
	liquid.set_shader_parameter("tint",art.accent)
	art.queue_redraw()

## The experience bar's share as its liquid shows it (-1 before the first projection).
func xp_share() -> float:
	return _xp_share

## A closed world forgets its progress, so the next one starts silent.
func forget_progress() -> void:
	_seen_level = -1
	_seen_xp = -1
	_shares = [-1.0,-1.0,-1.0]
	_xp_share = -1.0
	# Another world may stand at the same revisions with other values.
	last_state.clear()
	entity_revision_seen = -1

## Level-up and XP chimes; the first projection of a session stays silent.
func _progress_sound(level: int, xp: int) -> void:
	var audio: AudioDirector = owner_app.audio if owner_app!=null else null
	if audio!=null and _seen_level>=0:
		if level>_seen_level: audio.play(&"sfx_note_level_up")
		elif xp>_seen_xp: audio.play(&"sfx_note_xp")
	_seen_level = level
	_seen_xp = xp

# --- The portrait ------------------------------------------------------------------

## Starts `clip` of the figure's frames in the portrait (nothing when the
## figure has no such clip).
func _play_portrait(clip: String) -> void:
	if _portrait_frames==null or not _portrait_frames.has_animation(clip) or _portrait_frames.get_frame_count(clip)<1: return
	_clip = clip
	_frame = 0
	_frame_time = 0.0
	_show_portrait_frame()

## The portrait plays the figure's own idle at its own pace; a flinch runs
## once and returns to it. A figure with new frames (another runtime) starts
## over; one without the idle clip shows no face.
func _step_portrait(delta: float) -> void:
	var frames: SpriteFrames = player.visual.sprite_frames if player!=null and player.get("visual")!=null else null
	if frames!=_portrait_frames:
		_portrait_frames = frames
		_clip = ""
		face.visible = false
		_play_portrait(PORTRAIT_CLIP)
	if _portrait_frames==null or _clip.is_empty(): return
	var pace := _portrait_frames.get_animation_speed(_clip)
	if pace<=0.0: return
	_frame_time += delta
	var length := _portrait_frames.get_frame_duration(_clip,_frame)/pace
	if _frame_time<length: return
	_frame_time -= length
	_frame += 1
	if _frame>=_portrait_frames.get_frame_count(_clip):
		if _clip!=PORTRAIT_CLIP:
			_play_portrait(PORTRAIT_CLIP)
			return
		_frame = 0
	_show_portrait_frame()

func _show_portrait_frame() -> void:
	var texture := _portrait_frames.get_frame_texture(_clip,_frame)
	if texture==null:
		face.visible = false
		return
	# A frame packed in an atlas is read from its region there.
	var corner_at := FACE_ORIGIN
	var source: Texture2D = texture
	if texture is AtlasTexture and (texture as AtlasTexture).atlas!=null:
		corner_at += (texture as AtlasTexture).region.position
		source = (texture as AtlasTexture).atlas
	var extent := Vector2(source.get_size())
	face.texture = source
	face_material.set_shader_parameter("portrait_crop",Vector4(corner_at.x/extent.x,corner_at.y/extent.y,FACE_TEXELS/extent.x,FACE_TEXELS/extent.y))
	face_material.set_shader_parameter("grid",FACE_TEXELS)
	face.visible = true

func sync_portrait_effects(force: bool = false) -> void:
	if player == null or face_material == null or player.get("glow")==null:
		return
	var pulse := float(player.glow.pulse)
	if force or not is_equal_approx(_last_night_factor,active_night_factor):
		face_material.set_shader_parameter("night_factor",active_night_factor)
		_last_night_factor = active_night_factor
	if force or not is_equal_approx(_last_glow_pulse,pulse):
		face_material.set_shader_parameter("glow_pulse",pulse)
		_last_glow_pulse = pulse
	if player.glow.tuning is Dictionary and (force or _last_glow_tuning!=player.glow.tuning):
		var tuning: Dictionary = player.glow.tuning
		for key: String in ["colour","body_colour","core_tint","body_tint"]:
			var uniform_name := "glow_colour" if key == "colour" else key
			if tuning.has(key):
				face_material.set_shader_parameter(uniform_name,tuning[key])
		_last_glow_tuning = tuning.duplicate(true)
