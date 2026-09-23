"""Rebuild into a NEW version directory; never replace reviewed output."""
from pathlib import Path
import argparse,shutil,subprocess,sys
P=Path(__file__).resolve().parent
p=argparse.ArgumentParser(description=__doc__);p.add_argument('--output',type=Path,required=True,help='New directory inside animations/versions');args=p.parse_args();dest=args.output.expanduser().resolve();versions=(P.parent.parent if P.parent.parent.name=='versions' else P.parent/'versions').resolve()
if dest==versions or versions not in dest.parents:p.error('Output must be a new child of '+str(versions))
if dest.exists():p.error('Output already exists; choose a new version.')
import numpy  # Explicit dependency check before creating output.
ns=dest/'_source';ns.mkdir(parents=True)
for name in ['parts','baseline_parts','parts_before_quality_v2','parts_before_quality_v3','parts_before_quality_v4','parts_before_quality_v5','side_gait_parts','sleep_parts','godot_reference_lab']:
 shutil.copytree(P/name,ns/name,ignore=shutil.ignore_patterns('.godot','*.uid'))
for file in P.iterdir():
 if file.suffix in ['.py','.md'] or file.name in ['composition.json','composition_before_quality_v2.json','arm_reconstruction.json','lower_body_reconstruction.json','side_torso_reconstruction.json','protected_sources.json','side_heel_reconstruction.json','integration_authorized_changes.json','side_gait_measurements.json','composition_before_quality_v4.json','composition_before_quality_v5.json','far_limb_reconstruction.json','observed_scene_changes.json']:
  shutil.copy2(file,ns/file.name)
# Import source from the new directory, retaining the reviewed completed parts.
sys.path.insert(0,str(ns));import build_motion as b
b.build_actions(['jump','walk','sprint','sprint_jump','fight_left','fight_right']);b.build_sleep()
(ns/'inspection').mkdir(exist_ok=True)
for name in ['build_previews.py','verify_quality_v2.py','verify_far_limbs_and_jumps.py','verify_exports.py','review_arms.py','review_sources.py','compare_reference.py','package_metadata.py']:
 subprocess.run([sys.executable,str(ns/name)],check=True)
print('Created new version, pending visual acceptance:',dest)
