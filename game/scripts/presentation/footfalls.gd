class_name Footfalls
extends Node
## What a foot does to the world where it lands (user 2026-10-01: every
## character and mob meets the world by one rule): the step sound of the
## ground or of the gait it is crossed in (GroundSurface, WorldGait), a puff
## in the ground's colours, a splash with a water ring where it wades or
## kicked-up snow and mud where it trudges (PixelParticles), the print and
## the flattened cover (GroundCoverField) and, under a heavy foot, a tremor
## (CameraTremor). The player's strides (FootstepDust), the footfalls of
## actors with known feet (ActorFeet), every creature's strides
## (CreatureVoice) and its landings and first step into water (follow) come
## through here, and so does what a blow does to the ground (watch:
## WorldImpacts); what a passing body does to the props is its child
## PropTouches. Presentation only: it follows events, it drives nothing.

const GROUP := "footfalls"
## Weight 1 is the Rifthollow. From HEAVY up a foot throws earth and shakes
## the ground; particle counts follow the weight between MIN_SCALE and
## MAX_SCALE.
const HEAVY := 3.0
const MIN_SCALE := 0.34
const MAX_SCALE := 4.0
## Puffs start this far above the ground or the water surface (m) and drift
## against the way walked at this share of their speed.
const LIFT_M := 0.02
const BACK_DRIFT := 0.4
## Wading and trudging (user 2026-09-30): stronger splashes and a water ring
## per step in water (a brook's too, A4.8), snow or mud kicked up per
## trudging step, flying back with TRUDGE_KICK_BACK of the stride's
## direction.
const WATER_GAITS := WorldGait.WATER
const WADE_SPLASH_SCALE := 1.8
const WADE_RIPPLE_SCALE := 1.0
const TRUDGE_KICK_SCALE := 0.5
const TRUDGE_KICK_BACK := 0.3
## Gaits with their own step sound instead of the surface's (wading at a lake
## shore, a step in a brook's shallow water, a swimming stroke).
const GAIT_STEP_SOUNDS := {"wade":&"sfx_step_wade","brook":&"sfx_step_water","swim":&"sfx_step_swim"}
## Stepping into water, and a landing: its weight grows by this per metre
## fallen (over at most DROP_MAX_M) and its step sound is this much louder
## (dB). A creature's stride plays the step sound CREATURE_STEP_DB under its
## own.
const SPLASH_ENTER := &"sfx_wx_splash_enter"
const DROP_WEIGHT_PER_M := 0.5
const DROP_MAX_M := 4.0
const LAND_DB := 4.0
const CREATURE_STEP_DB := -6.0
## A fall from FallDamage.SAFE_METRES up lands with a sound of its own at
## the place (user 2026-10-29): in water the big splash, in snow the thud, on
## hard ground the heavy landing when it throws the body down or kills
## (FallDamage.TUMBLE_SHARE) and the light one below.
const FALL_WATER := &"sfx_wx_splash_big"
const FALL_SNOW := &"sfx_act_fall_snow_thud"
const FALL_HARD := &"sfx_act_fall_land_hard"
const FALL_LIGHT := &"sfx_act_fall_land_light"
## Particle colours of water, of its rings and of the biomes' ground.
const WATER_COLOURS := [Color("4f8fd0"),Color("a8d4f0")]
const RIPPLE_COLOURS := [Color("a8d4f0"),Color("e6f4fa")]
## A splash into water starts a wave this many times the body's weight (W0).
const SPLASH_WAVE := 1.6
const LAVA_COLOURS := [Color8(255,140,50),Color8(255,214,120),Color8(200,70,30)]
const BIOME_COLOURS := {"grass":[Color("5f8a34"),Color("6d5a3c")],"grove":[Color("7a8a3c"),Color("6d5a3c")],
	"forest":[Color("4d7433"),Color("5a4a32")],"stone":[Color("8a8e96"),Color("6c6f76")],"snow":[Color("e6ecf6"),Color("c8d2e2")],
	"desert":[Color("d2b87e"),Color("b89a62")],"beach":[Color("d8c28a"),Color("bfa874")],"swamp":[Color("4a5a30"),Color("3e3a2a")],
	"magic":[Color("7a6aa8"),Color("5a8a6a")],"ice":[Color("bfe0f0"),Color("e6f4fa")],
	"ash":[Color("3a3a42"),Color("5a4640")]}
