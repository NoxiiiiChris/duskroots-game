class_name RiftFx
extends RefCounted
## Rift-energy visuals (A2, alpha-plan §4.1): the floating focus crystal, the
## tool beam and the per-element fight slash. Real 3D geometry with
## pixel-quantised shaders (rift-energy rule: no 2D sprites); colours follow
## the player's element. Design record:
## Documentation/domains/rift-energy/tool-designs/rift-focus.md

const FOCUS_SHADER := preload("res://art/shaders/fx/rift_focus.gdshader")
const RIBBON_SHADER := preload("res://art/shaders/fx/rift_slash.gdshader")
## core, mid, edge and the slash traits per element. Sun, Moon and Star use
## their origin element's form in their own colours until A6 (user decision).
const STYLES := {
	"":{"core":Color("e6fff7"),"mid":Color("5ad8c8"),"edge":Color("1a5a70")},
	"flame":{"core":Color("ffe6c0"),"mid":Color("f07a38"),"edge":Color("a02818"),"spikes":1.0},
	"frost":{"core":Color("f0fbff"),"mid":Color("7cc8f0"),"edge":Color("1f5a9a"),"shards":1.0},
	"storm":{"core":Color("fffbd0"),"mid":Color("f2d23a"),"edge":Color("8a6a10"),"sparks":1.0,"jagged":1.0},
	"shadow":{"core":Color("d8c8ff"),"mid":Color("7a5ab8"),"edge":Color("2a1a4a"),"wisps":1.0},
	"light":{"core":Color("ffffff"),"mid":Color("ffe89a"),"edge":Color("c8a040"),"glow":1.0},
	"nature":{"core":Color("e8ffd0"),"mid":Color("78c460"),"edge":Color("2a6a2a"),"segments":1.0},
	"sun":{"core":Color("fff4d0"),"mid":Color("f5bc45"),"edge":Color("a86a10"),"spikes":1.0},
	"moon":{"core":Color("f4f4ff"),"mid":Color("cfd0ea"),"edge":Color("5a5c8a"),"shards":1.0},
	"star":{"core":Color("fff8ff"),"mid":Color("e6d2ff"),"edge":Color("7a5aa8"),"glow":1.0},
}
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
static func make_focus(element: String) -> Node3D:
	var root := Node3D.new()
	root.name = "RiftFocus"
	var material := ShaderMaterial.new()
	material.shader = FOCUS_SHADER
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
		chip.mesh = octahedron(0.06,0.1)
		chip.material_override = material
		chip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var angle := TAU*i/3.0
		chip.position = Vector3(cos(angle)*0.4,0.06*sin(angle*2.0),sin(angle)*0.4)
		orbit.add_child(chip)
	root.set_meta("material",material)
	return root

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
static func make_slash(element: String, centre: Vector3, facing: Vector3) -> Node3D:
	var look := style(element)
	var flat := Vector3(facing.x,0.0,facing.z).normalized()
	var base := atan2(flat.z,flat.x)
	var jagged := float(look.get("jagged",0.0))
	var points := []
	var count := 25
	for i in range(count):
		var t := float(i)/(count-1)
		var angle := base+deg_to_rad(-75.0+150.0*t)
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
