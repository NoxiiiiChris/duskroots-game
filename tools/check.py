#!/usr/bin/env python3
"""Run real Godot import and behavioral tests, failing on script errors too."""
from pathlib import Path
import os
import subprocess
import sys
import hashlib
import json
import re


def check_typography() -> None:
    font_dir = root / 'game/art/fonts'
    provenance = json.loads((font_dir / 'provenance.json').read_text())
    expected_roles = {'Pixelify Sans': 'lore, dialogue, Label3D world text', 'Rubik': 'all screen UI'}
    if set(provenance.get('families', {})) != set(expected_roles):
        raise SystemExit('Typography provenance must declare Pixelify Sans and Rubik')
    for family, role in expected_roles.items():
        record = provenance['families'][family]
        if record.get('role') != role or record.get('license') != 'SIL Open Font License 1.1':
            raise SystemExit(f'Font provenance role/license mismatch: {family}')
        for name, expected in record.get('files', {}).items():
            if hashlib.sha256((font_dir / name).read_bytes()).hexdigest() != expected:
                raise SystemExit(f'Font provenance mismatch: {name}')
    for license_name in ('OFL.txt', 'Rubik-OFL.txt'):
        if 'SIL OPEN FONT LICENSE Version 1.1' not in (font_dir / license_name).read_text():
            raise SystemExit(f'Font license missing: {license_name}')
    pixelify_settings = (font_dir / 'PixelifySans.ttf.import').read_text()
    for required in ('antialiasing=0', 'hinting=3', 'allow_system_fallback=false',
                     'subpixel_positioning=0', 'oversampling=1.0'):
        if required not in pixelify_settings:
            raise SystemExit(f'Pixelify import policy missing: {required}')
    rubik_settings = (font_dir / 'Rubik.ttf.import').read_text()
    for required in ('antialiasing=1', 'hinting=3', 'allow_system_fallback=false',
                     'multichannel_signed_distance_field=false', 'subpixel_positioning=0',
                     'oversampling=1.0'):
        if required not in rubik_settings:
            raise SystemExit(f'Rubik import policy missing: {required}')
    if 'theme/custom="res://art/fonts/theme.tres"' not in (root / 'game/project.godot').read_text():
        raise SystemExit('Global typography theme missing')
    for path in (root / 'game/scripts').rglob('*.gd'):
        source = path.read_text()
        if any(token in source for token in ('hud_pixel_font', 'SystemFont.new', 'FontFile.new')):
            raise SystemExit(f'Unapproved font provider: {path}')
        if 'Label3D.new()' in source and ('duskroot_typography.gd' not in source or 'LORE_' not in source):
            raise SystemExit(f'World text must use central typography: {path}')
        if 'Typography.REGULAR' in source or 'Typography.BOLD' in source:
            raise SystemExit(f'Control typography must use semantic screen/lore roles: {path}')
    required_docs = [root / name for name in (
        'README.md', 'Farming_Game_Master_Prompt.md', 'Duskroots_Technical_Design_Paper.md',
        'Documentation/art-direction.md', 'Documentation/architecture.md',
        'Documentation/ai-development-contract.md',
        'Documentation/domains/ui-and-input/README.md',
        'Project_Knowledge/project-state/README.md')]
    # New active prompts/instructions automatically join this audit.
    for path in (root / 'Documentation').rglob('*.md'):
        if any(word in path.name.lower() for word in ('prompt', 'instruction')):
            required_docs.append(path)
    for path in required_docs:
        content = path.read_text()
        if 'Rubik' not in content or 'Pixelify Sans' not in content or 'typography.md' not in content:
            raise SystemExit(f'Binding typography contract missing: {path}')
    print('TYPOGRAPHY: verified Rubik/Pixelify provenance, license, renderer policy and instruction contract')


