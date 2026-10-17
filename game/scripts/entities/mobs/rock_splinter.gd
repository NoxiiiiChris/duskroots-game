class_name RockSplinter
extends MobProjectile
## A rock splinter thrown out by the Erzknacker's ground slam (user
## 2026-10-09/10): one of three forms (a long shard, a chunk, a sliver; runtime
## creatures/erzknacker_splinter), thrown in an arc to its spot, hitting only
## the player (MobProjectile). It is torn from the ground, so it wears the
## ground's colour: its `stone` key ramp is computed from the dust colour of
## the ground it left (Footfalls.ground_colours, the footfall dust's source),
## and its dust is that ground's too.

const DATA_ROOT := "res://assets/runtime/creatures/erzknacker_splinter/v1/"
const KIND := "erzknacker_splinter"
const FORMS := ["fly_a","fly_b","fly_c"]
const SPEED := 6.0
const ARC := 1.1
const HIT_REACH := 0.3
const HIT_HEIGHT := 1.5
const BREAK_WEIGHT := 0.5
const BREAK_REACH := 0.3
const DUST := "dust"
const TRAIL_EVERY := 0.12
const BREAK_SCALE := 1.5
const BREAK_STRENGTH := 1.0
## The ground's dust colour is the splinter's lit face: this tone of its ramp
## (character.json fx_bands.rock = stone[7]).
const FACE_TONE := 7

## Its body pass (its look's), and the stone ramp it wears (from, to;
## empty: as rendered) until its look is bound.
var material: ShaderMaterial
var worn: Array = []

func _init() -> void:
	data_root = DATA_ROOT
	pixel_size = Erzknacker.PIXEL_SIZE
	speed = SPEED
	arc = ARC
	hit_reach = HIT_REACH
	hit_height = HIT_HEIGHT
	break_weight = BREAK_WEIGHT
	break_reach = BREAK_REACH
	particle = DUST
	trail_every = TRAIL_EVERY
	break_scale = BREAK_SCALE
	break_strength = BREAK_STRENGTH

## Whether the splinters' runtime export exists (the slam throws none without it).
static func available() -> bool:
	return FragmentMob.library_exists(DATA_ROOT)

## Which of the three forms it is (before launch).
func form(index: int) -> void:
	clip = FORMS[posmod(index,FORMS.size())]

## Its look (CreatureLook): lit like the ground it flies over, no glow.
func _look_profile() -> CreatureLookProfile:
	var profile := CreatureLookProfile.flung(CreatureLookProfile.Shading.CRACK,ANCHOR)
	profile.glow_strength = 0.0
	return profile

func _look_depth() -> float:
	return hit_reach

func _look_style(style: CreatureLookStyle) -> void:
	if not worn.is_empty(): style.key_swap(worn[0],worn[1])

## In the colour of the ground it left.
func _looked(_data: Dictionary) -> void:
	material = creature_look.passes[0]
	_ground_colours()

func _ground_colours() -> void:
	var footfalls := Footfalls.of(self)
	if footfalls==null: return
	var colours := footfalls.ground_colours(origin)
	if colours.is_empty(): return
	particle_colours.assign(colours)
	wear(colours[0])

## Recolours its stone ramp round `ground` as its lit face.
func wear(ground: Color) -> void:
	var entry: Dictionary = KeyRamp.table().get(KIND,{})
	if entry.is_empty(): return
	var from: Array = entry.ramp
	worn = [from,KeyRamp.around(ground,FACE_TONE,from.size(),float(entry.light_step))]
	if creature_look==null: return
	creature_look.style.key_swap(worn[0],worn[1])
	creature_look.restyle()
