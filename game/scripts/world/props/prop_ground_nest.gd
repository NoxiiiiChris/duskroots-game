class_name PropGroundNest
extends RefCounted
## The ground a prop sits in: a nest of grass tufts (reeds, snow and sand
## drifts, gravel per texture set) round its whole stand, like hand-drawn
## iso pixel art where objects stand *in* the grass (user 2026-09-28, with
## reference art): a dense root mass and tufts along the front of the stand
## grow over the prop's base, tufts behind and beside it show where the
## sprite leaves room.
##
## Computed per prop, no per-prop values, so future props get it too: the
## stand is a ground ellipse from the footprint (screen width, depth) and the
## width of the sprite's base, its front laid on the sprite's lowest row. The
## style per texture set (tones, mode, sizes in metres) comes from
## ground_decals.json (tools/tile_pack/ground_decals.py).
##
## Drawn in the sprite's own pixel grid on one upright quad moved along the
## view ray in front of every sprite pixel: in the orthographic iso view it
## lands exactly on the sprite's pixels. Tufts behind the prop are cut by the
## sprite's alpha, so they only show beside it. Normals point up, so it is
## lit exactly like the ground.

## A quad moved d metres toward the camera (horizontally) is raised by
## d*SCREEN_RISE to stay on the same screen pixels (iso camera,
## App.CAMERA_OFFSET 22/22/22: tan 35.26 deg). Ground depth d shows as
## d*SCREEN_RISE of the sprite's vertical metres.
const SCREEN_RISE := 0.7071
## Extra distance in front of the prop's front edge and of its base rows
## (world_prop_wind.gdshader: base rows sit base_clearance 0.08 view depth
## in front of the ground on their ray; 0.1 here is 0.12 along the ray).
const CLEARANCE := 0.1
const ALPHA_SOLID := 0.5
## Rows at the bottom of the sprite that count as its base (width, centre).
const BASE_ROWS := 4

static var _built: Dictionary = {}

## Nest for a prop in a biome, or null (no style, empty sprite).
static func create(prop: Dictionary, biome: String, key: String, flip: bool) -> MeshInstance3D:
	var data := PropGroundDecal.index()
	if data.is_empty(): return null
	var surface: Array = TerrainPresenter.SURFACES.get(biome if biome!="" else "grass",TerrainPresenter.SURFACES.grass)
	var sets: Dictionary = data.get("sets",{})
	if not sets.has(surface[0]) or not sets[surface[0]].has("nest"): return null
	# On standing cover the prop stands in the cover itself.
	if GroundCover.covers(str(surface[0])): return null
	var variant := absi(hash(key+"/nest"))%maxi(1,int(data.get("variants",1)))
	var cache := "%s|%s|%s|%d|%s" % [prop.id,surface[0],flip,variant,surface[1].to_html()]
	if not _built.has(cache):
		_built[cache] = _build(prop,sets[surface[0]].nest,flip,variant,surface[1])
	var built: Dictionary = _built[cache]
	if built.is_empty(): return null
	var nest := MeshInstance3D.new()
	nest.name = "GroundNest"
	nest.mesh = built.mesh
	nest.material_override = built.material
	nest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nest.position = Vector3(0.0,built.front*SCREEN_RISE,built.front).rotated(Vector3.UP,CardinalFacing.SCREEN_YAW)
	nest.rotation.y = CardinalFacing.SCREEN_YAW
	return nest

## The stand as a ground ellipse in sprite pixels: centre x/y, half width,
## half height. Width: the footprint or the base rows, whichever is wider;
## depth: the footprint's (or as deep as wide); its front on the lowest row.
static func stand(image: Image, prop: Dictionary, flip: bool, spread: float) -> Dictionary:
	var lowest := -1
	for y in range(image.get_height()-1,-1,-1):
		for x in range(image.get_width()):
			if image.get_pixel(x,y).a>=ALPHA_SOLID:
				lowest = y
				break
		if lowest>=0: break
	if lowest<0: return {}
	var left := image.get_width()
	var right := -1
	for y in range(maxi(0,lowest-BASE_ROWS+1),lowest+1):
		for x in range(image.get_width()):
			if image.get_pixel(x,y).a>=ALPHA_SOLID:
				left = mini(left,x)
				right = maxi(right,x)
	var pixel: float = prop.pixel_size
	var footprint: Vector2 = prop.get("footprint",Vector2.ZERO)
	var offset: Vector2 = prop.get("footprint_offset",Vector2.ZERO)
	var anchor: Vector2 = prop.anchor
	var ax: float = image.get_width()-anchor.x if flip else anchor.x
	var half_width := (right-left+1)*0.5
	var centre_x := (left+right+1)*0.5
	var depth := half_width*2.0*pixel
	if footprint!=Vector2.ZERO:
		# Trees stand on their trunk footprint; their roots are the base.
		half_width = maxf(half_width,footprint.x*0.5/pixel)
		depth = footprint.y
		centre_x = lerpf(centre_x,ax+(-offset.x if flip else offset.x)/pixel,0.5)
	# Rows stand WorldPropScatter.row_metres tall (square on screen).
	var half_height := maxf(1.5,depth*0.5*SCREEN_RISE/WorldPropScatter.row_metres(prop))
	return {"cx":centre_x,"a":half_width*spread,"b":half_height*spread,"cy":lowest+1-half_height*spread,"lowest":lowest}

