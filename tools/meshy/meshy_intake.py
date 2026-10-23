#!/usr/bin/env python3
"""Intake of raw models (Meshy downloads or any GLB the user supplies).

Reads each GLB as data only (header and JSON chunk; nothing in it runs), prints what it
holds and, with --archive, copies it unchanged into the immutable archive
~/Desktop/Duskroot_Archive/source_models/<date>_intake_<batch>/ with intake.json and
SHA256SUMS, plus a draft row for art/blender/SOURCE_MODELS.md. The repo copy (Git LFS)
is made only after the user picked the model for a role.

    python3 tools/meshy/meshy_intake.py ~/Downloads/*.glb
    python3 tools/meshy/meshy_intake.py ~/Downloads/*.glb --archive --batch downloads --date 2026-10-20
"""

from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import re
import shutil
import sys
from pathlib import Path

from glb_info import GlbError, GlbInfo, info_from_file
from meshy_api import write_json_atomic

ARCHIVE = Path.home() / "Desktop" / "Duskroot_Archive" / "source_models"
ID_PATTERN = re.compile(r"^[a-z][a-z0-9_]{1,47}$")
DATE_PATTERN = re.compile(r"^\d{4}-\d{2}-\d{2}$")
HASH_BLOCK = 4 * 1024 * 1024
MIB = 1024 * 1024


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        while block := handle.read(HASH_BLOCK):
            digest.update(block)
    return digest.hexdigest()


def archive_copy(source: Path, target: Path, digest: str) -> None:
    """Copies once; an existing archive file must carry the same hash (originals never change)."""
    if target.exists():
        if sha256_file(target) != digest:
            raise ValueError(f"refused: {target} exists with other content")
        return
    target.parent.mkdir(parents=True, exist_ok=True)
    temp = target.with_suffix(target.suffix + ".part")
    shutil.copyfile(source, temp)
    if sha256_file(temp) != digest:
        temp.unlink()
        raise ValueError(f"copy of {source.name} changed on the way (source still being written?)")
    temp.replace(target)
    target.chmod(0o444)


def line(name: str, info: GlbInfo) -> str:
    rig = f"skin {info.joints} joints" if info.skins else "no rig"
    return (f"{name[:58]:58} {info.bytes / MIB:7.1f} MiB {info.triangles:>9,} tris  {rig:16} "
            f"anims {info.animations}  imgs {len(info.images)}  size {info.size}  ({info.generator})")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("files", nargs="+", type=Path)
    parser.add_argument("--archive", action="store_true", help="copy into the immutable archive")
    parser.add_argument("--batch", default="downloads", help="archive folder name part")
    parser.add_argument("--date", default=dt.date.today().isoformat(), help="archive folder date")
    parser.add_argument("--archive-root", type=Path, default=ARCHIVE)
    args = parser.parse_args(argv)
    if not ID_PATTERN.match(args.batch) or not DATE_PATTERN.match(args.date):
        print("--batch must be a lower-case id and --date YYYY-MM-DD")
        return 2

    out_dir = args.archive_root.expanduser() / f"{args.date}_intake_{args.batch}"
    entries, rejected = {}, []
    for path in args.files:
        path = path.expanduser()
        if not path.is_file() or path.suffix.lower() != ".glb":
            rejected.append(f"{path.name}: not a .glb file")
            continue
        try:
            info = info_from_file(path)
        except (GlbError, OSError) as error:
            rejected.append(f"{path.name}: {error}")
            continue
        print(line(path.name, info))
        entries[path.name] = {"source": str(path), "info": info.to_dict()}

    for reason in rejected:
        print(f"REJECTED {reason}")
    if not args.archive or not entries:
        return 1 if rejected else 0

    for name, entry in entries.items():
        source = Path(entry["source"])
        entry["sha256"] = sha256_file(source)
        try:
            archive_copy(source, out_dir / name, entry["sha256"])
        except ValueError as error:
            print(f"FAIL {error}")
            return 1
        entry["archived"] = dt.datetime.now(dt.timezone.utc).isoformat(timespec="seconds")
    index_path = out_dir / "intake.json"
    index = json.loads(index_path.read_text(encoding="utf-8")) if index_path.exists() else {}
    index.update(entries)
    write_json_atomic(index_path, index)
    sums = "".join(f"{e['sha256']}  {n}\n" for n, e in sorted(index.items()) if "sha256" in e)
    (out_dir / "SHA256SUMS").write_text(sums, encoding="utf-8")
    print(f"\narchived {len(entries)} files in {out_dir}\n\nDraft rows for art/blender/SOURCE_MODELS.md:")
    for name, entry in sorted(entries.items()):
        print(f"| `{name}` ({args.date}) | `{entry['sha256']}` | {entry['info']['bytes'] / MIB:.0f} MB | "
              f"archive only | (role open) |")
    return 1 if rejected else 0


if __name__ == "__main__":
    sys.exit(main())
