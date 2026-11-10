class_name GroundCoverField
extends Node3D
## Drives the standing ground cover (GroundCover) for everything that walks
## through it (user 2026-09-28): the nearest actors push the tufts aside and
## flatten them, their steps leave a trail that stands up again over a few
## seconds, and moving actors on covered ground kick up the odd blade bit
## (GroundCoverParticles). Everything that stands in the world through an
## ActorContact is in ACTOR_GROUP by that (ActorContact adds it, so no mob
## can forget to); the player and an ActorFeet's own foot slots add
## themselves. What each of them presses into the cover as it goes is
## GroundCoverPrints'; prints fall for every actor within ACTIVE_METRES,
## the slots that push, sink and shade for the nearest MAX_ACTORS.
##
## It is also the way to the build queue (GroundCoverQueue): one GroundCover
## build per chunk quadrant, queued after a chunk's props (and after every
## edit swap), merged (a quadrant queued again before it is built is built
## once) and run by GeneratedWorld once the world is READY, only in frames
## without other jobs, nearest quadrant to the focus first (the grass grows
## in right after the start, user 2026-09-29). Each new cover replaces
## the quadrant's old one in the same job, so the grass never blinks out
## (user 2026-09-28: no visible reloading).

const ACTOR_GROUP := "ground_cover_actors"
## Shadow casters without a body (a flying bolt's ProjectileSustain, user
## 2026-10-25): their `contact_shadow` darkens the cover like an actor's, in
## the slots the actors leave free; they push, sink and hide nothing (their
## slot's push radius is 0, which every other use of a slot skips).
const SHADOW_GROUP := "ground_cover_shadows"
## An actor's sprite depth radius (dr_sprite_depth.gdshaderinc: its sprite
## sorts on a plane this far in front of its feet); the shader default when
## an actor sets none. Grass rooted between the feet and that plane is drawn
## in front of it, so the feet stand in the grass.
const DEPTH_RADIUS_META := "sprite_depth_radius"
const DEFAULT_DEPTH_RADIUS := 0.35
## Share of its body height (collision capsule) an actor sinks into a layer
## at most (user 2026-09-30: small mobs never vanish in deep snow); SINK_META
## overrides it in metres, 0 = as deep as the layer (the player: only its
## feet sink anyway).
const SINK_SHARE := 0.25
const SINK_META := "cover_sink_metres"
const MAX_ACTORS := 16
const MAX_TRAIL := 48
const ACTIVE_METRES := 30.0
## An actor's push radius round its feet (bends and flattens the grass; also
## the sideways reach of its depth window); actors without it push
## PUSH_METRES, the player's; the depth window scales with it.
## Creatures scale theirs with their body (user 2026-09-29); their trail
## scales alike.
const PUSH_RADIUS_META := "cover_push_radius"
## A sprite's half width over the larger of its push radius and footprint
## (contact shadow): the depth window's half width.
const SPRITE_WIDTH_SHARE := 1.5
## An actor whose feet are known pose by pose (ActorFeet: an Ancient) sets
## its sprite's half width itself (m) and reports each footfall (footfall());
## the field then leaves no prints and trail by distance for it.
const DEPTH_WIDTH_META := "sprite_depth_half_width"
const OWN_FOOTFALLS_META := "cover_own_footfalls"
## A small creature with known feet (ActorFeet without slots of its own)
## presses its own step prints (footfall()); its body's trail through the
## standing cover and its furrow through a deep layer stay GroundCoverPrints'.
const OWN_PRINTS_META := "cover_own_prints"
## A footfall's print in a layer: its oval's half axes as shares of the foot
## radius (across and along the way walked).
const FOOT_ACROSS := 0.8
const FOOT_ALONG := 1.2
## Scars: where a blow struck the ground the standing cover lies flat and
## stands up again over SCAR_SECONDS (user 2026-10-01: what abilities leave
## regenerates with time); the newest MAX_SCARS are kept.
const MAX_SCARS := 12
const SCAR_SECONDS := 40.0
## A blow marks the cover only where it lands, on the ground under it: at
## most BLOW_ABOVE_METRES over the terrain, read by a ray from BLOW_RAY_LIFT
## above the blow.
const BLOW_ABOVE_METRES := 0.6
const BLOW_RAY_LIFT := 0.3
## Default push radius round a foot; a trail stamp in the standing cover
## stands up again over TRAIL_SECONDS.
const PUSH_METRES := 0.5
const TRAIL_SECONDS := 5.0
## Cover is built per chunk quadrant.
const QUADRANT_METRES := 8.0
## Chunk body meta (+ quadrant): GroundCoverInputs.signature of its built cover.
const SIGNATURE_META := "cover_signature"

