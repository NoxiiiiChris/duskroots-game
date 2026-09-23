#!/usr/bin/env python3
"""Recompose eight-frame candidate clips from a trusted, frozen quality_v5 rig.

Does not repair source art, approve quality, or integrate Godot resources.
Requires Pillow and NumPy in the selected Python interpreter.
"""
from __future__ import annotations

import argparse
from contextlib import contextmanager
import hashlib
import importlib
import json
from pathlib import Path
import platform
import shutil
import sys

MODULES = ('build_motion', 'arm_mesh', 'leg_skin', 'audit', 'jump_rebuild')
ACTIONS = ('walk', 'sprint', 'jump', 'sprint_jump', 'fight_left', 'fight_right')


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write_json(path: Path, value) -> None:
    path.write_text(json.dumps(value, indent=2, ensure_ascii=False) + '\n')


def inside(root: Path, relative: str) -> Path:
    """Only ordinary files beneath the source; symlinks are not snapshotted."""
    candidate = root / relative
    if Path(relative).is_absolute() or '..' in Path(relative).parts:
        raise ValueError(f'Unsafe relative source path: {relative}')
    if any(p.is_symlink() for p in (candidate, *candidate.parents)):
        raise ValueError(f'Symlink source is unsupported: {relative}')
    resolved = candidate.resolve()
    if root not in resolved.parents or not resolved.is_file():
        raise ValueError(f'Missing or escaping source file: {relative}')
    return resolved


@contextmanager
def rig_module(snapshot: Path):
    """Import only the snapshot, isolating historical generic module names."""
    previous = {name: sys.modules.pop(name, None) for name in MODULES}
    old_path = sys.path[:]
    old_bytecode = sys.dont_write_bytecode
    sys.dont_write_bytecode = True
    sys.path.insert(0, str(snapshot))
    try:
        yield importlib.import_module('build_motion')
    finally:
        sys.path[:] = old_path
        sys.dont_write_bytecode = old_bytecode
        for name in MODULES:
            sys.modules.pop(name, None)
            if previous[name] is not None:
                sys.modules[name] = previous[name]