const MATERIAL_SHADE := 0.2
## A world prop's paving (a ruin's plaza) throws up stone dust (user
## 2026-10-02).
const PAVING_COLOURS: Array = BIOME_COLOURS["stone"]
## A blow that strikes the ground (WorldImpacts): a light one flattens the
## cover it sweeps for a moment; from HEAVY up it leaves a scar in the cover
## and throws up BLOW_RING puffs round it, at BLOW_RING_SHARE of its radius,
## each BLOW_RING_WEIGHT of its weight.
const BLOW_RING := 6
const BLOW_RING_SHARE := 0.7
const BLOW_RING_WEIGHT := 0.5
## An arc's blow sweeps the ground ahead of its origin: a circle of this
## share of its reach, as far ahead.
const ARC_SWEEP_SHARE := 0.5
## A light blow dents a ground layer by its weight's share of HEAVY (as deep
## as a print by GroundCoverPrints.depth_share); an arc only brushes it:
## ARC_DENT of that.
const ARC_DENT := 0.3

var app: Node
var particles: PixelParticles
## Props are rocking (WorldPropScatter.shake): their clock is moved on.
var _shaking := false

func configure(owner_app: Node, pool: PixelParticles) -> void:
	app = owner_app
	particles = pool
	name = "Footfalls"
	add_to_group(GROUP)
	add_child(PropTouches.create(owner_app))

## The footfalls of the scene tree `node` lives in, or null (tests, tools).
static func of(node: Node) -> Footfalls:
	if node==null or not node.is_inside_tree(): return null
	return node.get_tree().get_first_node_in_group(GROUP) as Footfalls

## A foot of `radius` m and `weight` lands at `at`, moving along `heading`
## (ground plane, may be zero); a radius of 0 leaves no print (the cover
## field presses that actor's prints by distance). `volume_db` trims the step
## sound, `puff` scales the puff of a stride on dry ground (a sprint);
## `gait` is how the ground there is crossed (WorldGait; null: looked up);
## `silent` leaves the step sound out (ActorFeet: the quick feet of a small
## creature are not all heard).
func land(at: Vector3, weight: float = 1.0, radius: float = 0.0, heading: Vector3 = Vector3.ZERO, volume_db: float = 0.0, puff: float = 1.0, gait: Variant = null, silent: bool = false) -> void:
	var world: WorldRoot = app.world_root
	var crossed: String = str(gait) if gait!=null else (world.gait_at(at) if world!=null else "")
	var heavy := weight>=HEAVY
	if not silent: step_sound(crossed,at,volume_db)
	_puff(at,weight,heading,puff,crossed)
	var generated := world as GeneratedWorld
	if generated!=null and generated.cover!=null and radius>0.0: generated.cover.footfall(at,radius,Vector2(heading.x,heading.z),heavy,weight)
	if heavy and app.tremor!=null: app.tremor.kick(at,weight)

## A body of `weight` touches down at `at` after a hop or a fall: the round
## crater it presses into a ground layer, `radius` m wide, with what the
## layer throws aside.
func crater(at: Vector3, radius: float, weight: float) -> void:
	# No app: a test's or a tool's footfalls, which stand in no world.
	var generated := app.world_root as GeneratedWorld if app!=null else null
	if generated!=null and generated.cover!=null and radius>0.0: generated.cover.footfall(at,radius,Vector2.ZERO,true,weight)

## What a foot or a blow of `weight` throws up at `at`: sparks out of lava, a
## splash and a water ring where the ground is waded, a puff in the ground's
## colours (earth under a heavy one), snow or mud where it is trudged.
func _puff(at: Vector3, weight: float, heading: Vector3, puff: float, gait: String) -> void:
	var scale := clampf(weight,MIN_SCALE,MAX_SCALE)
	var from := at+Vector3.UP*LIFT_M
	if app.world_root!=null and app.world_root.lava_at(at):
		particles.emit("sparkle",from,LAVA_COLOURS,scale)
		return
	var colours := ground_colours(at)
	if colours.is_empty(): return
	var wading: bool = gait in WATER_GAITS
	var on_water: bool = colours==WATER_COLOURS
	var back := -heading.normalized() if not heading.is_zero_approx() else Vector3.ZERO
	# Wading over a bed that is not lake water (a flooded edit) splashes in the ring colours.
	particles.emit("splash" if wading or on_water else ("stomp" if weight>=HEAVY else "footstep"),from,
		RIPPLE_COLOURS if wading and not on_water else colours,scale*(WADE_SPLASH_SCALE if wading else puff),back*BACK_DRIFT)
	if wading: ripple(from,scale*WADE_RIPPLE_SCALE)
	elif gait=="trudge": particles.emit("chunks",from,colours,scale*TRUDGE_KICK_SCALE,back*TRUDGE_KICK_BACK)