def check_hud_assets() -> None:
    import struct
    asset_dir = root / 'game/art/2d/ui/hq_v3'
    manifest = json.loads((asset_dir / 'manifest.json').read_text())
    for name, record in manifest['assets'].items():
        data = (asset_dir / (name + '.png')).read_bytes()
        if hashlib.sha256(data).hexdigest() != record['sha256']:
            raise SystemExit(f'HUD source drift: {name}')
        width, height, depth, color_type = struct.unpack('>IIBB', data[16:26])
        if [width, height] != record['native_size'] or depth != 8 or color_type != 6:
            raise SystemExit(f'HUD dimensions/RGBA contract failed: {name}')
    print('HUD ASSETS: 14 reviewed RGBA slices and native dimensions verified')


def check_surface_textures() -> None:
    import struct
    texture_dir = root / 'game/art/3d/textures'
    manifest = json.loads((texture_dir / 'manifest.json').read_text())
    required = {'wood', 'plank', 'plaster', 'stone', 'shingle', 'thatch',
                'metal', 'cloth', 'foliage', 'ground'}
    if set(manifest.get('surfaces', {})) != required:
        raise SystemExit('Duskroot surface manifest does not contain the ten required families')
    for surface, record in manifest['surfaces'].items():
        for channel in ('albedo', 'normal', 'orm'):
            file_record = record['files'][channel]
            path = texture_dir / file_record['path']
            data = path.read_bytes()
            if hashlib.sha256(data).hexdigest() != file_record['sha256']:
                raise SystemExit(f'Duskroot surface hash mismatch: {surface}/{channel}')
            width, height = struct.unpack('>II', data[16:24])
            if [width, height] != manifest['nativeSize']:
                raise SystemExit(f'Duskroot surface dimensions mismatch: {surface}/{channel}')
        material = root / 'game/art/3d/materials/surfaces' / record['material']
        if not material.is_file():
            raise SystemExit(f'Duskroot surface material missing: {surface}')
    shader_root = root / 'game/art/shaders'
    for shader in shader_root.rglob('*.gdshader'):
        if not shader.name.startswith('dr_'):
            raise SystemExit(f'Shader naming contract failed: {shader}')
    print('3D SURFACES: ten deterministic pixel families, hashes, dimensions and dr_ shader names verified')

# Retired brand names. The one-time save converter that used to own the first
# token is gone along with the legacy saves it read, but the audit stays so the
# names cannot creep back into the project. This file is not itself scanned.
LEGACY_BRANDING = (
    'harvestlight',
    'HARVESTLIGHT',
    ' '.join(('Harvest', 'Light')),
    ' '.join(('The', 'Shared', 'Valley')),
    ''.join(chr(code) for code in (72, 76)) + '_',
)
TEXT_SUFFIXES = {'.gd', '.godot', '.json', '.md', '.py', '.tscn', '.cfg', '.log', '.txt'}


def check_duskroot_naming() -> None:
    # These are architecture/UI names, not the legitimate farming domain.
    # Historical snapshots and immutable execution/changelog evidence are
    # deliberately outside this active-path audit.
    forbidden_active = (
        'farm_session.gd', 'farm_world.gd', 'farm_asset_catalog.gd',
        'farm_presenter.gd', 'farm_transport.gd', 'farm_assets.json',
        'FarmSession', 'FarmWorld', 'app.farm', 'user://farms/',
        'LOCAL FARM', 'Start a farm', 'Continue farming',
    )
    excluded_parts = {'snapshots', '__pycache__'}
    excluded_files = {
        root / 'Documentation/execution.md',
        root / 'Documentation/progress/CHANGELOG.md',
        root / 'Documentation/issues/open-issues.md',
        root / 'Project_Knowledge/project-state/07-milestone-status.md',
    }
    scan_roots = [root / 'game', root / 'Documentation', root / 'Project_Knowledge']
    scan_files = [root / 'README.md', root / 'Farming_Game_Master_Prompt.md']
    for scan_root in scan_roots:
        scan_files.extend(path for path in scan_root.rglob('*') if path.is_file() and '.godot' not in path.parts and not excluded_parts.intersection(path.parts))
    findings = []
    for path in scan_files:
        if path.resolve() in excluded_files or path.suffix.lower() not in TEXT_SUFFIXES:
            continue
        try:
            text = path.read_text(encoding='utf-8')
        except (OSError, UnicodeDecodeError):
            continue
        for token in LEGACY_BRANDING + forbidden_active:
            if token in text:
                findings.append(f'{path.relative_to(root)} contains {token!r}')
    if findings:
        raise SystemExit('DUSKROOT NAMING AUDIT FAILED:\n' + '\n'.join(findings))
    print('DUSKROOT NAMING AUDIT: no active legacy branding references')