var world: GeneratedWorld
var _trail: Array[Vector4] = []
var _next_trail := 0
var _scars: Array[Vector4] = []
var _next_scar := 0
## What the actors press into the cover as they go.
var _prints := GroundCoverPrints.new(self)
## The quadrants waiting for their cover and those growing on workers.
var _builds := GroundCoverQueue.new()
## What the cover throws up at the actors' feet and where something lands.
var _particles := GroundCoverParticles.new()

func _init() -> void:
	add_child(_particles)
	_trail.resize(MAX_TRAIL)
	_trail.fill(Vector4.ZERO)
	_scars.resize(MAX_SCARS)
	_scars.fill(Vector4.ZERO)

func configure(owner_world: GeneratedWorld) -> void:
	world = owner_world
	_builds.world = owner_world
	world.structures_changed.connect(_builds.regrow)
	GroundCover.tuft_materials()
	GroundCover.layer_materials()
	# A layer's prints close in its style's time (a full step's print).
	for texture_set: String in GroundCover.STYLES:
		if not GroundCover.has_layer(texture_set): continue
		var style := GroundCover.style_of(texture_set)
		GroundCover.trail().close_in(matter_of(style),float(style.drift_seconds),float(style.print_depth)*dent_metres(style))

func _enter_tree() -> void:
	# Another world, or the overworld back from a cave: the one trail of
	# every world starts without the prints of the space left behind, and
	# learns where this world's layers lie again.
	GroundCover.trail().reset()
	_builds.tell_trail()

func _exit_tree() -> void:
	# The trail's tick on a worker is waited for before the world goes.
	GroundCover.trail().settle()

