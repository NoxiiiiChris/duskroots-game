"""Headless Blender entry point (render stage only).

    Blender --background <master.blend> --python tools/blender_pixel/blender_entry.py -- \
        --character rifthollow --animation idle --out build/sprites/rifthollow/renders/raw

--animation static renders the rest pose. Writes <out>/<animation>/manifest.json; --fx-ground <set> re-renders
only the FX layer with its ground parts in that terrain set (<out>/<animation>_ground_<set>/); --normals adds the
normal pass of every character frame (<out>/<animation>_normal/, normal_pass.py).
"""
import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import blender_render_rig as br  # noqa: E402


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--character", required=True)
    ap.add_argument("--animation", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--profile", default=None)
    ap.add_argument("--fx-ground", default=None, help="re-render only the FX layer with its ground parts in this "
                                                       "terrain set (creature_fx.set_ground)")
    ap.add_argument("--normals", action="store_true", help="also render the normal pass of every character frame "
                                                           "(blender_render_rig.NORMAL_SUFFIX, normal_pass.py)")
    args = ap.parse_args(argv)
    char = br.load_character(args.character)
    anim = None if args.animation == "static" else args.animation
    manifest = br.render_character(args.character, anim, Path(args.out), args.profile or char["profile"],
                                   fx_ground=args.fx_ground, normals=args.normals)
    path = Path(args.out) / manifest["animation"] / "manifest.json"
    path.parent.mkdir(parents=True, exist_ok=True)  # an FX-only ground variant renders no character frames
    path.write_text(json.dumps(manifest, indent=2))
    print("DUSKROOT_MANIFEST", path)


if __name__ == "__main__":
    main()
