#!/usr/bin/env python3
"""Import an explicitly authorized, visually reviewed Desktop motion version."""
from pathlib import Path
import argparse, hashlib, json, shutil, re

ROOT = Path(__file__).resolve().parents[1]

def sha(path): return hashlib.sha256(path.read_bytes()).hexdigest()
def write(path, data): path.write_text(json.dumps(data, ensure_ascii=False, indent=2)+'\n')

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--export',type=Path,required=True)
    parser.add_argument('--backup',type=Path,required=True)
    parser.add_argument('--activate-reviewed',action='store_true',required=True)
    args=parser.parse_args(); source=args.export.resolve(); backup=args.backup.resolve()
    version=source.name
    if not re.fullmatch(r'quality_v[0-9]+',version): raise SystemExit('Export must be a named quality_vN version')
    review=json.loads((source/'_source/quality_review.json').read_text())
    if review.get('version')!=version: raise SystemExit('Review belongs to another version')
    if review['status']!='visual_review_passed': raise SystemExit('Visual review has not passed')
    for rel,digest in review['frame_hashes'].items():
        if sha(source/rel)!=digest: raise SystemExit('Reviewed frame changed: '+rel)
    saved=json.loads((backup/'manifest.json').read_text())
    regpath=ROOT/'game/assets/registry/assets.json'
    if saved['project']!=str(ROOT) or sha(regpath)!=saved['files']['game/assets/registry/assets.json']:
        raise SystemExit('Registry no longer matches the pre-integration backup')
    registry=json.loads(regpath.read_text()); old=registry['assets']['characters:duskroot_default']
    runtime=ROOT/'game/assets/runtime/characters/duskroot_default'/version
    authoring=ROOT/'game/assets/source/duskroot_default'/version
    if runtime.exists() or authoring.exists(): raise SystemExit('Version already exists; never overwrite runtime assets')
    runtime.mkdir(parents=True);authoring.mkdir(parents=True);(authoring/'.gdignore').write_text('')
    clips={};records={};dirs=old['directions']
    mapping={'idle':'breathing_idle','walk':'walk','run':'sprint','jump':'jump','sprint_jump':'sprint_jump','sleep':'sleep','punch_left':'fight/left','punch_right':'fight/right'}
    base=source.parents[1]
    for state,rel in mapping.items():
        src=base/rel if state=='idle' else source/rel
        m=json.loads((src/'manifest.json').read_text())
        durations=[300]*8 if state=='idle' else m['frame_durations_ms']
        for direction in dirs:
            dest=runtime/'animations'/state/direction;dest.mkdir(parents=True)
            paths=[]
            for i in range(8):
                original=src/direction.replace('-','')/'frames'/f'frame_{i:02}.png'
                target=dest/f'frame_{i:02}.png';shutil.copy2(original,target)
                assert sha(original)==sha(target)
                path='res://'+str(target.relative_to(ROOT/'game'));paths.append(path)
                records[path]={'source':str(original),'sha256':sha(target)}
            clips[state+'_'+direction]={'fps':10,'loop':state in ['idle','walk','run','sleep'],'frames':paths,'frame_durations_ms':durations}
    # Existing authored sitting remains unchanged; copied without import/UID files.
    for direction in dirs:
        original=ROOT/'game'/old['clips']['sit_'+direction]['frames'][0].removeprefix('res://')
        target=runtime/'animations/sit'/direction/'frame_00.png';target.parent.mkdir(parents=True);shutil.copy2(original,target)
        path='res://'+str(target.relative_to(ROOT/'game'));clips['sit_'+direction]={'fps':1,'loop':True,'frames':[path]};records[path]={'source':str(original),'sha256':sha(target)}
    s=source/'_source'
    for name in ['parts','parts_before_quality_v2','parts_before_quality_v3','parts_before_quality_v4','parts_before_quality_v5','side_gait_parts','baseline_parts','poses','sleep_parts']:
        if (s/name).exists():shutil.copytree(s/name,authoring/name)
    for p in s.iterdir():
        if p.is_file() and p.suffix in ['.json','.py','.md']:shutil.copy2(p,authoring/p.name)
    idle_source=base/'breathing_idle/_source'
    if idle_source.exists():shutil.copytree(idle_source,authoring/'breathing_idle',ignore=shutil.ignore_patterns('__pycache__','.godot','*.uid','*.import'))
    updated=dict(old);updated.update({'status':'approved','clips':clips,'animations':{name:{'fps':v['fps'],'loop':v['loop'],'frameCount':len(v['frames']),'frame_durations_ms':v.get('frame_durations_ms',[])} for name,v in clips.items()},'sequenceRoot':str(runtime.relative_to(ROOT/'game'))+'/animations','sheet':clips['idle_south']['frames'][0],'locomotion':old.get('locomotion',{'walkSpeed':1.9,'runSpeed':3.9,'walkAnimationRate':1.0,'walkCycleMetres':0.75,'runCycleMetres':1.15}),'motion_revision':version,'provenance':{'provider':'local authored composition','previous':old['provenance'],'desktop_export':str(source),'backup':str(backup),'activation_authorization':'Explicit user request: FINALER QUALITÄTSFIX + SPIELINTEGRATION + KAMPFSYSTEM-GRUNDLAGE','visual_review':'res://'+str((authoring/'quality_review.json').relative_to(ROOT/'game'))}})
    updated.pop('motion_review_pending',None)
    write(runtime/'provenance.json',{'frames':records,'directions':dirs,'source_parts':'res://'+str(authoring.relative_to(ROOT/'game')),'backup':str(backup)})
    saved['new_paths'] += [str(runtime.relative_to(ROOT)),str(authoring.relative_to(ROOT))];write(backup/'manifest.json',saved)
    registry['assets']['characters:duskroot_default']=updated
    write(regpath,registry)
    print('Activated',len(clips),'clips /',len(records),'PNG frames at',runtime)
if __name__=='__main__':main()