func _process(delta: float) -> void:
	if world==null: return
	var now := Time.get_ticks_msec()/1000.0
	var focus: Vector3 = world.focus
	var actors: Array = []
	for node: Node in get_tree().get_nodes_in_group(ACTOR_GROUP):
		var actor := node as Node3D
		if actor==null or not actor.is_inside_tree() or not actor.visible: continue
		if Vector2(actor.global_position.x-focus.x,actor.global_position.z-focus.z).length()>ACTIVE_METRES: continue
		actors.append(actor)
	actors.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(focus)<b.global_position.distance_squared_to(focus))
	var slots := PackedVector4Array()
	slots.resize(MAX_ACTORS)
	var shadows := PackedVector4Array()
	shadows.resize(MAX_ACTORS)
	var radii := PackedFloat32Array()
	radii.resize(MAX_ACTORS)
	var widths := PackedFloat32Array()
	widths.resize(MAX_ACTORS)
	var sinks := PackedFloat32Array()
	sinks.resize(MAX_ACTORS)
	var seen := {}
	# The actors whose particles are followed this frame: the nearest alone.
	var followed := {}
	for index in range(actors.size()):
		var actor: Node3D = actors[index]
		# Where it is drawn, between its physics ticks (PhysicsRate).
		var feet := actor.get_global_transform_interpolated().origin
		var push := float(actor.get_meta(PUSH_RADIUS_META,PUSH_METRES))
		var id := actor.get_instance_id()
		seen[id] = true
		# In the air by physics (the player), by its lifted sprite or by its
		# contact (creatures).
		var air := _prints.air_of(actor,id,delta)
		var in_air := air.z>0.0
		# The nearest push, sink and shade the cover; prints fall for all.
		var slotted := index<MAX_ACTORS
		if slotted:
			# A flying creature pushes no grass far below it.
			slots[index] = Vector4(feet.x,feet.y+air.x,feet.z,push)
			radii[index] = float(actor.get_meta(DEPTH_RADIUS_META,DEFAULT_DEPTH_RADIUS))
			widths[index] = push*SPRITE_WIDTH_SHARE
			sinks[index] = float(actor.get_meta(SINK_META)) if actor.has_meta(SINK_META) else _body_height(actor)*SINK_SHARE
			# Its contact shadow (shrinks while airborne) falls on the grass.
			var shadow := actor.get("contact_shadow") as Node3D
			if shadow!=null and shadow.is_inside_tree() and shadow.visible:
				var drawn := shadow.get_global_transform_interpolated()
				var at := drawn.origin
				var scale := drawn.basis.get_scale()
				shadows[index] = Vector4(at.x,at.z,scale.x*0.5,scale.z*0.5)
				widths[index] = maxf(push,scale.x*0.5)*SPRITE_WIDTH_SHARE
			if actor.has_meta(DEPTH_WIDTH_META): widths[index] = float(actor.get_meta(DEPTH_WIDTH_META))
		# Past the nearest, an actor's ground is read only once it has made
		# way enough to press something.
		elif not _prints.moved(id,Vector2(feet.x,feet.z),push/PUSH_METRES): continue
		var sets := ground_sets(feet)
		# The player's see-through silhouette starts above the cover.
		if slotted and actor.has_method("set_cover_height"): actor.call("set_cover_height",GroundCover.cover_height(sets[1]) if not sets[1].is_empty() else 0.0)
		_prints.press(actor,id,feet,sets[1],push,in_air,air.y,now)
		if slotted:
			followed[id] = true
			_particles.follow(actor,id,sets[0],sets[1])
	# An actor that fell out of the nearest gives its emitters up.
	_particles.keep(followed)
	_prints.keep(seen)
	GroundCover.trail().flush(focus.x,focus.z)
	var trail := PackedVector4Array(_trail)
	var used := mini(actors.size(),MAX_ACTORS)
	for caster: Node3D in _shadow_casters(focus,MAX_ACTORS-used):
		var cast := (caster.get("contact_shadow") as Node3D).global_transform
		slots[used] = Vector4(cast.origin.x,cast.origin.y,cast.origin.z,0.0)
		shadows[used] = Vector4(cast.origin.x,cast.origin.z,cast.basis.get_scale().x*0.5,cast.basis.get_scale().z*0.5)
		used += 1
	var tufts := GroundCover.tuft_materials()
	var layers := GroundCover.layer_materials()
	for list: Array[ShaderMaterial] in [tufts,layers]:
		for material: ShaderMaterial in list:
			material.set_shader_parameter("actor_count",used)
			material.set_shader_parameter("actors",slots)
			material.set_shader_parameter("actor_shadows",shadows)
			material.set_shader_parameter("actor_depth_radius",radii)
			material.set_shader_parameter("actor_depth_width",widths)
	for material: ShaderMaterial in layers: material.set_shader_parameter("actor_sink",sinks)
	# The trail's tiles are written to two sets in turn: the layers draw
	# from the one that holds them now.
	var prints := GroundCover.trail()
	for material: ShaderMaterial in layers:
		material.set_shader_parameter("trail_cells",prints.cells)
		material.set_shader_parameter("trail_table",prints.table)
	var scars := PackedVector4Array(_scars)
	for material: ShaderMaterial in tufts:
		material.set_shader_parameter("trail",trail)
		material.set_shader_parameter("scars",scars)
		material.set_shader_parameter("now",now)
		material.set_shader_parameter("trail_seconds",TRAIL_SECONDS)
		material.set_shader_parameter("scar_seconds",SCAR_SECONDS)

## The shadow casters near `focus` whose shadow shows, nearest first, at
## most `room` of them.
func _shadow_casters(focus: Vector3, room: int) -> Array[Node3D]:
	var casters: Array[Node3D] = []
	if room<=0: return casters
	for node: Node in get_tree().get_nodes_in_group(SHADOW_GROUP):
		var caster := node as Node3D
		var shadow := caster.get("contact_shadow") as Node3D if caster!=null else null
		if shadow==null or not shadow.is_visible_in_tree(): continue
		if Vector2(shadow.global_position.x-focus.x,shadow.global_position.z-focus.z).length()>ACTIVE_METRES: continue
		casters.append(caster)
	casters.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(focus)<b.global_position.distance_squared_to(focus))
	return casters.slice(0,room)

