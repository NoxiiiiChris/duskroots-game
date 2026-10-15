#!/usr/bin/env python3
"""Builds the repository's Godot engine from source with this folder's patches.

The engine the tests, the tools and the editor use is Godot 4.6-stable built
with `godot-4.6-*.patch` (Documentation/plan/performance.md, package 6e):

* `godot-4.6-gles3-timestamp-queries.patch`: the GLES3 driver issues its two
  per-frame GL timestamp queries only while something reads them (on macOS
  each one made the main thread wait for the GPU);
* `godot-4.6-gdscript-finish-cleanup.patch`: GDScript's exit cleanup holds
  every script until all are cleared (it stopped at a freed list entry and
  left scripts with their static caches to be reported as leaks);
* `godot-4.6-gles3-whole-number-upscale.patch`: a 3D picture drawn at a
  whole fraction of its target (`scaling_3d_scale` 0.5) is scaled up by
  copying texels instead of the linear filter (the render resolution
  setting: pixel art stays crisp; any other ratio is filtered as before);
* `godot-4.6-gles3-lazy-variants.patch`: where the GL offers no program
  binaries (Apple's OpenGL: no shader cache on disk), a shader's first bind
  compiles the program it asks for and no default program of every variant
  (188 of a start and walk's 316 compiles, and a first bind in play 18 to
  28 ms of a frame instead of 67 to 107: read on 2026-10-13).

The source is cloned outside the repository (default `~/godot-build`) and
nothing is installed: the script ends with the packed results under
`<build dir>/out_new` and prints where they go. Needs git, `uvx` (SCons runs
through it) and the platform's compiler: on macOS the Xcode command line
tools (and, for `--windows`, mingw-w64); on Linux (x86_64, the home server,
user decision 2026-10-14: the patched 4.6 on every machine) the packages
listed in `LINUX_PACKAGES`.

    python3 tools/perf/build_patched_godot.py --check    # source and patches only
    python3 tools/perf/build_patched_godot.py            # this host's editor and templates
    python3 tools/perf/build_patched_godot.py --windows  # macOS only: and the Windows editor

The host decides what is built: macOS builds the editor and the universal
macOS templates, Linux the editor (headless import, tests, the dedicated
server's work) and the Linux templates the dedicated server is exported with.

Assembled from the commands run on 2026-10-12 (M4, about 15 minutes for the
editor and 5 to 7 for each template from scratch).
"""
from __future__ import annotations

import argparse
import os
import pathlib
import shutil
import subprocess
import sys

TAG = "4.6-stable"
COMMIT = "89cea143987d564363e15d207438530651d943ac"
SOURCE_URL = "https://github.com/godotengine/godot.git"
TEMPLATE_VERSION = "4.6.stable"
PATCHES = ("godot-4.6-gles3-timestamp-queries.patch", "godot-4.6-gdscript-finish-cleanup.patch", "godot-4.6-gles3-whole-number-upscale.patch",
           "godot-4.6-gles3-lazy-variants.patch")
JOBS = 10  # macOS (M4); Linux uses every core of its host
# The game is GL Compatibility only: no Vulkan SDK is needed. Metal is built
# for arm64 alone (the engine's rule), so the x86_64 slices are OpenGL only.
MAC_COMMON = ("platform=macos", "vulkan=no", "debug_symbols=no")
MAC_TARGETS = (
    ("arm64", "editor", ("metal=yes",)),
    ("arm64", "template_release", ("metal=yes",)),
    ("arm64", "template_debug", ("metal=yes",)),
    ("x86_64", "template_release", ()),
    ("x86_64", "template_debug", ()),
)
WINDOWS_ARGS = ("platform=windows", "arch=x86_64", "target=editor", "use_mingw=yes", "vulkan=no", "d3d12=no", "debug_symbols=no")
# Linux x86_64, also GL Compatibility only. Clients are Windows and macOS
# (user 2026-10-14): the Linux templates serve the headless dedicated server.
LINUX_COMMON = ("platform=linuxbsd", "arch=x86_64", "vulkan=no", "debug_symbols=no")
LINUX_TARGETS = ("editor", "template_release", "template_debug")
# Debian/Ubuntu build dependencies of the linuxbsd platform (Godot's "Compiling
# for Linux" page), printed when the compiler or a library is missing.
LINUX_PACKAGES = ("build-essential", "pkg-config", "libx11-dev", "libxcursor-dev", "libxinerama-dev", "libgl1-mesa-dev",
                  "libglu1-mesa-dev", "libasound2-dev", "libpulse-dev", "libudev-dev", "libxi-dev", "libxrandr-dev",
                  "libwayland-dev")
