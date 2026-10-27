class_name RiftFx
extends RefCounted
## Rift-energy visuals (A2, alpha-plan §4.1): the floating focus crystal, the
## tool beam and the per-element fight slash. Real 3D geometry with
## pixel-quantised shaders (rift-energy rule: no 2D sprites); colours follow
## the player's element. Design record:
## Documentation/domains/rift-energy/tool-designs/rift-focus.md

const FOCUS_SHADER := preload("res://art/shaders/fx/dr_fx_rift_focus.gdshader")
const RIBBON_SHADER := preload("res://art/shaders/fx/dr_fx_rift_slash.gdshader")
## core, mid, edge and the slash traits per element. Sun, Moon and Star keep
## provisional forms in their own colours until A6 (user decision); water
## took over storm's slot and earth is new (element palette v2, 2026-09-26).
const STYLES := {
	"":{"core":Color("e6fff7"),"mid":Color("5ad8c8"),"edge":Color("1a5a70")},
	"flame":{"core":Color("ffe6c0"),"mid":Color("f07a38"),"edge":Color("a02818"),"spikes":1.0},
	"frost":{"core":Color("f0fbff"),"mid":Color("7cc8f0"),"edge":Color("1f5a9a"),"shards":1.0},
	"water":{"core":Color("e0f6ff"),"mid":Color("4a9ae0"),"edge":Color("163e7a"),"wisps":1.0},
	"earth":{"core":Color("f4e2c0"),"mid":Color("b0844e"),"edge":Color("4a3018"),"segments":1.0,"jagged":1.0},
	"nature":{"core":Color("e8ffd0"),"mid":Color("78c460"),"edge":Color("2a6a2a"),"segments":1.0},
	"sun":{"core":Color("fff4d0"),"mid":Color("f5bc45"),"edge":Color("a86a10"),"spikes":1.0},
	"moon":{"core":Color("f4f4ff"),"mid":Color("cfd0ea"),"edge":Color("5a5c8a"),"shards":1.0},
	"star":{"core":Color("fff8ff"),"mid":Color("e6d2ff"),"edge":Color("7a5aa8"),"glow":1.0},
	"out_of_reach":{"core":Color("d8dade"),"mid":Color("8c9098"),"edge":Color("3e4248")},
}
## A4.5 QOL: the focus turns grey while the cursor is out of reach.
const OUT_OF_REACH := "out_of_reach"
const TRAITS := ["spikes","shards","sparks","wisps","segments","glow"]
const SLASH_SECONDS := 0.36
## The slash plays as hard frames (constant interpolation, pixel-art timing).
const SLASH_FRAMES := 5
const SLASH_RADIUS := 2.2

static func style(element: String) -> Dictionary:
	return STYLES.get(element,STYLES[""])

static func _apply(material: ShaderMaterial, element: String) -> void:
	var look := style(element)
	for key: String in ["core","mid","edge"]: material.set_shader_parameter(key,look[key])
	for key: String in TRAITS: material.set_shader_parameter(key,float(look.get(key,0.0)))

## The focus: an octahedron crystal with three orbiting chips.
## Focus size (user 2026-09-26: "a little smaller", about 20 %).
const FOCUS_SCALE := 0.8
## The crystal draws after the transparent projections round it (the cell's
## outline, a spell's ring): over them, never painted by them.
const FOCUS_PRIORITY := 1
## The chips' orbit and size (m, before FOCUS_SCALE), and how far the focus
## reaches round its middle (m): what keeps it clear of a ghost.
const ORBIT_RADIUS := 0.4
const CHIP_RADIUS := 0.06
const FOCUS_EXTENT := (ORBIT_RADIUS+CHIP_RADIUS)*FOCUS_SCALE