## Queues the cover of a chunk's quadrants (GroundCoverQueue.queue).
func queue(body: StaticBody3D, coord: ChunkCoord, quadrants: Array = [0,1,2,3], when_changed: bool = false) -> void:
	_builds.queue(body,coord,quadrants,when_changed)

## Drops the queued builds of an evicted chunk.
func forget(key: String) -> void:
	_builds.forget(key)

## A chunk's new props shape the cover next door too
## (GroundCoverQueue.queue_neighbours).
func queue_neighbours(coord: ChunkCoord) -> void:
	_builds.queue_neighbours(coord)

## Whether cover is still to come: queued, or growing on a worker.
func has_queued() -> bool:
	return _builds.has_queued()

## Whether next_build has work for this frame.
func has_work() -> bool:
	return _builds.has_work()

## Unbuilt quadrants whose centre lies within `metres` of `centre`.
func queued_within(centre: Vector2, metres: float) -> int:
	return _builds.queued_within(centre,metres)

## The next step of the cover as a job {name, job} (GroundCoverQueue.next_build).
func next_build() -> Dictionary:
	return _builds.next_build()

func clear_queue() -> void:
	_builds.clear_queue()

## The covered texture set under a position, "" without standing cover
## (a pond or puddle carries none: GroundCover.POOL_MARGIN).
func cover_set(position: Vector3) -> String:
	return ground_sets(position)[1]

## [the covered set of the cell under a position (pools included), the set
## whose cover stands there ("" in a pond, a puddle, the water model's
## water and on an edited column: no tuft or layer grows there, so it takes
## no prints, sinks no feet and throws no bits)]; "" without cover, on or in
## a structure (a floor, a rug, a platform above the cover) and on a prop's
## paving (GroundCoverProps.PAVED_GROUP).
func ground_sets(position: Vector3) -> PackedStringArray:
	var cover: Variant = GroundCover.cover_of(world.cell_at(position.x,position.z))
	if cover==null or world.ground.roofed(position) or _on_structure(position,str(cover[0])) or GroundCoverProps.on_paving(get_tree(),position): return PackedStringArray(["",""])
	var ground := str(cover[0])
	var column := TerrainEdits.column_at(position.x,position.z)
	var bare := not world.pool_at(position.x,position.z,GroundCover.POOL_MARGIN).is_empty() or world.ground.liquid_at(column)!=null or world.edits.has_column(column)
	return PackedStringArray([ground,"" if bare else ground])

## True when a position stands on a structure (its top flush with the
## feet) or a structure lies within the reach of `texture_set`'s cover above
## the feet (GroundCover.built_over, from the feet as the ground).
func _on_structure(position: Vector3, texture_set: String) -> bool:
	return GroundCover.built_over(world.structures,position.x,position.z,position.y,GroundCover.cover_height(texture_set))

## One foot of `weight` set down at `at` (a foot of `radius` m, walking
## along `heading` on the ground plane; none: a round print, a landing):
## flattens the standing cover there for a while and presses its print into
## a layer, as deep as its weight presses (GroundCoverPrints.depth_share);
## `burst` throws the layer's snow or sand aside (a heavy step, a landing).
func footfall(at: Vector3, radius: float, heading: Vector2, burst: bool, weight: float = GroundCoverPrints.FULL_WEIGHT) -> void:
	if world==null: return
	var covered := ground_sets(at)[1]
	if covered.is_empty(): return
	var now := Time.get_ticks_msec()/1000.0
	if GroundCover.has_tufts(covered): flatten(at,radius,now)
	if not GroundCover.has_layer(covered): return
	var style := GroundCover.style_of(covered)
	var round := heading.length()<=GroundCoverTrail.MIN_HEADING
	GroundCover.trail().stamp(at.x,at.z,radius*(1.0 if round else FOOT_ACROSS),radius*(1.0 if round else FOOT_ALONG),heading,
		float(style.print_depth)*dent_metres(style)*GroundCoverPrints.depth_share(weight),matter_of(style))
	if burst and style.has("burst"): self.burst(at,covered)

