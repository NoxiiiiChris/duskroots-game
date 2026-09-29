extends RefCounted
## Shared by the ground cover review tools (capture_cover_looks.gd,
## capture_cover_props.gd): finds open ground of a biome near the spawn in
## the generator's cells, hops the player there, and can show one covered
## set as another (review stage).

const SEARCH_CELLS := 250
## Open ground: this many cells round the spot share its biome and level.
const CLEAR_CELLS := 3
## Hops toward a spot: length, lift above the ground (m), physics frames each.
const HOP_METRES := 10.0
const HOP_LIFT := 2.0
const HOP_FRAMES := 30
const SETTLE_FRAMES := 270
## Pond search reach (chunk rings) and the stand-off in pond radii.
const POND_CHUNKS := 30
const POND_STAND := 1.9

## Nearest ground cell of `biome` (ring search) whose CLEAR_CELLS
## neighbourhood is the same biome's ground on one level: its centre, or
## null.
static func find(generator: TerracedWorldGenerator, around: Vector3, biome: String) -> Variant:
	var field := TerracedWorldGenerator.Field.new(generator)
	var cell_metres := TerrainPresenter.CELL_METRES
	var centre := Vector2i(floori(around.x/cell_metres),floori(around.z/cell_metres))
	for ring in range(0,SEARCH_CELLS):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var at := centre+Vector2i(dx,dy)
				var info := field.cell(at.x,at.y)
				if info.kind!="ground" or str(info.biome)!=biome: continue
				var open := true
				for j in range(-CLEAR_CELLS,CLEAR_CELLS+1):
					for i in range(-CLEAR_CELLS,CLEAR_CELLS+1):
						var next := field.cell(at.x+i,at.y+j)
						if next.kind!="ground" or str(next.biome)!=biome or int(next.level)!=int(info.level): open = false
				if open: return Vector3((at.x+0.5)*cell_metres,float(info.level)*TerracedWorldGenerator.STEP_METRES,(at.y+0.5)*cell_metres)
	return null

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
				for pool: Dictionary in generator.pools(ChunkCoord.create(centre.x+dx,centre.y+dy)):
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
			if material==null or material.shader==null or material.shader.resource_path!=TerrainPresenter.TOP_SHADER: continue
			var sets: PackedInt32Array = material.get_shader_parameter("set_of")
			var tints: PackedVector3Array = material.get_shader_parameter("tint_of")
			for i in range(sets.size()):
				if TerrainPresenter.TOP_SETS[sets[i]]==own_set:
					sets[i] = slot
					tints[i] = Vector3.ONE
			material.set_shader_parameter("set_of",sets)
			material.set_shader_parameter("tint_of",tints)