static func make_focus(element: String) -> Node3D:
	var root := Node3D.new()
	root.name = "RiftFocus"
	root.scale = Vector3.ONE*FOCUS_SCALE
	var material := ShaderMaterial.new()
	material.shader = FOCUS_SHADER
	material.render_priority = FOCUS_PRIORITY
	var look := style(element)
	for key: String in ["core","mid","edge"]: material.set_shader_parameter(key,look[key])
	var core := MeshInstance3D.new()
	core.name = "Crystal"
	core.mesh = octahedron(0.24,0.42)
	core.material_override = material
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core)
	var orbit := Node3D.new()
	orbit.name = "Orbit"
	root.add_child(orbit)
	for i in range(3):
		var chip := MeshInstance3D.new()
		chip.mesh = octahedron(CHIP_RADIUS,0.1)
		chip.material_override = material
		chip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var angle := TAU*i/3.0
		chip.position = Vector3(cos(angle)*ORBIT_RADIUS,0.06*sin(angle*2.0),sin(angle)*ORBIT_RADIUS)
		orbit.add_child(chip)
	root.set_meta("material",material)
	return root

## The focus on the face it aims at (Graben's since 2026-10-10; Bauen's
## since A4.8 part 8 package 8, user 2026-10-27: projected to the pointer):
## over a floor at `point` it floats `hover` up, under a ceiling it hangs
## `hover` down, on a wall it floats `off` out of it (past the drawn rock).
## It stands upright everywhere (user 2026-10-27: turned into a wall it read
## as a flat square seen from the front). `lift` is the frame's bob.
static func place_focus(focus: Node3D, point: Vector3, normal: Vector3, hover: float, off: float, lift: float) -> void:
	focus.basis = Basis.from_scale(Vector3.ONE*FOCUS_SCALE)
	if absf(normal.y)>FaceAnchor.WALL_NORMAL_Y:
		focus.global_position = point+Vector3.UP*signf(normal.y)*(hover+lift)
		return
	focus.global_position = point+Vector3(normal.x,0.0,normal.z).normalized()*off+Vector3.UP*lift

static func recolor_focus(focus: Node3D, element: String) -> void:
	var material: ShaderMaterial = focus.get_meta("material")
	var look := style(element)
	for key: String in ["core","mid","edge"]: material.set_shader_parameter(key,look[key])

static func octahedron(radius: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := [Vector3(radius,0,0),Vector3(0,0,radius),Vector3(-radius,0,0),Vector3(0,0,-radius)]
	for i in range(4):
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i+1)%4]
		for tip: Vector3 in [Vector3(0,height,0),Vector3(0,-height*0.8,0)]:
			var normal := (b-a).cross(tip-a).normalized()
			if normal.dot(a+b+tip)<0.0: normal = -normal
			for point: Vector3 in [a,b,tip]:
				st.set_normal(normal)
				st.add_vertex(point)
	return st.commit()

