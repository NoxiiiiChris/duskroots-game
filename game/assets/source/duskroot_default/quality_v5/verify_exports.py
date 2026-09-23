from pathlib import Path
from PIL import Image
import json,hashlib
from audit import components,internal_holes
A=Path(__file__).resolve().parent.parent
D=['south','southwest','west','northwest','north','northeast','east','southeast']
ACT=['jump','walk','sprint','sprint_jump','sleep','fight_left','fight_right']
all_checks={}
for action in ACT:
 root=A/('fight/'+action.split('_')[1] if action.startswith('fight_') else action);m=json.loads((root/'manifest.json').read_text());duration=m['frame_durations_ms'];report={};pose=json.loads((A/'_source'/f'{action}_poses.json').read_text())
 for d in D:
  files=sorted((root/d/'frames').glob('*.png'));assert len(files)==8
  frames=[Image.open(f).convert('RGBA') for f in files];sheet=Image.open(root/d/f'{action}_{d}_8f.png').convert('RGBA');assert sheet.size==(2048,256)
  # The source parts already carry the direction's original palette.
  ref=Image.open(Path('/Users/christiandreger/Desktop/Websites - Projekte/Farming/game/art/references/character/Idle/rotations')/f'{dict(zip(D,["south","south-west","west","north-west","north","north-east","east","south-east"]))[d]}.png').convert('RGBA');pal={c for _,c in ref.getcolors(100000) if c[3]}
  rows=[]
  for i,im in enumerate(frames):
   assert im.size==(256,256);assert {v for _,v in im.getchannel('A').getcolors()}=={0,255};assert {c for _,c in im.getcolors(100000) if c[3]}<=pal
   assert im.tobytes()==sheet.crop((i*256,0,(i+1)*256,256)).tobytes();bb=im.getbbox();assert bb[0]>0 and bb[1]>0 and bb[2]<256 and bb[3]<256
   groups=components(im);assert len(groups)==1,(action,d,i,[len(g) for g in groups])
   info=pose[d]['poses'][i] if action=='sleep' else pose[d][i];pf=A/'_source'/info['parts_directory'];order=info['layer_order'];composite=Image.new('RGBA',(256,256))
   for n in order:composite.alpha_composite(Image.open(pf/f'{n}.png').convert('RGBA'))
   assert composite.tobytes()==im.tobytes(),(action,d,i,'parts composition')
   if action!='sleep':
    head=Image.open(pf/'head.png').convert('RGBA');assert all(im.getpixel((x,y))==head.getpixel((x,y)) for y in range(256) for x in range(256) if head.getpixel((x,y))[3])
    for arm in ['arm_left','arm_right']:
     part=Image.open(pf/f'{arm}.png').convert('RGBA');assert len(components(part))==1,(action,d,i,arm,'disconnected part');assert not internal_holes(part),(action,d,i,arm,'arm pinhole')
   else:
    fixed=Image.open(pf/'resting_head_arms_legs.png').convert('RGBA');assert all(im.getpixel((x,y))==fixed.getpixel((x,y)) for y in range(256) for x in range(256) if fixed.getpixel((x,y))[3])
   rows.append({'frame':i,'sha256':hashlib.sha256(files[i].read_bytes()).hexdigest(),'bbox':bb,'connected_components':1,'palette_valid':True,'hard_alpha':True,'separated_parts_recompose_exactly':True,'head_or_resting_surfaces_preserved':True})
  unique=len({f.tobytes() for f in frames});assert unique>=5,(action,d,'unique',unique)
  for ext in ['apng','gif']:
   im=Image.open(root/'_preview'/f'{d}.{ext}');assert im.n_frames==8,(action,d,ext,im.n_frames)
   for i in range(8):
    im.seek(i);assert im.info['duration']==duration[i]
    if ext=='apng':assert im.convert('RGBA').tobytes()==frames[i].tobytes()
  report[d]={'frames':rows,'unique_poses':unique,'transition_changed_pixels':[sum(a!=b for a,b in zip(frames[i].getdata(),frames[(i+1)%8].getdata())) for i in range(8)]}
  if action=='jump':
   idle=Image.open(Path('/Users/christiandreger/Desktop/Duskroot_Rigging_Final/animations/breathing_idle')/d/'frames/frame_00.png').convert('RGBA');changed=sum(a!=b for a,b in zip(frames[7].getdata(),idle.getdata()));report[d]['idle_handoff_repaired_contour_pixels']=changed
   for part in ['head','torso','leg_left','leg_right']:
    assert Image.open(A/'_source/poses/jump'/d/'frame_07'/f'{part}.png').tobytes()==Image.open(A/'_source/parts'/d/f'{part}.png').tobytes()
  if action=='sprint_jump':assert frames[7].tobytes()==Image.open(A/'sprint'/d/'frames/frame_00.png').convert('RGBA').tobytes(),(d,'sprint transition')
 if action.startswith('fight_'):
  for d in D:
   other=A/'fight'/('right' if action=='fight_left' else 'left')/d/'frames/frame_00.png'
   assert Image.open(root/d/'frames/frame_00.png').tobytes()==Image.open(other).tobytes()
   assert Image.open(root/d/'frames/frame_07.png').tobytes()==Image.open(other).tobytes()
 all_checks[action]=report
 print(action,'64 frames: alpha, palette, parts, head, sheet, timing and transitions passed',flush=True)
(A/'_source/final_validation.json').write_text(json.dumps(all_checks,indent=2)+'\n')
protected=json.loads((A/'_source/protected_sources.json').read_text())
authorized=json.loads((A/'_source/integration_authorized_changes.json').read_text()) if (A/'_source/integration_authorized_changes.json').exists() else {}
observed=json.loads((A/'_source/observed_scene_changes.json').read_text()) if (A/'_source/observed_scene_changes.json').exists() else {}
for p,h in protected.items():
 if p in observed:
  assert hashlib.sha256(Path(p).read_bytes()).hexdigest()==observed[p]['observed_sha256'],p+' changed since observation'
  assert hashlib.sha256(Path(observed[p]['backup_file']).read_bytes()).hexdigest()==h,p+' original backup mismatch'
  print('Observed scene change retained:',p,observed[p]['difference'])
  continue
 source=Path(authorized[p]['backup_file']) if p in authorized else Path(p)
 assert hashlib.sha256(source.read_bytes()).hexdigest()==h,p
print('Protected original art unchanged:',len(protected)-len(authorized)-len(observed),'authorized game changes with verified backup:',len(authorized))
