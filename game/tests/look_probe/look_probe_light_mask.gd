class_name LookProbeLightMask
extends RefCounted
## The world-space light mask of the look probe (visual-finish.md §16.11,
## "Light patterns"; Compatibility has neither light projectors nor decals):
## one RGBA image over the ground round the focus, read through
## dr_probe_light.gdshaderinc by the terrain, prop and sprite shaders like
## the cloud shadows will be (§16.2 item 3). RGB is light falling in a
## pattern: the lit window's light through the gaps of its blinds, as soft
## stripes on the ground in front of the house (each gap projected from a
## few points of the lamp inside, so the stripes' edges soften with their
## distance). A is the sun and moon's share: MASK_NEUTRAL keeps them, leaf
## dapples lift it toward full light inside a crown's shadow. Built once per
## shot on the CPU into an ImageTexture: a canvas render target cannot hold
## independent RGBA data channels (Codex, 2026-10-18). In the cave (scene 2)
## RGB is glowing moss instead, a glow of the ground itself
## (dr_probe_mask_ground with probe_light.z).

## The mask's square on the ground round the stage centre, and its texels.
const SIZE_METRES := 32.0
const PX_PER_METRE := 32.0
## The alpha that keeps the sun and moon (dr_probe_light: MASK_NEUTRAL).
const NEUTRAL := 128
## The lamp inside counts as this many points per side over its size (m).
const LAMP_SAMPLES := 4
## Crown shadow of the dapples: the crown's centre height and radius as
## shares of the tree's sprite height and width.
const CROWN_HEIGHT := 0.62
const CROWN_RADIUS := 0.36
## A dapple is full light out to this share of its radius, then fades.
const SPOT_CORE := 0.55
## Moss: its clumps' noise (features per metre, octaves), the noise band that
## turns into moss (low, high) and the share of a patch's radius it covers
## fully; inside a clump the share of texels that glow as specks, and the dim
## glow of the clump between them.
const MOSS_FREQUENCY := 1.6
const MOSS_OCTAVES := 3
const MOSS_BAND := Vector2(0.42,0.62)
const MOSS_CORE := 0.45
const MOSS_SPECKS := 0.38
const MOSS_BASE := 0.18

var image: Image
var texture: ImageTexture
var origin := Vector2.ZERO

func _init() -> void:
	var side := int(SIZE_METRES*PX_PER_METRE)
	image = Image.create(side,side,false,Image.FORMAT_RGBA8)
	centre_on(LookProbeStage.CENTRE)

## Lays the mask's square round `centre` (a stage's centre).
func centre_on(centre: Vector3) -> void:
	origin = Vector2(centre.x,centre.z)-Vector2.ONE*SIZE_METRES*0.5

func clear() -> void:
	image.fill(Color8(0,0,0,NEUTRAL))

## The global uniforms that show the mask (or hide it: `on` false). With
## `keep` the square stays laid while the mask is off (its image cleared to
## neutral by the caller): the water map (LookProbeWater) lies on the same
## square, so caustics and mirror twins go on without the mask's light.
func show(on: bool, keep: bool = false) -> void:
	if texture==null: texture = ImageTexture.create_from_image(image)
	else: texture.update(image)
	LookProbeLook.set_global("light_mask",texture)
	LookProbeLook.set_global("light_mask_rect",rect(origin,on or keep))

## The mask's square for the shaders (x, y the low corner, z, w one over the
## side), or none (zero: every hook off).
static func rect(low: Vector2, laid: bool) -> Vector4:
	return Vector4(low.x,low.y,1.0/SIZE_METRES,1.0/SIZE_METRES) if laid else Vector4.ZERO

