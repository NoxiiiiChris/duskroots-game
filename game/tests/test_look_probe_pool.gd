extends SceneTree
## The look probe's light budget per mesh (LookProbeLights.pool_by_mesh,
## visual-finish.md §16.11 "One light pool"): the figure's light comes first,
## a mesh never takes more than POOL of the lights paired with it by their
## boxes (the engine's 8 omni lights per mesh), meshes far apart keep their
## own budgets, the nearest lights to the focus win, a light no mesh takes
## still shines, and a light the pool does not manage (the figure's warm
## light, visible with no energy) takes its place first, unless it lives in
## another world (a SubViewport's own). Headless:
## Godot --headless --path game --script res://tests/test_look_probe_pool.gd

## Two ground meshes far apart (m) and the lights' range.
const APART := 100.0
const SIDE := 16.0
const REACH := 3.0

var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: failures.append(what)
	print(("ok   " if ok else "FAIL ")+what)

func run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var meshes: Array[MeshInstance3D] = [_ground(stage,Vector3.ZERO),_ground(stage,Vector3(APART,0.0,0.0))]
	var first := _light(stage,Vector3(SIDE*0.5,1.0,SIDE*0.5))
	var near: Array[OmniLight3D] = []
	var far: Array[OmniLight3D] = []
	var count := LookProbeLights.POOL+4
	for i in range(count):
		near.append(_light(stage,Vector3(1.0+float(i),1.0,SIDE*0.5)))
		far.append(_light(stage,Vector3(APART+1.0+float(i),1.0,SIDE*0.5)))
	var lone := _light(stage,Vector3(APART*0.5,1.0,APART*0.5))
	var world: Array[OmniLight3D] = []
	world.append_array(near)
	world.append_array(far)
	world.append(lone)
	var kept := LookProbeLights.pool_by_mesh(first,world,Vector3.ZERO,meshes)
	_check(first.visible and not kept.is_empty() and (kept[0].position as Vector3)==first.global_position,"the figure's light comes first")
	var near_kept := near.filter(func(light: OmniLight3D) -> bool: return light.visible).size()
	var far_kept := far.filter(func(light: OmniLight3D) -> bool: return light.visible).size()
	_check(near_kept==LookProbeLights.POOL-1,"the near mesh takes POOL lights with the figure's (%d of %d of its own)" % [near_kept,count])
	_check(far_kept==LookProbeLights.POOL,"the far mesh keeps its own budget (%d of %d)" % [far_kept,count])
	_check(kept.size()>LookProbeLights.POOL,"far apart meshes together shine more than POOL lights (%d)" % kept.size())
	_check(near[0].visible and not near[count-1].visible,"the lights nearest the focus win")
	_check(lone.visible,"a light no mesh takes still shines")
	# A light the pool does not manage (visible, even with no energy) takes a
	# place of the meshes it reaches first.
	var dark := _light(stage,Vector3(SIDE*0.5,1.0,SIDE*0.25))
	dark.light_energy = 0.0
	for light: OmniLight3D in world: light.visible = true
	first.visible = true
	LookProbeLights.pool_by_mesh(first,world,Vector3.ZERO,meshes,[dark] as Array[OmniLight3D])
	var beside := near.filter(func(light: OmniLight3D) -> bool: return light.visible).size()
	_check(beside==LookProbeLights.POOL-2,"a fixed light takes a place on its mesh (%d of the near mesh's own)" % beside)
	LookProbeLights.pool(first,world,Vector3.ZERO,[dark] as Array[OmniLight3D])
	var shining := world.filter(func(light: OmniLight3D) -> bool: return light.visible).size()+(1 if first.visible else 0)
	_check(shining==LookProbeLights.POOL-1,"the one pool leaves a place to a fixed light (%d)" % shining)
	# Lights of another world (a SubViewport's own, as the warm-up's) are none of the stage's.
	var other := SubViewport.new()
	other.own_world_3d = true
	root.add_child(other)
	var holder := Node3D.new()
	other.add_child(holder)
	var elsewhere := _light(holder,Vector3.ZERO)
	var managed: Array[OmniLight3D] = [first]
	managed.append_array(world)
	var found := LookProbeLights.unmanaged(root,stage.get_world_3d(),managed)
	_check(found.has(dark) and not found.has(elsewhere) and not found.has(first),"only the stage's world's other lights count (%d)" % found.size())
	print("LOOK PROBE POOL: %d checks, %d failures" % [checks,failures.size()])
	print("LOOK_PROBE_POOL %s" % ("PASS" if failures.is_empty() else "FAIL: "+"; ".join(failures)))
	quit(0 if failures.is_empty() else 1)

## A flat ground mesh SIDE m square with its low corner at `at`.
func _ground(parent: Node3D, at: Vector3) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(SIDE,0.5,SIDE)
	mesh.mesh = box
	parent.add_child(mesh)
	mesh.global_position = at+Vector3(SIDE*0.5,0.0,SIDE*0.5)
	return mesh

func _light(parent: Node3D, at: Vector3) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.omni_range = REACH
	light.light_energy = 1.0
	parent.add_child(light)
	light.global_position = at
	return light