# Export template names Godot 4 looks for in export_templates/<version>/.
LINUX_TEMPLATE_NAMES = {"template_release": "linux_release.x86_64", "template_debug": "linux_debug.x86_64"}


def run(command: list[str], cwd: pathlib.Path | None = None, quiet: bool = False) -> subprocess.CompletedProcess[str]:
    return subprocess.run(command, cwd=cwd, text=True, capture_output=quiet, check=False)


def must(command: list[str], cwd: pathlib.Path | None = None) -> None:
    if run(command, cwd).returncode != 0:
        sys.exit(f"failed: {' '.join(command)}")


def ensure_source(source: pathlib.Path) -> None:
    if not source.exists():
        source.parent.mkdir(parents=True, exist_ok=True)
        must(["git", "clone", "--depth", "1", "--branch", TAG, SOURCE_URL, str(source)])
    head = run(["git", "rev-parse", "HEAD"], source, quiet=True).stdout.strip()
    if head != COMMIT:
        sys.exit(f"{source} is at {head}, expected {COMMIT} ({TAG})")


def apply_patches(source: pathlib.Path, patches: pathlib.Path) -> None:
    for name in PATCHES:
        patch = str(patches / name)
        if run(["git", "apply", "--check", "-R", patch], source, quiet=True).returncode == 0:
            print(f"already applied: {name}")
        elif run(["git", "apply", "--check", patch], source, quiet=True).returncode == 0:
            must(["git", "apply", patch], source)
            print(f"applied: {name}")
        else:
            sys.exit(f"{name} neither applies nor is applied: the source has other changes")
    changed = run(["git", "status", "--short"], source, quiet=True).stdout.split("\n")
    print("changed files:", ", ".join(line[3:] for line in changed if line))


def scons(source: pathlib.Path, arguments: tuple[str, ...], jobs: int) -> None:
    must(["uvx", "scons", *arguments, f"-j{jobs}"], source)


def check_linux_tools() -> None:
    missing = [tool for tool in ("g++", "pkg-config", "uvx") if shutil.which(tool) is None]
    if missing:
        sys.exit(f"missing on this host: {', '.join(missing)}\n"
                 f"  sudo apt-get install -y {' '.join(LINUX_PACKAGES)}\n"
                 "  and uv from its official installer (uvx runs SCons)")


def pack_linux(source: pathlib.Path, out: pathlib.Path) -> None:
    if out.exists():
        sys.exit(f"{out} exists: move it away first (nothing is overwritten)")
    binaries = source / "bin"
    (out / "linux").mkdir(parents=True)
    editor = out / "linux" / "godot.linuxbsd.editor.x86_64"
    shutil.copy2(binaries / "godot.linuxbsd.editor.x86_64", editor)
    (out / "templates").mkdir()
    for target, name in LINUX_TEMPLATE_NAMES.items():
        shutil.copy2(binaries / f"godot.linuxbsd.{target}.x86_64", out / "templates" / name)
    (out / "templates" / "version.txt").write_text(TEMPLATE_VERSION + "\n")
    print(f"""
packed under {out}. To install (by hand, with no Godot running on the repository):
  linux/{editor.name} -> <checkout>/.tools/godot-linux/{editor.name}
                           (the engine of tests and tools here: export GODOT_BIN=<that path>)
  templates/*             -> ~/.local/share/godot/export_templates/{TEMPLATE_VERSION}/ on this host, and
                           ~/Library/Application Support/Godot/export_templates/{TEMPLATE_VERSION}/ on the Mac
                           to export the dedicated server from there
Keep what is replaced under another name.""")


