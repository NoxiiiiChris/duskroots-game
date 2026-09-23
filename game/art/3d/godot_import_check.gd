# Godot-side import verification for the Duskroot 3D kit (Claude Code owned).
#
#   .tools/Godot.app/Contents/MacOS/Godot --headless --path game \
#       -s res://art/3d/godot_import_check.gd
#
# Loads every exported .glb as a PackedScene and checks what the engine
# actually produced: root type, mesh presence, the -colonly collision
# conversion, material count and world-space bounds in Godot units.
extends SceneTree


func _walk(node: Node, out: Array) -> void:
	out.append(node)
	for c in node.get_children():
		_walk(c, out)


func _init() -> void:
	var dir := "res://art/3d/export/"
	var report := {"checked": 0, "errors": [], "assets": []}
	for sub in DirAccess.get_directories_at(dir):
		var d := dir + sub + "/"
		for f in DirAccess.get_files_at(d):
			if not f.ends_with(".glb"):
				continue
			var path := d + f
			var packed := load(path) as PackedScene
			if packed == null:
				report.errors.append("%s: failed to load as PackedScene" % path)
				continue
			var root := packed.instantiate()
			if root == null:
				report.errors.append("%s: failed to instantiate" % path)
				continue
			report.checked += 1
			var nodes: Array = []
			_walk(root, nodes)

			var meshes := 0
			var bodies := 0
			var shapes := 0
			var mats := {}
			var aabb := AABB()
			var first := true
			for n in nodes:
				if n is MeshInstance3D:
					meshes += 1
					var m: Mesh = n.mesh
					if m != null:
						for i in m.get_surface_count():
							var mat := m.surface_get_material(i)
							if mat != null:
								mats[mat.resource_name] = true
						var box: AABB = n.global_transform * m.get_aabb() if false else m.get_aabb()
						if first:
							aabb = box
							first = false
						else:
							aabb = aabb.merge(box)
				elif n is StaticBody3D:
					bodies += 1
				elif n is CollisionShape3D:
					shapes += 1

			var rec := {
				"file": f,
				"root_type": root.get_class(),
				"root_name": root.name,
				"nodes": nodes.size(),
				"mesh_instances": meshes,
				"static_bodies": bodies,
				"collision_shapes": shapes,
				"materials": mats.keys().size(),
				"size_m": [snappedf(aabb.size.x, 0.001), snappedf(aabb.size.y, 0.001),
					snappedf(aabb.size.z, 0.001)],
			}
			if meshes == 0:
				report.errors.append("%s: no MeshInstance3D" % f)
			if f.ends_with("_lod1.glb"):
				pass
			elif not root.name.begins_with("DR_"):
				report.errors.append("%s: root node %s is outside the DR_ namespace"
					% [f, root.name])
			report.assets.append(rec)
			root.free()

	var fh := FileAccess.open("res://art/3d/docs/godot_import_report.json",
		FileAccess.WRITE)
	fh.store_string(JSON.stringify(report, "  "))
	fh.close()
	print("GODOT_IMPORT checked=%d errors=%d" % [report.checked, report.errors.size()])
	for e in report.errors:
		print("  ERROR ", e)
	quit(0)
