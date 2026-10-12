class_name StatusFeedback
extends RefCounted
## Status effects shown on the player figure (user decision 2026-09-29: HUD
## icons + figure feedback; no screen filter): embers rise while burning, rime
## drifts while chilled, dark slag flecks at the feet in a slag puddle, dust
## kicks up while shoved, and pixel stars circle a stunned head (the stagger
## clip plays in player.gd). Sounds (A8): an effect that starts plays its own
## sound (START_SOUNDS), else the buff or debuff cue (a quiet effect, a light
## blow's nudge, has none); a buff that ends
## plays BUFF_OFF; LOOPS sound as long as their effect lasts. Effects running
## at the first update (a loaded save) start silently. Presentation only:
## reads StatusEffects.

## Seconds between bursts per effect, where on the figure (m above the feet)
## and the colours.
const FX := {
	"burn": {"preset":"embers","every":0.18,"height":0.8,"colours":[Color8(255,140,50),Color8(255,214,120),Color8(200,70,30)]},
	"chilled": {"preset":"rime","every":0.22,"height":1.3,"colours":[Color8(200,236,255),Color8(150,220,255),Color8(255,255,255)]},
	"slag": {"preset":"footstep","every":0.3,"height":0.05,"colours":[Color8(34,26,24),Color8(90,40,26)]},
	"webbed": {"preset":"footstep","every":0.25,"height":0.6,"colours":[Color8(232,222,196),Color8(178,170,150)]},
	"knockback": {"preset":"dust","every":0.08,"height":0.05,"colours":[Color8(150,132,104),Color8(118,100,78)]},
}
## Stars circling a stunned head: stepped orbit positions over the feet (the
## head top of the 3.4 m Rifthollow frame is at ~2.27 m).
const STAR_COUNT := 4
const STAR_HEIGHT := 2.35
const STAR_RADIUS := 0.32
const STAR_STEPS := 8
const STAR_STEP_SECONDS := 0.1
const STAR_COLOURS := [Color("fff2b0"),Color("ffd35a")]
## A 5 x 5 pixel star (plus shape with a bright centre).
const STAR_PIXELS := [Vector2i(2,0),Vector2i(1,1),Vector2i(2,1),Vector2i(3,1),Vector2i(0,2),Vector2i(1,2),Vector2i(3,2),
	Vector2i(4,2),Vector2i(1,3),Vector2i(2,3),Vector2i(3,3),Vector2i(2,4)]
const STAR_SIZE := 5
## Bursts scatter this far around the figure's axis (m).
const SPREAD := 0.25
const START_SOUNDS := {"chilled":&"sfx_ply_chilled","stagger":&"sfx_ply_stagger","knockback":&"sfx_ply_knockback"}
const BUFF_ON := &"sfx_ply_buff_on"
const BUFF_OFF := &"sfx_ply_buff_off"
const DEBUFF_ON := &"sfx_ply_debuff_on"
## Effect id -> loop sound (the AudioDirector loop key is LOOP_PREFIX + id).
const LOOPS := {"burn":&"sfx_ply_burn_loop"}
const LOOP_PREFIX := "status_"

var _timers: Dictionary = {}
var _stars: Array[Sprite3D] = []
var _star_time := 0.0
var _random := RandomNumberGenerator.new()
## Effect ids running at the last update; null before the first one.
var _running: Variant = null

func update(running: StatusEffects, figure: Node3D, pool: PixelParticles, delta: float) -> void:
	if running==null or figure==null or pool==null: return
	_sounds(running,AudioDirector.of(figure))
	_update_stars(running.has("stagger") and figure.figure_dissolve<=0.0,figure,delta)
	for id: String in FX:
		if not running.has(id):
			_timers.erase(id)
			continue
		var left := float(_timers.get(id,0.0))-delta
		if left<=0.0:
			var fx: Dictionary = FX[id]
			var at := figure.global_position+Vector3(_random.randf_range(-SPREAD,SPREAD),float(fx.height),_random.randf_range(-SPREAD,SPREAD))
			pool.emit(str(fx.preset),at,fx.colours)
			left = float(fx.every)
		_timers[id] = left

func _sounds(running: StatusEffects, audio: AudioDirector) -> void:
	var now := {}
	for effect: Dictionary in running.effects:
		if not StatusEffects.quiet(str(effect.id)): now[str(effect.id)] = true
	if audio!=null and _running!=null:
		for id: String in now:
			if not (_running as Dictionary).has(id): audio.play(START_SOUNDS.get(id,BUFF_ON if _buff(id) else DEBUFF_ON))
		for id: String in _running:
			if not now.has(id) and _buff(id): audio.play(BUFF_OFF)
	if audio!=null:
		for id: String in LOOPS:
			var key := StringName(LOOP_PREFIX+id)
			if now.has(id) and not audio.is_looping(key): audio.start_loop(key,LOOPS[id])
			elif not now.has(id) and audio.is_looping(key): audio.stop_loop(key)
	_running = now

## A new world: effects running at its first update start silently again.
func reset() -> void:
	_running = null
	_timers.clear()
	_star_time = 0.0
	for star: Sprite3D in _stars:
		if is_instance_valid(star): star.queue_free()
	_stars.clear()

## The stars orbit over the head in stepped positions while stunned.
func _update_stars(stunned: bool, figure: Node3D, delta: float) -> void:
	if _stars.is_empty() and stunned: _build_stars(figure)
	_star_time = _star_time+delta if stunned else 0.0
	var step := int(_star_time/STAR_STEP_SECONDS)
	for index in range(_stars.size()):
		var star := _stars[index]
		if not is_instance_valid(star): continue
		star.visible = stunned
		if not stunned: continue
		var angle := TAU*float((step+index*STAR_STEPS/STAR_COUNT)%STAR_STEPS)/float(STAR_STEPS)
		star.position = Vector3(cos(angle)*STAR_RADIUS,STAR_HEIGHT,sin(angle)*STAR_RADIUS)

func _build_stars(figure: Node3D) -> void:
	var sprite := figure.get("visual") as SpriteBase3D
	for index in range(STAR_COUNT):
		var image := Image.create(STAR_SIZE,STAR_SIZE,false,Image.FORMAT_RGBA8)
		var colour: Color = STAR_COLOURS[index%STAR_COLOURS.size()]
		for pixel: Vector2i in STAR_PIXELS: image.set_pixelv(pixel,colour)
		image.set_pixel(STAR_SIZE>>1,STAR_SIZE>>1,Color.WHITE)
		var star := Sprite3D.new()
		star.name = "StunStar%d" % index
		star.texture = ImageTexture.create_from_image(image)
		star.pixel_size = sprite.pixel_size if sprite!=null else 1.0/32.0
		star.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		star.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		star.shaded = false
		star.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		star.visible = false
		figure.add_child(star)
		_stars.append(star)

static func _buff(id: String) -> bool:
	return bool((StatusEffects.DEFS.get(id,{}) as Dictionary).get("buff",false))