static func _build(prop: Dictionary, style: Dictionary, flip: bool, variant: int, tint: Color) -> Dictionary:
	var texture: Texture2D = prop.texture
	var image := texture.get_image()
	if image==null: return {}
	if image.is_compressed(): image.decompress()
	if flip: image.flip_x()
	var pixel: float = prop.pixel_size
	var row := WorldPropScatter.row_metres(prop)
	var anchor: Vector2 = prop.anchor
	var ax: float = image.get_width()-anchor.x if flip else anchor.x
	var ellipse := stand(image,prop,flip,float(style.spread))
	if ellipse.is_empty(): return {}
	var height := maxi(3,roundi(float(style.height_m)/row))
	var drop := maxi(1,roundi(float(style.drop_m)/row))
	var a: float = ellipse.a
	var b: float = ellipse.b
	var left := floori(ellipse.cx-a)-height
	var top := floori(ellipse.cy-b)-height-1
	var width := ceili(2.0*a)+2*height+1
	var rows := ceili(ellipse.cy+b)+drop+1-top
	var canvas := Image.create(width,rows,false,Image.FORMAT_RGBA8)
	var painter := _Painter.new(canvas,style,hash(str(prop.id))%100000+997*variant,top,left,image)
	painter.paint(ellipse,height,drop)
	# Toward the camera until the quad is in front of every sprite pixel (the
	# depth-mapped front reaches the footprint's front edge, the base rows
	# sit on the ground in front, world_prop_wind.gdshader) and its lowest
	# row stays above the ground.
	var footprint: Vector2 = prop.get("footprint",Vector2.ZERO)
	var offset: Vector2 = prop.get("footprint_offset",Vector2.ZERO)
	var front: float = maxf(maxf(0.0,offset.y+footprint.y*0.5),(top+rows-anchor.y)*row/SCREEN_RISE)+CLEARANCE
	return {"mesh":_quad(Vector2((left-ax)*pixel,(anchor.y-top)*row),Vector2(width*pixel,rows*row)),
		"material":_material(ImageTexture.create_from_image(canvas),tint),"front":front}

static func _quad(top_left: Vector2, size: Vector2) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 := top_left.x
	var x1 := top_left.x+size.x
	var y0 := top_left.y-size.y
	var y1 := top_left.y
	var corners := [Vector3(x0,y0,0),Vector3(x1,y0,0),Vector3(x1,y1,0),Vector3(x0,y1,0)]
	var uvs := [Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)]
	# Front face toward the camera (clockwise), so the up normal is kept.
	for i: int in [0,2,1,0,3,2]:
		tool.set_normal(Vector3.UP)
		tool.set_uv(uvs[i])
		tool.add_vertex(corners[i])
	return tool.commit()

