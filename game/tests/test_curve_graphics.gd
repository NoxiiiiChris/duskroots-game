extends SceneTree
## Focused real-GPU runner for curve art-direction iterations.
const Probe = preload("res://tests/render_spike_curve_probe.gd")
const CombinedProbe = preload("res://tests/render_spike_curve_raster_probe.gd")
const CheckerDiagnostic = preload("res://tests/render_spike_checker_diagnostic.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("Curve graphics requires a real graphics backend; NOT_RUN")
		quit(1)
		return
	var forensic := "--checker-diagnostic" in OS.get_cmdline_user_args()
	var combined := "--combined-raster" in OS.get_cmdline_user_args()
	var output := ProjectSettings.globalize_path("res://../artifacts/"+("render-checker-diagnostic" if forensic else ("render-curve-raster" if combined else "render-curve"))+"/latest")
	DirAccess.make_dir_recursive_absolute(output)
	var probe = CheckerDiagnostic.new() if forensic else (CombinedProbe.new() if combined else Probe.new())
	var report: Dictionary = await probe.run(self,output,check)
	report.merge({"checks":checks,"failures":failures,"engine":Engine.get_version_info().string,"rendering_method":RenderingServer.get_current_rendering_method(),"rendering_driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name()})
	var file := FileAccess.open(output+"/graphical.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	print("CURVE GRAPHICS: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
