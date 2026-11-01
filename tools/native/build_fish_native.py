#!/usr/bin/env python3
"""Build the fish's native swim prototype (Documentation/plan/performance.md section 10).

FishSwimCore (native/fish_swim) is a GDExtension built with godot-cpp against this repository's
own engine: godot-cpp is fetched at a pinned commit outside the repository, the engine's API is
dumped from the main checkout's .tools/Godot.app (so the bindings match the patched 4.6 build),
and the library with its fish_swim.gdextension is written to game/native_bin (ignored by git). After
one headless import the engine lists it and loads it at every start on this machine (GDScript knows a
native class only when it is loaded at the start: typed calls); a machine that never built it has no
such file. The fish use it only with --fish-native (FishNative).

Usage: python3 tools/native/build_fish_native.py [--release] [--jobs N]
  --release  also builds template_release (for a release template run)
Environment: FISH_NATIVE_WORK (default ~/godot-build/fish_native), FISH_NATIVE_GODOT_CPP (default
~/godot-build/godot-cpp), DUSK_GODOT (the engine; default the main checkout's .tools build).
"""
from __future__ import annotations

import argparse
import os
import pathlib
import platform
import subprocess
import sys

GODOT_CPP_URL = "https://github.com/godotengine/godot-cpp.git"
GODOT_CPP_TAG = "10.0.0-stable"
GODOT_CPP_SHA = "507ed9d840c01a3c5b2a39af8bb4000bfac30bf5"
ROOT = pathlib.Path(__file__).resolve().parents[2]
SOURCE = ROOT / "native" / "fish_swim"
OUT = ROOT / "game" / "native_bin"
LIBRARY = "libfish_swim.macos.{target}.{arch}.dylib"
EXTENSION = OUT / "fish_swim.gdextension"
EXTENSION_TEXT = """; Written by tools/native/build_fish_native.py (not in git): the fish's native swim prototype,
; listed by the editor's import on this machine only (Documentation/plan/performance.md section 10).
[configuration]
entry_symbol = "fish_swim_library_init"
compatibility_minimum = "4.6"
reloadable = false

[libraries]
{libraries}
"""


def must(command: list[str], cwd: pathlib.Path, env: dict[str, str] | None = None) -> str:
    result = subprocess.run(command, cwd=cwd, env=env, capture_output=True, text=True)
    if result.returncode:
        sys.stdout.write(result.stdout[-4000:])
        sys.stderr.write(result.stderr[-4000:])
        raise SystemExit(f"failed: {' '.join(command)}")
    return result.stdout


def main_checkout() -> pathlib.Path:
    common = must(["git", "rev-parse", "--path-format=absolute", "--git-common-dir"], ROOT).strip()
    return pathlib.Path(common).parent


def godot_cpp(folder: pathlib.Path) -> None:
    """godot-cpp at the pinned commit (cloned once; a folder at another commit fails closed)."""
    if not folder.exists():
        must(["git", "clone", "--quiet", "--depth", "1", "--branch", GODOT_CPP_TAG, GODOT_CPP_URL, str(folder)], folder.parent)
    head = must(["git", "rev-parse", "HEAD"], folder).strip()
    if head != GODOT_CPP_SHA:
        raise SystemExit(f"{folder} is at {head}, not godot-cpp {GODOT_CPP_TAG} ({GODOT_CPP_SHA})")


def dump_api(engine: pathlib.Path, folder: pathlib.Path) -> None:
    """The engine's extension API and interface, dumped anew whenever the engine changed."""
    folder.mkdir(parents=True, exist_ok=True)
    stamp = folder / "engine.txt"
    version = must([str(engine), "--headless", "--version"], folder).strip()
    signature = f"{version} {engine.stat().st_mtime_ns}"
    if stamp.exists() and stamp.read_text() == signature and (folder / "extension_api.json").exists():
        return
    must([str(engine), "--headless", "--dump-extension-api", "--dump-gdextension-interface-json", "--quit"], folder)
    stamp.write_text(signature)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--release", action="store_true")
    parser.add_argument("--jobs", type=int, default=os.cpu_count() or 4)
    arguments = parser.parse_args()
    if sys.platform != "darwin" or platform.machine() != "arm64":
        raise SystemExit("the prototype builds on macOS arm64 only (game/native/fish_swim.gdextension)")
    work = pathlib.Path(os.environ.get("FISH_NATIVE_WORK", pathlib.Path.home() / "godot-build" / "fish_native"))
    cpp = pathlib.Path(os.environ.get("FISH_NATIVE_GODOT_CPP", pathlib.Path.home() / "godot-build" / "godot-cpp"))
    engine = pathlib.Path(os.environ.get("DUSK_GODOT", main_checkout() / ".tools/Godot.app/Contents/MacOS/Godot"))
    if not engine.exists():
        raise SystemExit(f"no engine at {engine}")
    work.mkdir(parents=True, exist_ok=True)
    godot_cpp(cpp)
    dump_api(engine, work / "gdextension")
    OUT.mkdir(parents=True, exist_ok=True)
    arch = "arm64"
    targets = ("template_debug", "template_release") if arguments.release else ("template_debug",)
    for target in targets:
        build = work / f"obj_{target}"
        build.mkdir(parents=True, exist_ok=True)
        library = OUT / LIBRARY.format(target=target, arch=arch)
        env = dict(os.environ, FISH_NATIVE_GODOT_CPP=str(cpp), FISH_NATIVE_BUILD=str(build), FISH_NATIVE_OUT=str(library))
        must(["uvx", "scons", "platform=macos", f"arch={arch}", f"target={target}", "optimize=speed", "debug_symbols=no",
              f"gdextension_dir={work / 'gdextension'}", f"build_profile={SOURCE / 'build_profile.json'}",
              f"-j{arguments.jobs}"], SOURCE, env)
        print(f"FISH NATIVE: built {library.relative_to(ROOT)}")
    keys = {"template_debug": "debug", "template_release": "release"}
    built = [target for target in keys if (OUT / LIBRARY.format(target=target, arch=arch)).exists()]
    EXTENSION.write_text(EXTENSION_TEXT.format(libraries="\n".join(
        f'macos.{keys[target]}.{arch} = "{LIBRARY.format(target=target, arch=arch)}"' for target in built)))
    print(f"FISH NATIVE: wrote {EXTENSION.relative_to(ROOT)}; run one headless import so the engine lists it")


if __name__ == "__main__":
    main()
