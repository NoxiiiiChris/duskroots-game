## Frozen for the ground effects' window A/B (tests/capture_ground_effects_look.gd):
## SlagPuddle as it was at 5b2251f, the commit before package 6b, without its class
## name; its constructor is an instance method and it binds the other frozen
## classes by path.
extends Node3D
## Burning slag puddle of the Glutkaefer's Magma-Ausschuettung (user decisions
## 2026-09-29, values "haerter"): lies SECONDS on the ground; a player inside
## burns (BURN_DPS) and is slowed (SLOW) through the authority's status effects,
## refreshed while they stand in it. The look is a flat pixel sprite
## generated here (dark slag rim, glowing cracks that pulse in steps); it
## sizzles while it lies (A8, a loop anchored to it).

const SECONDS := 4.0
const SOUND := &"sfx_cr_glut_puddle_loop"
const RADIUS := 1.1
## How the ground answers the slag splatting down (Footfalls weight).
const SPLAT_WEIGHT := 1.5
const BURN_DPS := 6.5
const SLOW := 0.4
## Effects are refreshed this long each time, so leaving ends them soon.
const REFRESH := 0.5
const TEXELS := 36
## Look: the ragged rim (radius share, wobble, lobes, jitter), the ember ring
## width and the hot core radius (shares of the radius).
const RIM := 0.82
const RIM_WOBBLE := 0.12
const RIM_LOBES := 5.0
const RIM_JITTER := 0.4
const EMBER_RING := 0.12
const CORE_RADIUS := 0.22
const CORE_HOT_SHARE := 0.6
## Forked glowing cracks: count, length (texels), bend per step (rad) and
## how many steps glow before they cool to embers.
const CRACKS := 6
const CRACK_STEPS := 14
const CRACK_BEND := 0.5
const CRACK_HOT_STEPS := 9
## The sprite lies this far above the ground (no z-fighting with the terrain).
const LIFT := 0.03
const PULSE_STEPS := 3
const PULSE_HZ := 1.5
const FADE_SECONDS := 0.6
## The picture's seed reads its place in these units a metre (centimetres).
const SEED_UNITS_PER_M := 100.0
const SLAG := Color8(34,26,24)
const EMBER := Color8(160,50,24)
const GLOW := Color8(255,140,50)
const CORE := Color8(255,214,120)

var player: CharacterBody3D
var authority: DuskrootWorld
## This puddle's reach (m), its seconds on the ground and the share of the
## burn it deals (configure; the Glutkaefer's slag is the constants above).
var radius := RADIUS
var seconds := SECONDS
var strength := 1.0
var age := 0.0
## Seconds until the effects on the player need a refresh.
var refresh_in := 0.0
var sprite := Sprite3D.new()

## `reach`, `lasting` and `burn_share` make a smaller, shorter, weaker one
## (the embers a flame Slime's lunge leaves): such a puddle is configured
## before it enters the tree, where its sprite takes its size.
func configure(local_player: CharacterBody3D, world_authority: DuskrootWorld, reach: float = RADIUS, lasting: float = SECONDS, burn_share: float = 1.0) -> void:
	player = local_player
	authority = world_authority
	radius = reach
	seconds = lasting
	strength = burn_share

func _ready() -> void:
	# Its picture once its spawner has placed it (the spawners place it right
	# after it enters): the picture's seed is its place.
	_paint.call_deferred()
	sprite.pixel_size = radius*2.0/float(TEXELS)
	sprite.rotation_degrees = Vector3(-90.0,0.0,0.0)
	sprite.position.y = LIFT
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sprite.shaded = false
	add_child(sprite)
	var audio := AudioDirector.of(self)
	if audio!=null: audio.start_loop(_sound_key(),SOUND,self)

func _exit_tree() -> void:
	var audio := AudioDirector.of(self)
	if audio!=null: audio.stop_loop(_sound_key())

func _sound_key() -> StringName:
	return StringName("slag_puddle_%d" % get_instance_id())

func _paint() -> void:
	sprite.texture = ImageTexture.create_from_image(_image())

## The seed of its picture: where it lies, in whole centimetres (the same on
## every host and in every run; an instance id moved with every object made
## before it, user 2026-10-17).
func picture_seed() -> int:
	return hash(Vector3i((global_position*SEED_UNITS_PER_M).round()))

## Round puddle: slag body, ember ring, forked glowing cracks and a hot core.
func _image() -> Image:
	var image := Image.create(TEXELS,TEXELS,false,Image.FORMAT_RGBA8)
	var random := RandomNumberGenerator.new()
	random.seed = picture_seed()
	var centre := Vector2(TEXELS,TEXELS)*0.5
	for y in range(TEXELS):
		for x in range(TEXELS):
			var d := (Vector2(x,y)+Vector2(0.5,0.5)-centre).length()/(TEXELS*0.5)
			var edge := RIM+RIM_WOBBLE*sin(atan2(y-centre.y,x-centre.x)*RIM_LOBES+random.randf()*RIM_JITTER)
			if d>edge: continue
			var colour := SLAG if d>edge-EMBER_RING else EMBER
			if d<CORE_RADIUS: colour = CORE if random.randf()<CORE_HOT_SHARE else GLOW
			image.set_pixel(x,y,colour)
	for crack in range(CRACKS):
		var angle := TAU*float(crack)/float(CRACKS)+random.randf()*CRACK_BEND
		var at := centre
		for step in range(CRACK_STEPS):
			at += Vector2(cos(angle),sin(angle))
			angle += random.randf_range(-CRACK_BEND,CRACK_BEND)
			var px := Vector2i(at)
			if px.x<0 or px.y<0 or px.x>=TEXELS or px.y>=TEXELS or image.get_pixelv(px).a==0.0: break
			image.set_pixelv(px,GLOW if step<CRACK_HOT_STEPS else EMBER)
	return image

func _physics_process(delta: float) -> void:
	age += delta
	if age>=seconds:
		queue_free()
		return
	# The sizzle fades out with the sprite (FADE_SECONDS).
	if age>=seconds-FADE_SECONDS:
		var audio := AudioDirector.of(self)
		if audio!=null and audio.is_looping(_sound_key()): audio.stop_loop(_sound_key())
	refresh_in -= delta
	if authority==null or not is_instance_valid(player) or refresh_in>0.0: return
	# On the same level only (a jump over it or a floor above stays safe);
	# the effects are renewed halfway through their REFRESH, not every tick.
	var offset := player.global_position-global_position
	if Vector2(offset.x,offset.z).length()<=radius and absf(offset.y)<=MobFooting.CLIMB:
		authority.apply_effect(player.actor_id,"burn",REFRESH,BURN_DPS*strength,"slag_puddle")
		authority.apply_effect(player.actor_id,"slag",REFRESH,SLOW,"slag_puddle")
		refresh_in = REFRESH*0.5

func _process(_delta: float) -> void:
	var pulse := floorf((0.5+0.5*sin(age*TAU*PULSE_HZ))*PULSE_STEPS)/PULSE_STEPS
	var fade := clampf((seconds-age)/FADE_SECONDS,0.0,1.0)
	sprite.modulate = Color(1.0+0.35*pulse,1.0+0.15*pulse,1.0,fade)
