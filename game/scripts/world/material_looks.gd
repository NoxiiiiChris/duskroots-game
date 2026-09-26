class_name MaterialLooks
extends RefCounted
## Look of built terrain per material (A3, variant C "hybrid", user decision
## 2026-09-26, mockup artifacts/a3-mockups/material_looks.png): stone, sand
## and snow use the world's pack textures, earth a recoloured sand tile with
## the grass-bank wall; wood, clay, brick, glass and ice get 16 px pixel-art
## patterns (32 px/m like the pack). Keys: "mtop:<id>" (terrain_material_top
## shader, keeps outline/lip/foot shade) and "mside:<id>" (walls).

const TOP_SHADER := "res://scripts/world/terrain_material_top.gdshader"
const PACK_TOPS := {"stone":"stone","sand":"desert","snow":"snow","earth":"desert"}
const PACK_SIDES := {"stone":"stone","sand":"desert","snow":"snow","earth":"grass"}
const RECOLOUR := {"earth":Color("7e583a")}
## Pattern palettes: dark, mid, light.
const PALETTES := {
	"wood":[Color8(92,58,32),Color8(130,86,48),Color8(164,114,66)],
	"clay":[Color8(140,74,50),Color8(178,98,64),Color8(206,128,88)],
	"brick":[Color8(110,44,36),Color8(150,62,48),Color8(180,92,72)],
	"glass":[Color8(120,190,200),Color8(170,225,230),Color8(235,255,255)],
	"ice":[Color8(110,160,210),Color8(150,200,235),Color8(210,240,255)],
}
## Glass lets a little of the world through (user: "not overdone").
const OPACITY := {"glass":0.8}
const PATTERN_PX := 16
const PATTERN_METRES := 0.5
static var _cache := {}

static func material(key: String) -> Material:
	if _cache.has(key): return _cache[key]
	var parts := key.split(":")
	var id := parts[1]
	var result: Material = _top(id) if parts[0]=="mtop" else _side(id)
	_cache[key] = result
	return result

static func _top(id: String) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = load(TOP_SHADER) if not OPACITY.has(id) else _translucent_top(float(OPACITY[id]))
	if PACK_TOPS.has(id):
		result.set_shader_parameter("tile",load(TerrainPresenter.PACK_DIR+PACK_TOPS[id]+"_top.png"))
		result.set_shader_parameter("tile_metres",TerrainPresenter.TOP_TILE_METRES)
		if RECOLOUR.has(id):
			var tint: Color = RECOLOUR[id]
			result.set_shader_parameter("recolour",Vector4(tint.r,tint.g,tint.b,0.85))
	else:
		result.set_shader_parameter("tile",pattern(id,"top"))
		result.set_shader_parameter("tile_metres",PATTERN_METRES)
	return result

## Translucent variant of the top shader (only translucent materials pay for
## the alpha pass; every other top stays opaque).
static func _translucent_top(opacity: float) -> Shader:
	var key := "shader:%.2f" % opacity
	if _cache.has(key): return _cache[key]
	var shader := Shader.new()
	shader.code = (load(TOP_SHADER) as Shader).code.replace("SPECULAR = 0.0;","SPECULAR = 0.0;\n\tALPHA = %.2f;" % opacity)
	_cache[key] = shader
	return shader

static func _side(id: String) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	if OPACITY.has(id):
		result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		result.albedo_color = Color(1,1,1,float(OPACITY[id]))
	if PACK_SIDES.has(id):
		result.albedo_texture = load(TerrainPresenter.PACK_DIR+PACK_SIDES[id]+"_side.png")
	else:
		result.albedo_texture = pattern(id,"side")
		# Wall UVs run 1 per 2 m (TerrainContourMesher): 16 px per 0.5 m.
		result.uv1_scale = Vector3(4,4,1)
	result.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	result.texture_repeat = true
	result.vertex_color_use_as_albedo = true
	result.roughness = 1.0
	result.metallic_specular = 0.0
	result.cull_mode = BaseMaterial3D.CULL_DISABLED
	return result

## 16 px pixel-art tile per material and face (deterministic).
static func pattern(id: String, face: String) -> ImageTexture:
	var key := "pattern:"+id+":"+face
	if _cache.has(key): return _cache[key]
	var palette: Array = PALETTES.get(id,[Color8(80,80,80),Color8(120,120,120),Color8(160,160,160)])
	var dark: Color = palette[0]
	var mid: Color = palette[1]
	var light: Color = palette[2]
	if face=="side":
		dark = dark.darkened(0.22)
		mid = mid.darkened(0.22)
		light = light.darkened(0.22)
	var image := Image.create(PATTERN_PX,PATTERN_PX,false,Image.FORMAT_RGB8)
	image.fill(mid)
	var random := RandomNumberGenerator.new()
	random.seed = hash(key)
	for y in range(PATTERN_PX):
		for x in range(PATTERN_PX):
			match id:
				"brick":
					if y%4==3 or (x+(4 if (y/4)%2==1 else 0))%8==7: image.set_pixel(x,y,dark)
					elif y%4==0: image.set_pixel(x,y,light)
				"wood":
					if (x if face=="top" else y)%5==4: image.set_pixel(x,y,dark)
					elif random.randf()<0.08: image.set_pixel(x,y,light)
				"clay":
					if (x*3+y*5)%11==0: image.set_pixel(x,y,light)
					elif (x*7+y)%13==0: image.set_pixel(x,y,dark)
				"glass":
					if (x+y)%16 in [3,4] or x==0 or y==0: image.set_pixel(x,y,light)
				"ice":
					if (x*2+y)%9==0 or posmod(x-y*3,13)==0 or x==0 or y==0: image.set_pixel(x,y,light)
	var texture := ImageTexture.create_from_image(image)
	_cache[key] = texture
	return texture
