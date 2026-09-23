#!/usr/bin/env python3
"""Bounded eight-view breathing reconstruction from the audited historical pixel-mask rig."""
import argparse
import ast
import collections
import json
import math
from pathlib import Path
import sys

from production import digest, write_json, inside

HISTORICAL_SHA256 = 'c105f0d70df32aa04f01f3b6dc89be7aa4658094985f4c74e0fd74168a7b9bd3'
FUNCTIONS = {'sha', 'translate', 'compose', 'pixels', 'components', 'reference_parts',
             'load_sources', 'torso_warp', 'enclosed_transparency', 'render_frame'}
CONSTANTS = {'UPPER', 'PELVIS', 'CENTER', 'MOTION', 'FRAME_MS', 'REFNAME'}


def historical_namespace(script, references, directions, parts, work, master):
    """No module import, build(), __main__, hardcoded paths or unrelated code runs."""
    from PIL import Image, ImageDraw
    tree = ast.parse(script.read_text())
    selected = []
    for node in tree.body:
        if isinstance(node, ast.FunctionDef) and node.name in FUNCTIONS:
            if node.name == 'load_sources':
                # This first statement reads the unrelated Desktop master manifest.
                if not isinstance(node.body[0], ast.Assign) or node.body[0].targets[0].id != 'master':
                    raise ValueError('Historical source shape changed')
                node.body = node.body[1:]
            selected.append(node)
        elif isinstance(node, ast.Assign) and len(node.targets) == 1 and isinstance(node.targets[0], ast.Name) and node.targets[0].id in CONSTANTS:
            selected.append(node)
    namespace = {'Path': Path, 'Image': Image, 'ImageDraw': ImageDraw, 'math': math,
                 'hashlib': __import__('hashlib'), 'collections': collections, 'json': json,
                 'REFS': references, 'DIRECTIONS': directions, 'PARTS': parts, 'WORK': work, 'master': master}
    exec(compile(ast.Module(body=selected, type_ignores=[]), str(script), 'exec'), namespace)
    return namespace