## The standing cover within `radius` m of `at` lies flat from `now` (s) for
## TRAIL_SECONDS: one stamp of the trail.
func flatten(at: Vector3, radius: float, now: float) -> void:
	_trail[_next_trail] = Vector4(at.x,at.z,now,radius)
	_next_trail = (_next_trail+1)%MAX_TRAIL

## Something swept low over the ground round `at` (a slash, a gust) or
## struck it lightly (a thrown lump breaking): the standing cover within
## `radius` m lies flat for a moment, like a trail, and a layer takes a
## round dent, `share` of a print's depth (0: none). Only where it lands on
## the ground (landing), and there.
func sweep(at: Vector3, radius: float, share: float = 0.0) -> void:
	if world==null: return
	var landed: Variant = landing(at)
	if landed==null: return
	var ground: Vector3 = landed
	var covered := ground_sets(ground)[1]
	if covered.is_empty(): return
	if GroundCover.has_tufts(covered): flatten(ground,radius,Time.get_ticks_msec()/1000.0)
	if share<=0.0 or not GroundCover.has_layer(covered): return
	var style := GroundCover.style_of(covered)
	GroundCover.trail().stamp(ground.x,ground.z,radius,radius,Vector2.ZERO,float(style.print_depth)*dent_metres(style)*share,matter_of(style))

## A blow struck the ground round `at` over `radius` m: the standing cover
## there lies flat for a while (a scar), a layer takes its round print and
## throws its snow or sand aside. Only where it lands on the ground
## (landing), and there.
func scar(at: Vector3, radius: float) -> void:
	if world==null: return
	var landed: Variant = landing(at)
	if landed==null: return
	var ground: Vector3 = landed
	var covered := ground_sets(ground)[1]
	if covered.is_empty(): return
	var now := Time.get_ticks_msec()/1000.0
	if GroundCover.has_tufts(covered):
		_scars[_next_scar] = Vector4(ground.x,ground.z,now,radius)
		_next_scar = (_next_scar+1)%MAX_SCARS
	if not GroundCover.has_layer(covered): return
	var style := GroundCover.style_of(covered)
	GroundCover.trail().stamp(ground.x,ground.z,radius,radius,Vector2.ZERO,float(style.print_depth)*dent_metres(style),matter_of(style))
	if style.has("burst"): burst(ground,covered)

## The ground point a blow at `at` lands on (Vector3), null where it does
## not land: higher over the terrain under it than BLOW_ABOVE_METRES (a
## thrown lump that breaks on a wall or in the air marks no ground below
## it), or with no terrain under it.
func landing(at: Vector3) -> Variant:
	var hit := world.terrain_ray(at.x,at.z,RID(),at.y+BLOW_RAY_LIFT)
	if hit.is_empty() or not on_ground(at.y,(hit.position as Vector3).y): return null
	return hit.position

## Whether a blow at height `at_y` strikes ground at `ground_y`.
static func on_ground(at_y: float, ground_y: float) -> bool:
	return at_y-ground_y<=BLOW_ABOVE_METRES

## One burst of a layered set's matter thrown aside at `at` on the ground (a
## landing, a blow); it falls back onto the layer's surface there.
func burst(at: Vector3, texture_set: String) -> void:
	_particles.burst(at,texture_set,surface_y(at))

## The height of the layer's surface over the ground point `at` (world y;
## a point on the terrain itself, as a foot's or landing's): the ground, the
## built layer's depth there and what its cells stand over or under their
## rest.
func surface_y(at: Vector3) -> float:
	return at.y+_builds.layer_depth(at.x,at.z)+GroundCover.trail().height_at(at.x,at.z)

## A print's full depth in a layered style's layer (m), and the matter its
## layer is made of (GroundCoverTrailCells.Matter).
static func dent_metres(style: Dictionary) -> float:
	return float(style.get("dent_metres",GroundCoverTrail.DENT_METRES))

static func matter_of(style: Dictionary) -> int:
	return int(style.get("matter",GroundCoverTrailCells.Matter.NONE))

## An actor's body height: its collision capsule's (every actor stands in
## one), 0 without.
static func _body_height(actor: Node3D) -> float:
	for child: Node in actor.get_children():
		var shape := child as CollisionShape3D
		if shape!=null and shape.shape is CapsuleShape3D: return (shape.shape as CapsuleShape3D).height
	return 0.0
