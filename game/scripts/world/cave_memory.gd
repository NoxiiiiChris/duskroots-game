class_name CaveMemory
extends RefCounted
## What a player has seen of one cave (A4.8 caves, user 2026-10-01 and
## 2026-10-09: discovered areas stay as a weak, cold, desaturated grey once
## the light has left them, what was never seen stays black). A raster over
## the cave's ground, one value per TEXEL_METRES: how well the place was seen
## (0 never, 255 in the light's core). Wherever the figure stands, the reach
## of its glow is marked; a mark never fades.
##
## The raster is plain data (`seen`), serialisable and the same on every
## machine for the same walk. Its presentation is one texture the terrain
## shaders read through shader globals (cave_memory.gdshaderinc): the
## Compatibility renderer limits the lights per mesh, so remembered ground is
## an emission term of the ground itself, not a light.
##
## It is saved with the cave (user 2026-10-09): one file FILE in the cave's
## folder beside its edit regions, written with every save like them (temp
## file, verified read-back, rename): MAGIC, format VERSION (u16), the
## raster's low corner in texels (2 x s32), its size (2 x u16), the length of
## what follows (u32) and `seen` as it is. A file that is damaged or does
## not fit this cave's raster is left as it is and the cave starts unseen.
##
## The raster covers the cave's carved area and MARGIN_METRES round it (what
## the player digs beyond that is lit, but not remembered).

const TEXEL_METRES := 1.0
const MARGIN_METRES := 48.0
## The glow's remembered reach round the figure (m): seen fully within CORE,
## thinning out to nothing at REACH (the figure's light reaches about 7 m,
## Player.CAVE_LIGHT_RANGE; its dim rim leaves no memory).
const CORE_METRES := 4.0
const REACH_METRES := 6.0
## The figure marks again after moving this far (m).
const STRIDE_METRES := 0.5
const FULL := 255
## How strongly remembered ground shows (the share of its own grey it emits;
## cave_memory.gdshaderinc).
const GLOW := 0.12
const FILE := "seen.dkcm"
const MAGIC := "DKCM"
const VERSION := 1
const HEADER_BYTES := 22
## The largest raster a file may claim (texels a side).
const MAX_SIDE := 4096

## The raster's low corner on the ground (m) and its size (texels).
var origin := Vector2.ZERO
var size := Vector2i.ZERO
var seen := PackedByteArray()
## True when `seen` changed since `texture` was last brought up to date.
var stale := true
## True when `seen` changed since it was last read from or written to a file.
var unsaved := false
var _marked := Vector2(INF,INF)
var _texture: ImageTexture

## The empty memory of the cave `layout`.
static func create(layout: CaveLayout) -> CaveMemory:
	var result := CaveMemory.new()
	var low := Vector2(layout.bounds.position)*CaveLayout.CELL-Vector2.ONE*MARGIN_METRES
	var high := Vector2(layout.bounds.end)*CaveLayout.CELL+Vector2.ONE*MARGIN_METRES
	result.origin = (low/TEXEL_METRES).floor()*TEXEL_METRES
	result.size = Vector2i(((high-result.origin)/TEXEL_METRES).ceil())
	result.seen.resize(result.size.x*result.size.y)
	return result

## Marks what the glow shows round `point` (ground x, z in m). True when the
## memory grew.
func visit(point: Vector2) -> bool:
	if point.distance_to(_marked)<STRIDE_METRES: return false
	_marked = point
	var grew := false
	var centre := (point-origin)/TEXEL_METRES
	var reach := REACH_METRES/TEXEL_METRES
	# The outermost ring of texels stays empty, so the shader's clamped
	# lookups beyond the raster read "never seen".
	var low := Vector2i((centre-Vector2.ONE*reach).floor()).max(Vector2i.ONE)
	var high := Vector2i((centre+Vector2.ONE*reach).ceil()).min(size-Vector2i.ONE*2)
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var distance := (Vector2(x,y)+Vector2(0.5,0.5)).distance_to(centre)*TEXEL_METRES
			var value := roundi(clampf((REACH_METRES-distance)/(REACH_METRES-CORE_METRES),0.0,1.0)*FULL)
			var index := y*size.x+x
			if value>seen[index]:
				seen[index] = value
				grew = true
	if grew:
		stale = true
		unsaved = true
	return grew

