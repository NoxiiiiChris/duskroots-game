extends SceneTree

const CurveProfile = preload("res://scripts/world/curve_presentation_system.gd")
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error("FAIL: "+message)

func _initialize() -> void:
	for value: Variant in [null,true,"0.01",-0.01,0.11,NAN,INF]:
		check(CurveProfile.create(value,6,48,8)==null,"Reject invalid/coerced curve strength")
	for value: Variant in [null,true,4.99,33,NAN,INF]:
		check(CurveProfile.create(0.01,value,48,8)==null,"Reject unsafe/invalid flat radius")
	for value: Variant in [null,true,6,129,NAN,INF]:
		check(CurveProfile.create(0.01,6,value,8)==null,"Reject invalid/overlapping radius limit")
	for value: Variant in [null,true,-1,33,NAN,INF]:
		check(CurveProfile.create(0.01,6,48,value)==null,"Reject invalid displacement cap")
	check(not CurveProfile.new().valid() and is_nan(CurveProfile.new().drop(Vector3.ZERO,Vector3.ZERO)),"Unconfigured curve fails closed")
	var profile := CurveProfile.create(0.01,6,48,8)
	var unchanged := profile.as_data()
	for point: Vector3 in [Vector3.ZERO,Vector3(3,2,4),Vector3(6,0,0),Vector3(-6,8,0)]:
		check(profile.project_point(point,Vector3.ZERO)==point,"Flat near field preserves exact point")
		check(profile.project_normal(point,Vector3.UP,Vector3.ZERO)==Vector3.UP,"Flat near field preserves normal")
	for distance in [7.0,10.0,18.0,32.0,48.0,64.0]:
		for sign_value in [-1,1]:
			var point := Vector3(distance*sign_value,2,0)
			var expected := minf(8,0.01*pow(minf(distance,48)-6,2))
			check(is_equal_approx(profile.drop(point,Vector3.ZERO),expected),"Symmetric bounded parabolic drop")
			var projected := profile.project_point(point,Vector3.ZERO)
			check(is_equal_approx(projected.y,2-expected) and projected.x==point.x and projected.z==point.z,"Projection changes only visual height")
			check(profile.unproject_point(projected,Vector3.ZERO).is_equal_approx(point),"Local point inverse restores logical coordinates")
			check(is_equal_approx(profile.drop(point+Vector3(31,9,-57),Vector3(31,9,-57)),expected),"Translating focus and point together preserves drop")
			var normal := profile.project_normal(point,Vector3.UP,Vector3.ZERO)
			check(is_equal_approx(normal.length(),1) and normal.y>0,"Deformed normal is finite unit/upward")
	var point := Vector3(12,0,5)
	var step := 0.01
	var dx := (profile.project_point(point+Vector3.RIGHT*step,Vector3.ZERO)-profile.project_point(point-Vector3.RIGHT*step,Vector3.ZERO)).normalized()
	var dz := (profile.project_point(point+Vector3.BACK*step,Vector3.ZERO)-profile.project_point(point-Vector3.BACK*step,Vector3.ZERO)).normalized()
	check(profile.project_normal(point,Vector3.UP,Vector3.ZERO).distance_to(dz.cross(dx).normalized())<0.0001,"Analytic normal matches finite-difference surface")
	for value: Vector3 in [Vector3(NAN,0,0),Vector3(INF,0,0),Vector3(8193,0,0)]:
		check(not profile.project_point(value,Vector3.ZERO).is_finite() and is_nan(profile.drop(Vector3.ZERO,value)),"Reject nonfinite/out-of-local-range points and focus")
	for normal: Vector3 in [Vector3.ZERO,Vector3(0,2,0),Vector3(0,NAN,0)]:
		check(not profile.project_normal(Vector3.ZERO,normal,Vector3.ZERO).is_finite(),"Reject invalid input normals")
	for disabled in [CurveProfile.create(0,6,48,8),CurveProfile.create(0.01,6,48,0)]:
		check(disabled.project_point(point,Vector3.ZERO)==point,"Zero strength/cap is exact identity")
	check(profile.as_data()==unchanged and profile.copy().as_data()==unchanged,"Queries and copies preserve profile data")
	check(not profile.project_point(Vector3(18,-8191,0),Vector3.ZERO).is_finite(),"Projection refuses a result outside the bounded local domain")
	check(not profile.unproject_point(Vector3(18,8191,0),Vector3.ZERO).is_finite(),"Inverse refuses a result outside the bounded local domain")
	var capped := CurveProfile.create(0.01,6,10,8)
	check(is_equal_approx(capped.drop(Vector3(100,0,0),Vector3.ZERO),0.16) and capped.project_normal(Vector3(100,0,0),Vector3.UP,Vector3.ZERO)==Vector3.UP,"Radius cap limits drop and returns horizontal normal")
	var subtle := CurveProfile.subtle_default()
	for pair in [[0,0.0],[8,0.0],[18,0.06],[32,0.3456],[64,1.5]]:
		var local := Vector3(pair[0],0,0)
		check(is_equal_approx(subtle.drop(local,Vector3.ZERO),pair[1]),"Subtle default has explicit bounded local falloff")
		check(is_equal_approx(subtle.drop(local+Vector3(1000,0,-2000),Vector3(1000,0,-2000)),pair[1]),"Exploration/local-origin translation never increases subtle curvature")
		check(subtle.drop(local,Vector3.ZERO)<=profile.drop(local,Vector3.ZERO),"Subtle profile never exceeds old stress profile")
	check(subtle.drop(Vector3(18,0,0),Vector3.ZERO)<=profile.drop(Vector3(18,0,0),Vector3.ZERO)/20,"18m view drop is reduced by at least twentyfold")
	check(subtle.copy().as_data()==subtle.as_data(),"Subtle default survives independent profile copies")
	print("CURVE PRESENTATION: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
