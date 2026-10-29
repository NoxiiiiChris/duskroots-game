class_name PlayerFigure
extends RefCounted
## The player's figure as it is drawn, moved out of player.gd (2026-10-10,
## player simulation plan P6): the sprite's build, the see-through outline
## behind walls, the ground blob shadow, the sprite depth radius, the
## dissolve's look and the idle breathing. Presentation only. It reads the
## body's place, whether it stands and its jump phase (for the shadow) and
## writes the sprite's transform and materials, never the body's movement.
## In the physics tick the shadow follows after the body has moved; the
## breathing, the sprite's place and the outline close the tick.

const AssetCatalog := preload("res://scripts/assets/asset_loader.gd")
## Sprite depth rule (A4): the default sprite look plus depth that never sinks
## into walls or objects behind the figure; radius = the body capsule.
const SPRITE_SHADER := preload("res://art/shaders/character/dr_character_sprite.gdshader")
const OCCLUDED_SHADER := preload("res://art/shaders/character/dr_character_occluded.gdshader")
## Farthest drop the ground blob shadow follows (m).
const SHADOW_REACH := 6.0
## The faintest step of that shadow while the body flies (ContactShadow.FADES).
const FLIGHT_SHADOW_FADE := 1
const IDLE_BREATH_CYCLES_PER_SECOND := 0.32
## The optical recoil (spells improvement plan, package 4a; user 2026-10-21):
## as a projectile leaves the hand the drawing jolts this many whole texels on
## screen against the shot and steps home on the beat over RECOIL_BEATS
## beats. Only the sprite's offset on its pivot moves; the body, its physics
## and the ground shadow stay.
const RECOIL_TEXELS := 2.0
const RECOIL_BEATS := 2

## The owning player (player.gd has no class_name, so it stays untyped).
var player
var outline: AnimatedSprite3D
var sprite_material: ShaderMaterial
var occluded_material: ShaderMaterial
var idle_breath_elapsed := 0.0
var _asset_error_reported := false
## The sprite's offset on its pivot (AssetCatalog.apply_pivot), the recoil's
## direction on screen, its beats left and the time left in its beat (s).
var pivot_offset := Vector2.ZERO
var _recoil_screen := Vector2.ZERO
var _recoil_beats := 0
var _recoil_beat_left := 0.0

func _init(owner: CharacterBody3D) -> void:
	player = owner

## The sprite, its sun shadow and the ground shadow, children of the body.
func build_sprite() -> void:
	player.visual = AnimatedSprite3D.new()
	player.visual.sprite_frames = player.shared_sprite_frames()
	player.visual_assets_ready = has_required_assets()
	if player.visual_assets_ready:
		player.visual.animation = "idle_south"
		player.visual.play(player.visual.animation)
	else:
		report_missing_assets_once()
		player.visual.visible = false
	player.visual.pixel_size = AssetCatalog.render_pixel_size("characters",player.CHARACTER_ID,player.VISUAL_LOGICAL_HEIGHT)
	player.visual.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	AssetCatalog.apply_pivot(player.visual,"characters",player.CHARACTER_ID)
	pivot_offset = player.visual.offset
	player.visual.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	player.visual.no_depth_test = false
	player.visual.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	player.visual.flip_h = false
	sprite_material = ShaderMaterial.new()
	sprite_material.shader = SPRITE_SHADER
	sprite_material.set_shader_parameter("depth_radius",player.SPRITE_DEPTH_RADIUS)
	player.visual.material_override = sprite_material
	player.add_child(player.visual)
	# Real sun/moon shadow from a camera-yaw twin (no self-shadowed half),
	# growing out of a small contact shadow at the feet.
	SpriteSunShadow.attach(player.visual)
	player.contact_shadow = ContactShadow.create(Vector2(0.62,0.3))
	player.add_child(player.contact_shadow)

## The see-through outline, the last of the body's sprites.
func build_outline() -> void:
	outline = AnimatedSprite3D.new()
	outline.sprite_frames = player.visual.sprite_frames
	if player.visual_assets_ready:
		outline.animation = player.visual.animation
		outline.play(player.visual.animation)
	outline.pixel_size = player.visual.pixel_size
	outline.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	outline.position = player.visual.position
	outline.offset = player.visual.offset
	outline.texture_filter = player.visual.texture_filter
	# Only the part really behind something shows (inverted depth test).
	occluded_material = ShaderMaterial.new()
	occluded_material.shader = OCCLUDED_SHADER
	occluded_material.set_shader_parameter("depth_radius",player.SPRITE_DEPTH_RADIUS)
	outline.material_override = occluded_material
	outline.visible = true
	outline.stop()
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	player.add_child(outline)

func has_required_assets() -> bool:
	if player.visual == null or player.visual.sprite_frames == null:
		return false
	for direction: String in player.DIRECTIONS:
		var clip := "idle_"+direction
		if not player.visual.sprite_frames.has_animation(clip) or player.visual.sprite_frames.get_frame_count(clip)<1 or player.visual.sprite_frames.get_frame_texture(clip,0)==null:
			return false
	return true

func report_missing_assets_once() -> void:
	if _asset_error_reported:
		return
	_asset_error_reported = true
	push_error("Player asset '%s' is missing required directional idle frames; rendering is disabled safely." % player.CHARACTER_ID)

