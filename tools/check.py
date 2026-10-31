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
    open_font = 'SIL Open Font License 1.1'
    # The codex pixel font (A4.95, user 2026-10-08) is the project's own: the
    # glyphs of the codex cards, exported as a bitmap font.
    own_font = "Project-owned (generated from the project's own glyphs)"
    expected_roles = {'Pixelify Sans': ('lore, dialogue, Label3D world text', open_font),
                      'Rubik': ('all screen UI', open_font),
                      'Duskroot Codex': ('codex pages', own_font)}
    if set(provenance.get('families', {})) != set(expected_roles):
        raise SystemExit('Typography provenance must declare Pixelify Sans, Rubik and Duskroot Codex')
    for family, (role, license_name) in expected_roles.items():
        record = provenance['families'][family]
        if record.get('role') != role or record.get('license') != license_name:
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
    # The codex font's files are the glyphs of pixelfont.py, nothing else.
    result = subprocess.run([sys.executable, str(root / 'tools/blender_pixel/ui/dusk_codex/export_font.py'), '--check'],
                            capture_output=True, text=True)
    if result.returncode:
        raise SystemExit(result.stderr.strip() or 'Codex font check failed')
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
        'README.md', 'Documentation/art-direction.md', 'Documentation/architecture.md',
        'Documentation/domains/ui-and-input/README.md',
        'Project_Knowledge/project-state/README.md')]
    # New active prompts/instructions automatically join this audit; the
    # archive holds retired documents only.
    for path in (root / 'Documentation').rglob('*.md'):
        if root / 'Documentation/archive' in path.parents:
            continue
        if any(word in path.name.lower() for word in ('prompt', 'instruction')):
            required_docs.append(path)
    for path in required_docs:
        content = path.read_text()
        if 'Rubik' not in content or 'Pixelify Sans' not in content or 'typography.md' not in content:
            raise SystemExit(f'Binding typography contract missing: {path}')
    print('TYPOGRAPHY: verified Rubik/Pixelify/codex font provenance, license, renderer policy and instruction contract')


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
    print(f"HUD ASSETS: {len(manifest['assets'])} reviewed RGBA slices and native dimensions verified")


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
# A token is only a finding where it is not a legitimate name: the retired
# two-letter prefix doubles as the hind-left leg in creature gait labels
# (HL_FL, HL_FR_HR, ...), so it does not count before another leg label.
LEGACY_ALLOWED_AFTER = {LEGACY_BRANDING[-1]: re.compile(r'(?:FL|FR|HL|HR)(?![A-Za-z])')}


def _contains_legacy(text: str, token: str) -> bool:
    allowed = LEGACY_ALLOWED_AFTER.get(token)
    if allowed is None:
        return token in text
    start = text.find(token)
    while start >= 0:
        if not allowed.match(text, start + len(token)):
            return True
        start = text.find(token, start + 1)
    return False


def check_duskroot_naming() -> None:
    # These are architecture/UI names, not the legitimate farming domain.
    # Historical snapshots and the archived execution record (it quotes the
    # retired file names) are deliberately outside this active-path audit.
    forbidden_active = (
        'farm_session.gd', 'farm_world.gd', 'farm_asset_catalog.gd',
        'farm_presenter.gd', 'farm_transport.gd', 'farm_assets.json',
        'FarmSession', 'FarmWorld', 'app.farm', 'user://farms/',
        'LOCAL FARM', 'Start a farm', 'Continue farming',
    )
    excluded_parts = {'snapshots', '__pycache__'}
    excluded_files = {
        root / 'Documentation/archive/execution.md',
        root / 'Documentation/archive/Duskroots_Technical_Design_Paper.md',
    }
    scan_roots = [root / 'game', root / 'Documentation', root / 'Project_Knowledge']
    scan_files = [root / 'README.md']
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
            if _contains_legacy(text, token):
                findings.append(f'{path.relative_to(root)} contains {token!r}')
    if findings:
        raise SystemExit('DUSKROOT NAMING AUDIT FAILED:\n' + '\n'.join(findings))
    print('DUSKROOT NAMING AUDIT: no active legacy branding references')


def check_roadmap() -> None:
    """The generated roadmap matches its source and every link resolves."""
    result = subprocess.run([sys.executable, str(root / 'tools/roadmap/build_roadmap.py'), '--check'],
                            capture_output=True, text=True)
    print(result.stdout.strip())
    if result.returncode:
        raise SystemExit(result.stderr.strip() or 'Roadmap check failed')


def check_key_ramps() -> None:
    """The game's copy of the creatures' key ramps (KeyRamp) matches their character.json."""
    result = subprocess.run([sys.executable, str(root / 'tools/blender_pixel/key_ramps_export.py'), '--check'],
                            capture_output=True, text=True)
    print(result.stdout.strip())
    if result.returncode:
        raise SystemExit(result.stderr.strip() or 'Key ramp check failed')


def check_menu_assets() -> None:
    """A4.95: the input icons and the menu codex frames match their provenance
    (hashes, nothing unlisted); the icons are also rebuilt from the archived
    pack and compared pixel for pixel where the archive is on this machine.
    The title scene's parts are cut again from their pictures and compared."""
    for script in ('tools/input_icons/build_input_icons.py', 'tools/blender_pixel/ui/dusk_codex/export_menu.py',
                   'tools/element_symbols/build_element_symbols.py', 'tools/ability_icons/export.py',
                   'tools/title_scene/title_scene_parts.py'):
        result = subprocess.run([sys.executable, str(root / script), '--check'], capture_output=True, text=True)
        print(result.stdout.strip())
        if result.returncode:
            raise SystemExit(result.stderr.strip() or f'Menu asset check failed: {script}')


