class_name ElementBolt
extends MobProjectile
## The element bolt of spells v1 (Documentation/plan/spells.md §2, §5, §7.1):
## a fast single projectile of the element its cast carries. It flies level
## along its heading at the height it left the hand, like the earth
## elemental's amber splinter: the ground, props, cliffs and pieces stop it.
## It hits the first creature its swept way meets (never the caster, never
## the player) and breaks there, on what is solid, or at its range. Its look
## is the element's own core, a runtime export of the Blender pipeline per
## element; without it the cast is refused (art fails closed, `available`).
## Its trail and its break are particles of the one particle engine in the
## element's colours, its glow a real light through EffectLights. Bolts are
## pooled by their caster (RiftToolMagic): `_retire` hands it back.

## The runtime export of each element's core (spells.md §5).
const DATA_ROOT := "res://assets/runtime/spells/bolt_%s/v1/"
## World metres a texel of the core shows: the scale of the creature
## exports it is rendered with (the fragment mobs' 0.0079).
const PIXEL_SIZE := 0.0079
## What stops it.
const SOLID_MASK := PhysicsLayers.GROUND|PhysicsLayers.SOLID_PROPS|PhysicsLayers.CLIFFS|PhysicsLayers.PIECES
## How the ground answers where it breaks (Footfalls weight, m).
const BREAK_WEIGHT := 0.3
const BREAK_REACH := 0.3
## Its trail every so many seconds, and its break's particle scale and strength.
const TRAIL_EVERY := 0.04
const BREAK_SCALE := 3.0
const BREAK_STRENGTH := 2.5
## The particle preset of its trail and break per element (PixelParticles).
const TRAILS := {"flame":"embers","frost":"rime","water":"splash","earth":"dust","nature":"sparkle",
	"sun":"sparkle","moon":"sparkle","star":"sparkle"}
const TRAIL_FALLBACK := "sparkle"
## Its light: range (m) and energy (what glows gives real light).
const LIGHT_RANGE := 2.4
const LIGHT_ENERGY := 0.9

signal retired(bolt: ElementBolt)

var heading := Vector3.ZERO
var range_m := 0.0
var flown := 0.0
var light: OmniLight3D

## Whether the core of `element_id` exists as a runtime export.
static func available(element_id: String) -> bool:
	return element_id in Entity.all_elements() and FragmentMob.library_exists(root_of(element_id))

## The runtime export root of `element_id`'s core.
static func root_of(element_id: String) -> String:
	return DATA_ROOT % element_id

## Sends it from `from` (the hand) along `toward` with the values of `spec`
## for a cast of `cast_element` by `by`. Add it to the tree first.
func fire(by: Node3D, from: Vector3, toward: Vector3, spec: SpellSpec, cast_element: String) -> void:
	hits = Hits.CREATURES
	element = cast_element
	data_root = root_of(cast_element)
	pixel_size = PIXEL_SIZE
	speed = spec.value("speed_mps")
	range_m = spec.value("range_m")
	hit_reach = spec.value("hit_reach_m")
	hit_height = spec.value("hit_height_m")
	push = spec.push_for(cast_element)
	break_weight = BREAK_WEIGHT
	break_reach = BREAK_REACH
	trail_every = TRAIL_EVERY
	break_scale = BREAK_SCALE
	break_strength = BREAK_STRENGTH
	particle = str(TRAILS.get(cast_element,TRAIL_FALLBACK))
	var look := RiftFx.style(cast_element)
	particle_colours = [look.core,look.mid,look.edge]
	heading = Vector3(toward.x,0.0,toward.z).normalized()
	flown = 0.0
	visible = true
	set_physics_process(true)
	launch(by,from,from+heading*range_m,spec.value("damage"),spec.riders_for(cast_element),spec.id)
	_glow(look.mid)

func _physics_process(delta: float) -> void:
	age += delta
	var step := minf(speed*delta,range_m-flown)
	var from := global_position
	var next := from+heading*step
	# What is solid ends its way first: no creature behind a wall is hit.
	var solid := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,next,SOLID_MASK))
	var stop: Vector3 = solid.position if not solid.is_empty() else next
	var body := _first_creature(from,stop)
	if body!=null:
		global_position = from.lerp(stop,_share_to(from,stop,body))
		_break_on_body(body)
		return
	if not solid.is_empty():
		global_position = stop
		_break(false)
		return
	global_position = next
	flown += step
	trail_in -= delta
	if trail_in<=0.0:
		trail_in = trail_every
		_shed(TRAIL_AMOUNT,TRAIL_STRENGTH)
	if flown>=range_m or age>=MAX_SECONDS: _break(false)

## How far along from `from` to `next` it meets `body` (0..1).
func _share_to(from: Vector3, next: Vector3, body: Node3D) -> float:
	var way := Vector2(next.x-from.x,next.z-from.z)
	if way.length_squared()<=0.0: return 0.0
	return clampf(Vector2(body.global_position.x-from.x,body.global_position.z-from.z).dot(way)/way.length_squared(),0.0,1.0)

func _glow(colour: Color) -> void:
	if light==null:
		light = OmniLight3D.new()
		light.omni_range = LIGHT_RANGE
		light.shadow_enabled = false
		add_child(light)
	light.light_color = colour
	EffectLights.want(light,LIGHT_ENERGY)

## Back to its caster's pool: hidden, still, dark.
func _retire() -> void:
	if light!=null: EffectLights.want(light,0.0)
	visible = false
	set_physics_process(false)
	retired.emit(self)
