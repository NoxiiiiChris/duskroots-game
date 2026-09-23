#!/usr/bin/env python3
"""Audit a checksummed external animation export in a new isolated snapshot.

Read-only against the export and active game; never generates or repairs pixels.
"""
import argparse
from collections import Counter
import json
from pathlib import Path
import re
import shutil

from animation_pipeline import qa


def audit(source, destination):
    source = Path(source).absolute()
    if Path(destination).resolve().is_relative_to(source.resolve()):
        raise ValueError('Audit destination must be outside the source export')
    expected = json.loads(qa.safe_path(source, 'checksums.json').read_text())
    if not isinstance(expected, dict) or not expected:
        raise ValueError('Nonempty explicit checksum manifest required')
    expected = dict(expected, **{'checksums.json': qa.digest(source / 'checksums.json')})
    for name, digest in expected.items():
        if qa.digest(qa.safe_path(source, name)) != digest:
            raise ValueError(f'Export hash mismatch: {name}')
    target = qa.new_target(destination)
    snapshot = target / 'candidate'
    snapshot.mkdir()
    for name, digest in expected.items():
        path = qa.safe_path(snapshot, name)
        path.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(qa.safe_path(source, name), path)
        if qa.digest(path) != digest or qa.digest(qa.safe_path(source, name)) != digest:
            raise ValueError(f'Concurrent source change: {name}')
    manifest = json.loads((snapshot / 'manifest.json').read_text())
    animations = manifest.get('animations')
    if not isinstance(animations, dict) or not animations or any(
            not isinstance(name, str) or not re.fullmatch('[a-z][a-z0-9_]{0,63}', name)
            for name in animations):
        raise ValueError('Invalid bounded animation identifiers')
    review = json.loads((snapshot / 'qa/visual-review.json').read_text())
    reviewed_frames = 0
    for clip in review['clips']:
        if qa.digest(qa.safe_path(snapshot, clip['evidence'])) != clip['evidence_sha256']:
            raise ValueError('Historical visual evidence changed')
        for frame, digest in clip['frame_hashes'].items():
            name = f"{clip['animation']}/{clip['direction']}/frames/frame_{frame}.png"
            if qa.digest(qa.safe_path(snapshot, name)) != digest:
                raise ValueError(f'Historical reviewed frame changed: {name}')
            reviewed_frames += 1
    reports = {}
    for animation, relative in manifest['animations'].items():
        root = qa.safe_path(snapshot, relative).parent
        report = qa.check(root)
        (target / animation).mkdir()
        qa.save_report(report, target / animation)
        reports[animation] = {'technical': report['technical_status'],
                              'checks': dict(Counter(row['status'] for row in report['checks'])),
                              'hashed_inputs': len(report['hashes'])}
    result = {'source': str(source), 'snapshot': str(snapshot),
              'manifest_sha256': expected['manifest.json'],
              'checksums_sha256': expected['checksums.json'],
              'verified_export_files': len(expected) - 1,
              'historical_visual_frame_hashes_verified': reviewed_frames,
              'fresh_visual_review': 'NOT_RUN', 'integration': 'Planned',
              'human_approval': manifest.get('user_approved'), 'animations': reports}
    qa.write_json(target / 'audit.json', result)
    print(json.dumps(result, indent=2))
    return all(r['technical'] == 'PASS' for r in reports.values())


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('destination', type=Path)
    args = parser.parse_args()
    raise SystemExit(0 if audit(args.source, args.destination) else 1)
