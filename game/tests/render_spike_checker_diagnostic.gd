extends "res://tests/render_spike_curve_raster_probe.gd"
## Opt-in forensic pass. Runs and retains the unchanged failing combined case first.
const PIXELS := [Vector2i(641,256),Vector2i(530,290),Vector2i(893,448)]
var poses: Dictionary = {}
var diagnostic_shader: Shader

func vector_data(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

func pose_data() -> Dictionary:
	var t := camera.get_camera_transform()
	var p := camera.get_camera_projection()
	return {"origin":vector_data(t.origin),"basis":[vector_data(t.basis.x),vector_data(t.basis.y),vector_data(t.basis.z)],"projection":[[p.x.x,p.x.y,p.x.z,p.x.w],[p.y.x,p.y.y,p.y.z,p.y.w],[p.z.x,p.z.y,p.z.z,p.z.w],[p.w.x,p.w.y,p.w.z,p.w.w]],"marker_screen":camera.unproject_position(MARKER),"pose_bytes":var_to_bytes(t).hex_encode()}

func capture(label: String) -> Image:
	if label=="combined-curved" or label.begins_with("combined-raster-"):
		poses[label] = camera.transform
		report.get_or_add("exact_camera",{})[label] = pose_data()
	return await super.capture(label)

func bytes_rgb(image: Image, pixel: Vector2i) -> Array:
	var c := image.get_pixelv(pixel)
	return [roundi(c.r*255),roundi(c.g*255),roundi(c.b*255)]

func decode_nibbles(parts: Array, start: int) -> Array:
	var bytes: Array = []
	for i in range(4): bytes.append(parts[start+i*2]+16*parts[start+i*2+1])
	return bytes

func build_shader() -> void:
	# Preserve the exact vertex source. Only fragment output is instrumented.
	var original := TerrainShader.code
	var vertex_source := original.substr(original.find("void vertex()"),original.find("void fragment()")-original.find("void vertex()"))
	var declarations := original.substr(original.find("uniform float"),original.find("void vertex()")-original.find("uniform float"))
	diagnostic_shader = Shader.new()
	diagnostic_shader.code = "shader_type spatial;\nrender_mode world_vertex_coords, cull_disabled, unshaded, fog_disabled;\n"+declarations+"uniform int diagnostic_channel = 0;\nuniform bool diagnostic_constant = false;\nuniform bool diagnostic_ramp = false;\n"+vertex_source+"""
vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}
void fragment() {
	vec2 value = diagnostic_constant ? vec2(1.234567, -18.76543) : logical_xz;
	uint x = floatBitsToUint(value.x);
	uint z = floatBitsToUint(value.y);
	vec3 encoded = vec3(0.0);
	for (int i=0; i<3; i++) {
		int k = diagnostic_channel*3+i;
		uint value_bits = k<8 ? x : z;
		uint nibble = (value_bits >> uint((k%8)*4)) & 15u;
		if (diagnostic_ramp) nibble = uint(int(FRAGCOORD.x)%16);
		encoded[i] = (32.0+12.0*float(nibble))/255.0;
	}
	ALBEDO = OUTPUT_IS_SRGB ? encoded : to_linear(encoded);
}
"""

func read_coordinates(label: String, shift: Vector2i, constant: bool = false) -> Array:
	terrain_material.set_shader_parameter("diagnostic_constant",constant)
	var channels: Array = []
	for channel in range(6):
		terrain_material.set_shader_parameter("diagnostic_channel",channel)
		channels.append(await super.capture("forensic-"+label+"-bytes-"+str(channel)))
	var values: Array = []
	for pixel in PIXELS:
		var current: Vector2i = pixel+Vector2i(-shift.x,shift.y)
		var parts: Array = []
		for image in channels:
			for byte in bytes_rgb(image,current): parts.append(roundi((byte-32)/12.0))
		var xbytes := decode_nibbles(parts,0)
		var zbytes := decode_nibbles(parts,8)
		var x := PackedByteArray(xbytes).decode_float(0)
		var z := PackedByteArray(zbytes).decode_float(0)
		values.append({"baseline_pixel":[pixel.x,pixel.y],"current_pixel":[current.x,current.y],"x":x,"z":z,"x_bytes":xbytes,"z_bytes":zbytes,"cpu_checker":fposmod(floor(x)+floor(z),2.0),"ray_origin":vector_data(camera.project_ray_origin(Vector2(current)+Vector2(0.5,0.5))),"ray_normal":vector_data(camera.project_ray_normal(Vector2(current)+Vector2(0.5,0.5)))})
	return values

func nearby_triangles() -> Array:
	var result: Array = []
	for child in scene.get_children():
		if not child is MeshInstance3D or child.material_override!=terrain_material: continue
		var arrays: Array = child.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for index in range(0,indices.size(),3):
			var a := vertices[indices[index]]
			var selected := false
			for point in [Vector3(2.1365,0,-13),Vector3(1,0,-9.231),Vector3(15,0,-11.2735)]:
				if absf(a.x-point.x)<1 and absf(a.z-point.z)<1: selected = true
			if selected:
				result.append([vector_data(a),vector_data(vertices[indices[index+1]]),vector_data(vertices[indices[index+2]])])
	return result

func test_modes() -> void:
	await super.test_modes()
	var original_shader := terrain_material.shader
	var original_pose := camera.transform
	build_shader()
	terrain_material.shader = diagnostic_shader
	camera.transform = poses["combined-curved"]
	terrain_material.set_shader_parameter("diagnostic_ramp",true)
	var ramp := await super.capture("forensic-nibble-ramp")
	for x in range(32,288):
		var rgb := bytes_rgb(ramp,Vector2i(x,16))
		var correct := true
		for byte in rgb:
			if roundi((byte-32)/12.0)!=x%16: correct = false
		check.call(correct,"Forensic nibble ramp decodes exactly at x="+str(x))
	terrain_material.set_shader_parameter("diagnostic_ramp",false)
	var calibration := await read_coordinates("constant",Vector2i.ZERO,true)
	for sample in calibration:
		check.call(sample.x_bytes==[75,6,158,63] and sample.z_bytes==[154,31,150,193],"Forensic GPU byte transport matches known float32 constants")
	report["terrain_triangles"] = nearby_triangles()
	var cases: Array = []
	for curved in [false,true]:
		check.call(curve_enabled(curved),"Forensic curve state selected")
		for key in poses:
			camera.transform = poses[key]
			var index := int(key.trim_prefix("combined-raster-")) if key!="combined-curved" else -1
			var shift := Vector2i(OFFSETS[index].round()) if index>=0 else Vector2i.ZERO
			var label: String = ("curved-" if curved else "flat-")+key
			var coordinates := await read_coordinates(label,shift)
			cases.append({"label":label,"curved":curved,"camera":pose_data(),"coordinates":coordinates})
	terrain_material.shader = original_shader
	check.call(curve_enabled(true),"Forensic pose controls retain original curved shader")
	var controls: Array = []
	# These are separate causal interventions; original failures above remain mandatory.
	for pair in [["combined-raster-0","combined-curved",Vector2i.ZERO],["combined-raster-6","combined-raster-7",Vector2i(-1,1)]]:
		camera.transform = poses[pair[1]]
		var controlled := await super.capture("forensic-pose-control-"+pair[0])
		var baseline := Image.load_from_file(output+"/curve-combined-curved.png")
		var difference := aligned_difference(baseline,controlled,pair[2])
		check.call(difference.changed_pixels==0,"Forensic exact pose substitution removes isolated offset failure: "+pair[0])
		controls.append({"original_case":pair[0],"substituted_pose":pair[1],"difference":difference})
	camera.transform = original_pose
	check.call(curve_enabled(false),"Forensic original shader and flat state restored")
	var restored := await super.capture("forensic-original-restored")
	var original := Image.load_from_file(output+"/curve-combined-flat.png")
	check.call(restored.get_data()==original.get_data(),"Forensic instrumentation restores original pixels bitwise")
	report["forensic"] = {"calibration":calibration,"cases":cases,"pose_controls":controls,"production_mutation":false,"original_case_unchanged":true}
