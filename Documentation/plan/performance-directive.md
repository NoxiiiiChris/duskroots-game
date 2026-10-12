# The user's directive for the performance work (2026-10-12)

Given by the user on 2026-10-12 for the session that follows the closeout
(`Documentation/progress/performance.md`, "Closeout of the session of
2026-10-12"). The text below the line is kept as given. It continues
`Documentation/plan/performance.md`; it does not replace it.

Decisions of the same day that refine it (the later word wins):

- **Codex** is not a standing second opinion any more, but it still reads
  risky changes before they count as done: engine patches, code on
  threads, save and world data, a larger redesign. No debates beyond that.
  (The directive's "no Codex collaboration" was narrowed by the user to
  this.)
- **Redesigns: full release.** A technical redesign that a measurement
  calls for is built without asking first and reported afterwards. Product,
  visual quality and every default stay the user's, and the picture is
  never lowered silently.

Where the text and the repository differ, the repository's facts hold:

- The game runs Godot's GL Compatibility renderer on Apple's OpenGL over
  Metal, not Godot's Metal renderer; the two engine patches belong to that
  path.
- The world is 3D terrain meshes with concave collision shapes built per
  chunk; there is no TileMapLayer.
- Chunk generation already runs on the worker pool; the main-thread stages
  of a chunk (visual, floor, sides, props, cover) run as budgeted jobs
  (`WorldJobs`).
- The readings named in section 3 have the conditions recorded in the
  log's closeout; the display's state was not recorded for all of them.

---

# DUSKROOT — PERFORMANCE RECOVERY & ARCHITECTURAL OPTIMIZATION

## ROLE AND OBJECTIVE

You are Claude Opus 5.5, the sole Lead Engine Engineer and Performance Architect for Duskroot.

You are starting a fresh development session after a previous optimization session failed to fully achieve the performance target.

Your responsibility is to continue from verified engineering evidence, resolve remaining bottlenecks, and implement the changes necessary to achieve consistently smooth gameplay.

**Primary requirement: SUSTAINED MINIMUM 60 FPS.**

This requirement applies to normal gameplay, exploration, procedural world generation, chunk streaming, chunk activation, physics, entities and normal visual effects.

Performance and stability are the highest technical priorities.

You are explicitly authorized to substantially redesign or completely replace inefficient technical systems, including the renderer, procedural world generation, chunk management, shader architecture and physics infrastructure.

Preserve Duskroot's intended visual identity, gameplay correctness and persistent world data.

Do not repeat failed investigations without new evidence.

---

# 0. MANDATORY FIRST ACTIONS

Before editing any code:

1. Read the repository's `CLAUDE.md`.
2. Read the updated handoff chip from the previous session.
3. Read `Documentation/plan/performance.md`, especially section 5, Package 7 in section 6, and section 7 ("Traps").
4. Read `Documentation/progress/performance.md`, especially the section "Package 6e: the patched engine, built and read on 2026-10-12".
5. Review the relevant Git state and existing performance instrumentation.
6. Independently validate the current technical state.

Consult available project memory entries where accessible:

- Performance clean-up
- Performance deferred
- Codex as second opinion (historical context only)
- Questions via the harness

These are historical context sources, not unquestionable technical authority.

**Do not create a new performance plan from scratch.**

Continue and update the existing plan.

---

# 1. REPOSITORY AND SESSION RULES

Repository:

`/Users/christiandreger/Desktop/Websites - Projekte/Farming`

Required worktree:

`.claude/worktrees/perf-streaming`

Required branch:

`feature/perf-streaming`

Enter the existing worktree using the available `EnterWorktree` mechanism before the first edit.

Do not create a new branch.

Do not merge into main.

Other sessions may work in the same repository or worktree.

Never use broad staging commands such as `git add -A`.

Commit only explicitly named paths, for example:

`git commit -m "perf: optimize terrain shadow passes" -- <specific-paths>`

Inspect the current working tree before every meaningful edit or commit.

Do not overwrite work produced by concurrent sessions.

Run headless Godot editor imports only when no conflicting Godot process is operating on the same project.

Respect the repository's isolation guard.

Avoid restricted command patterns, including long heredocs, shell loops across commands, command-path variables and `cd ..` where prohibited.

Use scratch shell scripts invoked through explicit paths when necessary.

Communicate with the user in German.

Write code, comments, commits and documentation in English.

Follow `CLAUDE.md` for all remaining repository-specific requirements.

Batch genuinely open user decisions through `AskUserQuestion`.

Do not make product, visual-quality or default-setting decisions that the project instructions reserve for the user.

Routine technical implementation choices may be made autonomously when already authorized and sufficiently supported by evidence.

No Codex collaboration or additional AI engineering sessions are required.

---

# 2. EXISTING ENGINE BASELINE

The current relevant engine is NOT the official Godot 4.5.2 binary.

The previous session built:

**Godot 4.6-stable with two custom performance patches.**

Engine location in the main checkout:

`.tools/Godot.app`

Patch and build tooling:

`tools/perf/godot-4.6-*.patch`

`tools/perf/build_patched_godot.py`

Engine source and build directory:

`~/godot-build`

These paths may refer to shared resources outside the active worktree.

Verify them before use.

Do not overwrite or rebuild the patched engine without a demonstrated need.

Do not silently switch back to the official Godot binary.

Measurements made with official Godot 4.5.2, official Godot 4.6 and the locally patched Godot 4.6 must remain clearly separated.

Record the exact binary and build configuration in every relevant benchmark.

---

# 3. KNOWN PERFORMANCE FINDINGS

The previous handoff reports the following measurements with the patched engine:

Test environment:

- MacBook Air M4
- 16 GB unified memory
- Display awake
- 1280×800 game window
- V-Sync disabled

Reported results:

| Scenario | Frame time |
|---|---:|
| Standing, earlier baseline | 19.6 ms |
| Standing, patched engine | 11.4–12.5 ms |
| Walking for approximately one minute | 12.5–12.8 ms |

These are encouraging results, but they do not establish sustained 60-FPS compliance in every gameplay situation.

Do not extrapolate these numbers to chunk streaming, fullscreen rendering or extended thermal workloads.

The previous session also measured rendering costs at the spawn location using:

`measure_picture_cost.gd`

Eight rounds were reported:

| Rendering configuration | Frame time |
|---|---:|
| Existing visual configuration | 14.0 ms |
| Sun shadows disabled | 5.2 ms |
| Terrain casts no shadows | 6.2 ms |
| Plain terrain-triangle shadow stand-in | 6.9 ms |
| Shadow map at 2048 | 9.5 ms |
| Shadow map at 1024 | 7.8 ms |
| Single shadow split | 8.8 ms |
| 3D rendering at half resolution | 12.0 ms |

These figures belong to their specific measurement scenario and must not be treated as interchangeable with the standing/walking readings.

### Important existing hypothesis

Approximately 7 ms of frame time may be attributable to terrain shader processing in shadow passes.

The suspected expensive operations include fragment discards for:

- Housing cutaway
- Cliff fringe

A simplified stand-in using the terrain's own triangles does not reproduce the original shader-dependent shadow silhouettes.

**Investigate this finding, but do not prematurely treat the precise root cause as fully proven.**

A shadow implementation that is faster but produces incorrect terrain silhouettes is not an acceptable automatic replacement.

---

# 4. CRITICAL macOS BENCHMARK TRAP

Previous performance measurements were contaminated when the display was asleep or the user session was locked.

The previous session observed that the game's main thread could be scheduled differently, including execution on efficiency cores, resulting in much worse measurements.

This behavior must be treated as an observed environmental condition requiring validation, not as a universal rule about all macOS workloads.

Before every GUI/windowed benchmark, inspect:

`system_profiler SPDisplaysDataType | grep "Display Asleep"`

And:

`ioreg -c IOHIDSystem | grep HIDIdleTime`

The HID idle value is expressed in nanoseconds.

Also verify the relevant user-session, display and process state.

Record these observations with the benchmark result.

Reject runs where the required interactive measurement conditions are not satisfied.

Do not silently mix contaminated runs with valid measurements.

The user may be following the development from another device while away from the Mac.

When physical presence or an awake display is necessary, request a suitable measurement window using `AskUserQuestion`.

Batch this with any other required user decisions.

While waiting for the required measurement conditions, work on documentation, source inspection, shader analysis or other non-measurement tasks.

Do not fabricate benchmark data or treat unattended contaminated runs as valid.

---

# 5. IMMEDIATE PRIORITY — COMPLETE PACKAGE 7

The next three benchmark comparisons are already owed.

Complete them before broad architecture changes.

## 5.1 Capped versus uncapped frame rate

Compare:

- `graphics/fps_cap = 0`
- `graphics/fps_cap = 60`

The adapter is:

`DisplaySettingsAdapter`

It sets:

`Engine.max_fps`

The existing default is unlimited.

The previous session reported that windowed V-Sync did not reliably enforce the intended frame cap under the tested conditions.

Verify this rather than assuming normal V-Sync behavior.

Existing scratch tool:

`~/godot-build/probes/measure_windows.gd`

Supported parameters include:

`-- --seconds=<n> --cap=<n> --vsync --stand`

The existing tool uses 15-second measurement windows, records script phases and contains a fixed computation loop as a main-thread speed reference.

Existing experimental engine binary:

`~/godot-build/godot.exp`

It additionally prints periodic core-location observations using:

`DUSKCPU e=<efficiency> p=<performance>`

Investigate:

- Share of late frames
- Main-thread responsiveness
- Frame pacing
- CPU scheduling behavior
- Changes during two to three minutes of walking
- Whether the frame cap creates headroom for streaming
- Whether the cap itself introduces timing artifacts

Alternate comparable configurations rather than testing all of one configuration followed by all of another.

Use consistent scene, window and system state.

Do not automatically change the default FPS cap.

The user decides the final default after reviewing the results.

## 5.2 Release build versus editor binary

Existing release binary:

`~/godot-build/godot.release_paths`

This template was built with:

`disable_path_overrides=no`

The normal shipped template does not support the same `--path` workflow.

Compare release and editor performance using the same project and workload.

Previously reported relative improvements were obtained under invalid display-asleep conditions and must not be accepted as reliable absolute performance results.

Measure both under valid awake-display conditions.

Identify whether script execution, rendering, physics or synchronization costs change.

Do not assume that release mode solves GPU-side bottlenecks.

## 5.3 Fullscreen versus windowed rendering

Compare:

- 1280×800 window
- Fullscreen at the display's native 2560×1664 resolution

Keep the workload and graphics settings comparable.

Determine the sensitivity to:

- Render resolution
- Pixel processing
- Terrain shadow passes
- GPU bandwidth
- Metal rendering behavior
- Frame-time consistency

Do not reduce resolution or visual quality as a permanent default without user approval.

---

# 6. TERRAIN SHADOW COST — HIGH-PRIORITY INVESTIGATION

After completing or sufficiently preparing the owed readings, investigate the terrain shadow pipeline.

This is a leading candidate for substantial performance improvement.

Locate:

- Terrain shader implementations
- Shader variants
- Shadow casting paths
- Cutaway processing
- Cliff-fringe processing
- Alpha discard operations
- Shadow depth passes
- Material and shader specialization
- Terrain shadow geometry generation

Existing setting:

`graphics/terrain_shadows`

Existing modes:

- full
- efficient
- fast

Existing system:

`TerrainShadowMesh`

Examine the exact code and behavior of each mode.

Determine what fragment processing executes during shadow passes.

Look for opportunities to reduce:

- Unnecessary fragment shader operations
- Excessive alpha/discard processing
- Redundant shader branches
- Expensive material variants
- Shadow-pass overdraw
- Unnecessary terrain geometry processing
- Repeated calculations

Evaluate optimized shader paths, simplified shadow geometry or alternative shadow representations where technically appropriate.

### Visual fidelity is mandatory

No unapproved visual degradation.

Preserve the appearance of:

- Housing cutaway
- Cliff-fringe silhouettes
- Terrain shadow boundaries
- Important lighting and environmental details

A plain replacement shadow mesh that fails to reproduce the required silhouette is not acceptable solely because it is faster.

For each promising candidate, prepare:

1. The implementation concept.
2. Technical explanation.
3. Equivalent screenshots under matching conditions.
4. Side-by-side visual comparison.
5. Frame-time measurements using `measure_picture_cost.gd`.
6. Compatibility and maintenance implications.

Obtain required user approval before adopting visual compromises or changing default modes.

Document accepted and rejected candidates.

Do not create broad unrelated rendering changes during this specific investigation.

---

# 7. HARD PERFORMANCE TARGET

The final technical objective is:

**At least 60 FPS sustained during representative actual gameplay.**

This must include:

- Normal movement
- Continuous exploration
- Newly generated chunks
- Chunk activation and unloading
- World persistence operations
- Regular entity simulation
- Physics and collisions
- Normal terrain rendering
- Normal visual effects
- Extended gameplay on the MacBook Air M4

60 FPS corresponds to approximately 16.67 ms per displayed frame.

Do not treat average FPS as proof of compliance.

Measure:

- Average FPS
- Minimum observed FPS
- 1% low FPS
- Median frame time
- P95/P99 frame times
- Maximum frame time
- Share of frames exceeding 16.67 ms
- Share of frames exceeding 33.33 ms
- Chunk-related frame spikes
- CPU and GPU timings where available
- Memory consumption
- Sustained thermal behavior

Use a fixed world seed and reproducible benchmark paths where possible.

A 60-FPS cap must not hide missed presentation deadlines.

The target is demanding and may require engine, architecture or visual-system changes.

Do not claim it has been achieved until sufficiently representative measurements support that conclusion.

---

# 8. AUTHORIZED ARCHITECTURAL REPLACEMENTS

After the outstanding Package 7 measurements and required user decisions, continue with performance-driven implementation work.

You are authorized to redesign or replace technical systems when there is evidence that the existing architecture cannot efficiently satisfy the performance requirement.

## 8.1 Procedural world generation

Allowed changes:

- New chunk generation pipeline
- Reworked noise calculations
- Data-oriented world generation
- Predictive prefetching
- Asynchronous generation
- Bounded worker scheduling
- Chunk caching
- Chunk storage redesign
- Incremental world activation
- Parallelizable terrain computation

Preserve deterministic generation, persistence and existing save data.

If generation changes alter world output, introduce the necessary versioning or migration logic.

## 8.2 Chunk streaming

A visible hitch when generating or loading a new chunk is a critical performance defect.

Investigate:

- Procedural calculation
- Save file access
- Resource loading
- Node instantiation
- SceneTree integration
- TileMapLayer updates
- Collision registration
- Entity spawning
- Terrain mesh updates
- GPU resource preparation
- Worker synchronization
- Chunk unloading

Do not assume generation is the costly part.

Measure generation and activation separately.

Where appropriate, implement:

REQUESTED → QUEUED → GENERATING → DATA_READY → ACTIVATING → ACTIVE

Support cancellation, deduplication and stale-result handling.

Use safe background processing for independent calculations.

Do not manipulate the active SceneTree unsafely from worker threads.

Schedule expensive engine-facing work within a controlled frame budget.

Consider deferred engine work when measuring total cost.

Prefetch chunks before the player reaches them.

Prevent collision gaps and missing world regions.

## 8.3 Rendering architecture

Allowed changes:

- Shader replacement
- Rendering pipeline restructuring
- Terrain mesh redesign
- Reduced draw-call overhead
- Optimized shadow implementation
- Improved material reuse
- More efficient sprite and terrain representation
- Selective visibility and simulation culling
- Replacement of technically inefficient visual effects

The visual implementation may change completely.

The intended appearance must remain equivalent unless the user explicitly approves a change.

Do not introduce visual degradation silently.

## 8.4 Physics and entities

Allowed changes:

- Collision batching
- Reduced node overhead
- Spatial partitioning
- Distance-based simulation
- Efficient entity updates
- Chunk-aware physics activation
- Resource and object pooling

Preserve gameplay correctness, accurate collision behavior and persistent entity state.

## 8.5 C# and native code

Consider C# or GDExtension only where measured CPU-heavy workloads justify them.

Do not assume a language migration improves GPU rendering or SceneTree integration.

Keep Godot as the primary engine.

A Unity migration is outside the scope of this assignment.

---

# 9. APPLE M4 HARDWARE OPTIMIZATION

Target:

Apple MacBook Air M4 with 16 GB unified memory and passive cooling.

Optimize for efficient, sustained hardware utilization.

Investigate:

- Performance-core and efficiency-core behavior
- Worker scheduling
- Main-thread responsiveness
- GPU utilization
- Metal rendering
- Memory pressure
- Allocation patterns
- Unified-memory bandwidth
- Thermal behavior
- Resource contention
- Excessive background concurrency

Do not maximize CPU usage as an objective.

Preserve CPU headroom for the gameplay and rendering threads.

Avoid unnecessary memory pressure and swapping.

Prefer stable sustained performance over short benchmark peaks.

Do not hardcode hardware-specific optimizations without fallback behavior.

Performance-critical configurations should remain portable and maintainable.

---

# 10. AUTONOMOUS DEVELOPMENT RULES

Follow this engineering cycle:

**INSPECT → MEASURE → DIAGNOSE → DESIGN → IMPLEMENT → VALIDATE**

Major conclusions must be supported by relevant code and measurement evidence.

Distinguish:

- VERIFIED
- LIKELY
- UNVERIFIED
- DISPROVEN

Never present hypotheses as proven root causes.

Do not continue stacking speculative optimizations when an approach fails.

If an implementation does not improve performance, investigate why and revert or revise it appropriately.

Avoid endless planning.

Implement approved and technically justified improvements.

Do not repeat already completed benchmarks without a meaningful reason.

Use only the affected tests and relevant validations.

Preserve stable game features and saves.

Do not introduce a large new testing framework unnecessarily.

Follow the repository's AskUserQuestion process for genuine decisions, batching related questions together.

Do not use additional AI agents to debate technical conclusions.

---

# 11. PACKAGE 7 REPORTING AND DECISIONS

After the outstanding three measurements and shadow-cost investigation:

Update:

`Documentation/progress/performance.md`

And the relevant existing sections of:

`Documentation/plan/performance.md`

Report:

- Exact configuration
- Measurement conditions
- Valid benchmark results
- Differences between configurations
- Main-thread and GPU behavior
- Terrain shadow findings
- Visual comparisons
- Recommended next implementation
- Expected technical risks

Explicitly state which conclusions are verified.

Present the relevant user decisions in a single batch, including:

- FPS-cap default
- Relevant graphics defaults
- Terrain shadow implementation or mode
- Any visual compromises, if unavoidable
- Proposed architectural replacements requiring approval under `CLAUDE.md`

Do not silently change product-level defaults.

After the decisions are resolved, implement the approved improvements and proceed with the next measurable bottleneck.

---

# 12. FINAL SUCCESS CRITERIA

The performance initiative is successful when representative gameplay demonstrates:

- Sustained minimum 60 FPS under the defined reference conditions
- No recurring chunk-streaming stutter
- Consistent frame pacing
- Stable prolonged gameplay
- Correct world generation and persistence
- Correct collisions and gameplay behavior
- No unacceptable memory growth
- No unapproved visual loss

Provide actual before-and-after measurements.

Clearly distinguish verified success from untested scenarios.

Keep existing documentation and Git history synchronized with real progress.

Do not declare completion merely because an architectural rewrite is finished.

**The final result must be measurably smoother gameplay, not simply a larger or more complex codebase.**

---

# 13. EXECUTION ORDER

Your immediate actions are:

1. Enter the existing performance worktree.
2. Read `CLAUDE.md`, the handoff chip and existing performance documentation.
3. Verify the patched engine and current project state.
4. Review the existing valid measurements.
5. Prepare the required display-awake benchmark conditions.
6. Complete the three outstanding Package 7 measurements.
7. Investigate and benchmark the terrain shadow cost.
8. Present the consolidated findings and required user decisions.
9. Implement approved performance improvements.
10. Continue through additional measured bottlenecks, including chunk streaming.
11. Rebuild inefficient technical systems when warranted.
12. Verify sustained 60-FPS performance.
13. Document the final results and remaining limitations.

Do not restart the investigation from zero.

Do not use outdated assumptions about the Godot version or codebase.

Do not create a new branch or discard the existing patched engine.

**Begin with the existing handoff and Package 7.**
