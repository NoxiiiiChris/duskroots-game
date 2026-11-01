class_name GroundSlagLook
extends GroundEffectLook
## A slag puddle's picture (look mode `slag`; the Glutkaefer's slag, user
## 2026-09-29, and a flame Slime's embers): a flat pixel sprite generated from
## its place (a dark slag rim, an ember ring, forked glowing cracks and a hot
## core), its cracks pulsing in steps, fading out in its last seconds. Its
## light, where its spec gives one (user 2026-10-23: in its glow's colour,
## stepped with its pulse, fading with it, its reach growing with its
## owner's size), shines through the effects' light budget (EffectLights).

const TEXELS := 36
## The ragged rim (radius share, wobble, lobes, jitter), the ember ring width
## and the hot core radius (shares of the radius).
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
## Its pulse: steps, rate (Hz) and how much brighter red and green glow at its top.
const PULSE_STEPS := 3
const PULSE_HZ := 1.5
const PULSE_RED := 0.35
const PULSE_GREEN := 0.15
## The picture's seed reads its place in these units a metre (centimetres).
const SEED_UNITS_PER_M := 100.0
const SLAG := Color8(34,26,24)
const EMBER := Color8(160,50,24)
const GLOW := Color8(255,140,50)
const CORE := Color8(255,214,120)

var sprite := Sprite3D.new()
## Its light (null: its spec gives none).
var light: OmniLight3D

func setup(effect: GroundEffect) -> void:
	# Its picture once it is placed (it is placed before it enters): the picture's seed is its place.
	# Handed weakly: a puddle freed before then is no argument a deferred call can convert.
	_paint.call_deferred(weakref(effect))
	sprite.pixel_size = effect.radius*2.0/float(TEXELS)
	sprite.rotation_degrees = Vector3(-90.0,0.0,0.0)
	sprite.position.y = LIFT
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sprite.shaded = false
	effect.add_child(sprite)
	var shines := effect.spec.light
	if shines.is_empty(): return
	light = OmniLight3D.new()
	light.light_color = shines.colour
	light.omni_range = float(shines.range)*effect.size_scale
	light.shadow_enabled = false
	light.position.y = float(effect.spec.look.light_height)
	light.visible = false
	effect.add_child(light)

func present(effect: GroundEffect) -> void:
	var pulse := float(pulse_step(effect.age))/PULSE_STEPS
	sprite.modulate = Color(1.0+PULSE_RED*pulse,1.0+PULSE_GREEN*pulse,1.0,effect.fade())
	if light!=null: EffectLights.want(light,float(effect.spec.light.energy)*effect.light_gain())

## The pulse's step at `age` (0 .. PULSE_STEPS).
static func pulse_step(age: float) -> int:
	return int(floorf((0.5+0.5*sin(age*TAU*PULSE_HZ))*PULSE_STEPS))

func _paint(held: WeakRef) -> void:
	var effect := held.get_ref() as GroundEffect
	if effect==null: return
	sprite.texture = ImageTexture.create_from_image(image_of(picture_seed(effect.global_position)))

## The seed of its picture: where it lies, in whole centimetres (the same on
## every host and in every run; an instance id moved with every object made
## before it, user 2026-10-17).
static func picture_seed(at: Vector3) -> int:
	return hash(Vector3i((at*SEED_UNITS_PER_M).round()))

## Round puddle: slag body, ember ring, forked glowing cracks and a hot core.
static func image_of(seed_value: int) -> Image:
	var image := Image.create(TEXELS,TEXELS,false,Image.FORMAT_RGBA8)
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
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