## The sound of a fall of `drop` m onto `ground`.
static func fall_sound(ground: FallDamage.Ground, drop: float) -> StringName:
	if ground==FallDamage.Ground.WATER: return FALL_WATER
	if ground==FallDamage.Ground.SNOW: return FALL_SNOW
	return FALL_HARD if FallDamage.share(drop,FallDamage.Ground.HARD)>=FallDamage.TUMBLE_SHARE else FALL_LIGHT

## A body came down at `at` after `drop` m of falling (every body's landing,
## FallDamage's metres): from SAFE_METRES up the sound of the fall on the
## ground there, beside the landing step (`land`); below it nothing.
func fall(at: Vector3, drop: float) -> void:
	if app.audio==null or not is_finite(drop) or drop<FallDamage.SAFE_METRES: return
	app.audio.play(fall_sound(FallDamage.ground_at(app.world_root,at),drop),at)

## The step sound at `at`: the gait's own, else the ground surface's.
func step_sound(gait: String, at: Vector3, volume_db: float) -> void:
	if app.audio==null: return
	var id: StringName = GAIT_STEP_SOUNDS[gait] if GAIT_STEP_SOUNDS.has(gait) else GroundSurface.step_id(GroundSurface.at(app.world_root as GeneratedWorld,at))
	app.audio.play(id,at,volume_db)

## A water ring round `at` at the water surface there (at `at` itself
## without one); on water it also starts a wave on the surface (LiquidWake).
func ripple(at: Vector3, scale: float) -> void:
	var level := _surface(at)
	var surface := Vector3(at.x,(at.y if is_nan(level) else level)+LIFT_M,at.z)
	particles.emit("ripple",surface,RIPPLE_COLOURS,scale)
	if not is_nan(level): _wave(surface,scale)

## Bubbles rising to the water's surface over `at` and breaking there (a
## defeated fish, FishLook.vanish), at `at` itself without water.
func bubbles(at: Vector3, scale: float) -> void:
	var level := _surface(at)
	particles.emit("bubbles",Vector3(at.x,(at.y if is_nan(level) else level)+LIFT_M,at.z),RIPPLE_COLOURS,scale)

## A body of `weight` steps from dry ground into water at `at`: a splash and
## a wave SPLASH_WAVE times its weight; `sound` its own (a fish's leap).
func splash(at: Vector3, weight: float, sound: StringName = SPLASH_ENTER) -> void:
	if app.audio!=null: app.audio.play(sound,at)
	var scale := clampf(weight,MIN_SCALE,MAX_SCALE)
	particles.emit("splash",at+Vector3.UP*LIFT_M,WATER_COLOURS,scale)
	var level := _surface(at)
	if not is_nan(level): _wave(Vector3(at.x,level+LIFT_M,at.z),scale*SPLASH_WAVE)

## The water's surface at `at` (NAN without water), an open pond's too
## (LiquidWake.surface_at).
func _surface(at: Vector3) -> float:
	var world := app.world_root as GeneratedWorld
	if world!=null: return LiquidWake.surface_at(world,at)
	return app.world_root.water_level_at(at) if app.world_root!=null else NAN

func _wave(surface: Vector3, scale: float) -> void:
	var wake := LiquidWake.of(get_tree())
	if wake!=null: wake.wave(surface,scale)

## Shows and sounds what a creature's world contact reports: its landings
## (heavier the farther it fell) and its first step into water; its trail
## through liquid is LiquidWake's.
static func follow(body: Node3D, contact: ActorContact, weight: float) -> void:
	LiquidWake.track(body,weight)
	contact.weight = weight
	contact.touched_down.connect(func(drop: float, _hopped: bool) -> void:
		var falls := Footfalls.of(body)
		if falls==null: return
		falls.land(body.global_position,weight*(1.0+clampf(drop,0.0,DROP_MAX_M)*DROP_WEIGHT_PER_M),0.0,Vector3.ZERO,LAND_DB)
		falls.crater(body.global_position,float(body.get_meta(GroundCoverField.PUSH_RADIUS_META,GroundCoverField.PUSH_METRES))*GroundCoverPrints.LAND_SHARE,weight)
		falls.fall(body.global_position,drop))
	contact.entered_water.connect(func() -> void:
		var falls := Footfalls.of(body)
		if falls!=null: falls.splash(body.global_position,weight))

