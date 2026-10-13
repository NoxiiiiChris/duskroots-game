class_name MaterialLooks
extends RefCounted
## Look of built terrain per material (A3, variant C "hybrid", user decision
## 2026-09-26, mockup artifacts/a3-mockups/material_looks.png): stone, sand
## and snow use the world's pack textures, earth a recoloured sand tile with
## the grass-bank wall; wood, clay, brick, glass and ice get 16 px pixel-art
## patterns (32 px/m like the pack). Keys: "mtop:<id>" (terrain_material_top
## shader, keeps outline/lip/foot shade) and "mside:<id>" (walls).
## A4 adds the ten building blocks of the user's icon library as 16 px
## patterns (planks, birch/dark planks, cobblestone, stone brick, sandstone,
## crystal grass/stone, ember stone, obsidian).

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
	# A4 building blocks (library icons, user decision 2026-09-27); a fourth
	# colour is the accent (crystal, ember, glint).
	"planks":[Color8(96,62,34),Color8(146,98,56),Color8(178,128,74)],
	"birch_planks":[Color8(150,128,96),Color8(206,188,150),Color8(232,220,190)],
	"dark_planks":[Color8(40,26,20),Color8(72,48,34),Color8(98,68,48)],
	"cobblestone":[Color8(62,64,74),Color8(118,122,132),Color8(150,154,164)],
	"stone_brick":[Color8(62,64,74),Color8(126,130,140),Color8(156,160,170)],
	"sandstone":[Color8(170,132,82),Color8(214,178,120),Color8(236,210,160)],
	"crystal_grass":[Color8(58,112,52),Color8(92,150,70),Color8(128,184,90),Color8(120,236,220)],
	"crystal_stone":[Color8(70,74,92),Color8(112,118,138),Color8(146,152,172),Color8(110,230,226)],
	"ember_stone":[Color8(44,36,38),Color8(78,66,66),Color8(104,90,88),Color8(240,120,40)],
	"obsidian":[Color8(18,14,28),Color8(38,30,56),Color8(66,54,96),Color8(170,150,240)],
	# Fragment mobs (2026-09-29): basalt, the Glutkaefer's matter; column tops, columns on the walls.
	"basalt":[Color8(34,35,42),Color8(58,60,70),Color8(86,90,102)],
}
## Glass lets a little of the world through (user: "not overdone").
const OPACITY := {"glass":0.8}
const PATTERN_PX := 16
## A tile's mean channel counts at least this much for a tint (_tint).
const MEAN_FLOOR := 0.02
const PATTERN_METRES := 0.5
static var _cache := {}

static func material(key: String) -> Material:
	if _cache.has(key): return _cache[key]
	var parts := key.split(":")
	var id := parts[1]
	var result: Material = _top(id) if parts[0]=="mtop" else (_wall(id) if parts[0]=="mwall" else _side(id))
	_cache[key] = result
	return result

static func _top(id: String) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	# A translucent top is blended and casts nothing: only the opaque one follows the cutaway.
	TerrainCastShaders.give(result,load(TOP_SHADER) if not OPACITY.has(id) else _translucent_top(float(OPACITY[id])))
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

static func _side(id: String) -> ShaderMaterial:
	# The side shader (A4): the StandardMaterial3D look plus the housing cutaway.
	var result := ShaderMaterial.new()
	TerrainCastShaders.give(result,load(TerrainPresenter.SIDE_SHADER) if not OPACITY.has(id) else _translucent_side(float(OPACITY[id])))
	if PACK_SIDES.has(id):
		result.set_shader_parameter("albedo_texture",load(TerrainPresenter.PACK_DIR+PACK_SIDES[id]+"_side.png"))
	else:
		result.set_shader_parameter("albedo_texture",pattern(id,"side"))
		# Wall UVs run 1 per 2 m (TerrainContourMesher): 16 px per 0.5 m.
		result.set_shader_parameter("uv1_scale",Vector3(4,4,1))
	return result

## "mwall:<id>" (A4.8 tunnels, TerrainHollowMesh): the material's ground
## texture on a hollow's walls and ceiling, UVs in TOP_TILE_METRES like the
## floor it meets; materials without a pack tile keep their wall pattern.
static func _wall(id: String) -> ShaderMaterial:
	if not PACK_TOPS.has(id): return _side(id)
	var result := ShaderMaterial.new()
	TerrainCastShaders.give(result,load(TerrainPresenter.SIDE_SHADER))
	var tile: Texture2D = load(TerrainPresenter.PACK_DIR+PACK_TOPS[id]+"_top.png")
	result.set_shader_parameter("albedo_texture",tile)
	if RECOLOUR.has(id): result.set_shader_parameter("albedo",_tint(tile,RECOLOUR[id]))
	return result