## How well the ground at `point` (m) was seen, 0 .. 1.
func seen_at(point: Vector2) -> float:
	var texel := Vector2i(((point-origin)/TEXEL_METRES).floor())
	if texel.x<0 or texel.y<0 or texel.x>=size.x or texel.y>=size.y: return 0.0
	return float(seen[texel.y*size.x+texel.x])/FULL

## The raster as the shaders read it, brought up to date.
func texture() -> ImageTexture:
	if _texture!=null and not stale: return _texture
	var image := Image.create_from_data(size.x,size.y,false,Image.FORMAT_L8,seen)
	if _texture==null: _texture = ImageTexture.create_from_image(image)
	else: _texture.update(image)
	stale = false
	return _texture

## The raster's place on the ground for the shaders: its low corner (m) and
## the reciprocal of its extent (1/m).
func rect() -> Vector4:
	return Vector4(origin.x,origin.y,1.0/(float(size.x)*TEXEL_METRES),1.0/(float(size.y)*TEXEL_METRES))

## Shows `memory` on the terrain at `strength` (0 .. 1 of GLOW); null: none.
static func show(memory: CaveMemory, strength: float = 1.0) -> void:
	if memory==null:
		RenderingServer.global_shader_parameter_set("cave_memory_rect",Vector4.ZERO)
		RenderingServer.global_shader_parameter_set("cave_memory_glow",0.0)
		return
	RenderingServer.global_shader_parameter_set("cave_memory",memory.texture())
	RenderingServer.global_shader_parameter_set("cave_memory_rect",memory.rect())
	RenderingServer.global_shader_parameter_set("cave_memory_glow",GLOW*strength)

## Whether `file` is a memory's file in a cave's folder (or its interrupted
## temp file).
static func own_file(file: String) -> bool:
	return file==FILE or file==FILE+".tmp"

func encode() -> PackedByteArray:
	var buffer := StreamPeerBuffer.new()
	buffer.put_data(MAGIC.to_ascii_buffer())
	buffer.put_u16(VERSION)
	buffer.put_32(roundi(origin.x/TEXEL_METRES))
	buffer.put_32(roundi(origin.y/TEXEL_METRES))
	buffer.put_u16(size.x)
	buffer.put_u16(size.y)
	buffer.put_u32(seen.size())
	buffer.put_data(seen)
	return buffer.data_array

## Takes over what `bytes` (a file's) remember. False, with nothing changed,
## unless they are a whole memory of exactly this raster.
func adopt(bytes: PackedByteArray) -> bool:
	if bytes.size()<HEADER_BYTES or bytes.slice(0,4).get_string_from_ascii()!=MAGIC: return false
	var buffer := StreamPeerBuffer.new()
	buffer.data_array = bytes
	buffer.seek(4)
	if buffer.get_u16()!=VERSION: return false
	var corner := Vector2(buffer.get_32(),buffer.get_32())*TEXEL_METRES
	var extent := Vector2i(buffer.get_u16(),buffer.get_u16())
	var length := buffer.get_u32()
	if extent.x>MAX_SIDE or extent.y>MAX_SIDE or extent!=size or not corner.is_equal_approx(origin): return false
	if length!=size.x*size.y or length!=bytes.size()-HEADER_BYTES: return false
	seen = bytes.slice(HEADER_BYTES)
	stale = true
	unsaved = false
	return true

## Reads the memory saved in a cave's `folder` ("" or no file: none).
func load_folder(folder: String) -> void:
	var path := folder+"/"+FILE
	if folder.is_empty() or not FileAccess.file_exists(path): return
	if not adopt(FileAccess.get_file_as_bytes(path)): push_warning("Cave memory not readable, left untouched: "+path)

## Writes the memory into a cave's `folder` when it changed. Returns {ok,
## message}.
func flush(folder: String) -> Dictionary:
	if not unsaved or folder.is_empty(): return {"ok":true,"message":""}
	var error := DirAccess.make_dir_recursive_absolute(folder)
	if error!=OK: return {"ok":false,"message":"Cave folder: "+error_string(error)}
	var bytes := encode()
	var path := folder+"/"+FILE
	var temp := path+".tmp"
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if file==null: return {"ok":false,"message":"Cannot write "+temp}
	file.store_buffer(bytes)
	file.close()
	if FileAccess.get_file_as_bytes(temp)!=bytes:
		DirAccess.remove_absolute(temp)
		return {"ok":false,"message":"Cave memory verification failed"}
	error = DirAccess.rename_absolute(temp,path)
	if error!=OK: return {"ok":false,"message":"Cave memory rename: "+error_string(error)}
	unsaved = false
	return {"ok":true,"message":""}