root = Path(__file__).resolve().parent.parent
# Ceiling per Godot run, wall time: it only catches a run that hangs. The
# water fit suite meshes 243 chunks and the edit scenes (about four minutes
# of CPU); other sessions' renders stretched that to 24 minutes.
SUITE_SECONDS = 1800
# A test that provokes an engine error on purpose (a missing or broken file
# in a failure probe) announces it on a line of its own with this prefix and
# the start of the error's text; each announcement allows exactly one
# matching "ERROR: " line. stdout and stderr are captured apart, so the order
# of the two lines does not matter.
EXPECTED_ERROR = 'EXPECTED ERROR: '
ENGINE_ERROR = 'ERROR: '


def unexpected_errors(output: str) -> list[str]:
    """Every error line no announcement allows, and every announcement no error matched."""
    lines = output.splitlines()
    announced = [line[len(EXPECTED_ERROR):] for line in lines if line.startswith(EXPECTED_ERROR)]
    found = []
    for line in lines:
        if 'ERROR:' not in line or line.startswith(EXPECTED_ERROR):
            continue
        text = line[len(ENGINE_ERROR):] if line.startswith(ENGINE_ERROR) else None
        match = next((index for index, start in enumerate(announced) if text is not None and text.startswith(start)), None)
        if match is None:
            found.append(f'unexpected: {line.strip()}')
        else:
            announced.pop(match)
    return found + [f'announced but missing: {start}' for start in announced]
