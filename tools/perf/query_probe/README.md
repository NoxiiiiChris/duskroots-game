# Engine probe

A plain 3D scene (400 boxes, a shadowed sun, 1,091 draw calls) that prints
the median frame of eight seconds: it reads an engine build, not the game
(Documentation/plan/performance.md, package 6e). On the M4 under macOS the
official Godot 4.6 reads 6.4 ms and the patched build 1.7 ms.

## The Windows reading

Copy this folder beside the two builds and run, in a terminal in that
place, first the official console build and then the patched one:

    Godot_v4.6-stable_win64_console.exe --path query_probe --script res://probe.gd
    godot.windows.editor.x86_64.console.exe --path query_probe --script res://probe.gd

Send back, for each, the line `PROBE ... median X ms` and the line
`OpenGL API ...` (the driver). Run each twice, in turn, with nothing else
busy on the PC. If the official build's `OpenGL API` line names ANGLE, add
`--rendering-driver opengl3` before `--path`: the engine issues the queries
only on native OpenGL (the patched build here has no ANGLE).

Then the GPU times, which cannot be read on macOS (they are 0 there in any
build): the same two builds with `--script res://profile_check.gd`. Both
should print a `viewport gpu` time above 0 in the line `CHECK measuring`,
and about the same one.

The patched Windows editor is built with
`python3 tools/perf/build_patched_godot.py --windows` (it lands in
`~/godot-build/out_new/windows/`; keep `godot.windows.editor.x86_64.exe`
beside the console starter, which only opens it with a console).
