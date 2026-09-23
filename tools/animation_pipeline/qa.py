#!/usr/bin/env python3
"""Candidate-only sprite QA and isolated, hash-verified transfers. Never activates assets."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import statistics
import sys
from datetime import datetime, timezone
from PIL import Image


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def safe_path(root, name):
    """Only explicit POSIX-relative files; reject every symlink component."""
    root = Path(root).absolute()
    p = Path(name)
    if not isinstance(name, str) or not name or p.is_absolute() or '\\' in name or any(x in ('', '.', '..') for x in name.split('/')):
        raise ValueError(f'unsafe relative path: {name!r}')
    if root.is_symlink() or any(x.is_symlink() for x in root.parents):
        raise ValueError('symlink in root')
    out = root
    for part in p.parts:
        out = out / part
        if out.is_symlink():
            raise ValueError(f'symlink rejected: {name}')
    return out


def new_target(path):
    p = Path(path).absolute()
    if p.exists() or p.is_symlink() or any(x.is_symlink() for x in p.parents):
        raise ValueError('target must be new, with no symlink ancestors')
    # Work products and backups must never become imported Godot resources.
    if any((x / 'project.godot').exists() for x in (p, *p.parents)):
        raise ValueError('target inside Godot project rejected')
    p.mkdir(parents=True)
    (p / '.gdignore').write_text('')
    return p


def write_json(path, data):
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + '\n')


def load_image(path):
    with Image.open(path) as im:
        if im.format != 'PNG' or im.mode != 'RGBA':
            raise ValueError('expected native RGBA PNG')
        im.load()
        return im.copy()


def pixel_data(im):
    return im.get_flattened_data() if hasattr(im, "get_flattened_data") else im.getdata()


def measure_part(im, axis):
    """Measure complete, unoccluded local image normal to its supplied bone axis."""
    a, b = axis
    dx, dy = b[0] - a[0], b[1] - a[1]
    length = math.hypot(dx, dy)
    if not length:
        raise ValueError('zero-length local bone axis')
    nx, ny = -dy / length, dx / length
    alpha = im.getchannel('A')
    widths = []
    for t in (.2, .35, .5, .65, .8):
        cx, cy = a[0] + t * dx, a[1] + t * dy
        hits = set()
        for k in range(-2 * max(im.size), 2 * max(im.size) + 1):
            x, y = round(cx + k * nx), round(cy + k * ny)
            if 0 <= x < im.width and 0 <= y < im.height and alpha.getpixel((x, y)):
                hits.add((x, y))
        widths.append(len(hits))
    pixels = [p for p in pixel_data(im) if p[3]]
    counts = {}
    for p in pixels:
        counts[p[:3]] = counts.get(p[:3], 0) + 1
    return {'median_perpendicular_width': statistics.median(widths), 'cross_sections': widths,
            'segment_length': length, 'opaque_area': len(pixels),
            'palette_fractions': {','.join(map(str, c)): n / len(pixels) for c, n in counts.items()}}


def nonempty_text(value):
    return isinstance(value, str) and bool(value.strip())


def valid_optional_structure(m):
    directions = m.get('directions', {})
    if not isinstance(directions, dict) or any(not isinstance(c, dict) or not isinstance(c.get('frames'), list)
            or not all(nonempty_text(n) for n in c['frames']) or not nonempty_text(c.get('sheet')) for c in directions.values()):
        return False
    alpha = m.get('allowed_alpha', [0,255])
    if not isinstance(alpha, list) or not alpha or any(type(a) is not int or not 0 <= a <= 255 for a in alpha):
        return False
    palette = m.get('palette')
    if palette is not None and (not isinstance(palette, list) or not palette or any(not isinstance(c,list) or len(c) != 3 or any(type(x) is not int or not 0 <= x <= 255 for x in c) for c in palette)):
        return False
    extras = m.get('extra_files', [])
    parts = m.get('local_parts', [])
    if not isinstance(extras,list) or not all(nonempty_text(x) for x in extras) or not isinstance(parts,list):
        return False
    for part in parts:
        if not isinstance(part,dict) or not all(nonempty_text(part.get(k)) for k in ('name','path','reference')):
            return False
        for k in ('axis','reference_axis'):
            axis = part.get(k)
            if not isinstance(axis,list) or len(axis) != 2 or any(not isinstance(p,list) or len(p) != 2 or any(type(x) not in (int,float) or not math.isfinite(x) for x in p) for p in axis):
                return False
        if part.get('direction') is not None and not nonempty_text(part['direction']):
            return False
        tolerances = part.get('tolerances',{})
        if not isinstance(tolerances,dict):
            return False
        for tolerance in tolerances.values():
            if not isinstance(tolerance,dict) or not nonempty_text(tolerance.get('reason')):
                return False
            bounds = tolerance.get('range')
            if not isinstance(bounds,list) or len(bounds) != 2 or any(type(x) not in (int,float) or not math.isfinite(x) for x in bounds) or bounds[0] > bounds[1]:
                return False
    return True


def check(root):
    root = Path(root)
    manifest_path = safe_path(root, 'manifest.json')
    manifest = json.loads(manifest_path.read_text())
    if not isinstance(manifest, dict):
        raise ValueError('manifest must be a JSON object')
    hashes = {'manifest.json': digest(manifest_path)}
    rows = []
    def row(method, status, value=None, direction=None, frame=None, part='whole', reference=None, tolerance=None, evidence=None):
        rows.append(dict(animation=manifest.get('animation'), direction=direction, frame=frame, part=part,
                         method=method, reference=reference, value=value, tolerance=tolerance,
                         status=status, evidence=evidence))
    def read(name):
        path = safe_path(root, name)
        hashes[name] = digest(path)
        return load_image(path)
    size = manifest.get('frame_size')
    count = manifest.get('frame_count')
    directions = manifest.get('directions', {})
    expected = manifest.get('expected_directions')
    duration = manifest.get('durations_ms')
    valid = (type(manifest.get('schema_version')) is int and manifest.get('schema_version') == 1 and isinstance(manifest.get('character'), str)
             and isinstance(manifest.get('animation'), str) and isinstance(size, list) and len(size) == 2
             and all(type(x) is int and x > 0 for x in size) and type(count) is int and 1 <= count <= 128
             and isinstance(expected, list) and bool(expected) and all(isinstance(x, str) for x in expected)
             and len(expected) == len(set(expected)) and isinstance(directions, dict)
             and isinstance(duration, list) and len(duration) == count
             and all(type(x) in (int, float) and math.isfinite(x) and x > 0 for x in duration)
             and type(manifest.get('loop')) is bool)
    valid = valid and valid_optional_structure(manifest)
    row('manifest_contract', 'PASS' if valid else 'FAIL', 'v1 dimensions/count/timing/loop/directions')
    if not valid:
        return finish(root, hashes, rows, manifest)
    pivot = manifest.get('pivot')
    pivot_ok = isinstance(pivot, list) and len(pivot) == 2 and all(type(x) in (int, float) and math.isfinite(x) for x in pivot) and 0 <= pivot[0] < size[0] and 0 <= pivot[1] < size[1]
    row('pivot_metadata', 'PASS' if pivot_ok else 'FAIL', pivot, tolerance='inside declared canvas; visual registration remains REVIEW')
    row('direction_coverage', 'PASS' if set(expected) == set(directions) else 'FAIL', sorted(directions), reference=expected)
    allowed_alpha = manifest.get('allowed_alpha', [0, 255])
    palette = manifest.get('palette')
    for direction, clip in directions.items():
        frames = clip.get('frames', [])
        row('frame_count', 'PASS' if len(frames) == count else 'FAIL', len(frames), direction, tolerance=count)
        images = []
        for i, name in enumerate(frames):
            row('frame_naming', 'PASS' if Path(name).name == f'frame_{i:02d}.png' else 'FAIL', name, direction, i)
            try:
                im = read(name)
                images.append(im)
                row('rgba_dimensions', 'PASS' if list(im.size) == size else 'FAIL', list(im.size), direction, i, evidence=name, tolerance=size)
                pixels = list(pixel_data(im))
                row('alpha_values', 'PASS' if all(p[3] in allowed_alpha for p in pixels) else 'FAIL', sorted(set(p[3] for p in pixels)), direction, i, tolerance=allowed_alpha, evidence=name)
                colors = set(p[:3] for p in pixels if p[3])
                row('palette', ('PASS' if colors <= {tuple(c) for c in palette} else 'FAIL') if palette else 'REVIEW', len(colors), direction, i, tolerance=palette, evidence=name)
                a = im.getchannel('A'); bbox = a.getbbox()
                border = bbox is not None and (bbox[0] == 0 or bbox[1] == 0 or bbox[2] == im.width or bbox[3] == im.height)
                row('empty_or_border', 'FAIL' if bbox is None else ('REVIEW' if border else 'PASS'), bbox, direction, i, evidence=name, tolerance='nonempty; border contact requires crop review')
                pts = {(x, y) for y in range(im.height) for x in range(im.width) if a.getpixel((x,y))}
                isolated = sum(not any((x+dx,y+dy) in pts for dx in (-1,0,1) for dy in (-1,0,1) if dx or dy) for x,y in pts)
                row('isolated_pixels_8_neighbours', 'REVIEW' if isolated else 'PASS', isolated, direction, i, evidence=name, tolerance='any isolated pixel reviewed, no universal rejection')
                row('anatomy_texture_registration', 'REVIEW', 'Inspect feet, far limbs, joints, outline, shading, torso/head, contact and directional action at 1x/NN/playback', direction, i, evidence=name)
            except (OSError, ValueError) as e:
                row('read_frame', 'FAIL', str(e), direction, i, evidence=name)
        if len(images) == count and all(list(im.size) == size for im in images):
            assembled = Image.new('RGBA', (size[0] * count, size[1]))
            for i, im in enumerate(images):
                assembled.paste(im, (i * size[0], 0))
            try:
                sheet = read(clip['sheet'])
                row('sheet_assembly', 'PASS' if sheet.size == assembled.size and sheet.tobytes() == assembled.tobytes() else 'FAIL', direction=direction, evidence=clip['sheet'], tolerance='byte-equal decoded RGBA horizontal concatenation')
            except (OSError, ValueError, KeyError) as e:
                row('sheet_assembly', 'FAIL', str(e), direction)
            pairs = [(i, i+1) for i in range(count-1)] + ([(count-1,0)] if manifest['loop'] else [])
            for i,j in pairs:
                changed = sum(a != b for a,b in zip(pixel_data(images[i]), pixel_data(images[j])))
                row('loop_seam' if j == 0 else 'temporal_pixel_delta', 'REVIEW', changed, direction, f'{i}->{j}', tolerance='pose-dependent; inspect synchronized playback', evidence=[frames[i], frames[j]])
    for part in manifest.get('local_parts', []):
        try:
            current = read(part['path']); reference = read(part['reference'])
            measurements = measure_part(current, part['axis'])
            ref = measure_part(reference, part['reference_axis'])
            for metric in ('median_perpendicular_width', 'segment_length', 'opaque_area'):
                tolerance = part.get('tolerances', {}).get(metric)
                calibrated = (isinstance(tolerance, dict) and tolerance.get('reason') and isinstance(tolerance.get('range'), list) and len(tolerance['range']) == 2)
                value = measurements[metric]
                status = ('PASS' if tolerance['range'][0] <= value <= tolerance['range'][1] else 'FAIL') if calibrated else 'REVIEW'
                row('local_' + metric, status, {'candidate': value, 'reference': ref[metric]}, part.get('direction'), part.get('frame'), part['name'], part['reference'], tolerance, part['path'])
            row('local_shading_distribution', 'REVIEW', measurements['palette_fractions'], part.get('direction'), part.get('frame'), part['name'], part['reference'], 'compare equivalent complete local parts, no universal score', part['path'])
        except (OSError, ValueError, KeyError, TypeError) as e:
            row('local_part_input', 'FAIL', str(e), part=part.get('name'))
    for name in manifest.get('extra_files', []):
        try:
            hashes[name] = digest(safe_path(root, name))
            row('extra_file_hash', 'PASS', evidence=name)
        except (OSError, ValueError) as e:
            row('extra_file_hash', 'FAIL', str(e), evidence=name)
    return finish(root, hashes, rows, manifest)


def finish(root, hashes, rows, manifest):
    # Recheck after processing to reject modifications during a read-only run.
    if any(digest(safe_path(root, name)) != value for name, value in hashes.items()):
        raise ValueError('input changed during QA; repeat using immutable snapshot')
    return {'schema_version': 1, 'character': manifest.get('character'), 'animation': manifest.get('animation'),
            'created_utc': datetime.now(timezone.utc).isoformat(), 'hashes': hashes,
            'technical_status': 'FAIL' if any(r['status'] == 'FAIL' for r in rows) else 'PASS',
            'visual_status': 'REVIEW', 'checks': rows}


def save_report(report, target):
    write_json(target / 'qa.json', report)
    lines = ['# Animation QA', '', f"Technical: {report['technical_status']}; visual: REVIEW", '',
             'Automatic PASS is not visual approval. qa.json contains all measurements and exact input hashes.', '',
             '| Direction | Frame | Part | Method | Status | Value / tolerance / reference / evidence |', '|---|---|---|---|---|---|']
    for r in report['checks']:
        details = json.dumps({k:r[k] for k in ('value','tolerance','reference','evidence')}, ensure_ascii=False).replace('|','\\|').replace('\n',' ')
        lines.append('| ' + ' | '.join(str(r[k]) for k in ('direction','frame','part','method','status')) + ' | ' + details + ' |')
    (target / 'qa.md').write_text('\n'.join(lines) + '\n')


def validate_approvals(report, approvals):
    if not isinstance(approvals,dict) or not isinstance(approvals.get('directions'),dict):
        raise ValueError('approval must contain a directions object')
    if report['technical_status'] != 'PASS' or approvals.get('hashes') != report['hashes']:
        raise ValueError('failed QA or stale approval hashes')
    directions = {r['direction'] for r in report['checks'] if r['direction'] is not None}
    for direction in directions:
        entry = approvals.get('directions', {}).get(direction, {})
        if not isinstance(entry,dict) or entry.get('status') != 'approved' or not all(nonempty_text(entry.get(k)) for k in ('reviewer','evidence','reference')):
            raise ValueError(f'missing manual, referenced approval: {direction}')
    return True


def transfer(root, names, destination, kind):
    if not isinstance(names, list) or not names or len(set(names)) != len(names):
        raise ValueError('explicit nonempty unique relative path list required')
    reserved = {'.gdignore', 'transfer-manifest.json', 'qa.json', 'qa.md', 'approval-status.json'}
    if any(n in reserved for n in names):
        raise ValueError('reserved output path')
    inputs = {n: safe_path(root, n) for n in names}
    hashes = {n: digest(p) for n,p in inputs.items()}
    target = new_target(destination)
    for name,p in inputs.items():
        out = safe_path(target, name); out.parent.mkdir(parents=True, exist_ok=True)
        with out.open('xb') as f:
            f.write(p.read_bytes())
        if digest(out) != hashes[name]:
            raise ValueError('source changed while copying; discard incomplete target')
    write_json(target / 'transfer-manifest.json', {'schema_version':1, 'kind':kind,
               'created_utc':datetime.now(timezone.utc).isoformat(), 'origin':str(Path(root).absolute()), 'hashes':hashes,
               'restoration':'Use restore into a new isolated directory, verify, then explicitly integrate selected paths.'})
    return target


def restore(root, destination):
    manifest = json.loads(safe_path(root,'transfer-manifest.json').read_text())
    hashes = manifest['hashes']
    for name, sha in hashes.items():
        if digest(safe_path(root,name)) != sha:
            raise ValueError(f'backup hash mismatch: {name}')
    return transfer(root, list(hashes), destination, 'restore')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='command', required=True)
    p = sub.add_parser('check'); p.add_argument('root'); p.add_argument('--output', required=True)
    p = sub.add_parser('export'); p.add_argument('root'); p.add_argument('destination'); p.add_argument('--approvals')
    p = sub.add_parser('backup'); p.add_argument('root'); p.add_argument('paths_json'); p.add_argument('destination')
    p = sub.add_parser('restore'); p.add_argument('root'); p.add_argument('destination')
    args = parser.parse_args()
    try:
        if args.command == 'check':
            report = check(args.root); save_report(report, new_target(args.output))
            print(report['technical_status'] + ' / visual REVIEW'); return int(report['technical_status'] == 'FAIL')
        if args.command == 'export':
            report = check(args.root)
            if report['technical_status'] != 'PASS': raise ValueError('technical QA failed; export refused')
            approval = json.loads(Path(args.approvals).read_text()) if args.approvals else None
            if approval: validate_approvals(report, approval)
            target = transfer(args.root, list(report['hashes']), args.destination, 'candidate-export')
            if json.loads((target/'transfer-manifest.json').read_text())['hashes'] != report['hashes']:
                raise ValueError('inputs changed after QA; discard incomplete export')
            save_report(report,target)
            write_json(target/'approval-status.json', {'status':'manual_direction_approved' if approval else 'pending_visual_review', 'production_activated':False, 'approval':approval})
        elif args.command == 'backup':
            transfer(args.root, json.loads(Path(args.paths_json).read_text()), args.destination, 'backup')
        else: restore(args.root, args.destination)
        print('Completed isolated transfer; production assets were not activated.')
        return 0
    except (OSError, ValueError, KeyError, TypeError) as e:
        print(f'ERROR: {e}', file=sys.stderr); return 2


if __name__ == '__main__':
    sys.exit(main())
