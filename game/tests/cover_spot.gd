extends RefCounted
## Shared by the ground cover review tools (capture_cover_looks.gd,
## capture_cover_props.gd): starts the world right in a biome, finds a pond
## of it and hops the player there, and shows one covered set as another
## (review stage).

## Hops toward a spot: length, lift above the ground (m), physics frames each.
const HOP_METRES := 10.0
const HOP_LIFT := 2.0
const HOP_FRAMES := 30
const SETTLE_FRAMES := 270
## Longest wait for the world to get ready (s).
const READY_SECONDS := 90
## Pond search reach (chunk rings) and the stand-off in pond radii.
const POND_CHUNKS := 30
const POND_STAND := 1.9

## Starts the app's world right in `biome` (App.developer_spawn_biome) and
## waits until it is ready and its jobs (terrain, props, cover) are done,
## at most READY_SECONDS (frames run fast in a window kept on top, so the
## wait is timed, not counted). False when the world did not get ready or
## fell back to the bootstrap floor (a busy machine: nothing to review).
static func start_in(tree: SceneTree, app: Node, biome: String) -> bool:
	app.developer_spawn_biome = biome
	app.begin()
	var deadline := Time.get_ticks_msec()+READY_SECONDS*1000
	while not app.world_ready and Time.get_ticks_msec()<deadline: await tree.process_frame
	while app.world_ready and not (app.world_root as GeneratedWorld).jobs_idle() and Time.get_ticks_msec()<deadline: await tree.process_frame
	return app.world_ready and (app.world_root as GeneratedWorld).status=="READY"

## The spot in front of (toward the camera from) the nearest pond in
## `biome` within POND_CHUNKS chunk rings, so the pond fills the view above
## the player; null without one.
static func find_pond(generator: TerracedWorldGenerator, around: Vector3, biome: String) -> Variant:
	var field := TerracedWorldGenerator.Field.new(generator)
	var centre := ChunkRuntimeCoordinator.coord_for_position(around)
	var toward := CardinalFacing.screen_to_world(Vector2.DOWN)
	for ring in range(0,POND_CHUNKS):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				for pool: Dictionary in TerrainPools.of(generator,ChunkCoord.create(centre.x+dx,centre.y+dy)):
					var cell := Vector2i(floori(float(pool.x)/TerrainPresenter.CELL_METRES),floori(float(pool.z)/TerrainPresenter.CELL_METRES))
					if pool.kind!="pond" or field.climate(cell.x,cell.y)!=biome: continue
					var off := float(pool.radius)*POND_STAND
					return Vector3(float(pool.x)+toward.x*off,float(pool.level)*TerracedWorldGenerator.STEP_METRES,float(pool.z)+toward.z*off)
	return null

## Hops the player there in steps so streaming keeps the ground resident,
## then waits for the world's jobs (terrain, props, cover) to finish.
static func go(tree: SceneTree, app: Node, target: Vector3) -> void:
	while Vector2(app.player.position.x-target.x,app.player.position.z-target.z).length()>0.5:
		var next: Vector3 = app.player.position.move_toward(Vector3(target.x,app.player.position.y,target.z),HOP_METRES)
		next.y = maxf(target.y,app.player.position.y)+HOP_LIFT
		app.player.position = next
		app.player.velocity = Vector3.ZERO
		app.last_safe_position = next
		app.focus = next
		for i in range(HOP_FRAMES): await tree.physics_frame
	for i in range(SETTLE_FRAMES): await tree.process_frame
	while not (app.world_root as GeneratedWorld).jobs_idle(): await tree.process_frame

## Shows every biome of `own_set` as `texture_set`: its cover (GroundCover
## stand-in) and the resident terrain tops' tiles (their per-chunk set_of
## table): a review stage for a biome the world does not generate yet.
static func show_as(root: Node, own_set: String, texture_set: String) -> void:
	var slot := TerrainPresenter.TOP_SETS.find(texture_set)
	for biome: String in TerrainPresenter.SURFACES:
		if TerrainPresenter.SURFACES[biome][0]==own_set: GroundCover.try_biome_as(biome,texture_set)
	for node: Node in root.find_children("*","MeshInstance3D",true,false):
		var mesh := (node as MeshInstance3D).mesh
		if mesh==null: continue
		for index in range(mesh.get_surface_count()):
			var material := mesh.surface_get_material(index) as ShaderMaterial
			var held := TerrainCastShaders.source_of(material)
			if held==null or held.resource_path!=TerrainPresenter.TOP_SHADER: continue
			var sets: PackedInt32Array = material.get_shader_parameter("set_of")
			var tints: PackedVector3Array = material.get_shader_parameter("tint_of")
			for i in range(sets.size()):
				if TerrainPresenter.TOP_SETS[sets[i]]==own_set:
					sets[i] = slot
					tints[i] = Vector3.ONE
			material.set_shader_parameter("set_of",sets)
			material.set_shader_parameter("tint_of",tints)