static func _material(texture: Texture2D, tint: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.albedo_color = tint
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.5
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 1.0
	material.metallic_specular = 0.0
	return material

## Paints the nest in sprite pixel coordinates (canvas = sprite - top/left).
class _Painter:
	var canvas: Image
	var sprite: Image
	var style: Dictionary
	var salt: int
	var top: int
	var left: int
	var tones: Dictionary = {}
	var stones: Array = []
	var mode := "blades"
	var serial := 0

	func _init(target: Image, nest_style: Dictionary, seed_salt: int, top_row: int, left_column: int, source: Image) -> void:
		canvas = target
		sprite = source
		style = nest_style
		salt = seed_salt
		top = top_row
		left = left_column
		mode = str(style.mode)
		for key: String in style.tones: tones[key] = Color.html(str(style.tones[key]))
		for colour: Variant in style.stones: stones.append(Color.html(str(colour)))
		tones["mass"] = Color.html(str(style.mass))
		tones["tip"] = Color.html(str(style.tip))
		if style.has("moss"):
			tones["moss0"] = Color.html(str(style.moss[0]))
			tones["moss1"] = Color.html(str(style.moss[1]))

	## Deterministic value in [0, 1) (terrain_art.hashed).
	func hashed(x: int, y: int, extra: int) -> float:
		var h := (x*374761393+y*668265263+(salt+extra)*144269504) & 0xFFFFFFFF
		h = ((h ^ (h >> 13))*1274126177) & 0xFFFFFFFF
		return float((h ^ (h >> 16)) & 0xFFFFFF)/float(0x1000000)

	func next() -> float:
		serial += 1
		return hashed(serial,serial*7,91)

	## `behind`: only where the sprite leaves room.
	func dot(x: int, y: int, colour: Color, behind: bool) -> void:
		if behind and x>=0 and y>=0 and x<sprite.get_width() and y<sprite.get_height() and sprite.get_pixel(x,y).a>=ALPHA_SOLID:
			return
		var cx := x-left
		var cy := y-top
		if cx>=0 and cx<canvas.get_width() and cy>=0 and cy<canvas.get_height():
			canvas.set_pixel(cx,cy,colour)

	func arc(e: Dictionary, x: float, front: bool) -> float:
		var u: float = clampf((x-e.cx)/e.a,-1.0,1.0)
		var along: float = sqrt(1.0-u*u)*e.b
		return e.cy+along if front else e.cy-along

	func paint(e: Dictionary, height: int, drop: int) -> void:
		var x0 := floori(e.cx-e.a)
		var x1 := ceili(e.cx+e.a)
		# Back of the stand first (cut by the sprite), then the root mass on
		# the front arc, then the front tufts, farthest first.
		growth(e,x0,x1,height,false)
		for x in range(x0,x1+1):
			var y := roundi(arc(e,x,true))
			var edge: float = 1.0-absf(x-e.cx)/e.a
			var lower := y+roundi(drop*edge*hashed(x,1,12))
			for yy in range(y-1-int(edge>0.25),lower+1):
				dot(x,yy,tones.mass if yy<=y else tones.base,false)
		growth(e,x0,x1,height,true)

	## Tufts rooted along one half of the ellipse (and a little inside it),
	## taller toward the middle, tapering at the ends.
	func growth(e: Dictionary, x0: int, x1: int, height: int, front: bool) -> void:
		var roots: Array = []
		var count := int((x1-x0+1)*float(style.density)*(0.7 if front else 0.45))
		for i in range(count):
			var x := lerpf(x0-1.0,x1+1.0,next())
			var inward: float = next()*next()*0.35*e.b
			var y: float = arc(e,x,front)+(-inward if front else inward)
			var edge: float = clampf(1.0-absf(x-e.cx)/(e.a+1.0),0.0,1.0)
			roots.append(Vector3(x,y,edge))
		roots.sort_custom(func(p: Vector3, q: Vector3) -> bool: return p.y<q.y)
		for root: Vector3 in roots:
			var size := height*(0.45+0.55*sqrt(root.z))*(0.55+0.45*next())
			if not front: size *= 0.8
			match mode:
				"blades": tuft(roundi(root.x),roundi(root.y),size,not front)
				"drift": heap(roundi(root.x),roundi(root.y),size*0.6,not front)
				_: pebble(roundi(root.x),roundi(root.y),size,not front)

	## A tuft of 3-5 sharp blades from one root: dark at the root, light
	## toward the tip, the odd bright tip (reference: iso pixel grass).
	func tuft(x: int, y: int, size: float, behind: bool) -> void:
		var blades := 3+int(next()*3.0)
		for i in range(blades):
			var lean := (float(i)-(blades-1)*0.5)*0.45+(next()-0.5)*0.5
			var length := maxi(2,roundi(size*(0.6+0.4*next())*(1.0-absf(lean)*0.25)))
			var foot := x+int(round((float(i)-(blades-1)*0.5)*0.6))
			for step in range(length):
				var t := float(step)/float(maxi(1,length-1))
				var colour: Color = tones.shade if t<0.25 else (tones.base if t<0.6 else tones.light)
				if step==length-1 and next()<float(style.tip_share): colour = tones.tip
				dot(foot+roundi(lean*step*0.5),y-step,colour,behind)
		dot(x,y,tones.mass,behind)
		dot(x+1,y,tones.mass,behind)

	## A drift heap: bright crest, light flanks, shade at the foot.
	func heap(x: int, y: int, size: float, behind: bool) -> void:
		var h := maxi(1,roundi(size))
		var w := h+1+int(next()*3.0)
		for dx in range(-w,w+1):
			var column := roundi(h*(1.0-float(dx*dx)/float((w+1)*(w+1))))
			for step in range(column):
				var colour: Color = tones.high if step==column-1 else (tones.light if step>=column-2 else tones.base)
				dot(x+dx,y-step,colour,behind)
			dot(x+dx,y+1,tones.shade,behind)

	## Gravel: a pebble, or a moss tuft on stone.
	func pebble(x: int, y: int, size: float, behind: bool) -> void:
		if tones.has("moss0") and next()<0.3:
			for step in range(maxi(1,roundi(size))):
				dot(x,y-step,tones.moss0 if step==0 else tones.moss1,behind)
				if step>0 and next()<0.5: dot(x+1,y-step,tones.moss1,behind)
			return
		var rows: Array = [".OO.","OLBO","OBBO"] if size>=3.0 and next()<0.6 else [".O.","OLO"]
		for dy in range(rows.size()):
			var row: String = rows[dy]
			for dx in range(row.length()):
				var key := row[dx]
				if key!=".":
					dot(x+dx-1,y-rows.size()+1+dy,{"O":stones[0],"B":stones[1],"L":stones[2]}[key],behind)
