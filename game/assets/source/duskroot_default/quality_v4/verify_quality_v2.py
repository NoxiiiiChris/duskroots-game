from pathlib import Path
from PIL import Image
import json,hashlib
from audit import components,internal_holes
S=Path(__file__).resolve().parent;A=S.parent;R=json.loads((S/'composition.json').read_text());report={}
for d,r in R.items():
 for n,path in r['parts'].items():
  im=Image.open(S/path);assert len(components(im))==1,(d,n,'source fragments');assert not internal_holes(im),(d,n,'source holes')
 assert Image.open(S/r['parts']['head']).tobytes()==Image.open(S/'parts_before_quality_v2'/d/'head.png').tobytes(),(d,'head source changed')
for action in ['jump','walk','sprint','sprint_jump','fight_left','fight_right']:
 rows=json.loads((S/f'{action}_poses.json').read_text());report[action]={}
 for d,poses in rows.items():
  r=R[d];source_head=Image.open(S/r['parts']['head']).convert('RGBA');report[action][d]=[]
  for i,p in enumerate(poses):
   pf=S/p['parts_directory'];head=Image.open(pf/'head.png').convert('RGBA');expected=Image.new('RGBA',(256,256));expected.alpha_composite(source_head,tuple(p['head_translation']));assert expected.tobytes()==head.tobytes(),(action,d,i,'head identity')
   checks={}
   for n in ['leg_left','leg_right']:
    im=Image.open(pf/f'{n}.png').convert('RGBA');assert len(components(im))==1,(action,d,i,n,'leg fragments');assert not internal_holes(im),(action,d,i,n,'leg holes')
    if 'leg_pixel_repairs' in p:
     info=p['leg_pixel_repairs'][n];dx,dy=info['foot_translation_px'];source=Image.open(S/r['parts'][n]).convert('RGBA');top=info['foot_top_y'];mask_points=[(x,y) for y in range(top,256) for x in range(256) if source.getpixel((x,y))[3]]
     assert all(im.getpixel((x+dx,y+dy))==source.getpixel((x,y)) for x,y in mask_points),(action,d,i,n,'foot texture altered')
     checks[n]={'intact_foot_pixels':len(mask_points),'foot_translation_px':[dx,dy]}
   report[action][d].append({'frame':i,'head_translation':p['head_translation'],'feet':checks})
  if action=='jump':
   assert poses[3]['head_translation'][1]<0 and poses[6]['head_translation'][1]>=2 and poses[7]['head_translation']==[0,0]
  if d=='north' and action.startswith('fight_'):
   arm='arm_'+action.split('_')[1]
   for i in [3,4]:
    a,b,c=poses[i]['targets'][arm];assert c[1]<b[1]<a[1],(action,'North strike path')
    assert poses[i]['layer_order'].index(arm)<poses[i]['layer_order'].index('torso')<poses[i]['layer_order'].index('head')
base=A.parents[1]
unchanged=0
for d in R:
 for i in range(8):
  rel=Path('sleep')/d/'frames'/f'frame_{i:02}.png';assert (A/rel).read_bytes()==(base/rel).read_bytes();unchanged+=1
(S/'quality_v2_validation.json').write_text(json.dumps({'checks':report,'sleep_frames_unchanged':unchanged,'North_strike_direction':'toward screen North and behind torso/head','head_source_identity_preserved':True},indent=2)+'\n')
print('Quality v2: all source parts connected; all feet intact; North strike directed away; head identity/motion valid; 64 Sleep frames unchanged.')
