#!/usr/bin/env python3
"""Capture explicit project inputs and verify an isolated, non-overwriting restore."""
from pathlib import Path
import argparse
import hashlib
import json
import shutil
import tempfile

ROOT = Path(__file__).resolve().parents[1]
INPUTS = (
    'game/project.godot', 'game/scripts', 'game/scenes', 'game/data', 'game/tests',
    'game/assets/registry',
    'game/assets/runtime/characters/duskroot_default/quality_v5',
    'game/assets/source/duskroot_default/quality_v5',
    'game/art/2d/ui/hq_v3', 'game/art/fonts', 'game/art/shaders',
    'tools/check.py', 'tools/godot.sh',
    'tools/check_graphics.py', 'tools/rebaseline_snapshot.py',
    'tools/test_rebaseline_snapshot.py', 'tools/check_animation_export.py',
    'tools/test_animation_export_audit.py',
    'tools/bake_render_spike.py', 'artifacts/render-spike/r3-bake-v02',
    'Documentation', 'Project_Knowledge/project-state',
    'README.md', 'Farming_Game_Master_Prompt.md', 'Duskroots_Technical_Design_Paper.md',
    'artifacts/motion-v5', 'artifacts/ui-quality-v3',
)


def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def safe_child(parent, relative):
    rel = Path(relative)
    if rel.is_absolute() or '..' in rel.parts or not rel.parts:
        raise ValueError(f'Unsafe manifest path: {relative}')
    result = parent / rel
    if any(p.is_symlink() for p in (result, *result.parents)):
        raise ValueError(f'Symlink not allowed: {relative}')
    if not result.resolve().is_relative_to(parent.resolve()):
        raise ValueError(f'Path escapes root: {relative}')
    return result


def records(snapshot):
    manifest = json.loads((snapshot / 'manifest.json').read_text())
    if manifest.get('schema') != 1 or not isinstance(manifest.get('files'), dict):
        raise ValueError('Unsupported snapshot manifest')
    return manifest['files']


def verify(snapshot, target=None):
    entries = records(snapshot)
    source = target or snapshot / 'files'
    for relative, expected in entries.items():
        path = safe_child(source, relative)
        if not path.is_file() or digest(path) != expected:
            raise ValueError(f'Missing or changed snapshot file: {relative}')
    return len(entries)


def capture(destination):
    if destination.exists() or destination.is_relative_to(ROOT / 'game'):
        raise ValueError('Snapshot requires a new directory outside game/')
    selected = set()
    for relative in INPUTS:
        path = safe_child(ROOT, relative)
        if not path.exists():
            raise ValueError(f'Required baseline input missing: {relative}')
        selected.update(p for p in path.rglob('*') if p.is_file()) if path.is_dir() else selected.add(path)
    selected.update((ROOT / 'artifacts').glob('*.log'))
    destination.mkdir(parents=True)
    hashes = {}
    for path in sorted(selected):
        relative = path.relative_to(ROOT).as_posix()
        safe_child(ROOT, relative)
        output = safe_child(destination / 'files', relative)
        output.parent.mkdir(parents=True, exist_ok=True)
        before = digest(path)
        shutil.copy2(path, output)
        if digest(path) != before or digest(output) != before:
            raise ValueError(f'Concurrent input change: {relative}')
        hashes[relative] = before
    (destination / 'manifest.json').write_text(json.dumps({
        'schema': 1, 'project_root': str(ROOT), 'files': hashes,
        'user_saves': 'Excluded; no user save was read or copied.',
        'approval': 'Preservation hashes only; not human art approval.',
    }, indent=2) + '\n')
    return verify(destination)


def restore(snapshot, destination):
    verify(snapshot)
    if destination.exists() or destination.is_relative_to(ROOT):
        raise ValueError('Restore requires a NEW destination outside the project')
    destination.mkdir(parents=True)
    for relative in records(snapshot):
        source = safe_child(snapshot / 'files', relative)
        output = safe_child(destination, relative)
        output.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, output)
    return verify(snapshot, destination)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('operation', choices=('capture', 'verify', 'restore-test', 'diff'))
    parser.add_argument('snapshot', type=Path)
    args = parser.parse_args()
    snapshot = args.snapshot.absolute()
    if any(p.is_symlink() for p in (snapshot, *snapshot.parents)):
        parser.error('Symlink snapshot paths are not permitted')
    if args.operation == 'diff':
        changed = [relative for relative, expected in records(snapshot).items()
                   if not safe_child(ROOT, relative).is_file()
                   or digest(safe_child(ROOT, relative)) != expected]
        print(json.dumps({'changed': changed}, indent=2))
        return
    if args.operation == 'capture':
        count = capture(snapshot)
    elif args.operation == 'verify':
        count = verify(snapshot)
    else:
        with tempfile.TemporaryDirectory(prefix='duskroots-restore-test-') as temp:
            count = restore(snapshot, Path(temp).resolve() / 'restored')
    print(json.dumps({'operation': args.operation, 'files': count, 'result': 'PASS'}))


if __name__ == '__main__':
    main()