## The window's light through its blinds: every gap between the slats seen
## from LAMP_SAMPLES^2 points of the lamp (`lamp_size` m wide) projected
## onto the ground; `colour` times `energy` where the lamp shines straight
## down a metre away, falling off with the square of the distance.
func stripes(house: LookProbeHouse, colour: Color, energy: float, lamp_size: float) -> void:
	var gaps := _gaps(house)
	var lamp := house.lamp_at
	var face_x := house.window_corners[0].x
	var weight := energy/float(LAMP_SAMPLES*LAMP_SAMPLES)
	var side := image.get_width()
	var light := PackedFloat32Array()
	light.resize(side*side)
	for sy in range(LAMP_SAMPLES):
		for sz in range(LAMP_SAMPLES):
			var jitter := Vector3(0.0,(float(sy)+0.5)/LAMP_SAMPLES-0.5,(float(sz)+0.5)/LAMP_SAMPLES-0.5)*lamp_size
			var from := lamp+jitter
			for gap: Vector2 in gaps:
				var corners: Array[Vector2] = []
				for corner: Vector2 in [Vector2(gap.x,house.window_corners[0].z),Vector2(gap.x,house.window_corners[1].z),
						Vector2(gap.y,house.window_corners[1].z),Vector2(gap.y,house.window_corners[0].z)]:
					var through := Vector3(face_x,corner.x,corner.y)
					var t := from.y/(from.y-through.y)
					var ground := from+(through-from)*t
					corners.append(Vector2(ground.x,ground.z))
				_add_quad(corners,from,weight,light)
	for y in range(side):
		for x in range(side):
			var amount := light[y*side+x]
			if amount<=0.0: continue
			var texel := image.get_pixel(x,y)
			var add := colour*amount
			image.set_pixel(x,y,Color(minf(texel.r+add.r,1.0),minf(texel.g+add.g,1.0),minf(texel.b+add.b,1.0),texel.a))

## Leaf dapples: soft spots of full light scattered over the ground the
## crown of `tree` (a prop node, its sprite's quad the crown) shadows from
## the sun travelling along `travel`; `count` spots of `spot` metres.
func dapples(tree: Node3D, travel: Vector3, count: int, spot: float, seed: int) -> void:
	var sprite := tree.get_child(0) as MeshInstance3D
	var quad := sprite.mesh as QuadMesh
	var height := quad.size.y*CROWN_HEIGHT
	var radius := quad.size.x*CROWN_RADIUS
	var drop := height/maxf(-travel.y,0.05)
	var centre := tree.global_position+Vector3(0.0,height,0.0)+travel*drop
	var along := Vector2(travel.x,travel.z).normalized()
	var stretch := 1.0/maxf(-travel.y,0.2)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for i in range(count):
		var angle := rng.randf()*TAU
		var reach := sqrt(rng.randf())*radius
		var offset := Vector2(cos(angle),sin(angle))*reach
		offset += along*offset.dot(along)*(stretch-1.0)
		var size := spot*rng.randf_range(0.5,1.2)
		_add_spot(Vector2(centre.x,centre.z)+offset,size,along,stretch)