root = Path(__file__).resolve().parent.parent
engine = os.environ.get('GODOT_BIN', str(root / '.tools/Godot.app/Contents/MacOS/Godot'))
commands = [
    ('import', ['--headless', '--editor', '--import', '--quit']),
    ('tests', ['--headless', '--script', 'res://tests/test_foundation.gd']),
    ('clean-world-tests', ['--headless', '--script', 'res://tests/test_clean_world.gd']),
    ('world-substrate-tests', ['--headless', '--script', 'res://tests/test_world_substrate.gd']),
    ('hierarchical-world-generator-tests', ['--headless', '--script', 'res://tests/test_hierarchical_world_generator.gd']),
    ('macro-region-descriptor-tests', ['--headless', '--script', 'res://tests/test_macro_region_descriptor.gd']),
    ('region-descriptor-tests', ['--headless', '--script', 'res://tests/test_region_descriptor.gd']),
    ('chunk-streaming-plan-tests', ['--headless', '--script', 'res://tests/test_chunk_streaming_plan.gd']),
    ('chunk-request-batch-plan-tests', ['--headless', '--script', 'res://tests/test_chunk_request_batch_plan.gd']),
    ('chunk-request-transition-plan-tests', ['--headless', '--script', 'res://tests/test_chunk_request_transition_plan.gd']),
    ('chunk-request-ledger-tests', ['--headless', '--script', 'res://tests/test_chunk_request_ledger.gd']),
    ('chunk-generation-request-envelope-tests', ['--headless', '--script', 'res://tests/test_chunk_generation_request_envelope.gd']),
    ('generated-world-tests', ['--script', 'res://tests/test_generated_world.gd', '--', '--world-visible', '--world-output='+str(root / 'artifacts/generated-world')]),
    ('terrain-contour-data-tests', ['--headless', '--script', 'res://tests/test_terrain_contour_data.gd']),
    ('terrain-contour-connectivity-tests', ['--headless', '--script', 'res://tests/test_terrain_contour_connectivity.gd']),
    ('terrain-contour-incidence-tests', ['--headless', '--script', 'res://tests/test_terrain_contour_incidence.gd']),
    ('terrain-contour-components-tests', ['--headless', '--script', 'res://tests/test_terrain_contour_components.gd']),
    ('terrain-contour-composition-tests', ['--headless', '--script', 'res://tests/test_terrain_contour_composition.gd']),
    ('terrain-contour-four-patch-tests', ['--headless', '--script', 'res://tests/test_terrain_contour_four_patch.gd']),
    ('terrain-contour-adjacency-tests', ['--headless', '--script', 'res://tests/test_terrain_contour_adjacency.gd']),
    ('terrain-contour-hop-distance-tests', ['--headless', '--script', 'res://tests/test_terrain_contour_hop_distance.gd']),
    ('terrain-contour-two-start-tests', ['--headless', '--script', 'res://tests/test_terrain_contour_two_start.gd']),
    ('terrain-contour-two-start-counts-tests', ['--headless', '--script', 'res://tests/test_terrain_contour_two_start_counts.gd']),
    ('world-interaction-tests', ['--headless', '--script', 'res://tests/test_world_interaction.gd']),
    ('render-spike-tests', ['--headless', '--script', 'res://tests/test_render_spike.gd']),
    ('session-state-tests', ['--headless', '--script', 'res://tests/test_session_state.gd']),
    ('save-system-tests', ['--headless', '--script', 'res://tests/test_save_system.gd']),
    ('playable-duskroot-tests', ['--headless', '--script', 'res://tests/test_playable_duskroot.gd']),
    ('hud-tests', ['--headless', '--script', 'res://tests/test_hud.gd']),
    ('art-ui-tests', ['--headless', '--script', 'res://tests/test_art_ui.gd']),
    ('sprite-contract-tests', ['--headless', '--script', 'res://tests/test_sprite_contract.gd']),
    ('motion-integration-tests', ['--headless', '--script', 'res://tests/test_motion_integration.gd']),
    ('asset-pipeline-tests', ['--headless', '--script', 'res://tests/test_asset_pipeline.gd']),
    ('asset-lab-smoke', ['--headless', 'res://scenes/asset_lab.tscn', '--', '--smoke-asset-lab']),
    ('no-inventory-tests', ['--headless', '--script', 'res://tests/test_no_inventory.gd']),
    ('transport-tests', ['--headless', '--script', 'res://tests/test_duskroot_transport.gd']),
    ('world-pixel-projection-tests', ['--headless', '--script', 'res://tests/test_world_pixel_projection.gd']),
    ('curve-presentation-tests', ['--headless', '--script', 'res://tests/test_curve_presentation.gd']),
    # World presentation, mobs and entities (previously run only by hand).
    ('world-props-tests', ['--headless', '--script', 'res://tests/test_world_props.gd']),
    ('terrain-v2-tests', ['--headless', '--script', 'res://tests/test_terrain_v2.gd']),
    ('slime-combat-tests', ['--headless', '--script', 'res://tests/test_slime_combat.gd']),
    ('moosling-companion-tests', ['--headless', '--script', 'res://tests/test_moosling_companion.gd']),
    ('entity-foundation-tests', ['--headless', '--script', 'res://tests/test_entity_foundation.gd']),
    ('settings-tests', ['--headless', '--script', 'res://tests/test_settings.gd']),
    ('world-catalogue-tests', ['--headless', '--script', 'res://tests/test_world_catalogue.gd']),
]
check_duskroot_naming()
check_typography()
check_hud_assets()
check_surface_textures()
(root / 'artifacts').mkdir(exist_ok=True)
asset_unit = subprocess.run(
    [sys.executable, '-m', 'unittest', 'tools/pixellab/test_pipeline.py', 'tools/pixellab/test_promotion.py'],
    cwd=root,
    capture_output=True,
    text=True,
    timeout=90,
)
asset_output = asset_unit.stdout + asset_unit.stderr
(root / 'artifacts/pixellab-unit.log').write_text(asset_output)
print(asset_output)
if asset_unit.returncode:
    sys.exit(1)
godot_counts = {}
for name, args in commands:
    command = [engine, '--path', str(root / 'game'), *args]
    print('RUN:', repr(command), flush=True)
    try:
        result = subprocess.run(command, capture_output=True, text=True, timeout=240)  # hop-distance sweep alone takes ~130 s
    except (OSError, subprocess.TimeoutExpired) as error:
        print(f'FAILED: {error}', file=sys.stderr)
        sys.exit(1)
    output = result.stdout + result.stderr
    (root / f'artifacts/{name}.log').write_text(output)
    print(output)
    if result.returncode or 'SCRIPT ERROR:' in output or 'ERROR:' in output:
        sys.exit(1)
    if name not in ('import', 'asset-lab-smoke'):
        summaries = re.findall(r'^[A-Z][A-Z _0-9-]*: (\d+) checks[,;] (\d+) failures\s*$', output, re.MULTILINE)
        if len(summaries) != 1 or int(summaries[0][1]) != 0:
            sys.exit(f'Missing, ambiguous or failing completion summary: {name}')
        godot_counts[name] = int(summaries[0][0])
print('GODOT CHECK TOTAL:', sum(godot_counts.values()), '(fresh named suites only; not graphics acceptance)')
print('Godot import and foundation checks passed.')
