extends SceneTree
## Reactive water (W0, user 2026-10-24), without a world or a window:
## LiquidRipples keeps its ring and body slots (the oldest ring gives way, a
## ring runs RING_LIFE, the look's strength scales it, a frame takes at most
## BODIES bodies and forgets them on begin) and lays them out as the shaders
## read them; LiquidWake leaves a body standing in water a ring once a beat
## (none while it moves, a heavier body more slowly, none out of water) and
## its waterline every frame (moving within MOVING_MS of its last wake step,
## treading water after: the wake's arms only while it moves, user
## 2026-10-26), also in an open natural pond (a decal on flat
## ground: no frozen pond, no puddle); changed sources go into the next of
## its textures (at most once a frame), unchanged ones write none, and a
## texture holding the global is not bound again (a cave's world binds its
## own while it is shown, the world takes it back); the water, stream,
## floating-leaf and water-plant shaders still compile with the waves (the
## headless renderer parses them: their uniform lists hold the new uniforms,
## the water's and the stream's also those of the figure's lapping, foaming
## cut).

const SHADERS := {
	"res://scripts/world/terrain_water.gdshader":["wave_light","wave_foam_cut","contact_foam","contact_swash"],
	"res://scripts/world/terrain_stream.gdshader":["wave_light","wave_foam_cut","contact_foam","contact_swash"],
	"res://scripts/world/props/world_prop_afloat.gdshader":["wave_push_px"],
	"res://scripts/world/props/world_prop_wind.gdshader":["waves","wave_lean_px"],
}

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_slots()
	_layout()
	_standing()
	_ponds()
	_rebinding()
	await _turns()
	_shaders()
	print("LIQUID RIPPLE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _slots() -> void:
	var ripples := LiquidRipples.new()
	check(ripples.running(0.0)==0,"no ring runs at first")
	for i in LiquidRipples.RINGS+1: ripples.ring(Vector3(float(i),0.0,0.0),0.01,0.3,10.0)
	check(ripples.running(10.0)==LiquidRipples.RINGS,"the slots hold RINGS rings, the oldest gives way")
	var first := ripples.image().get_pixel(0,0)
	check(is_equal_approx(first.r,float(LiquidRipples.RINGS)),"the ring past the slots took the oldest slot")
	check(ripples.running(10.0+LiquidRipples.RING_LIFE+0.1)==0,"a ring runs RING_LIFE seconds")
	var strong := LiquidRipples.new()
	strong.strength = 2.0
	strong.ring(Vector3.ZERO,0.01,0.3,0.0)
	check(is_equal_approx(strong.image().get_pixel(0,0).a,0.02),"the look's strength scales a ring's amplitude")
	for j in LiquidRipples.BODIES+3: ripples.body(Vector3(float(j),0.0,0.0),0.2)
	var image := ripples.image()
	var last := (LiquidRipples.RINGS+LiquidRipples.BODIES-1)*LiquidRipples.TEXELS_PER_SOURCE
	check(is_equal_approx(image.get_pixel(last,0).r,float(LiquidRipples.BODIES-1)),"a frame takes the first BODIES bodies")
	ripples.begin()
	check(is_equal_approx(ripples.image().get_pixel(last+1,0).g,0.0),"begin forgets the last frame's bodies")

func _layout() -> void:
	var ripples := LiquidRipples.new()
	ripples.ring(Vector3(3.0,1.0,-4.0),0.02,0.4,5.0)
	ripples.body(Vector3(-2.0,0.5,7.0),0.16)
	var image := ripples.image()
	check(image.get_width()==(LiquidRipples.RINGS+LiquidRipples.BODIES)*LiquidRipples.TEXELS_PER_SOURCE and image.get_height()==1,"one row of two texels a source")
	check(image.get_format()==Image.FORMAT_RGBAF,"float texels")
	var ring := image.get_pixel(0,0)
	var ring_kind := image.get_pixel(1,0)
	check(is_equal_approx(ring.r,3.0) and is_equal_approx(ring.g,-4.0) and is_equal_approx(ring.b,5.0) and is_equal_approx(ring.a,0.02),"a ring's first texel: x, z, start, amplitude")
	check(is_equal_approx(ring_kind.r,0.4) and is_equal_approx(ring_kind.g,LiquidRipples.KIND_RING),"a ring's second texel: wavelength, kind ring")
	var at := LiquidRipples.RINGS*LiquidRipples.TEXELS_PER_SOURCE
	var body := image.get_pixel(at,0)
	check(is_equal_approx(body.r,-2.0) and is_equal_approx(body.g,7.0) and is_equal_approx(body.b,0.16),"a body's first texel: x, z, radius")
	check(is_equal_approx(image.get_pixel(at+1,0).g,LiquidRipples.KIND_BODY) and is_zero_approx(image.get_pixel(at+1,0).b),"a body's second texel: kind body, treading water")
	ripples.begin()
	ripples.body(Vector3(-2.0,0.5,7.0),0.16,true)
	check(is_equal_approx(ripples.image().get_pixel(at+1,0).b,1.0),"a moving body's second texel says it moves")

func _standing() -> void:
	var wake := LiquidWake.new()
	var beat := int(LiquidWake.STAND_RING_SECONDS*1000.0)
	var rings := 0
	# A body standing in water from 0 ms (its last wake step) for three beats.
	for now in range(0,beat*3+1,100):
		if wake.standing(1,Vector3.ZERO,0.5,1.0,now,0): rings += 1
	check(rings==3,"a standing body leaves a ring once a beat (%d)" % rings)
	check(wake.ripples.running(LiquidRipples.clock())>0,"its rings start waves")
	var moving := LiquidWake.new()
	var moved := 0
	for now in range(0,beat*3+1,100):
		if moving.standing(2,Vector3.ZERO,0.5,1.0,now,now): moved += 1
	check(moved==0,"a body still making wake steps leaves no standing ring")
	var heavy := LiquidWake.new()
	var heavy_rings := 0
	for now in range(0,beat*3+1,100):
		if heavy.standing(3,Vector3.ZERO,0.5,4.0,now,0): heavy_rings += 1
	check(heavy_rings>0 and heavy_rings<rings,"a heavier body rings more slowly (%d)" % heavy_rings)
	var dry := LiquidWake.new()
	check(not dry.standing(4,Vector3.ZERO,NAN,1.0,beat*2,0),"no ring out of water")
	var line := LiquidWake.new()
	line.ripples.begin()
	line.standing(5,Vector3(1.0,0.0,2.0),0.5,1.0,10,0)
	var waterline := line.ripples.image().get_pixel(LiquidRipples.RINGS*LiquidRipples.TEXELS_PER_SOURCE,0)
	check(is_equal_approx(waterline.r,1.0) and is_equal_approx(waterline.b,LiquidWake.WATERLINE_RADIUS),"a body in water has its waterline every frame")
	# Regression (user 2026-10-26): treading water in a current its waterline
	# trails no wake arms; just after a wake step it does.
	var tread := LiquidWake.STAND_RING_SECONDS*1000.0
	line.ripples.begin()
	line.standing(5,Vector3(1.0,0.0,2.0),0.5,1.0,int(tread),0)
	var treading := line.ripples.image().get_pixel(LiquidRipples.RINGS*LiquidRipples.TEXELS_PER_SOURCE+1,0)
	line.ripples.begin()
	line.standing(5,Vector3(1.0,0.0,2.0),0.5,1.0,int(tread),int(tread)-LiquidWake.MOVING_MS/2)
	var swimming := line.ripples.image().get_pixel(LiquidRipples.RINGS*LiquidRipples.TEXELS_PER_SOURCE+1,0)
	check(is_zero_approx(treading.b) and is_equal_approx(swimming.b,1.0),"treading water its waterline trails no arms, moving it does")
	for node: LiquidWake in [wake,moving,heavy,dry,line]: node.free()

## Regression (Codex 2026-10-24): a natural pond (TerrainPools, its decal a
## film over flat ground, WorldGait.water_level NAN there) is water for a
## body standing in it: its surface at the decal, its rings and waterline.
func _ponds() -> void:
	var pond := {"x":0.0,"z":0.0,"radius":2.0,"kind":"pond","level":2,"look":""}
	var surface := LiquidWake.pond_surface(pond)
	check(is_equal_approx(surface,TerrainPresenter.pool_surface(pond)),"an open pond's surface is its decal's")
	check(is_nan(LiquidWake.pond_surface(pond.merged({"look":"frozen"},true))),"a frozen pond is no water to stand in")
	check(is_nan(LiquidWake.pond_surface(pond.merged({"kind":"puddle"},true))),"a puddle is no water to stand in")
	check(is_nan(LiquidWake.pond_surface({})),"no pool, no water")
	# Standing on the pond's floor (its ground, under the decal's film); on a
	# plate built over it; in a dry tunnel under it (Codex 2026-10-24).
	var feet := Vector3(0.5,float(pond.level)*TerrainPresenter.STEP_METRES,0.5)
	var level := LiquidWake.pond_under(pond,feet,false)
	check(is_equal_approx(level,surface),"a body on a pond's floor stands in its water")
	check(is_nan(LiquidWake.pond_under(pond,feet+Vector3.UP*TerrainPresenter.STEP_METRES,false)),"a body on a plate over a pond stays dry")
	check(is_nan(LiquidWake.pond_under(pond,feet-Vector3.UP*2.0,true)),"a body in a dry tunnel under a pond stays dry")
	var wake := LiquidWake.new()
	var beat := int(LiquidWake.STAND_RING_SECONDS*1000.0)
	var rings := 0
	for now in range(0,beat*2+1,100):
		if wake.standing(1,feet,level,1.0,now,0): rings += 1
	check(rings==2,"a body standing in a pond leaves its rings (%d)" % rings)
	var waterline := wake.ripples.image().get_pixel(LiquidRipples.RINGS*LiquidRipples.TEXELS_PER_SOURCE,0)
	check(is_equal_approx(waterline.r,feet.x) and is_equal_approx(waterline.g,feet.z),"and has its waterline")
	wake.free()

## Regression (Codex 2026-10-24): a world shown again after a cave's takes
## the global back. Performance (user 2026-10-26): unchanged sources write
## no texture and a texture holding the global is not bound again.
func _rebinding() -> void:
	var bound := {}
	var overworld := BindRecorder.new(bound)
	var cave := BindRecorder.new(bound)
	overworld.publish(1.0)
	var binds := int(bound.get(BindRecorder.BINDS,0))
	overworld.publish(1.5)
	check(int(bound.get(BindRecorder.BINDS,0))==binds and is_equal_approx(float(bound.get(LiquidRipples.CLOCK,0.0)),1.5),"a texture holding the global is not bound again, the clock is")
	cave.publish(1.0)
	check(bound.get(LiquidRipples.TEXTURE)==cave.texture(),"the cave's waves are drawn while it is shown")
	overworld.publish(2.0)
	check(bound.get(LiquidRipples.TEXTURE)==overworld.texture(),"the overworld's waves are drawn again after the cave")

## Performance (user 2026-10-26): changed sources go into the next of
## LiquidRipples.TEXTURES (the GPU may still draw with the one before), at
## most once a frame; unchanged ones write none.
func _turns() -> void:
	var bound := {}
	var ripples := BindRecorder.new(bound)
	ripples.publish(1.0)
	var first := ripples.texture()
	ripples.ring(Vector3.ZERO,0.01,0.3,1.0)
	ripples.publish(1.1)
	check(ripples.texture()==first,"a change within the frame waits for the next frame")
	await _next_frame()
	ripples.publish(1.2)
	var second := ripples.texture()
	check(second!=first and bound.get(LiquidRipples.TEXTURE)==second,"the next frame writes the change into the next texture and binds it")
	await _next_frame()
	ripples.publish(1.3)
	check(ripples.texture()==second,"unchanged sources write no texture")
	var seen := [first,second]
	for turn in range(LiquidRipples.TEXTURES-1):
		ripples.ring(Vector3(float(turn+1),0.0,0.0),0.01,0.3,1.0)
		await _next_frame()
		ripples.publish(1.4)
		seen.append(ripples.texture())
	check(seen.slice(0,LiquidRipples.TEXTURES).all(func(texture: Variant) -> bool: return seen.count(texture)==(2 if texture==first else 1)) and seen.back()==first,"the textures are written in turn (%d of them)" % LiquidRipples.TEXTURES)

## Waits until the engine counts another frame (the first process_frame may
## come within the frame that is running).
func _next_frame() -> void:
	var frame := Engine.get_process_frames()
	while Engine.get_process_frames()==frame: await process_frame

## LiquidRipples whose global parameters land in a shared record.
class BindRecorder extends LiquidRipples:
	const BINDS := &"binds"
	var record: Dictionary
	func _init(shared: Dictionary) -> void:
		super()
		record = shared
	func _bind(parameter: StringName, value: Variant) -> void:
		record[parameter] = value
		if parameter==LiquidRipples.TEXTURE: record[BINDS] = int(record.get(BINDS,0))+1

func _shaders() -> void:
	for path: String in SHADERS:
		var shader := load(path) as Shader
		var names := []
		if shader!=null:
			for uniform: Dictionary in shader.get_shader_uniform_list(): names.append(str(uniform.name))
		for wanted: String in SHADERS[path]:
			check(names.has(wanted),"%s compiles with its uniform %s" % [path.get_file(),wanted])

