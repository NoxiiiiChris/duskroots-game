class_name LookProbeClouds
extends Node
## The look probe's sky (visual-finish.md §16.2 item 3, §16.6 R2, §16.5
## W2/W3, §16.11): one cloud layer drifting with the shared wind, whose
## shadows darken the sun and moon on the ground, the props and the figure
## (dr_probe_light.gdshaderinc, one tiling noise texture read once per
## pixel), and which the water mirrors with stars and the moon's or sun's
## disc (dr_probe_water.gdshaderinc). A sheet lightning lights the clouds
## (flash). The clock runs with the frames, or stands pinned for the stills.
## Every value from the variant (LookProbeLook, LookProbeCaveLook).

## The noise texture's side (texels) and how many cloud features it holds
## across; the fbm's octaves.
const NOISE_SIDE := 256
const NOISE_FEATURES := 4.0
const NOISE_OCTAVES := 4
const NOISE_SEED := 29
## A sun or moon this low counts as this high (the slant's sine).
const LOWEST_SUN := 0.05

## The probe's clock (s); pinned while `pinned` (the stills).
var clock := 0.0
var pinned := false
var noise_texture: ImageTexture
var _drift := Vector2.ZERO
var _scale := 0.0
var _cover := 0.0
var _flash := 0.0
var _cloud_colour := Color.BLACK

func _ready() -> void:
	if noise_texture==null: noise_texture = ImageTexture.create_from_image(noise())
	LookProbeLook.set_global("probe_cloud_noise",noise_texture)

## Seamless fbm noise for the cloud layer (0..1 in R), equalised: each
## value is its rank, so a cover of c clouds exactly c of the sky.
static func noise() -> Image:
	var source := FastNoiseLite.new()
	source.seed = NOISE_SEED
	source.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	source.fractal_type = FastNoiseLite.FRACTAL_FBM
	source.fractal_octaves = NOISE_OCTAVES
	source.frequency = NOISE_FEATURES/float(NOISE_SIDE)
	var raw := source.get_seamless_image(NOISE_SIDE,NOISE_SIDE,false,false,0.1,true)
	var values := PackedFloat32Array()
	values.resize(NOISE_SIDE*NOISE_SIDE)
	for y in range(NOISE_SIDE):
		for x in range(NOISE_SIDE): values[y*NOISE_SIDE+x] = raw.get_pixel(x,y).r
	var order := range(values.size())
	order.sort_custom(func(a: int, b: int) -> bool: return values[a]<values[b])
	var image := Image.create(NOISE_SIDE,NOISE_SIDE,false,Image.FORMAT_L8)
	var last := float(values.size()-1)
	for rank in range(order.size()):
		var i: int = order[rank]
		var v := float(rank)/last
		image.set_pixel(i%NOISE_SIDE,int(float(i)/float(NOISE_SIDE)),Color(v,v,v))
	return image

## The variant's clouds and sky mirror under `sun` (the App's one light,
## sun or moon), drifting with the shared wind (`wind` the direction on the
## ground, unit; `speed` m/s); `disc_at` where the moon's or sun's disc shows
## on the water (ground x z). Everything off with `look.clouds` false and
## `look.sky_mirror` 0.
func apply(look: Dictionary, sun: DirectionalLight3D, wind: Vector2, speed: float, disc_at: Vector2) -> void:
	_drift = -wind*speed
	var cover := float(look.cloud_cover) if bool(look.clouds) else 0.0
	var size := maxf(float(look.cloud_size),1.0)
	var height := float(look.cloud_height)
	var toward := sun.global_transform.basis.z
	var slant := Vector2(toward.x,toward.z)/maxf(toward.y,LOWEST_SUN)*height
	LookProbeLook.set_global("probe_cloud_shade",Vector4(float(look.cloud_darkness),float(look.cloud_softness),slant.x,slant.y))
	_scale = 1.0/(size*NOISE_FEATURES)
	_cover = cover
	var mirror := float(look.sky_mirror)
	var sky: Color = look.sky_colour
	LookProbeLook.set_global("probe_sky",Vector4(sky.r,sky.g,sky.b,mirror))
	_cloud_colour = look.cloud_colour
	var disc: Color = look.disc_colour
	LookProbeLook.set_global("probe_sky_disc",Vector4(disc.r,disc.g,disc.b,float(look.disc_size)))
	LookProbeLook.set_global("probe_sky_at",Vector4(disc_at.x,disc_at.y,height,float(look.sky_wobble)))
	LookProbeLook.set_global("probe_sky_stars",Vector2(float(look.stars),float(look.star_light)))
	_flash = 0.0
	_move()

## A sheet lightning's light on the clouds (0: none).
func flash(amount: float) -> void:
	_flash = amount
	_move()

func _process(delta: float) -> void:
	if pinned: return
	clock += delta
	_move()

func _move() -> void:
	var at := _drift*clock
	LookProbeLook.set_global("probe_clouds",Vector4(at.x,at.y,_scale,_cover))
	LookProbeLook.set_global("probe_sky_cloud",Vector4(_cloud_colour.r,_cloud_colour.g,_cloud_colour.b,_flash))