## Shows what the blows of `impacts` do to the ground they strike.
func watch(impacts: WorldImpacts) -> void:
	impacts.landed.connect(_on_blow)

func _on_blow(blow: Dictionary, _report: Dictionary) -> void:
	var at: Vector3 = blow.at
	var shake := float(blow.get("shake",0.0))
	var under_roof := app.world_root is GeneratedWorld and (app.world_root as GeneratedWorld).ground.roofed(at)
	# A blow in a tunnel does not rock what stands on the land above it.
	if shake>0.0 and not under_roof: _shake_props(at,shake)
	if not bool(blow.get("ground",false)): return
	var world: WorldRoot = app.world_root
	var weight := float(blow.get("weight",1.0))
	var forward: Vector3 = blow.get("forward",Vector3.ZERO)
	forward = Vector3(forward.x,0.0,forward.z).normalized()
	# An arc sweeps the ground in front of its origin; a circle strikes round it.
	var swept := float(blow.get("arc_cos",-1.0))>-1.0 and forward.length_squared()>0.0
	var radius := float(blow.reach)*(ARC_SWEEP_SHARE if swept else 1.0)
	var centre := at+forward*radius if swept else at
	var generated := world as GeneratedWorld
	if weight<HEAVY:
		if generated!=null and generated.cover!=null: generated.cover.sweep(centre,radius,dent_share(weight,swept))
		_puff(centre,weight,Vector3.ZERO,1.0,world.gait_at(centre) if world!=null else "")
		return
	if generated!=null and generated.cover!=null: generated.cover.scar(centre,radius)
	land(centre,weight,0.0,Vector3.ZERO,LAND_DB)
	for index in range(BLOW_RING):
		var out := Vector3.RIGHT.rotated(Vector3.UP,TAU*float(index)/float(BLOW_RING))
		var point := centre+out*radius*BLOW_RING_SHARE
		_puff(point,weight*BLOW_RING_WEIGHT,-out,1.0,world.gait_at(point) if world!=null else "")

## The share of a print's depth a light blow of `weight` dents a ground
## layer by; `swept`: an arc that only brushes it.
static func dent_share(weight: float, swept: bool) -> float:
	return GroundCoverPrints.depth_share(weight/HEAVY)*(ARC_DENT if swept else 1.0)

## Props within `radius` m of `at` rock.
func _shake_props(at: Vector3, radius: float) -> void:
	WorldPropScatter.shake(at,radius,WorldPropScatter.shake_clock())
	_shaking = true

func _process(_delta: float) -> void:
	if _shaking: _shaking = WorldPropScatter.shake_tick(WorldPropScatter.shake_clock())

## The world closes: no shake outlives it in the props' shared materials.
func _exit_tree() -> void:
	WorldPropScatter.shake_clear()

## Particle colours of the ground under `at`: water, then a world prop's
## paving, then a built terrain material, then the biome.
func ground_colours(at: Vector3) -> Array:
	var world: Variant = app.world_root
	if not world is GeneratedWorld: return BIOME_COLOURS.grass
	var generated: GeneratedWorld = world
	if GroundSurface.is_water(generated,at): return WATER_COLOURS
	# In a tunnel: the material its floor is cut into.
	var hollow := generated.ground.hollow_at(at)
	if WorldGait.on_paving(generated,at) and hollow.is_empty(): return PAVING_COLOURS
	var column := TerrainEdits.column_at(at.x,at.z)
	var top := generated.edits.top_material(column)
	if top>0 or not hollow.is_empty():
		var id := MaterialRegistry.id_of(top) if hollow.is_empty() else generated.authority.material_at(column,hollow[0])
		var colour: Color = MaterialRegistry.COLOURS.get(id,Color.GRAY)
		return [colour,colour.darkened(MATERIAL_SHADE)]
	var biome := str(generated.cell_at(at.x,at.z).get("biome","grass"))
	return BIOME_COLOURS.get(biome,BIOME_COLOURS.grass)
