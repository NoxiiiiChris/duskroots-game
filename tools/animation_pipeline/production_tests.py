#!/usr/bin/env python3
"""Bounded real-rig production/export regression test; outputs remain REVIEW."""
import argparse
import json
from pathlib import Path
from PIL import Image
from production import generate, digest, inside, write_json


def run(source: Path, output: Path) -> dict:
    output.mkdir(parents=True, exist_ok=False)
    first = output / 'first'
    second = output / 'second'
    generate(source, first, 'walk', ['east'])
    # A new run uses the first frozen rig, proving no historical Desktop root is read.
    generate(first / '_source', second, 'walk', ['east'])
    manifest = json.loads((first / 'manifest.json').read_text())
    frames = manifest['directions']['east']['frames']
    sheet = Image.open(first / manifest['directions']['east']['sheet'])
    assertions = []
    for i, relative in enumerate(frames):
        image = Image.open(first / relative)
        assert image.format == 'PNG' and image.mode == 'RGBA' and image.size == (256, 256)
        assert sheet.crop((i * 256, 0, (i + 1) * 256, 256)).tobytes() == image.tobytes()
        assert digest(first / relative) == digest(second / relative)
        poses = json.loads((first / 'walk/east/poses.json').read_text())
        pose = poses[i]
        assembled = Image.new('RGBA', (256, 256))
        for part in pose['layer_order']:
            assembled.alpha_composite(Image.open(first / 'walk/east' / pose['parts_directory'] / f'{part}.png'))
        assert assembled.tobytes() == image.tobytes()
    assert len(frames) == 8 and sheet.size == (2048, 256)
    assertions += ['8 RGBA 256x256 frames', 'exact 8x1 sheet reconstruction',
                   '8 exact per-layer recompositions', '8 repeatable PNG SHA-256 hashes from relocated snapshot']
    before = digest(first / 'checksums.json')
    try:
        generate(source, first, 'walk', ['east'])
        raise AssertionError('Existing output unexpectedly accepted')
    except FileExistsError:
        assert digest(first / 'checksums.json') == before
    assertions.append('existing output refused without overwrite')
    for invalid in ('../composition.json', '/tmp/escape.png'):
        try:
            inside(source.resolve(), invalid)
            raise AssertionError('Unsafe relative path accepted')
        except ValueError:
            pass
    assertions.append('traversal and absolute part paths refused')
    try:
        generate(source, output / 'missing-direction', 'walk', ['missing'])
        raise AssertionError('Missing direction accepted')
    except ValueError:
        assert not (output / 'missing-direction').exists()
    assertions.append('unavailable direction refused before creating output')
    fake_game = output / 'isolated-godot-project'
    fake_game.mkdir()
    (fake_game / 'project.godot').write_text('; isolated safety fixture\n')
    try:
        generate(source, fake_game / 'candidate', 'walk', ['east'])
        raise AssertionError('Godot target accepted')
    except ValueError:
        assert not (fake_game / 'candidate').exists()
    assertions.append('new output inside Godot project refused before creating assets')
    real_parent = output / 'real-parent'
    real_parent.mkdir()
    alias = output / 'symlink-parent'
    alias.symlink_to(real_parent.resolve(), target_is_directory=True)
    try:
        try:
            generate(source, alias / 'candidate', 'walk', ['east'])
            raise AssertionError('Symlink parent accepted')
        except ValueError:
            assert not (real_parent / 'candidate').exists()
    finally:
        alias.unlink()
    assertions.append('symlink output ancestor refused before resolve')
    assert (first / '.gdignore').is_file()
    assert '.gdignore' not in manifest['extra_files']
    assertions.append('candidate gdignore present without colliding with QA export reserved files')
    hashes = json.loads((first / 'checksums.json').read_text())
    assert all(digest(first / relative) == checksum for relative, checksum in hashes.items())
    assertions.append('all first-run export and snapshot hashes validated')
    preview = Image.open(first / 'walk/east/preview.apng')
    assert preview.n_frames == 8
    assertions.append('APNG contains 8 playback frames')
    report = {'status': 'PASS', 'visual_status': 'REVIEW', 'assertions': assertions,
              'first': str(first.resolve()), 'second': str(second.resolve()),
              'tested_files_sha256': {p: digest(first / p) for p in frames},
              'limitations': ['No visual acceptance or Godot integration.',
                  'Real production smoke test covers east walk only; other supported clips require their own validation.']}
    write_json(output / 'test-report.json', report)
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True, help='New test output directory')
    args = parser.parse_args()
    try:
        report = run(args.source, args.output)
    except (OSError, ValueError, AssertionError) as error:
        parser.exit(2, f'Production test failed: {error}\n')
    print(json.dumps(report, indent=2))


if __name__ == '__main__':
    main()
