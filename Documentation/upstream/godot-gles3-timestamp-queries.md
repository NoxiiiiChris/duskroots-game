# Draft for the Godot issue tracker: per-frame GL timestamp queries stall macOS

Status: draft, not sent (the user sends it, or releases it to be sent). The
readings are from `Documentation/progress/performance.md` (sections "The
median frame" and "The timestamp queries in Godot 4.6, and on Windows");
the patch below was built and measured on 2026-10-12 (plan, package 6e) and
is kept as `tools/perf/godot-4.6-gles3-timestamp-queries.patch`.

## Title

Compatibility renderer on macOS: `glQueryCounter` issued every frame makes
the main thread wait for the GPU (frame time 5x in a plain scene)

## Tested versions

- Reproducible in 4.6.stable (`89cea1439`) and 4.5.2.stable (`6ce3de25a`),
  official macOS editor builds.
- The code is the same in `master`
  (`drivers/gles3/storage/utilities.cpp`).

## System information

macOS 27.0, MacBook Air M4, Compatibility renderer, native OpenGL
("OpenGL API 4.1 Metal - 91.7 - Compatibility - Using Device: Apple -
Apple M4"), vsync off.

## Issue description

`GLES3::Utilities` records two timestamps every frame, "Internal Begin"
(`_capture_timestamps_begin`) and "Internal End"
(`capture_timestamps_end`). On desktop OpenGL (`is_gles_over_gl()`) each
`capture_timestamp` calls `glQueryCounter(..., GL_TIMESTAMP)`, whether or
not anything reads the timestamps (no visual profiler open, no viewport
measuring its render time, `capturing_timestamps` false).

Apple's OpenGL implementation over Metal answers `glQueryCounter` by
flushing the context and waiting for the GPU. A `sample` of the main
thread (10 s at 1 ms) shows 60 to 70 % of its time in:

```
RenderingServerDefault::_draw(bool, double)
 GLES3::Utilities::capture_timestamps_end()
  GLES3::Utilities::capture_timestamp(String const&)
   glQueryCounter_Exec                       (GLEngine)
    gldGetQueryInfo                          (AppleMetalOpenGLRenderer)
     GLDContextRec::flushContext(bool)       (AppleMetalOpenGLRenderer)
      _dispatch_semaphore_wait_slow -> semaphore_wait_trap
```

No other thread is busy meanwhile. Every frame is therefore the CPU's work
plus the GPU's, one after the other, and the GPU idles while the scripts
run.

The wait buys nothing on macOS: the timestamps read back as 0 there
(`viewport_get_measured_render_time_gpu` is 0.000 ms with
`viewport_set_measure_render_time` on, in the official build as in the
patched one), which #102634 already notes ("Apple just chooses to ignore
the timestamps"). The queries were added in #67032 to be always available;
their cost was not discussed there, and no issue or pull request found on
2026-10-12 covers it.

## Readings

Without the queries means: the same official binary with
`glQueryCounter` and `glGetQueryObjectui64v` interposed to do nothing
(`DYLD_INSERT_LIBRARIES`, a measuring aid; nothing else changes).

| Scene | With the queries | Without |
|---|---|---|
| Plain scene, 400 boxes, one shadowed sun, 1,091 draw calls, 1280x800 (4.6.stable) | 6.85 / 6.72 ms a frame | 1.38 / 1.41 ms |
| A game scene, about 450 draw calls, 880,000 triangles, standing (4.5.2) | 19.5 / 19.6 / 19.8 ms | 11.1 / 10.9 ms |
| The same, walking with chunks streaming in (4.5.2) | 22.2 ms | 12.5 ms |

With the patch below (4.6-stable built from source, arm64, against the
official 4.6.stable, alternating runs on the same machine):

| Scene | Official 4.6.stable | Patched |
|---|---|---|
| The plain scene above | 6.37 / 6.45 / 6.59 ms a frame | 1.94 / 1.71 / 1.62 ms |
| The game scene, standing | 19.6 / 19.6 ms | 11.4 / 12.5 ms |
| The same, walking with chunks streaming in | 22.0 / 22.6 ms | 14.4 to 17.3 ms (five runs) |

A `sample` of the patched build's main thread shows no `glQueryCounter`
in the plain scene; the remaining wait is the buffer swap.

ANGLE over Metal (`--rendering-driver opengl3_angle`), which issues no such
query, is slower in the game scene for other reasons (45.7 ms; the main
thread waits in `rx::mtl::BufferPool::allocateNewBuffer` in the shadow
passes), so it is no way round.

## Steps to reproduce

1. Open the minimal project (a script that builds a camera, a
   `DirectionalLight3D` with shadows, a subdivided plane and 400
   `MeshInstance3D` boxes, vsync off, and prints the median frame time of
   eight seconds).
2. Run it on macOS with the Compatibility renderer and native OpenGL.
3. Sample the process (`sample <pid> 5 1`): the main thread waits in
   `glQueryCounter` as above.

## Suggested change

Issue the GL timestamp query only when a reader exists: while
`capturing_timestamps` is set (the editor's visual profiler) or a viewport
measures its render time; record the CPU time as today in every case, and
read back (`glGetQueryObjectui64v`) only the queries that were issued.
The two internal timestamps of every frame then cost nothing when nobody
profiles.

## Patch

Against 4.6-stable (`89cea1439`); `capture_timestamp` is the same in
`master`. Every caller outside the driver already has a reader
(`RENDER_TIMESTAMP` is guarded by `capturing_timestamps`,
`RendererViewport::_draw_viewport` by `measure_render_time`), so only the
two internal timestamps change: they issue the query while
`capturing_timestamps` is set, read once per frame. A timestamp without a
query reports the GPU time of the closest queried one, so the frame
profile's base stays valid in the frames around a switch.

Not verified on macOS, because the timestamps are 0 there in any build:
that the visual profiler's GPU times are unchanged while it is open. That
is to be read on Windows or Linux.

```diff
diff --git a/drivers/gles3/storage/utilities.cpp b/drivers/gles3/storage/utilities.cpp
index b096a8a..b0cdedc 100644
--- a/drivers/gles3/storage/utilities.cpp
+++ b/drivers/gles3/storage/utilities.cpp
@@ -322,14 +322,25 @@ void Utilities::capture_timestamps_begin() {
 }
 
 void Utilities::capture_timestamp(const String &p_name) {
+	// Callers outside the driver only capture while something reads the result
+	// (`capturing_timestamps` or a viewport measuring its render time).
+	_capture_timestamp(p_name, true);
+}
+
+void Utilities::_capture_timestamp(const String &p_name, bool p_query_gpu) {
 	ERR_FAIL_COND(frames[frame].timestamp_count >= max_timestamp_query_elements);
 
+	// A GPU timestamp query can be expensive (Apple's OpenGL over Metal flushes
+	// the context and waits for the GPU), so it is only issued for a reader.
+	bool gpu_queried = false;
 #ifdef GL_API_ENABLED
-	if (RasterizerGLES3::is_gles_over_gl()) {
+	if (p_query_gpu && RasterizerGLES3::is_gles_over_gl()) {
 		glQueryCounter(frames[frame].queries[frames[frame].timestamp_count], GL_TIMESTAMP);
+		gpu_queried = true;
 	}
 #endif // GL_API_ENABLED
 
+	frames[frame].timestamp_gpu_queried[frames[frame].timestamp_count] = gpu_queried;
 	frames[frame].timestamp_names[frames[frame].timestamp_count] = p_name;
 	frames[frame].timestamp_cpu_values[frames[frame].timestamp_count] = OS::get_singleton()->get_ticks_usec();
 	frames[frame].timestamp_count++;
@@ -340,10 +351,20 @@ void Utilities::_capture_timestamps_begin() {
 	if (frames[frame].timestamp_count) {
 #ifdef GL_API_ENABLED
 		if (RasterizerGLES3::is_gles_over_gl()) {
+			// A timestamp without a query reports the GPU time of the closest queried one
+			// (the next one for those leading the frame), so that differences stay valid.
+			uint64_t gpu_time = 0;
+			for (uint32_t i = 0; i < frames[frame].timestamp_count; i++) {
+				if (frames[frame].timestamp_gpu_queried[i]) {
+					glGetQueryObjectui64v(frames[frame].queries[i], GL_QUERY_RESULT, &gpu_time);
+					break;
+				}
+			}
 			for (uint32_t i = 0; i < frames[frame].timestamp_count; i++) {
-				uint64_t temp = 0;
-				glGetQueryObjectui64v(frames[frame].queries[i], GL_QUERY_RESULT, &temp);
-				frames[frame].timestamp_result_values[i] = temp;
+				if (frames[frame].timestamp_gpu_queried[i]) {
+					glGetQueryObjectui64v(frames[frame].queries[i], GL_QUERY_RESULT, &gpu_time);
+				}
+				frames[frame].timestamp_result_values[i] = gpu_time;
 			}
 		}
 #endif // GL_API_ENABLED
@@ -354,11 +375,13 @@ void Utilities::_capture_timestamps_begin() {
 	frames[frame].timestamp_result_count = frames[frame].timestamp_count;
 	frames[frame].timestamp_count = 0;
 	frames[frame].index = Engine::get_singleton()->get_frames_drawn();
-	capture_timestamp("Internal Begin");
+	// Read once per frame: the flag can be set from another thread.
+	frame_internal_gpu_queries = capturing_timestamps;
+	_capture_timestamp("Internal Begin", frame_internal_gpu_queries);
 }
 
 void Utilities::capture_timestamps_end() {
-	capture_timestamp("Internal End");
+	_capture_timestamp("Internal End", frame_internal_gpu_queries);
 	frame = (frame + 1) % FRAME_COUNT;
 }
 
diff --git a/drivers/gles3/storage/utilities.h b/drivers/gles3/storage/utilities.h
index 9e40d59..e75e355 100644
--- a/drivers/gles3/storage/utilities.h
+++ b/drivers/gles3/storage/utilities.h
@@ -186,6 +186,7 @@ public:
 		GLuint queries[MAX_QUERIES];
 		TightLocalVector<String> timestamp_names;
 		TightLocalVector<uint64_t> timestamp_cpu_values;
+		bool timestamp_gpu_queried[MAX_QUERIES] = {}; // Whether a GL query was issued for the timestamp.
 		uint32_t timestamp_count = 0;
 		TightLocalVector<String> timestamp_result_names;
 		TightLocalVector<uint64_t> timestamp_cpu_result_values;
@@ -198,6 +199,7 @@ public:
 
 	Frame frames[FRAME_COUNT]; // Frames for capturing timestamps. We use 3 so we don't need to wait for commands to complete
 	uint32_t frame = 0;
+	bool frame_internal_gpu_queries = false; // `capturing_timestamps` as it was when the frame began.
 
 	virtual void capture_timestamps_begin() override;
 	virtual void capture_timestamp(const String &p_name) override;
@@ -206,6 +208,7 @@ public:
 	virtual uint64_t get_captured_timestamp_gpu_time(uint32_t p_index) const override;
 	virtual uint64_t get_captured_timestamp_cpu_time(uint32_t p_index) const override;
 	virtual String get_captured_timestamp_name(uint32_t p_index) const override;
+	void _capture_timestamp(const String &p_name, bool p_query_gpu);
 	void _capture_timestamps_begin();
 	void capture_timestamps_end();
 
```

## Minimal reproduction project

`tools/perf/query_probe` of this repository (`project.godot`, `probe.gd`),
to be attached as a zip.
