# Draft for the Godot issue tracker: per-frame GL timestamp queries stall macOS

Status: draft, not sent (the user sends it, or releases it to be sent). The
readings are from `Documentation/progress/performance.md` (sections "The
median frame" and "The timestamp queries in Godot 4.6, and on Windows");
the patch is written and checked by the engine build (plan, package 6e) and
is attached then.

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

## Readings

Without the queries means: the same official binary with
`glQueryCounter` and `glGetQueryObjectui64v` interposed to do nothing
(`DYLD_INSERT_LIBRARIES`, a measuring aid; nothing else changes).

| Scene | With the queries | Without |
|---|---|---|
| Plain scene, 400 boxes, one shadowed sun, 1,091 draw calls, 1280x800 (4.6.stable) | 6.85 / 6.72 ms a frame | 1.38 / 1.41 ms |
| A game scene, about 450 draw calls, 880,000 triangles, standing (4.5.2) | 19.5 / 19.6 / 19.8 ms | 11.1 / 10.9 ms |
| The same, walking with chunks streaming in (4.5.2) | 22.2 ms | 12.5 ms |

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

## Minimal reproduction project

`tools/perf/query_probe` of this repository (`project.godot`, `probe.gd`),
to be attached as a zip.