## The tint that brings a tile's mean colour to `colour` (the side shader
## multiplies; the top shader's recolour blends toward its colour instead).
static func _tint(tile: Texture2D, colour: Color) -> Color:
	var image := tile.get_image()
	if image==null or image.is_empty(): return colour
	if image.is_compressed(): image.decompress()
	var sum := Vector3.ZERO
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var texel := image.get_pixel(x,y).srgb_to_linear()
			sum += Vector3(texel.r,texel.g,texel.b)
	var mean := sum/float(image.get_width()*image.get_height())
	var goal := colour.srgb_to_linear()
	return Color(minf(goal.r/maxf(mean.x,MEAN_FLOOR),1.0),minf(goal.g/maxf(mean.y,MEAN_FLOOR),1.0),minf(goal.b/maxf(mean.z,MEAN_FLOOR),1.0)).linear_to_srgb()

## Translucent variant of the side shader (glass walls).
static func _translucent_side(opacity: float) -> Shader:
	var key := "side_shader:%.2f" % opacity
	if _cache.has(key): return _cache[key]
	var shader := Shader.new()
	shader.code = (load(TerrainPresenter.SIDE_SHADER) as Shader).code.replace("SPECULAR = 0.0;","SPECULAR = 0.0;\n\tALPHA = %.2f;" % opacity)
	_cache[key] = shader
	return shader

## 16 px pixel-art tile per material and face (deterministic).
static func pattern(id: String, face: String) -> ImageTexture:
	var key := "pattern:"+id+":"+face
	if _cache.has(key): return _cache[key]
	var palette: Array = PALETTES.get(id,[Color8(80,80,80),Color8(120,120,120),Color8(160,160,160)])
	var dark: Color = palette[0]
	var mid: Color = palette[1]
	var light: Color = palette[2]
	var accent: Color = palette[3] if palette.size()>3 else light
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
				"planks","birch_planks","dark_planks":
					# Boards 4 px wide with staggered butt joints.
					var along := x if face=="top" else y
					var across := y if face=="top" else x
					if along%4==3: image.set_pixel(x,y,dark)
					elif (across+(along/4)*6)%16==0: image.set_pixel(x,y,dark)
					elif along%4==0: image.set_pixel(x,y,light)
				"stone_brick":
					if y%5==4 or (x+(4 if (y/5)%2==1 else 0))%8==7: image.set_pixel(x,y,dark)
					elif y%5==0 or (x+(4 if (y/5)%2==1 else 0))%8==0: image.set_pixel(x,y,light)
				"cobblestone":
					var cell := Vector2i(x/5,y/4)
					var shift := posmod(hash(cell*7),3)
					if (x+shift)%5==4 or (y+(cell.x%2))%4==3: image.set_pixel(x,y,dark)
					elif posmod(hash(cell),3)==0: image.set_pixel(x,y,light)
				"sandstone":
					if y%6==5: image.set_pixel(x,y,dark)
					elif y%6==0 or random.randf()<0.05: image.set_pixel(x,y,light)
				"crystal_grass":
					if random.randf()<0.12: image.set_pixel(x,y,light)
					elif random.randf()<0.1: image.set_pixel(x,y,dark)
					if posmod(x*5+y*3,23)==0 or posmod(x*5+y*3,23)==1: image.set_pixel(x,y,accent)
				"crystal_stone":
					if posmod(x-y,11)==0 or posmod(x+y*2,17)==0: image.set_pixel(x,y,accent)
					elif random.randf()<0.1: image.set_pixel(x,y,dark)
					elif random.randf()<0.08: image.set_pixel(x,y,light)
				"ember_stone":
					if posmod(x*3+y*5,19)==0 or posmod(x*7-y*2,23)==0: image.set_pixel(x,y,accent)
					elif random.randf()<0.14: image.set_pixel(x,y,dark)
				"obsidian":
					if x==y or x==y+1: image.set_pixel(x,y,light)
					elif (x+y)==20: image.set_pixel(x,y,accent)
					elif random.randf()<0.1: image.set_pixel(x,y,dark)
				"basalt":
					if face=="top":
						# Offset rows of column tops: dark joints, a lit upper edge.
						var shift := 4 if (y/4)%2==1 else 0
						if y%4==3 or (x+shift)%8==7: image.set_pixel(x,y,dark)
						elif y%4==0: image.set_pixel(x,y,light)
					else:
						# Vertical columns 4 px wide with a lit left edge and rare cross cracks.
						if x%4==3: image.set_pixel(x,y,dark)
						elif x%4==0: image.set_pixel(x,y,light)
						elif posmod(hash(Vector2i(x/4,y)),13)==0: image.set_pixel(x,y,dark)
	var texture := ImageTexture.create_from_image(image)
	_cache[key] = texture
	return texture