## A flat ribbon through `points`, `width` wide along `side` (UV.x along,
## UV.y across).
static func ribbon(points: Array, width: float, side: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(points.size()-1):
		var u0 := float(i)/(points.size()-1)
		var u1 := float(i+1)/(points.size()-1)
		var p0: Vector3 = points[i]
		var p1: Vector3 = points[i+1]
		var half := side*width*0.5
		var quad := [[p0-half,Vector2(u0,0)],[p0+half,Vector2(u0,1)],[p1+half,Vector2(u1,1)],[p1-half,Vector2(u1,0)]]
		for k: int in [0,1,2,0,2,3]:
			st.set_uv(quad[k][1])
			st.add_vertex(quad[k][0])
	return st.commit()

## Dashed beam from the focus to the target (rebuilt as they move).
static func make_beam(element: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "RiftBeam"
	var material := ShaderMaterial.new()
	material.shader = RIBBON_SHADER
	_apply(material,element)
	material.set_shader_parameter("beam",1.0)
	material.set_shader_parameter("texels",Vector2(64.0,4.0))
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

static func update_beam(beam: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var points := []
	for i in range(21):
		var t := i/20.0
		points.append(from.lerp(to,t)+Vector3.UP*sin(t*PI)*minf(0.4,from.distance_to(to)*0.12))
	beam.mesh = ribbon(points,0.12,Vector3.UP)

## The element slash: a crescent swept around `centre` toward `facing`,
## animated once and freed. Storm zigzags like lightning.
## `sweep` 1 runs the crescent from the body's left to its right, -1 back.
static func make_slash(element: String, centre: Vector3, facing: Vector3, sweep: float = 1.0) -> Node3D:
	var look := style(element)
	var flat := Vector3(facing.x,0.0,facing.z).normalized()
	var base := atan2(flat.z,flat.x)
	var jagged := float(look.get("jagged",0.0))
	var points := []
	var count := 25
	for i in range(count):
		var t := float(i)/(count-1)
		var angle := base+deg_to_rad(-75.0+150.0*t)*sweep
		var radius := SLASH_RADIUS*(1.0+(0.12 if i%2==1 else -0.08)*jagged)
		points.append(centre+Vector3(cos(angle),0.1*sin(t*PI),sin(angle))*radius)
	var node := MeshInstance3D.new()
	node.name = "RiftSlash_"+(element if not element.is_empty() else "base")
	# The ribbon lies nearly flat, its outer edge away from the player, so the
	# crescent reads from the iso camera like the 2D reference.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(points.size()-1):
		var u0 := float(i)/(points.size()-1)
		var u1 := float(i+1)/(points.size()-1)
		var p0: Vector3 = points[i]
		var p1: Vector3 = points[i+1]
		var in0 := centre+(p0-centre)*0.6+Vector3.UP*0.08
		var in1 := centre+(p1-centre)*0.6+Vector3.UP*0.08
		var quad := [[in0,Vector2(u0,0)],[p0,Vector2(u0,1)],[p1,Vector2(u1,1)],[in1,Vector2(u1,0)]]
		for k: int in [0,1,2,0,2,3]:
			st.set_uv(quad[k][1])
			st.add_vertex(quad[k][0])
	node.mesh = st.commit()
	var material := ShaderMaterial.new()
	material.shader = RIBBON_SHADER
	_apply(material,element)
	material.set_shader_parameter("progress",0.0)
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta("material",material)
	node.ready.connect(func() -> void:
		var animation := node.create_tween()
		animation.tween_method(func(value: float) -> void:
			material.set_shader_parameter("progress",(floorf(value*SLASH_FRAMES)+0.5)/SLASH_FRAMES),0.0,0.999,SLASH_SECONDS)
		animation.tween_callback(node.queue_free))
	return node

## Rift remnant colours per find kind (A3 world finds).
const REMNANT_STYLES := {
	"shape":{"core":Color("fff4d0"),"mid":Color("e1c682"),"edge":Color("7a5a20")},
	"recipe":{"core":Color("f2e6ff"),"mid":Color("b07ae8"),"edge":Color("4a2a78")},
	"cache":{"core":Color("e6fff7"),"mid":Color("5ad8c8"),"edge":Color("1a5a70")},
	# A4.5 shape splinter (placeholder look: a bronze-teal remnant).
	"splinter":{"core":Color("fff0d8"),"mid":Color("d8a860"),"edge":Color("2a6a70")},
}
const REMNANT_PX := 24
const REMNANT_SCALE := 1.7

## A rift remnant (A3, alpha-plan §5.1): 3D mixed with 2D pixel art. Three
## banded crystal shards rise out of a flat pixel-art rune shard lying on the
## ground (nearest-filtered texture). The shards are real octahedra, but
## rasterised once into a pixel sprite in the fixed camera projection (user
## feedback 2026-09-26: "more pixel-art"): one texel per world art pixel, flat
## bands and a dark outline, so their edges step like the props around them.
## Shards and rune go with the cave view and the Riss-Sog as one piece
## (WorldPieces; user 2026-10-16).
static func make_remnant(kind: String, seed_value: int, force: String = "") -> Node3D:
	var look: Dictionary = REMNANT_STYLES.get(kind,REMNANT_STYLES.cache)
	var root := Node3D.new()
	root.name = "RiftRemnant"
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var shards: Array[Dictionary] = []
	for i in range(3):
		var height := 0.34 if i==0 else random.randf_range(0.14,0.22)
		var angle := TAU*i/3.0+random.randf()
		var rotation := Vector3(random.randf_range(-0.3,0.3),random.randf()*TAU,random.randf_range(-0.3,0.3))
		shards.append({"radius":0.1 if i==0 else 0.06,"height":height,
			"transform":Transform3D(Basis.from_euler(rotation),Vector3(0.0,0.3,0.0) if i==0 else Vector3(cos(angle)*0.22,height*0.6,sin(angle)*0.22))})
	var shard_sprite := _shard_sprite(shards,look)
	WorldPieces.dress(shard_sprite)
	root.add_child(shard_sprite)
	var rune := MeshInstance3D.new()
	rune.name = "RuneShard"
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.9,0.9)
	rune.mesh = plane
	rune.position.y = 0.02
	# The rune ring carries the signature (colour + glyph) of an Ancient's force.
	rune.material_override = WorldPieces.material(_rune_texture(style(force) if not force.is_empty() else look,random,force),false)
	rune.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(rune)
	# Readable from the default zoom without dwarfing props.
	root.scale = Vector3.ONE*REMNANT_SCALE
	return root

## World size of one remnant art pixel (0.025 m, chosen beside the old pack
## props and creatures; since 2026-09-29 props render at 24 px/m and
## creatures finer, see prop-and-ground-decisions.md).
const REMNANT_TEXEL := 0.025
## The game camera looks along -CAMERA_OFFSET (22, 22, 22) with UP as up.
const VIEW_BACK := Vector3(0.57735,0.57735,0.57735)
const VIEW_RIGHT := Vector3(0.70711,0.0,-0.70711)
const VIEW_UP := Vector3(-0.40825,0.8165,-0.40825)

## Rasterises the octahedron shards (local space, before REMNANT_SCALE) into
## a billboard sprite: depth-tested flat faces banded like the focus shader
## (core/mid/edge by how directly a face looks at the camera) plus outline.
static func _shard_sprite(shards: Array[Dictionary], look: Dictionary) -> Sprite3D:
	var texel := REMNANT_TEXEL/REMNANT_SCALE
	var triangles := []
	var low := Vector2(INF,INF)
	var high := Vector2(-INF,-INF)
	for shard: Dictionary in shards:
		var radius: float = shard.radius
		var height: float = shard.height
		var transform: Transform3D = shard.transform
		var ring := [Vector3(radius,0,0),Vector3(0,0,radius),Vector3(-radius,0,0),Vector3(0,0,-radius)]
		for i in range(4):
			for tip: Vector3 in [Vector3(0,height,0),Vector3(0,-height*0.8,0)]:
				var points: Array[Vector3] = [transform*(ring[i] as Vector3),transform*(ring[(i+1)%4] as Vector3),transform*tip]
				var normal := (points[1]-points[0]).cross(points[2]-points[0]).normalized()
				if normal.dot(points[0]+points[1]+points[2]-3.0*transform.origin)<0.0: normal = -normal
				var facing := absf(normal.dot(VIEW_BACK))
				var colour: Color = look.core if facing>0.72 else (look.mid if facing>0.42 else (look.edge if facing>0.18 else Color("08101a")))
				var screen: Array[Vector3] = []
				for point: Vector3 in points:
					var at := Vector2(point.dot(VIEW_RIGHT),-point.dot(VIEW_UP))/texel
					low = low.min(at)
					high = high.max(at)
					screen.append(Vector3(at.x,at.y,point.dot(VIEW_BACK)))
				triangles.append({"points":screen,"colour":colour})
	low = (low-Vector2(2,2)).floor()
	high = (high+Vector2(2,2)).ceil()
	var size := Vector2i(high-low)
	var image := Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
	var depth := PackedFloat32Array()
	depth.resize(size.x*size.y)
	depth.fill(-INF)
	for triangle: Dictionary in triangles:
		var p: Array[Vector3] = triangle.points
		var a := Vector2(p[0].x,p[0].y)-low
		var b := Vector2(p[1].x,p[1].y)-low
		var c := Vector2(p[2].x,p[2].y)-low
		var area := (b-a).cross(c-a)
		if absf(area)<0.0001: continue
		for y in range(maxi(0,floori(minf(a.y,minf(b.y,c.y)))),mini(size.y,ceili(maxf(a.y,maxf(b.y,c.y)))+1)):
			for x in range(maxi(0,floori(minf(a.x,minf(b.x,c.x)))),mini(size.x,ceili(maxf(a.x,maxf(b.x,c.x)))+1)):
				var at := Vector2(x+0.5,y+0.5)
				var w0 := (c-b).cross(at-b)/area
				var w1 := (a-c).cross(at-c)/area
				var w2 := 1.0-w0-w1
				if w0<0.0 or w1<0.0 or w2<0.0: continue
				var z := w0*p[0].z+w1*p[1].z+w2*p[2].z
				if z<=depth[y*size.x+x]: continue
				depth[y*size.x+x] = z
				image.set_pixel(x,y,triangle.colour)
	# One-texel dark outline around the silhouette.
	var outlined := image.duplicate() as Image
	for y in range(size.y):
		for x in range(size.x):
			if image.get_pixel(x,y).a>0.0: continue
			for offset: Vector2i in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
				var n := Vector2i(x,y)+offset
				if n.x>=0 and n.y>=0 and n.x<size.x and n.y<size.y and image.get_pixelv(n).a>0.0:
					outlined.set_pixel(x,y,Color("08101a"))
					break
	var sprite := Sprite3D.new()
	sprite.name = "Shards"
	sprite.texture = ImageTexture.create_from_image(outlined)
	sprite.pixel_size = texel
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.shaded = false
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Texture pixel (0,0) is screen `low`; the node origin is screen (0,0).
	sprite.centered = false
	sprite.offset = Vector2(low.x,-high.y)
	return sprite

## Pixel-art rune shard: a broken ring of dark stone with glowing glyph dots.
## 5x5 force glyphs (rows top to bottom, "#" = lit) drawn in the rune centre.
const FORCE_GLYPHS := {
	"nature":["..#..",".###.","#.#.#","..#..","..#.."],
	"earth":["#####","#...#","#.#.#","#...#","#####"],
	"water":[".#...","#.#.#","...#.",".#...","#.#.#"],
	"flame":["..#..",".##..",".###.","#####",".###."],
	"frost":["#.#.#",".###.","#####",".###.","#.#.#"],
}

static func _rune_texture(look: Dictionary, random: RandomNumberGenerator, force: String = "") -> ImageTexture:
	var image := Image.create(REMNANT_PX,REMNANT_PX,false,Image.FORMAT_RGBA8)
	var centre := Vector2(REMNANT_PX,REMNANT_PX)*0.5
	var stone := Color("2a2634")
	for y in range(REMNANT_PX):
		for x in range(REMNANT_PX):
			var d := (Vector2(x,y)+Vector2(0.5,0.5)).distance_to(centre)
			var angle := fposmod((Vector2(x,y)-centre).angle(),TAU)
			if d>7.5 and d<11.0 and fmod(angle,TAU/5.0)>0.35:
				image.set_pixel(x,y,stone if d<10.0 else Color("16141c"))
	for i in range(5):
		var angle := TAU*i/5.0+0.6
		var at := centre+Vector2(cos(angle),sin(angle))*9.0
		image.set_pixel(int(at.x),int(at.y),look.core)
		image.set_pixel(int(at.x)+1,int(at.y),look.mid)
	var glyph: Array = FORCE_GLYPHS.get(force,[])
	if glyph.is_empty():
		for i in range(6):
			var at := centre+Vector2(random.randf_range(-4,4),random.randf_range(-4,4))
			image.set_pixel(int(at.x),int(at.y),look.edge)
	for row in range(glyph.size()):
		for column in range(5):
			if str(glyph[row])[column]=="#": image.set_pixel(int(centre.x)-2+column,int(centre.y)-2+row,look.mid)
	return ImageTexture.create_from_image(image)