## Glowing moss: clumps in round patches (ground x, z and radius, m),
## thinning out toward a patch's rim (value noise, seeded by `seed`), each a
## dim glow of `colour` with single texels glowing fully as specks; the
## shader gives them their energy.
func moss(patches: Array[Vector3], colour: Color, seed: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.noise_type = FastNoiseLite.TYPE_VALUE
	noise.frequency = MOSS_FREQUENCY
	noise.fractal_octaves = MOSS_OCTAVES
	var specks := RandomNumberGenerator.new()
	specks.seed = seed
	var side := image.get_width()
	for patch: Vector3 in patches:
		var centre := Vector2(patch.x,patch.y)
		var low := _pixel(centre-Vector2.ONE*patch.z)
		var high := _pixel(centre+Vector2.ONE*patch.z)
		for y in range(maxi(floori(low.y),0),mini(ceili(high.y),side-1)+1):
			for x in range(maxi(floori(low.x),0),mini(ceili(high.x),side-1)+1):
				var ground := _ground(Vector2i(x,y))
				var r := ground.distance_to(centre)/patch.z
				if r>=1.0: continue
				var value := (noise.get_noise_2d(ground.x,ground.y)+1.0)*0.5
				var amount := smoothstep(MOSS_BAND.x,MOSS_BAND.y,value*(1.0-smoothstep(MOSS_CORE,1.0,r)))
				var speck := specks.randf()
				if amount<=0.0: continue
				var shade := 1.0 if speck<amount*MOSS_SPECKS else amount*MOSS_BASE
				var texel := image.get_pixel(x,y)
				image.set_pixel(x,y,Color(maxf(texel.r,colour.r*shade),maxf(texel.g,colour.g*shade),maxf(texel.b,colour.b*shade),texel.a))

## Gaps between the blinds' slats (low, high), in the window opening.
static func _gaps(house: LookProbeHouse) -> Array[Vector2]:
	var edges: Array[Vector2] = house.slats.duplicate()
	edges.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x<b.x)
	var gaps: Array[Vector2] = []
	var low := LookProbeHouse.WINDOW_Y.x
	for slat: Vector2 in edges:
		if slat.x>low: gaps.append(Vector2(low,slat.x))
		low = slat.y
	if LookProbeHouse.WINDOW_Y.y>low: gaps.append(Vector2(low,LookProbeHouse.WINDOW_Y.y))
	return gaps

func _pixel(ground: Vector2) -> Vector2:
	return (ground-origin)*PX_PER_METRE

func _ground(pixel: Vector2i) -> Vector2:
	return origin+(Vector2(pixel)+Vector2(0.5,0.5))/PX_PER_METRE

## Adds the light of `lamp` inside a convex quad on the ground to `light`
## (one float per texel).
func _add_quad(corners: Array[Vector2], lamp: Vector3, weight: float, light: PackedFloat32Array) -> void:
	var low := Vector2(INF,INF)
	var high := -low
	for corner: Vector2 in corners:
		low = low.min(_pixel(corner))
		high = high.max(_pixel(corner))
	var side := image.get_width()
	for y in range(maxi(floori(low.y),0),mini(ceili(high.y),side-1)+1):
		for x in range(maxi(floori(low.x),0),mini(ceili(high.x),side-1)+1):
			var ground := _ground(Vector2i(x,y))
			if not _inside(corners,ground): continue
			var to := Vector3(ground.x,0.0,ground.y)-lamp
			var distance := to.length()
			var falloff := clampf((-to.y/distance)/(distance*distance),0.0,1.0)
			light[y*side+x] += weight*falloff

static func _inside(corners: Array[Vector2], point: Vector2) -> bool:
	var sign := 0.0
	for i in range(corners.size()):
		var a := corners[i]
		var b := corners[(i+1)%corners.size()]
		var cross := (b-a).cross(point-a)
		if absf(cross)<0.000001: continue
		if sign==0.0: sign = signf(cross)
		elif signf(cross)!=sign: return false
	return true

## Lifts the sun's share toward full light in a soft spot, stretched along
## the sun's way.
func _add_spot(centre: Vector2, size: float, along: Vector2, stretch: float) -> void:
	var reach := size*stretch
	var low := _pixel(centre-Vector2.ONE*reach)
	var high := _pixel(centre+Vector2.ONE*reach)
	var side := image.get_width()
	var across := Vector2(-along.y,along.x)
	for y in range(maxi(floori(low.y),0),mini(ceili(high.y),side-1)+1):
		for x in range(maxi(floori(low.x),0),mini(ceili(high.x),side-1)+1):
			var d := _ground(Vector2i(x,y))-centre
			var r := Vector2(d.dot(along)/stretch,d.dot(across)).length()/size
			if r>=1.0: continue
			var lift := 1.0-smoothstep(SPOT_CORE,1.0,r)
			var texel := image.get_pixel(x,y)
			var neutral := float(NEUTRAL)/255.0
			var share := maxf(texel.a,neutral+(1.0-neutral)*lift)
			image.set_pixel(x,y,Color(texel.r,texel.g,texel.b,share))