engine = os.environ.get('GODOT_BIN', str(root / '.tools/Godot.app/Contents/MacOS/Godot'))
commands = [
    ('import', ['--headless', '--editor', '--import', '--quit']),
    # Rebuilt lean at the A4.7 phase end (user 2026-09-30): the old suites
    # were deleted on 2026-09-29; each phase adds the tests that guard it.
    ('terrain-v6-tests', ['--headless', '--script', 'res://tests/test_terrain_v6.gd']),
    # A4.8: the water model of edited terrain (determinism, undo, no damming,
    # lake gates, joins, save/load).
    ('water-model-tests', ['--headless', '--script', 'res://tests/test_water_model.gd']),
    # A4.8: the gait reads the water model on open ground (a dug pit wades,
    # a diverted stream's dried bed is plain ground, a lava pit is a pond).
    ('water-gait-tests', ['--headless', '--script', 'res://tests/test_water_gait.gd']),
    # A4.8: no liquid standing past its ground (every surface edge and every
    # falling sheet of the generated chunk meshes, three seeds).
    ('water-fit-tests', ['--headless', '--script', 'res://tests/test_water_fit.gd']),
    # A4.8: the depth forms (frequency per climate, depth at most 16 m, the
    # spawn clear, gorges, craters and spiral sinkholes walked in and out).
    ('depth-form-tests', ['--headless', '--script', 'res://tests/test_depth_forms.gd']),
    # A4.8: the depth view (opens only in depressions, the dithered band).
    ('depth-view-tests', ['--headless', '--script', 'res://tests/test_depth_view.gd']),
    # A4.8: cliff drops (walls and one-way rails, dug steps judged alone, the
    # closed rail over deep water, a shoved mob) and the fall damage rules.
    ('cliff-drop-tests', ['--headless', '--script', 'res://tests/test_cliff_drops.gd']),
    # A4.8: caves (layouts per rift and tier walked to everywhere, rift sites).
    ('cave-tests', ['--headless', '--script', 'res://tests/test_caves.gd']),
    # A4.8: what a cave holds (finds, ores by depth, light islands, wall and
    # thread spots, the spawn plan per tier, the four ores as materials).
    ('cave-find-tests', ['--headless', '--script', 'res://tests/test_cave_finds.gd']),
    # A4.8: stepping through a rift in the real app (the cave as the app's
    # world, the parked overworld, the cave's own saved edits, world deletion).
    ('cave-travel-tests', ['--headless', '--script', 'res://tests/test_cave_travel.gd']),
    # A4.8: the cave plan made on a worker at the rift's key is the main
    # thread's (layout, waters, finds, chamber, spawns), refused arguments.
    ('cave-plan-tests', ['--headless', '--script', 'res://tests/test_cave_plan.gd']),
    # A4.8: creature spawn sites (the warden's chamber and its pillars, cave
    # slimes, the arrival hall's shelter, the moving Erzknacker, the slain heap).
    ('cave-spawn-site-tests', ['--headless', '--script', 'res://tests/test_cave_spawn_sites.gd']),
    # A4.8: the spawn sites in the real app (an earth and a frost cave of tier
    # 1), the boss room's pieces, the warden's calm and return, the room's states.
    ('cave-spawn-site-app-tests', ['--headless', '--script', 'res://tests/test_cave_spawn_sites_app.gd']),
    # A4.8 boss rooms: a cave's layout version (cave.json; version 1 byte for
    # byte, version 2's boss hall, refused versions, the version file).
    ('cave-layout-version-tests', ['--headless', '--script', 'res://tests/test_cave_layout_versions.gd']),
    # A4.8 boss rooms: the room kit and plan (every built warden's template,
    # the pieces on the hall's floor, the seal's way, variety), the hall's
    # steps and its shelter.
    ('boss-room-tests', ['--headless', '--script', 'res://tests/test_boss_room.gd']),
    # A4.8 boss rooms: the room's own cave cut (variant A) and the pieces that
    # go with it.
    ('boss-room-cut-tests', ['--headless', '--script', 'res://tests/test_boss_room_cut.gd']),
    # A4.8 boss rooms: a flame hall's lava channel (real lava of the cave's
    # waters, no end basin, the dry floor still walks, its vents beside it).
    ('boss-channel-tests', ['--headless', '--script', 'res://tests/test_boss_channel.gd']),
    # A4.8 boss rooms: a warden's fight on the host (who takes part, its
    # health by the players in its hall, the rewards, the first victory in
    # the findings block of save schema 10).
    ('warden-encounter-tests', ['--headless', '--script', 'res://tests/test_warden_encounter.gd']),
    # A4.8 boss rooms BR5: a warden fights from its data alone where nothing
    # is drawn, the very fight of one that is shown (the creature trace's
    # scenario, its lines compared), its splinters flying unseen.
    ('elemental-unseen-tests', ['--headless', '--fixed-fps', '30', '--script', 'res://tests/test_elemental_unseen.gd']),
    # A4.8 boss rooms BR5: a warden's running fight handed to a late joiner
    # goes on as the host's; states that do not fit are refused whole.
    ('elemental-state-tests', ['--headless', '--fixed-fps', '30', '--script', 'res://tests/test_elemental_state.gd']),
    # A4.8: everything drawn in the world goes with the cave view and the
    # Riss-Sog (world pieces, the particle pool, creatures by their ground,
    # followed pieces, the creature shaders' raster line).
    ('cave-view-leftover-tests', ['--headless', '--script', 'res://tests/test_cave_view_leftovers.gd']),
    # Dark lights stay hidden (2026-10-21): the farmer's CharacterLight, the
    # rift light, an Ancient's chest light and the sun with no energy.
    ('dark-light-tests', ['--headless', '--script', 'res://tests/test_dark_lights.gd']),
    # A4.8 tunnels, the hollow layer: spans under intact ground, crossing and
    # joining, the break-through rule, validation, the mesh with its collision
    # and the open mouth, save/load exact and failing closed, undo and redo.
    ('hollow-tests', ['--headless', '--script', 'res://tests/test_hollows.gd']),
    # A4.8 tunnels, bodies, view and light: the ground under a body in a
    # tunnel and above it, footing and ground rays on the mesher's collision,
    # the way to the open air and its dark, the local tunnel view.
    ('tunnel-body-tests', ['--headless', '--script', 'res://tests/test_tunnel_bodies.gd']),
    # The build look sweep's terrain findings (user 2026-10-29): rays through
    # the floor collision's shared edges meet the ground (the faces overlap),
    # and no flood water stands over the ground level with a lake's shore.
    ('floor-edge-ray-tests', ['--headless', '--script', 'res://tests/test_floor_edge_rays.gd']),
    ('shore-film-tests', ['--headless', '--script', 'res://tests/test_shore_film.gd']),
    # A4.8 tunnels, the tool Graben: the work on the wheel, corridor and
    # chamber cells, the aim's floor, the cave cap, props at a break-through.
    ('tunnel-dig-tests', ['--headless', '--script', 'res://tests/test_tunnel_dig.gd']),
    # A4.8 part 8, the build rework: the one occupancy query (the ground with
    # its hollows cut out, plates, solid pieces, a step's prospective state)
    # and undo / redo of building checked on the state a step leaves.
    ('build-space-tests', ['--headless', '--script', 'res://tests/test_build_space.gd']),
    ('build-undo-tests', ['--headless', '--script', 'res://tests/test_build_undo.gd']),
    # Block shapes (stair step, slope): plate flags, the region codec's
    # version 3, the plates op and cuts, the shapes' boxes and wedge.
    ('build-shape-tests', ['--headless', '--script', 'res://tests/test_build_shapes.gd']),
    # Building and breaking in tunnels: blocks on floors and under ceilings,
    # support by contact, niches and their locks, a home under a tunnel's rock.
    ('build-tunnel-tests', ['--headless', '--script', 'res://tests/test_build_tunnel.gd']),
    # The looks of blocks and plates: the structure shaders with the cave
    # cut, the hard-edged views and the cave memory, their twins and warm-up;
    # cores and echoes go with the cuts, finds and furniture take the grey.
    ('build-look-tests', ['--headless', '--script', 'res://tests/test_build_looks.gd']),
    # The home's cut (a cellar's over the ground in front of it) and the
    # depth and tunnel views hide with a hard edge: no see-through raster.
    ('structure-cutaway-tests', ['--headless', '--script', 'res://tests/test_structure_cutaway.gd']),
    # Structure chunks through the world's jobs: built in bounded steps off
    # the tree and swapped in whole, walkable only once in, a cut's chunks
    # and globals in one frame, an edit's reach, builds held while doors swing.
    ('structure-chunk-tests', ['--headless', '--script', 'res://tests/test_structure_chunks.gd']),
    # The ore blocks (package 7): appended materials, 2 -> 1 recipes, names,
    # a build round trip, the Dämmerstein's glowing veins and their lights.
    ('ore-block-tests', ['--headless', '--script', 'res://tests/test_ore_blocks.gd']),
    # A4.8 underground water and lava: the water model walks the tunnels'
    # hollows (joins by air, a lake's and a stream's water in a corridor, a
    # dip and a bump, sealed tunnels dry, either order equals a reload), the
    # mesh draws it, bodies wade in it, the authority digs into water.
    ('underground-water-tests', ['--headless', '--script', 'res://tests/test_underground_water.gd']),
    # The damage numbers (text, colours, bundles of steady damage, the switch).
    ('damage-number-tests', ['--headless', '--script', 'res://tests/test_damage_numbers.gd']),
    # Water plants (2026-10-08): the scatter's water layer on the natural
    # terrain (determinism, habitats, depth ranges, special and frozen water).
    ('water-plant-tests', ['--headless', '--script', 'res://tests/test_water_plants.gd']),
    # Reactive water (W0, 2026-10-24): the wave sources' slots and layout,
    # rings while standing, waterlines, and the water shaders compiling.
    ('liquid-ripple-tests', ['--headless', '--script', 'res://tests/test_liquid_ripples.gd']),
    # The floating figure's waterline (W0): the sprite shader compiles with it
    # and finds it by the tint the pipeline bakes into the swim clips.
    ('swim-waterline-tests', ['--headless', '--script', 'res://tests/test_swim_waterline.gd']),
    # Props answer passing bodies (2026-10-08): who is touched and how, soft
    # bushes, the touched props round a body, the shader's shake slots.
    ('prop-touch-tests', ['--headless', '--script', 'res://tests/test_prop_touches.gd']),
    # Performance package 1: the scatter's memo of neighbour chunks places
    # the same props in any walking order.
    ('scatter-memo-tests', ['--headless', '--script', 'res://tests/test_scatter_memo.gd']),
    # Performance package 2: the creature frame loader names the frames the
    # libraries build from.
    ('creature-frame-loader-tests', ['--headless', '--script', 'res://tests/test_creature_frame_loader.gd']),
    # A kind loads ahead of residency (2026-10-15): what a resident chunk asks
    # for was owned by the ring of chunks beyond the resident area before.
    ('kinds-ahead-tests', ['--headless', '--script', 'res://tests/test_kinds_ahead.gd']),
    # Performance package 6s: every Slime frame read from its sheet is the
    # single frame pixel for pixel, on the same canvas.
    ('creature-sheet-tests', ['--headless', '--script', 'res://tests/test_creature_sheets.gd']),
    ('frame-reader-tests', ['--headless', '--script', 'res://tests/test_frame_reader.gd']),
    # The creature look part (creature-architecture.md sections 6, 12, 13):
    # the contract's channels, poses and backends, the one builder.
    ('creature-look-contract-tests', ['--headless', '--script', 'res://tests/test_creature_look_contract.gd']),
    # Ground effects as data (section 11): specs, placing, groups, looks,
    # the cave cut and the slag's light.
    ('ground-effect-tests', ['--headless', '--script', 'res://tests/test_ground_effect.gd']),
    # An Ancient's ground sets: owning, the release radius, a set before its base.
    ('ancient-ground-tests', ['--headless', '--script', 'res://tests/test_ancient_ground.gd']),
    # The terrain's shadow walls: one under each rim of the flat tops, and
    # the thinned rims of the fast step within their slack.
    ('terrain-shadow-mesh-tests', ['--headless', '--script', 'res://tests/test_terrain_shadow_mesh.gd']),
    # The ground's shaders leave the cutaway out of the sun's shadow passes
    # and take their twins while a cut, a view or the raster is on.
    ('terrain-cast-shader-tests', ['--headless', '--script', 'res://tests/test_terrain_cast_shaders.gd']),
    # The edge cues' view and level constants, the floors' levels per chunk
    # and the wrapped height map the foot shadow reads (W3).
    ('terrain-edge-cue-tests', ['--headless', '--script', 'res://tests/test_terrain_edge_cues.gd']),
    # The ground cover round the spawn of seed 1 stays tuft for tuft what it
    # was, however its build is moved (rays, workers, queueing).
    ('cover-fingerprint-tests', ['--headless', '--script', 'res://tests/test_cover_fingerprint.gd']),
    # Snow, sand and ash layers follow dug terrain: no layer over a dug or
    # raised column, the edge on the ground beside it, quadrants meet.
    ('cover-dug-tests', ['--headless', '--script', 'res://tests/test_cover_dug.gd']),
    # The cover's picked looks: meadow zones, transitions and their open map,
    # the bare spots (drawn and cover kinds, props kept off), the atlas cells.
    ('cover-zones-tests', ['--headless', '--script', 'res://tests/test_cover_zones.gd']),
    # What a chunk brings from its generation task: the scatter's plan places
    # the props the live scatter places, and a chunk admitted with another
    # shadow step's walls gets its own.
    ('chunk-plan-tests', ['--headless', '--script', 'res://tests/test_chunk_plans.gd']),
    # Chunks leaving (performance plan section 6, item 3): a leaving body is
    # out of the tree at once and freed one a frame; a fallback, a shut and
    # the departures' release free what waits.
    ('chunk-departure-tests', ['--headless', '--script', 'res://tests/test_chunk_departures.gd']),
    # A frame with a physics tick leaves the world's admission and jobs to
    # the next frame without one, which gets its budget on top; never at
    # 30 fps and below, while loading or with the switch off.
    ('world-jobs-tests', ['--headless', '--script', 'res://tests/test_world_jobs.gd']),
    # The chunk cache in memory (plan item 3a): walking back takes a chunk's
    # mesh from the cache, a row equal to a fresh one; an entry that does not
    # fit fails closed into the mesher; the budget's order and lifetime.
    ('chunk-cache-tests', ['--headless', '--script', 'res://tests/test_chunk_cache.gd']),
    # A resident chunk's memory (plan item 3b): a built, swapped or re-cast
    # chunk keeps its mesher's pieces alone, never the merged copy.
    ('resident-chunk-memory-tests', ['--headless', '--script', 'res://tests/test_resident_chunk_memory.gd']),
    ('stream-cache-tests', ['--headless', '--script', 'res://tests/test_stream_caches.gd']),
    ('world-generation-config-tests', ['--headless', '--script', 'res://tests/test_world_generation_config.gd']),
    ('spawn-search-tests', ['--headless', '--script', 'res://tests/test_spawn_search.gd']),
    ('local-emitter-tests', ['--headless', '--script', 'res://tests/test_local_emitters.gd']),
    # A4.95: world statistics (stats.json beside an untouched descriptor, a
    # missing file shows a dash, an unreadable one is never overwritten).
    ('world-stats-tests', ['--headless', '--script', 'res://tests/test_world_stats.gd']),
    # Deleting a built world (2026-10-09): structure regions in edits/ go with
    # the world, a foreign file there still blocks the deletion.
    ('world-delete-tests', ['--headless', '--script', 'res://tests/test_world_delete.gd']),
    # A4.95: loading (LoadJob phases and progress; the app's load of a real
    # world: every phase at its counter, no play before all are done, cancel,
    # a stale request, a failed world; warm-up and threaded preload).
    ('load-tests', ['--headless', '--script', 'res://tests/test_load_job.gd']),
    # A4.95: the code-drawn menu parts (medallion orbit, load bar).
    ('menu-parts-tests', ['--headless', '--script', 'res://tests/test_menu_parts.gd']),
    # A4.95: the floating screens on the app (title, world list with orbit
    # and statistics, delete confirmation).
    ('menu-screen-tests', ['--headless', '--script', 'res://tests/test_menu_screens.gd']),
    # A4.95: input icons (every default binding has an icon in both styles
    # and all variants, pad families, the text cap, hint lines per device).
    ('input-icon-tests', ['--headless', '--script', 'res://tests/test_input_icons.gd']),
    # A4.95: the codex book (clips on their frame times, pages handed over by
    # a turn, rest rectangles from the uv map, input only on the still book).
    ('codex-book-tests', ['--headless', '--script', 'res://tests/test_codex_book.gd']),
    # The title's scene round the codex (user 2026-10-15): parts at the book's
    # scale on whole pixels, the altar under the book, motion on the beat.
    ('title-scene-tests', ['--headless', '--script', 'res://tests/test_title_scene.gd']),
    # A4.95: the settings in the open codex (pages fit in both languages,
    # draft and Apply, paged bindings, modal capture, display confirmation).
    ('settings-menu-tests', ['--headless', '--script', 'res://tests/test_settings_menu.gd']),
    # UI texts (user 2026-10-14/15): both languages, every literal key in the
    # table, Riss and Stufe in German, Title Case names, decimals per language.
    ('ui-text-tests', ['--headless', '--script', 'res://tests/test_ui_texts.gd']),
    # Element symbols (user review 2026-10-09): all eight elements in both
    # styles and sizes, inside their atlases; the index validation.
    ('element-symbol-tests', ['--headless', '--script', 'res://tests/test_element_symbols.gd']),
    # A4.8 part 6: the mode wheel (modes, layers and skipped layers by key
    # and pad, wheel turns, Ctrl/Cmd + wheel zoom, matter list, collapse by
    # frames, every old entry reachable, nothing left of the old selection UI).
    ('mode-wheel-tests', ['--headless', '--script', 'res://tests/test_mode_wheel.gd']),
    ('build-band-tests', ['--headless', '--script', 'res://tests/test_build_band.gd']),
    # A4.8 part 8 package 8: faces on a seed's real walls (a natural wall
    # drawn inside its columns is a side face of its rock, not the crown).
    ('face-anchor-tests', ['--headless', '--script', 'res://tests/test_face_anchor.gd']),
    # A4.8 phase end audio (user 2026-10-29): the falls' landings, the steam,
    # fill and drain sounds, and the cave's and deep ground's ambience.
    ('a48-sound-tests', ['--headless', '--script', 'res://tests/test_a48_sounds.gd']),
    ('cave-ambience-tests', ['--headless', '--script', 'res://tests/test_cave_ambience.gd']),
    # Locomotion rework (complete 2026-10-09): each mob led through its gaits
    # outside a world (paces against its gait table, only planned clips, turns,
    # changes, its fight); the Slime's also guards its forms and both shaders.
    ('fadenfuchs-gait-tests', ['--headless', '--script', 'res://tests/test_fadenfuchs_gaits.gd']),
    ('kieselmolch-gait-tests', ['--headless', '--script', 'res://tests/test_kieselmolch_gaits.gd']),
    ('glutkaefer-gait-tests', ['--headless', '--script', 'res://tests/test_glutkaefer_gaits.gd']),
    ('eisschnepfe-gait-tests', ['--headless', '--script', 'res://tests/test_eisschnepfe_gaits.gd']),
    ('slime-gait-tests', ['--headless', '--script', 'res://tests/test_slime_gaits.gd']),
    # The Slime's habitat (2026-10-09): groups by the biome, home ground,
    # the day's parts, the leaf slime's rest, each element's own ground.
    ('slime-habitat-tests', ['--headless', '--script', 'res://tests/test_slime_habitat.gd']),
    # Elementals (2026-10-10): the earth elemental led through its states on
    # its test stage (the export with hand layers, waking, the attack choice,
    # every attack's blow, the free fist, the second phase, leaving, death).
    ('elemental-tests', ['--headless', '--script', 'res://tests/test_elemental.gd']),
    # Cave creatures (2026-10-10): Erzknacker, Hohlspinne and the Glimmfalter
    # swarm led outside a world (paces against their gait tables, only planned
    # clips, their minds, attacks, the thread, the swarm), the key ramps.
    ('cave-creature-tests', ['--headless', '--script', 'res://tests/test_cave_creatures.gd']),
    # Things flung as data (creature architecture package 2): every projectile
    # spec read and refused whole when broken, the kinds' traits, the one throw path.
    ('projectile-spec-tests', ['--headless', '--script', 'res://tests/test_projectile_spec.gd']),
    # Spawn place (regression 2026-10-14): every kind the fragment spawner
    # knows, spawned away from the world origin, stands at its spawn point
    # and home when its first state is entered; its first goals are taken
    # from there.
    ('spawn-place-tests', ['--headless', '--script', 'res://tests/test_spawn_place.gd']),
    # The player's trajectory (player simulation plan, P1): scripted input on
    # a fixed stage against the golden record; one tick per frame at the
    # record's 60 ticks (PhysicsRate.OLD_SWITCH; the body steps at 60 a
    # second at the game's 30 Hz too).
    ('player-motion-tests', ['--headless', '--fixed-fps', '60', '--script', 'res://tests/test_player_motion.gd', '--', '--physics-60']),
    # Movement package II: the step hop, narrow holes and caught bodies on
    # real terrain, and swimming; one tick per frame.
    ('player-step-speed-tests', ['--headless', '--fixed-fps', '30', '--script', 'res://tests/test_player_step_speed.gd']),
    ('player-swim-tests', ['--headless', '--fixed-fps', '30', '--script', 'res://tests/test_player_swim.gd']),
    # The mobs' part of it (2026-10-25): narrow holes walked over by every
    # mob; deep water's lids, a shoved mob floating sunk and paddling ashore
    # past blocked banks (a real Slime too), the water form, the tint.
    ('mob-footing-tests', ['--headless', '--fixed-fps', '30', '--script', 'res://tests/test_mob_footing.gd']),
    ('mob-water-tests', ['--headless', '--fixed-fps', '30', '--script', 'res://tests/test_mob_water.gd']),
    # Living water (fish F1/F2, 2026-10-25): every fish export loads with its
    # forms, swim table and released sheets; the swimming body keeps its band,
    # the beat and the water (banks, wading, head-on bodies, a leap's reach).
    ('fish-library-tests', ['--headless', '--script', 'res://tests/test_fish_libraries.gd']),
    ('fish-swim-tests', ['--headless', '--fixed-fps', '30', '--script', 'res://tests/test_fish_swim.gd']),
    ('fish-swim-node-tests', ['--headless', '--fixed-fps', '30', '--script', 'res://tests/test_fish_swim.gd', '--', '--fish-nodes']),
    # Where wild fish live (F3): the chunk plan by the waters table, a cave's
    # lake for the cave kinds only, the spawner settling them in their band.
    ('fish-habitat-tests', ['--headless', '--fixed-fps', '30', '--script', 'res://tests/test_fish_habitat.gd']),
    ('fish-habitat-node-tests', ['--headless', '--fixed-fps', '30', '--script', 'res://tests/test_fish_habitat.gd', '--', '--fish-nodes']),
    # A fish's mind and its school (F4): roaming, fleeing and coming back,
    # rest by day, leaps, a school's shape, a predator's meal.
    ('fish-mind-tests', ['--headless', '--fixed-fps', '30', '--script', 'res://tests/test_fish_mind.gd']),
    ('fish-mind-node-tests', ['--headless', '--fixed-fps', '30', '--script', 'res://tests/test_fish_mind.gd', '--', '--fish-nodes']),
    # The reference trace of the fish as nodes (fish-manager.md package 3; the
    # node rows until the user's acceptance deletes the node path):
    # a fixed scenario's places, velocities, poses and tiers tick by tick
    # against the record made before the fish became data.
    # The flock drawing bodies, and nodes until the node path is deleted.
    ('fish-flock-tests', ['--headless', '--fixed-fps', '120', '--script', 'res://tests/test_fish_flock.gd']),
    ('fish-flock-node-tests', ['--headless', '--fixed-fps', '120', '--script', 'res://tests/test_fish_flock.gd', '--', '--fish-nodes']),
    ('fish-trace-node-tests', ['--headless', '--fixed-fps', '30', '--script', 'res://tests/test_fish_trace.gd', '--', '--fish-nodes']),
    # The same trace on the data path (package 3, 2c): the fish as FishBody
    # objects the spawner's FishBodies ticks, no fish node, compared with the
    # node fish's record (the same fixture, the same tolerance).
    ('fish-trace-tests', ['--headless', '--fixed-fps', '30', '--script', 'res://tests/test_fish_trace.gd']),
    # A fish's movement against the walls without a node (FishMover): the
    # server body slides bit for bit as the floating CharacterBody3D twin.
    ('fish-mover-tests', ['--headless', '--fixed-fps', '30', '--script', 'res://tests/test_fish_mover.gd']),
    # A fish's health, hits and drops (F6): classes by length, the fall's
    # bones and scale, the nine materials and their icons, blows, the aim and
    # flights finding a fish, its flight, defeat and credit; its sounds.
    ('fish-vitals-tests', ['--headless', '--fixed-fps', '30', '--script', 'res://tests/test_fish_vitals.gd']),
    ('fish-vitals-node-tests', ['--headless', '--fixed-fps', '30', '--script', 'res://tests/test_fish_vitals.gd', '--', '--fish-nodes']),
    # The fish stage (F7): the nearest lake with a deep part, its shore, every
    # form in groups within reach, no mob or wild fish, predators fed.
    ('fish-stage-tests', ['--headless', '--script', 'res://tests/test_fish_stage.gd']),
    ('fish-stage-node-tests', ['--headless', '--script', 'res://tests/test_fish_stage.gd', '--', '--fish-nodes']),
    # The simulation tiers (world actors' performance, 2026-10-26): near every
    # tick, the middle every third in even slots going as far, frozen beyond
    # and woken, the picture eased with no jump, the exemptions, groups in
    # step, full rate when the tiers are off or gone.
    ('sim-tier-tests', ['--headless', '--fixed-fps', '30', '--script', 'res://tests/test_sim_tiers.gd']),
    # The simulation tiers' data subjects (a FishBody's duck type, no node):
    # placed as a node is, slots shared, the beat, full rate, groups, leaving.
    ('sim-tier-data-tests', ['--headless', '--fixed-fps', '30', '--script', 'res://tests/test_sim_tiers_data.gd']),
    # The rescue hop's way (regression, Codex 2026-10-24): a low ceiling
    # flattens it, a wall between rules the place out.
    ('player-unstuck-arc-tests', ['--headless', '--script', 'res://tests/test_player_unstuck_arc.gd']),
    # The ledge pull-up by tiers and the glide (movement package II, locked
    # until A6): the mechanics without their clips; one tick per frame.
    ('player-pullup-glide-tests', ['--headless', '--fixed-fps', '60', '--script', 'res://tests/test_player_pullup_glide.gd']),
    # The glide's rift lightning (GlideLightning: the thread umbrella, the
    # wings the flight's) on a stand-in figure: shapes, the glide clips' hand
    # anchors, opening, holding, tearing and rest.
    ('glide-lightning-tests', ['--headless', '--script', 'res://tests/test_glide_lightning.gd']),
    # The rift wings' flight (movement package III, locked until its story
    # quest): opening, beats, height limit, sink, speed, cost, dive and fall,
    # what ends it, under ground, the tool's rest, the glide beside it.
    ('player-flight-tests', ['--headless', '--fixed-fps', '60', '--script', 'res://tests/test_player_flight.gd']),
    # The scripted moves the base drives (a ladder's climb and its release),
    # on a test world: what the trajectory test's stage cannot show.
    ('scripted-move-tests', ['--headless', '--script', 'res://tests/test_scripted_moves.gd']),
    # What a save holds, byte for byte: the same play of the authority
    # writes the golden save, and the golden save survives load and write.
    ('save-identity-tests', ['--headless', '--script', 'res://tests/test_save_identity.gd']),
    # The authority's player tick without an app: clock, day change, sprint,
    # effects, the respawn wait and when a save is due.
    ('authority-tick-tests', ['--headless', '--script', 'res://tests/test_authority_tick.gd']),
    # Status effects: stacks, elements, pair rules, records and the 8 -> 9 reader.
    ('status-effect-tests', ['--headless', '--script', 'res://tests/test_status_effects.gd']),
    ('spell-book-tests', ['--headless', '--script', 'res://tests/test_spell_book.gd']),
    # The spell resolver: focus-form shapes, modifiers, a cast's snapshot, spell numbers in texts.
    ('spell-resolver-tests', ['--headless', '--script', 'res://tests/test_spell_resolver.gd']),
    ('spell-bolt-tests', ['--headless', '--script', 'res://tests/test_spell_bolt.gd']),
    ('spell-cast-tests', ['--headless', '--fixed-fps', '30', '--script', 'res://tests/test_spell_cast.gd']),
    ('spell-sprites-tests', ['--headless', '--script', 'res://tests/test_spell_sprites.gd']),
    ('spell-fx-tests', ['--headless', '--script', 'res://tests/test_spell_fx.gd']),
    # The rift lightning: its look, its leader, beats built ahead, steady past the flash budget.
    ('spell-lightning-tests', ['--headless', '--script', 'res://tests/test_spell_lightning.gd']),
    # At most three bright flashes a second on screen, shared by every source.
    ('flash-limiter-tests', ['--headless', '--script', 'res://tests/test_flash_limiter.gd']),
    ('spell-aim-tests', ['--headless', '--script', 'res://tests/test_spell_aim.gd']),
    # Where an attack is aimed: the creature under the pointer, a wall's foot, a prop's ground; hit marks.
    ('combat-aim-tests', ['--headless', '--script', 'res://tests/test_combat_aim.gd']),
    # The bolt's launch kit: the charge at the hand, its light, puff, ground answer and after-glow.
    ('bolt-launch-tests', ['--headless', '--script', 'res://tests/test_bolt_launch.gd']),
    # PixelParticles' spell options: colour and size stepped on the beat, the ramp, the hops on the ground.
    ('pixel-particles-tests', ['--headless', '--script', 'res://tests/test_pixel_particles.gd']),
    # The figure's optical recoil: whole texels against the shot, home on the beat.
    ('player-recoil-tests', ['--headless', '--script', 'res://tests/test_player_recoil.gd']),
    # Strong hits hold the world a beat: alone the time scale, in co-op the effects' picture.
    ('hit-stop-tests', ['--headless', '--script', 'res://tests/test_hit_stop.gd']),
    # The player HUD on a stage of its own: parts, vials, portrait, status row, plaque.
    ('hud-vitals-tests', ['--headless', '--script', 'res://tests/test_hud_vitals.gd']),
    # The hint over something to use: the interact input's icon, per device, alone (no speech bubble).
    ('interact-prompt-tests', ['--headless', '--script', 'res://tests/test_interact_prompt.gd']),
    # Speech and emote bubbles (speech-bubbles.md): the art's manifest, the pop,
    # bob, loop and close on the beat, one bubble per head by priority, every
    # tool message fitting a bubble in both languages, fails closed without art.
    ('world-bubble-tests', ['--headless', '--script', 'res://tests/test_world_bubble.gd']),
    # Creature reactions: one shared Creature.react with cooldowns for every kind,
    # its bubble at the bar's head, every hook and state table naming known emotes.
    ('creature-react-tests', ['--headless', '--script', 'res://tests/test_creature_react.gd']),
    # The rift tool's words over the player: each tool message sent once to the
    # player's bubble; hints, discoveries and messages without a bubble in the HUD.
    ('bubble-routing-tests', ['--headless', '--script', 'res://tests/test_bubble_routing.gd']),
    # Player emotes: EmoteEvent round trip and checks, the repeat gap, the
    # session's send and apply, V tap and hold, the wheel's places and names.
    ('emote-wheel-tests', ['--headless', '--script', 'res://tests/test_emote_wheel.gd']),
    # The figures' syllable voices (voice-palette.md): the shipped palette and the
    # letter map, a line's schedule and melody, the speaker's timing, cut and bed,
    # the bubble typing and growing with it, silent repeats, the voice settings.
    ('voice-palette-tests', ['--headless', '--script', 'res://tests/test_voice_palette.gd']),
    # The creatures' health bars: who shows, the fade, the pale rest of a blow, the names.
    ('mob-bar-tests', ['--headless', '--script', 'res://tests/test_mob_bars.gd']),
    # Animals take a blow's damage but are never defeated: exhaustion, recovery, a spared companion.
    ('enduring-vitals-tests', ['--headless', '--script', 'res://tests/test_enduring_vitals.gd']),
    # The world's one wind (2026-10-23, A8.5 item 7 pulled forward): the
    # globals' start values, determinism from seed and minute, the weather's
    # strengths and easing, no shader with a gust uniform of its own.
    ('world-wind-tests', ['--headless', '--script', 'res://tests/test_world_wind.gd']),
]
check_duskroot_naming()
check_roadmap()
check_key_ramps()
check_typography()
check_hud_assets()
check_surface_textures()
check_menu_assets()
(root / 'artifacts').mkdir(exist_ok=True)
godot_counts = {}
for name, args in commands:
    command = [engine, '--path', str(root / 'game'), *args]
    print('RUN:', repr(command), flush=True)
    try:
        result = subprocess.run(command, capture_output=True, text=True, timeout=SUITE_SECONDS)
    except (OSError, subprocess.TimeoutExpired) as error:
        print(f'FAILED: {error}', file=sys.stderr)
        sys.exit(1)
    output = result.stdout + result.stderr
    (root / f'artifacts/{name}.log').write_text(output)
    print(output)
    if result.returncode or 'SCRIPT ERROR:' in output:
        sys.exit(1)
    unexpected = unexpected_errors(output)
    if unexpected:
        sys.exit(f'{name}: ' + '; '.join(unexpected))
    if name != 'import':
        summaries = re.findall(r'^[A-Z][A-Z _0-9-]*: (\d+) checks[,;] (\d+) failures\s*$', output, re.MULTILINE)
        if len(summaries) != 1 or int(summaries[0][1]) != 0:
            sys.exit(f'Missing, ambiguous or failing completion summary: {name}')
        godot_counts[name] = int(summaries[0][0])
print('GODOT CHECK TOTAL:', sum(godot_counts.values()), '(fresh named suites only; not graphics acceptance)')
print('Godot import and terrain checks passed.')