def generate(source: Path, output: Path, animation: str, directions: list[str]) -> dict:
    # Check dependencies and request before reserving the output directory.
    try:
        import numpy
        import PIL
        from PIL import Image
    except ImportError as error:
        raise ValueError('Select a Python environment with Pillow and NumPy; no packages were installed.') from error
    source = source.expanduser().absolute()
    output = output.expanduser().absolute()
    for kind, path in (('source', source), ('output', output)):
        if any(p.is_symlink() for p in (path, *path.parents)):
            raise ValueError(f'Symlink in {kind} path is unsupported.')
    source = source.resolve(strict=True)
    output = output.resolve()
    if any((p / 'project.godot').is_file() for p in (output, *output.parents)):
        raise ValueError('Output inside a Godot project is forbidden; use an isolated artifacts directory.')
    if output == source or source in output.parents or output in source.parents:
        raise ValueError('Output must be separate from the source tree.')
    if animation not in ACTIONS:
        raise ValueError(f'Unsupported animation {animation}; supported: {", ".join(ACTIONS)}')
    if not directions or len(set(directions)) != len(directions):
        raise ValueError('Provide one or more distinct existing directions.')
    composition = json.loads(inside(source, 'composition.json').read_text())
    for direction in directions:
        if direction not in composition or direction not in ('south', 'southwest', 'west', 'northwest', 'north', 'northeast', 'east', 'southeast'):
            raise ValueError(f'Direction is unavailable: {direction}')
    names = ['composition.json', *(name + '.py' for name in MODULES)]
    for direction in directions:
        rec = composition[direction]
        if set(rec['parts']) != {'head', 'torso', 'arm_left', 'arm_right', 'leg_left', 'leg_right'}:
            raise ValueError(f'Incomplete six-part rig: {direction}')
        names.extend(rec['parts'].values())
    names = sorted(set(names))
    before = {name: digest(inside(source, name)) for name in names}
    # mkdir is the reservation: never merge into or overwrite an existing export.
    output.mkdir(parents=True, exist_ok=False)
    (output / '.gdignore').write_text('')
    snapshot = output / '_source'
    snapshot.mkdir()
    for name in names:
        destination = snapshot / name
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(inside(source, name), destination)
    copied = {name: digest(snapshot / name) for name in names}
    after = {name: digest(inside(source, name)) for name in names}
    write_json(output / 'snapshot.json', {'source_root': str(source), 'files': before,
               'copied_files': copied, 'source_after_snapshot': after,
               'consistent': before == copied == after,
               'scope': 'Exact selected rig dependencies; historical external references are provenance only.'})
    if before != copied or before != after:
        raise ValueError('Source changed while snapshotting; candidate blocked. Use a new output after sources stabilize.')
    files = []
    with rig_module(snapshot) as rig:
        for direction in directions:
            record = composition[direction]
            clip = output / animation / direction
            (clip / 'frames').mkdir(parents=True)
            (clip / 'layers').mkdir()
            frames, poses = [], []
            for index in range(8):
                frame, layers, pose = rig.rig_pose(direction, record, animation, index)
                if frame.mode != 'RGBA' or frame.size != (256, 256) or not frame.getbbox():
                    raise ValueError(f'Invalid generated frame: {direction}/{index}')
                frame.save(clip / 'frames' / f'frame_{index:02}.png')
                layer_dir = clip / 'layers' / f'frame_{index:02}'
                layer_dir.mkdir()
                for part, image in layers.items():
                    image.save(layer_dir / f'{part}.png')
                recomposed = rig.compose(layers, pose['layer_order'])
                if recomposed.tobytes() != frame.tobytes():
                    raise ValueError(f'Layer reassembly differs: {direction}/{index}')
                pose['parts_directory'] = f'layers/frame_{index:02}'
                poses.append(pose)
                frames.append(frame)
            sheet = Image.new('RGBA', (2048, 256))
            for index, frame in enumerate(frames):
                sheet.paste(frame, (256 * index, 0))
            sheet.save(clip / f'{animation}_{direction}_8f.png')
            # Full canvas, never cropped: diagnosis cannot silently clip feet.
            sheet.resize((4096, 512), Image.Resampling.NEAREST).save(clip / 'contact_nn2.png')
            frames[0].save(clip / 'preview.apng', format='PNG', save_all=True,
                           append_images=frames[1:], duration=rig.TIMES[animation],
                           loop=0, disposal=0, blend=0)
            write_json(clip / 'poses.json', poses)
            files.append(str(clip.relative_to(output)))
        manifest = {
            'schema_version': 1, 'character': 'duskroot_default', 'animation': animation,
            'expected_directions': directions, 'frame_count': 8, 'frame_size': [256, 256],
            'directions': {d: {'frames': [f'{animation}/{d}/frames/frame_{i:02}.png' for i in range(8)],
                               'sheet': f'{animation}/{d}/{animation}_{d}_8f.png'} for d in directions},
            'durations_ms': rig.TIMES[animation],
            'loop': animation in ('walk', 'sprint'), 'pivot': [128, 192],
            'world_motion_baked': False, 'preview_repeats_one_shots': True,
            'sheet_layout': {'columns': 8, 'rows': 1, 'spacing': 0},
            'extra_files': [str(p.relative_to(output)) for p in sorted(output.rglob('*')) if p.is_file() and p.name != '.gdignore'],
            'clips': files, 'source_composition': '_source/composition.json',
            'producer': 'quality_v5 rig_pose, unmodified snapshot',
            'environment': {'python': platform.python_version(), 'pillow': PIL.__version__, 'numpy': numpy.__version__},
            'quality_status': 'REVIEW', 'integration_authorized': False,
            'limitations': ['Technical recomposition is not visual approval.',
                'Idle and sleep require their distinct source workflows; this adapter does not synthesize them.'],
        }
    # Original selected inputs and frozen source must remain unchanged through rendering.
    unchanged = before == {name: digest(inside(source, name)) for name in names}
    unchanged &= copied == {name: digest(snapshot / name) for name in names}
    if not unchanged:
        raise ValueError('Input changed during rendering; candidate blocked.')
    write_json(output / 'manifest.json', manifest)
    hashes = {str(p.relative_to(output)): digest(p) for p in sorted(output.rglob('*')) if p.is_file()}
    write_json(output / 'checksums.json', hashes)
    return manifest


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', required=True, type=Path, help='Trusted quality_v5 source directory')
    parser.add_argument('--output', required=True, type=Path, help='New directory, separate from source')
    parser.add_argument('--animation', required=True, choices=ACTIONS)
    parser.add_argument('--direction', required=True, action='append', dest='directions', help='Repeat for each existing requested direction')
    args = parser.parse_args()
    try:
        result = generate(args.source, args.output, args.animation, args.directions)
    except (ValueError, OSError, KeyError, TypeError, json.JSONDecodeError) as error:
        parser.exit(2, f'Production blocked: {error}\n')
    print(json.dumps({'output': str(args.output.resolve()), 'status': result['quality_status'], 'clips': result['clips']}))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
