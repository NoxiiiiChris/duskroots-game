class_name LedgeStage
extends StepStage
## The stage of the pull-up and glide test (test_player_pullup_glide.gd):
## StepStage's real terrain chunks on level ground, dug instead into blocks
## of several heights whose west faces are jumped at, one block with a plate
## laid low over its top (no room to stand), a tower to glide from, and a
## wall of a structure's collision (a box on PhysicsLayers.STRUCTURES).

## Blocks [first x column, first z column, height in steps]; each is BLOCK
## columns wide along x and z. The west face is jumped at along +x.
const BLOCK := 8
const BLOCKS: Array[Vector3i] = [Vector3i(20,10,6),Vector3i(20,30,8),Vector3i(20,50,10),Vector3i(20,70,12),Vector3i(20,90,4),Vector3i(60,10,6)]
## The names of BLOCKS by index.
const ONE_HALF := 0
const TWO := 1
const TWO_HALF := 2
const THREE := 3
const ONE := 4
const ROOFED := 5
## The plate over ROOFED's top: its height over the top and its thickness
## (m): too low to stand under, its own edge out of a jump's reach.
const ROOF_OVER := 1.2
const ROOF_THICK := 0.2
## The tower glided from: [first x column, first z column, height in steps].
const TOWER := Vector3i(60,50,40)
## The structure wall: its west face's x, its middle z, its size (m).
const WALL_FACE_X := 45.0
const WALL_MIDDLE_Z := 30.0
const WALL_SIZE := Vector3(1.5,2.0,3.0)

## The middle of a block's west face on the ground (m).
static func face(index: int) -> Vector3:
	var block := BLOCKS[index]
	return Vector3(float(block.x)*TerrainEdits.COLUMN_METRES,0.0,(float(block.y)+float(BLOCK)*0.5)*TerrainEdits.COLUMN_METRES)

## A block's height (m).
static func height(index: int) -> float:
	return float(BLOCKS[index].z)*TerrainEdits.STEP_METRES

## The tower's east face on the ground (m) and its height (m).
static func tower_face() -> Vector3:
	return Vector3(float(TOWER.x+BLOCK)*TerrainEdits.COLUMN_METRES,0.0,(float(TOWER.y)+float(BLOCK)*0.5)*TerrainEdits.COLUMN_METRES)

static func tower_height() -> float:
	return float(TOWER.z)*TerrainEdits.STEP_METRES

func _ready() -> void:
	super()
	var roofed := BLOCKS[ROOFED]
	var top := height(ROOFED)
	var size := Vector3(float(BLOCK)*TerrainEdits.COLUMN_METRES,ROOF_THICK,float(BLOCK)*TerrainEdits.COLUMN_METRES)
	var corner := Vector3(float(roofed.x)*TerrainEdits.COLUMN_METRES,top+ROOF_OVER,float(roofed.y)*TerrainEdits.COLUMN_METRES)
	add_child(_box("Roof",corner+size*0.5,size))
	add_child(_box("StructureWall",Vector3(WALL_FACE_X+WALL_SIZE.x*0.5,WALL_SIZE.y*0.5,WALL_MIDDLE_Z),WALL_SIZE))

func _dig() -> void:
	for block: Vector3i in BLOCKS+[TOWER]:
		for z in range(block.y,block.y+BLOCK):
			for x in range(block.x,block.x+BLOCK):
				_dig_column(Vector2i(x,z),block.z)

## A box on the structures' layer centred at `centre` (m).
static func _box(title: String, centre: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title
	body.collision_layer = PhysicsLayers.STRUCTURES
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = centre
	return body
