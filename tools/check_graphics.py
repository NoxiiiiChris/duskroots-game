#!/usr/bin/env python3
"""Run real graphical regressions serially; preserve every attempt and engine error."""
from pathlib import Path
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
SUITES = {
    'clean': (['--resolution', '1440x900', '--script', 'res://tests/test_clean_world.gd', '--', '--visual'], 'latest-clean-world'),
    'hud960': (['--resolution', '960x600', '--script', 'res://tests/test_hud.gd', '--', '--visual'], 'ui-quality-v3'),
    'hud1440': (['--resolution', '1440x900', '--script', 'res://tests/test_hud.gd', '--', '--visual'], 'ui-quality-v3'),
    'motion': (['--script', 'res://tests/test_motion_integration.gd', '--', '--capture-motion'], 'motion-v5'),
    'spike': (['--resolution', '1440x900', '--script', 'res://tests/test_render_spike.gd', '--', '--visual'], 'render-spike/latest'),
    'curve': (['--resolution', '960x640', '--script', 'res://tests/test_curve_graphics.gd'], 'render-curve/latest'),
    'checker_diagnostic': (['--resolution', '960x640', '--script', 'res://tests/test_curve_graphics.gd', '--', '--checker-diagnostic'], 'render-checker-diagnostic/latest'),
    'curve_raster': (['--resolution', '960x640', '--script', 'res://tests/test_curve_graphics.gd', '--', '--combined-raster'], 'render-curve-raster/latest'),
}
COMPLETION_MARKERS = {'clean': 'CLEAN WORLD:', 'hud960': 'HUD:', 'hud1440': 'HUD:', 'motion': 'MOTION INTEGRATION:', 'spike': 'RENDER SPIKE:', 'curve': 'CURVE GRAPHICS:'}
COMPLETION_MARKERS['curve_raster'] = 'CURVE GRAPHICS:'
COMPLETION_MARKERS['checker_diagnostic'] = 'CURVE GRAPHICS:'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--phase', required=True, choices=['R0', 'R1', 'R2', 'R3', 'R4', *[f'M{i}' for i in range(9)]])
    parser.add_argument('--suite', choices=['all', *SUITES], default='all')
    parser.add_argument('--rendering-method', choices=['gl_compatibility', 'forward_plus', 'mobile'],
                        help='Explicit diagnostic engine override; never edits project.godot')
    args = parser.parse_args()
    folder = ROOT / 'artifacts' / 'rebaseline' / args.phase
    folder.mkdir(parents=True, exist_ok=True)
    attempt = Path(tempfile.mkdtemp(prefix='graphics-', dir=folder))
    engine = os.environ.get('GODOT_BIN', str(ROOT / '.tools/Godot.app/Contents/MacOS/Godot'))
    results = {}
    print(f'GRAPHICS ATTEMPT: {attempt}', flush=True)
    # Forensic instrumentation is explicitly requested, not an acceptance suite.
    for name in ([key for key in SUITES if key != 'checker_diagnostic'] if args.suite == 'all' else [args.suite]):
        flags, source = SUITES[name]
        command = [engine, '--path', str(ROOT / 'game'), *flags]
        if args.rendering_method:
            command[1:1] = ['--rendering-method', args.rendering_method]
        started_ns = time.time_ns()
        print(f'RUN GRAPHICS: {name}', flush=True)
        try:
            process = subprocess.run(command, cwd=ROOT, capture_output=True, text=True, timeout=300)
            output = process.stdout + process.stderr
            passed = process.returncode == 0 and 'ERROR:' not in output and 'leaked at exit' not in output
            error = None if COMPLETION_MARKERS[name] in output else 'Missing suite completion marker'
            passed = passed and error is None
        except (OSError, subprocess.TimeoutExpired) as exc:
            output = str(exc)
            if isinstance(exc, subprocess.TimeoutExpired):
                for stream in (exc.stdout, exc.stderr):
                    output += '\n' + (stream.decode(errors='replace') if isinstance(stream, bytes) else stream or '')
            passed = False
            error = type(exc).__name__
        (attempt / f'{name}.log').write_text(output)
        origin = ROOT / 'artifacts' / source
        if source == 'latest-clean-world':
            origin = ROOT / 'artifacts/rebaseline/latest-clean-world'
        captures = {}
        for path in sorted(origin.glob('*')):
            if path.is_file() and path.suffix in ('.png', '.json') and path.stat().st_mtime_ns >= started_ns:
                target = attempt / name / path.name
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(path, target)
                captures[path.name] = hashlib.sha256(target.read_bytes()).hexdigest()
        if not captures:
            passed = False
            error = error or 'No fresh render evidence'
        if name in ('motion', 'spike') and 'graphical.json' not in captures:
            passed = False
            error = error or 'Missing fresh suite completion report'
        results[name] = {'result': 'PASS' if passed else 'FAIL', 'error': error, 'command': command, 'captures': captures}
        (attempt / 'results.json').write_text(json.dumps(results, indent=2) + '\n')
        print(f'{name}: {results[name]["result"]}; {len(captures)} fresh evidence files', flush=True)
        if not passed:
            print(output[-6000:])
            return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
