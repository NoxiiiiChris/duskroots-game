extends SceneTree

const PixelProjection = preload("res://scripts/world/world_pixel_projection.gd")
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error("FAIL: "+message)

func _initialize() -> void:
	for value: Variant in [null,true,7,257,32.0,"32"]:
		check(PixelProjection.create(value,1)==null,"Reject invalid/coerced native PPM")
	for value: Variant in [null,false,0,5,1.0,"1"]:
		check(PixelProjection.create(32,value)==null,"Reject invalid/coerced raster zoom")
	var unconfigured := PixelProjection.new()
	check(not unconfigured.valid() and unconfigured.pixels_per_metre()==0 and not unconfigured.snap_focus(Vector3.ZERO).is_finite(),"Unconfigured projection fails closed")
	for zoom in [1,2,3,4]:
		var projection := PixelProjection.create(32,zoom)
		check(projection.pixels_per_metre()==32*zoom and is_equal_approx(projection.camera_size(480),15.0/zoom),"Integer display scale and viewport height determine exact PPM")
		for value: Variant in [null,true,63,8193,480.0]:
			check(is_nan(projection.camera_size(value)),"Invalid viewport height fails closed")
		for phase: Vector2 in [Vector2.ZERO,Vector2(0.25,0.75)]:
			for point: Vector3 in [Vector3.ZERO,Vector3(1.13,2.29,-3.41),Vector3(-23.27,-1.31,35.16),Vector3(128,0,-128)]:
				var snapped := projection.snap_focus(point,phase)
				var pixel := projection.screen_plane(snapped)*projection.pixels_per_metre()+phase
				check((pixel-pixel.round()).length()<0.005,"Snapped focus lands on declared raster phase")
				check((projection.screen_plane(snapped-point)*projection.pixels_per_metre()).abs().x<=0.505 and (projection.screen_plane(snapped-point)*projection.pixels_per_metre()).abs().y<=0.505,"Presentation correction stays within half a pixel per screen axis")
				check(absf((snapped-point).dot(PixelProjection.TOWARD))<0.00005,"Snap preserves camera depth component")
				var shifted := projection.snap_focus(point+(PixelProjection.RIGHT*3+PixelProjection.UP*-2)/projection.pixels_per_metre(),phase)
				check((projection.screen_plane(shifted-snapped)*projection.pixels_per_metre()-Vector2(3,-2)).length()<0.01,"Positive/negative whole-pixel motion remains translation equivariant")
		for point: Vector3 in [Vector3(NAN,0,0),Vector3(INF,0,0),Vector3(9000,0,0)]:
			check(not projection.snap_focus(point).is_finite(),"Reject nonfinite/out-of-local-range focus")
		for phase: Vector2 in [Vector2(-0.1,0),Vector2(1,0),Vector2(0,NAN)]:
			check(not projection.snap_focus(Vector3.ZERO,phase).is_finite(),"Reject invalid origin phase")
		var pose := projection.camera_pose(Vector3(1,2,3))
		check(pose.basis.is_equal_approx(Basis(PixelProjection.RIGHT,PixelProjection.UP,PixelProjection.TOWARD)),"Pose preserves exact isometric basis without per-frame look_at drift")
		check(not projection.camera_pose(Vector3.ZERO,NAN).origin.is_finite(),"Reject nonfinite camera distance")
	for native_ppm in [8,32,256]:
		for zoom in [1,4]:
			var projection := PixelProjection.create(native_ppm,zoom)
			for point: Vector3 in [Vector3(8191,0,0),Vector3(-4096,0,4096)]:
				var result := projection.snap_focus(point)
				var pixel := projection.screen_plane(result)*projection.pixels_per_metre()
				check(not result.is_finite() or (pixel-pixel.round()).length()<=0.0142,"Large local focus either meets raster precision or fails closed for rebasing")
	print("PIXEL PROJECTION: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