def pack_macos(source: pathlib.Path, out: pathlib.Path, windows: bool) -> None:
    if out.exists():
        sys.exit(f"{out} exists: move it away first (nothing is overwritten)")
    binaries = source / "bin"
    template = out / "templates" / "macos_template.app"
    shutil.copytree(source / "misc/dist/macos_template.app", template)
    (template / "Contents/MacOS").mkdir(parents=True)
    for target in ("release", "debug"):
        universal = template / "Contents/MacOS" / f"godot_macos_{target}.universal"
        must(["lipo", "-create", str(binaries / f"godot.macos.template_{target}.arm64"),
              str(binaries / f"godot.macos.template_{target}.x86_64"), "-output", str(universal)])
        universal.chmod(0o755)
    must(["zip", "-q", "-9", "-r", "macos.zip", "macos_template.app"], out / "templates")
    (out / "templates" / "version.txt").write_text(TEMPLATE_VERSION + "\n")
    app = out / "Godot.app"
    shutil.copytree(source / "misc/dist/macos_tools.app", app)
    (app / "Contents/MacOS").mkdir(parents=True)
    shutil.copy2(binaries / "godot.macos.editor.arm64", app / "Contents/MacOS/Godot")
    # Signed ad hoc: enough to run on this machine.
    must(["codesign", "--force", "--deep", "-s", "-", str(app)])
    if windows:
        (out / "windows").mkdir()
        for name in ("godot.windows.editor.x86_64.exe", "godot.windows.editor.x86_64.console.exe"):
            shutil.copy2(binaries / name, out / "windows" / name)
    print(f"""
packed under {out}. To install (by hand, with no Godot running on the repository):
  Godot.app             -> <main checkout>/.tools/Godot.app (the engine of every test and tool)
                           and beside the official editor in /Applications
  templates/macos.zip,
  templates/version.txt -> ~/Library/Application Support/Godot/export_templates/{TEMPLATE_VERSION}/
Keep what is replaced under another name; the official 4.5.2 stays as .tools/Godot-4.5.2.app.""")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--build-dir", type=pathlib.Path, default=pathlib.Path.home() / "godot-build")
    parser.add_argument("--check", action="store_true", help="check the source and the patches, build nothing")
    parser.add_argument("--windows", action="store_true", help="macOS only: also cross-build the Windows editor (mingw-w64)")
    parser.add_argument("--jobs", type=int, default=0, help="parallel compile jobs (default: 10 on macOS, every core on Linux)")
    arguments = parser.parse_args()
    host = {"darwin": "macos", "linux": "linux"}.get(sys.platform)
    if host is None:
        sys.exit(f"no build path for this host ({sys.platform}): macOS and Linux only")
    if host == "linux" and arguments.windows:
        sys.exit("--windows is a macOS cross-build; Windows from Linux comes in its own package")
    jobs = arguments.jobs or (JOBS if host == "macos" else os.cpu_count() or 1)
    patches = pathlib.Path(__file__).resolve().parent
    build: pathlib.Path = arguments.build_dir.expanduser().resolve()
    if patches.is_relative_to(build) or build.is_relative_to(patches.parents[1]):
        sys.exit("the build directory must be outside the repository")
    source = build / "godot"
    ensure_source(source)
    apply_patches(source, patches)
    if arguments.check:
        return
    if host == "linux":
        check_linux_tools()
        for target in LINUX_TARGETS:
            scons(source, (*LINUX_COMMON, f"target={target}"), jobs)
        pack_linux(source, build / "out_new")
        return
    for arch, target, extra in MAC_TARGETS:
        scons(source, (*MAC_COMMON, f"arch={arch}", f"target={target}", *extra), jobs)
    if arguments.windows:
        scons(source, WINDOWS_ARGS, jobs)
    pack_macos(source, build / "out_new", arguments.windows)


if __name__ == "__main__":
    main()