## The blob shadow stays on the ground under the player (A4 shadow decision
## 2026-09-27): airborne it lies where the feet will land and shrinks and
## fades in steps with the height; beyond SHADOW_REACH it is gone. In flight
## it marks the ground under the body down to the flight's reach, never
## fainter than its middle step (user 2026-10-29: a marker on the ground).
func update_contact_shadow() -> void:
	if player.contact_shadow==null: return
	if player.grounded() and (not player.jump_active or player.jump_windup):
		player.contact_shadow.visible = true
		player.contact_shadow.position.y = 0.03
		player.contact_shadow.follow(0.0)
		return
	var from: Vector3 = player.global_position+Vector3.UP*0.1
	var flying: bool = player.flight.active
	var query := PhysicsRayQueryParameters3D.create(from,from+Vector3.DOWN*(PlayerFlight.GROUND_REACH if flying else SHADOW_REACH),PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES,[player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	player.contact_shadow.visible = not hit.is_empty()
	if hit.is_empty(): return
	var ground: Vector3 = hit.position
	player.contact_shadow.global_position.y = ground.y+0.03
	player.contact_shadow.follow(player.global_position.y-ground.y,FLIGHT_SHADOW_FADE if flying else ContactShadow.FADES.size()-1)

func sync_occlusion() -> void:
	if not player.visual_assets_ready or outline==null or player.visual==null:
		return
	outline.animation = player.visual.animation
	outline.set_frame_and_progress(player.visual.frame,player.visual.frame_progress)
	if sprite_material!=null and player.visual.sprite_frames.has_animation(player.visual.animation) and player.visual.frame<player.visual.sprite_frames.get_frame_count(player.visual.animation):
		var frame_texture: Texture2D = player.visual.sprite_frames.get_frame_texture(player.visual.animation,player.visual.frame)
		sprite_material.set_shader_parameter("sprite_texture",frame_texture)
		occluded_material.set_shader_parameter("sprite_texture",frame_texture)

## The ground cover's height where the player stands (GroundCoverField):
## the see-through silhouette shows only where what hides the body rises
## above it, so feet in grass, reeds or snow never shine through it.
func set_cover_height(metres: float) -> void:
	if occluded_material!=null: occluded_material.set_shader_parameter("floor_metres",metres)

## Sprite depth radius (A4 depth rule): lying in a bed the body reaches half
## the bed toward the camera, so the bed does not hide the legs.
func set_depth_radius(radius: float) -> void:
	for material: ShaderMaterial in [sprite_material,occluded_material,player.glow.material]:
		if material!=null: material.set_shader_parameter("depth_radius",radius)

## Whether the figure floats (its swim clips' baked waterline foams and
## laps: dr_character_sprite.gdshader, W0).
func set_afloat(on: bool) -> void:
	if sprite_material!=null: sprite_material.set_shader_parameter("afloat",on)

## The dissolve's look on the sprite; the outline hides meanwhile.
func show_dissolve(amount: float) -> void:
	sprite_material.set_shader_parameter("dissolve",amount)
	outline.visible = amount<=0.0

func idle_breath_scale(elapsed: float) -> Vector3:
	var breath := maxf(0.0,sin(elapsed*TAU*IDLE_BREATH_CYCLES_PER_SECOND))
	return Vector3.ONE*(1.0+breath*0.012)

func breathe(delta: float, idle: bool) -> void:
	# Authored breathing pixels already contain the motion; never scale them again.
	if player.has_directional_clip("idle") and player.visual.sprite_frames.get_frame_count("idle_"+player.facing)>1:
		player.visual.scale = Vector3.ONE
		idle_breath_elapsed = 0.0
		return
	if idle:
		idle_breath_elapsed += delta
		player.visual.scale = idle_breath_scale(idle_breath_elapsed)
	else:
		idle_breath_elapsed = 0.0
		player.visual.scale = Vector3.ONE

## Where the sprite stands on the body this step (the edge sit's lip, the
## swimmer's float), a recoil's jolt on its pivot over `delta` (s; the
## body's step, PhysicsRate.player_steps); the ground shadow stays under it.
func place(offset: Vector3, delta: float = -1.0) -> void:
	player.visual.rotation = Vector3.ZERO
	player.visual.position = offset
	_step_recoil(delta if delta>=0.0 else player.get_physics_process_delta_time())
	player.visual.offset = pivot_offset+recoil_texels()
	player.contact_shadow.position.x = offset.x
	player.contact_shadow.position.z = offset.z

## The drawing jolts against a shot along `heading` (a world direction; its
## height ignored); the next places step it home.
func recoil(heading: Vector3) -> void:
	var screen := CardinalFacing.world_to_screen(Vector3(heading.x,0.0,heading.z))
	if screen.length_squared()<0.0001: return
	_recoil_screen = -screen.normalized()
	_recoil_beats = RECOIL_BEATS
	_recoil_beat_left = PlayerStride.BEAT_S

## The recoil's jolt now (texels on the sprite's offset, y up): whole texels,
## fewer each beat, none once it is over.
func recoil_texels() -> Vector2:
	if _recoil_beats<=0: return Vector2.ZERO
	var screen := (_recoil_screen*RECOIL_TEXELS*float(_recoil_beats)/float(RECOIL_BEATS)).round()
	return Vector2(screen.x,-screen.y)

## The recoil `delta` s on: one beat fewer each beat.
func _step_recoil(delta: float) -> void:
	if _recoil_beats<=0: return
	_recoil_beat_left -= delta
	while _recoil_beat_left<=0.0 and _recoil_beats>0:
		_recoil_beats -= 1
		_recoil_beat_left += PlayerStride.BEAT_S

## The outline takes the sprite's frame and place.
func sync_outline() -> void:
	sync_occlusion()
	outline.flip_h = false
	outline.rotation = Vector3.ZERO
	outline.scale = player.visual.scale
	outline.position = player.visual.position
	outline.offset = player.visual.offset