def generate(script, references, output, directions, comparison=None, parts_root=None, south_parts_root=None, idle_manifest=None):
    try:
        from PIL import Image
    except ImportError as error:
        raise ValueError('Select a Python interpreter with Pillow.') from error
    from qa import new_target
    if not directions or len(directions) != len(set(directions)) or any(d not in ('north', 'east', 'west', 'south', 'southwest', 'southeast', 'northwest', 'northeast') for d in directions):
        raise ValueError('Provide distinct existing eight-view direction names.')
    script, references = script.expanduser().absolute(), references.expanduser().absolute()
    if any(p.is_symlink() for p in (script, *script.parents, references, *references.parents)):
        raise ValueError('Source symlinks are unsupported.')
    script, references = script.resolve(strict=True), references.resolve(strict=True)
    if digest(script) != HISTORICAL_SHA256:
        raise ValueError('Historical script differs from the audited revision; review adapter before executing.')
    refnames = {d: d.replace('west','-west').replace('east','-east').lstrip('-') + '.png' for d in directions}
    inputs = {refnames[d]: inside(references, refnames[d]) for d in directions}
    supplements = {}; master = {'directions': {}}; alignment = {}
    if any(d in ('southwest','southeast','northwest','northeast') for d in directions):
        if parts_root is None: raise ValueError('Diagonal production requires --parts-root with original rigging manifest and parts.')
        parts_root = parts_root.expanduser().absolute()
        manifest_file = inside(parts_root,'manifest.json'); original_master = json.loads(manifest_file.read_text())
        supplements['parts/original-manifest.json'] = manifest_file
        for d in directions:
            if d not in ('southwest','southeast','northwest','northeast'): continue
            rec = original_master['directions'][d]; master['directions'][d] = rec
            for part in rec['parts']:
                file = inside(parts_root,part['file'])
                if digest(file) != part['output_sha256']: raise ValueError(f'Original diagonal part hash changed: {d}')
                supplements['parts/'+part['file']] = file
    if 'south' in directions:
        if south_parts_root is None or idle_manifest is None: raise ValueError('South requires --south-parts-root and --idle-manifest containing historical placement/source hashes.')
        south_parts_root = south_parts_root.expanduser().absolute()
        idle_manifest = idle_manifest.expanduser().absolute()
        record = json.loads(inside(idle_manifest.parent,idle_manifest.name).read_text())['directions']['south']
        supplements['work/original-idle-manifest.json'] = idle_manifest
        for item in record['sources']:
            name = next((n for n in ('head','torso','arms/right','arms/left','legs/right','legs/left') if item['file'].endswith('/body_parts/'+n+'/south.png')),None)
            if name is None or name in alignment: raise ValueError('Invalid South source mapping')
            file = inside(south_parts_root,name+'/south.png')
            if digest(file) != item['sha256']: raise ValueError(f'South part hash changed: {name}')
            supplements['south_parts/'+name+'/south.png'] = file
            alignment[name] = {'offset':item['placement_top_left_character_px'],'exact':item['aligned_exact_source_pixels'],'opaque':item['source_opaque_pixels']}
        if len(alignment)!=6: raise ValueError('South requires all six historical parts')
    supplemental_hashes = {n:digest(p) for n,p in supplements.items()}
    hashes = {name: digest(p) for name, p in inputs.items()}
    for path in inputs.values():
        with Image.open(path) as reference:
            bbox = reference.getbbox()
            if reference.format != 'PNG' or reference.mode != 'RGBA' or reference.size != (256,256) or bbox is None or not (0 < bbox[0] < bbox[2] < 256 and 0 < bbox[1] < bbox[3] < 256):
                raise ValueError('Reference must be native RGBA PNG, 256x256, nonempty with canvas margin.')
    target = output.expanduser().absolute().resolve()
    if target == references or references in target.parents or target in references.parents or target == script.parent or script.parent in target.parents:
        raise ValueError('Output must be separate from the source directories.')
    for extra_root in (parts_root, south_parts_root, idle_manifest.parent if idle_manifest is not None else None):
        if extra_root is not None:
            protected = extra_root.expanduser().resolve()
            if target == protected or protected in target.parents or target in protected.parents:
                raise ValueError('Output overlaps supplemental source root.')
    target = new_target(output)
    snapshot = target / '_source'; snapshot.mkdir(); (snapshot / 'references').mkdir()
    (snapshot / 'build_breathing.historical.py').write_bytes(script.read_bytes())
    for name, path in inputs.items():
        (snapshot / 'references' / name).write_bytes(path.read_bytes())
    if hashes != {n:digest(snapshot/'references'/n) for n in hashes} or digest(snapshot/'build_breathing.historical.py') != HISTORICAL_SHA256:
        raise ValueError('Source changed during snapshot.')
    for name,path in supplements.items():
        copied = snapshot/name; copied.parent.mkdir(parents=True,exist_ok=True); copied.write_bytes(path.read_bytes())
        if digest(copied)!=supplemental_hashes[name]: raise ValueError('Supplement changed during snapshot')
    if alignment:
        for name,record in alignment.items(): record['source']=str((snapshot/'south_parts'/name/'south.png').resolve())
        write_json(snapshot/'work/south_alignment.json',alignment)
    ns = historical_namespace(snapshot/'build_breathing.historical.py', snapshot/'references', directions, snapshot/'parts', snapshot/'work', master)
    data = ns['load_sources']()
    manifests, checks = {}, []
    for direction, record in data.items():
        clip = target/'breathing_idle'/direction; (clip/'frames').mkdir(parents=True); (clip/'layers').mkdir()
        baseline = ns['compose'](record['layers'], record['order'])
        baseline.save(clip/'baseline.png')
        frames = []; poses = []; palette = {c for _, c in record['reference'].getcolors(1000000) if c[3]}
        for i in range(8):
            frame, layers = ns['render_frame'](direction, record, i)
            if frame.crop((0,172,256,256)).tobytes() != baseline.crop((0,172,256,256)).tobytes():
                raise ValueError('Historical fixed-support contract failed')
            if {c for _, c in frame.getcolors(1000000) if c[3]} - palette:
                raise ValueError('Historical reference palette contract failed')
            if frame.mode != 'RGBA' or frame.size != (256,256) or len(ns['components'](ns['pixels'](frame))) != 1:
                raise ValueError('Historical format or connected-body contract failed')
            path = clip/'frames'/f'frame_{i:02}.png'; frame.save(path)
            directory = clip/'layers'/f'frame_{i:02}'; directory.mkdir()
            for name, layer in layers.items(): layer.save(directory/f'{name}.png')
            frames.append(Image.open(path).copy())
            poses.append({'motion': ns['MOTION'][i], 'parts_directory': f'layers/frame_{i:02}', 'layer_order':record['order']})
            result = {'direction':direction, 'frame':i, 'sha256':digest(path), 'fixed_support':'PASS'}
            if comparison is not None:
                old = inside(comparison.expanduser().resolve(strict=True),f'{direction}/frames/frame_{i:02}.png')
                result.update(comparison_file=str(old), comparison_sha256=digest(old),
                              png_hash_equal=digest(old)==digest(path),
                              decoded_rgba_equal=Image.open(old).convert('RGBA').tobytes()==frame.tobytes())
            checks.append(result)
        sheet=Image.new('RGBA',(2048,256))
        for i,frame in enumerate(frames):sheet.paste(frame,(i*256,0))
        sheet.save(clip/f'breathing_idle_{direction}_8f.png')
        sheet.resize((4096,512),Image.Resampling.NEAREST).save(clip/'contact_nn2.png')
        frames[0].save(clip/'preview.apng',format='PNG',save_all=True,append_images=frames[1:],duration=[300]*8,loop=0,disposal=0,blend=0)
        write_json(clip/'poses.json',poses)
        write_json(clip/'composition.json',{'layer_order':record['order'], 'normalization_px':record['normalization_px'], 'sources':record['sources'], 'baseline_corrections':record['baseline_corrections']})
        manifests[direction]={'frames':[f'breathing_idle/{direction}/frames/frame_{i:02}.png' for i in range(8)],'sheet':f'breathing_idle/{direction}/breathing_idle_{direction}_8f.png'}
    if supplemental_hashes != {n:digest(p) for n,p in supplements.items()} or supplemental_hashes != {n:digest(snapshot/n) for n in supplements}:
        raise ValueError('Supplemental originals or snapshot changed during production.')
    if hashes != {n:digest(p) for n,p in inputs.items()} or digest(script) != HISTORICAL_SHA256:
        raise ValueError('Original inputs changed during production.')
    if hashes != {n:digest(snapshot/'references'/n) for n in hashes} or digest(snapshot/'build_breathing.historical.py') != HISTORICAL_SHA256:
        raise ValueError('Frozen inputs changed during production.')
    if any(digest(Path(r['comparison_file'])) != r['comparison_sha256'] for r in checks if 'comparison_file' in r):
        raise ValueError('Comparison changed during production.')
    write_json(target/'snapshot.json',{'historical_script':str(script),'historical_sha256':HISTORICAL_SHA256,'reference_root':str(references),'reference_hashes':hashes,'supplemental_hashes':supplemental_hashes,'unchanged':True,'extraction':'Whitelisted AST functions/constants; only master-manifest read removed from load_sources; Explicit requested directions; South placements reconstructed from hashed historical manifest, diagonal parts verified against master hashes.'})
    write_json(target/'comparison.json',{'quality_status':'REVIEW','frames':checks,'comparison_is_new_approval':False})
    write_json(target/'manifest.json',{'schema_version':1,'character':'duskroot_default','animation':'breathing_idle','expected_directions':directions,'directions':manifests,'frame_size':[256,256],'frame_count':8,'durations_ms':[300]*8,'loop':True,'pivot':[128,192],'quality_status':'REVIEW','world_motion_baked':False,'integration_authorized':False,'extra_files':[str(p.relative_to(target)) for p in sorted(target.rglob('*')) if p.is_file() and p.name!='.gdignore']})
    write_json(target/'checksums.json',{str(p.relative_to(target)):digest(p) for p in sorted(target.rglob('*')) if p.is_file()})
    return {'output':str(target),'status':'REVIEW','frames':len(checks),'png_hash_matches':sum(r.get('png_hash_equal',False) for r in checks),'decoded_matches':sum(r.get('decoded_rgba_equal',False) for r in checks)}


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--historical-script',type=Path,required=True);p.add_argument('--references',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True);p.add_argument('--direction',action='append',required=True,dest='directions')
    p.add_argument('--compare',type=Path,help='Existing breathing_idle export root; read-only per-frame comparison')
    p.add_argument('--parts-root',type=Path);p.add_argument('--south-parts-root',type=Path);p.add_argument('--idle-manifest',type=Path)
    a=p.parse_args()
    try:result=generate(a.historical_script,a.references,a.output,a.directions,a.compare,a.parts_root,a.south_parts_root,a.idle_manifest)
    except (OSError,ValueError,TypeError,KeyError,AssertionError) as error:p.exit(2,f'Breathing production blocked: {error}\n')
    print(json.dumps(result))


if __name__=='__main__':main()
