"""Verify measured native near/far contours, limb ownership and calf/sole joins."""
from pathlib import Path
from PIL import Image,ImageDraw
import json,hashlib,numpy as np
from audit import components,internal_holes
S=Path(__file__).resolve().parent;A=S.parent;R=json.loads((S/'composition.json').read_text());M=json.loads((S/'side_gait_measurements.json').read_text());report={'checks':0,'parts':{},'frames':{},'changed_frames':{}}
def check(v,message):
 report['checks']+=1
 if not v:raise AssertionError(message)
for d,m in M.items():
 ref=np.array(Image.open(S/'side_gait_parts'/d/'reference_aligned.png'));report['parts'][d]={}
 for n,p in m['parts'].items():
  part=Image.open(S/R[d]['parts'][n]);arr=np.array(part);top=p['foot_rigid_top_y'];mask=arr[:,:,3]>0
  foot=part.crop((0,top,256,256));b=foot.getbbox();ys,xs=np.where(mask)
  check(len(components(part))==1 and not internal_holes(part),d+n+' source disconnected')
  check(top>p['bones'][1][1],d+n+' sole starts above knee')
  if n==m['near']:
   visible=mask.copy();visible[:top]=False
   check(np.all(arr[visible]==ref[visible]),d+' near sole differs from own original reference')
   check(b[2]-b[0]==26,d+' near foot scaled or incomplete')
  report['parts'][d][n]={'anatomical_location':'near' if n==m['near'] else 'far','bbox_xyxy_exclusive':list(part.getbbox()),'sole_bbox_xyxy_exclusive':[b[0],b[1]+top,b[2],b[3]+top],'sole_width_px':b[2]-b[0],'sole_height_px':b[3]-b[1],'opaque_pixels':int(mask.sum()),'foot_rigid_top_y':top,'reference_match_sole_pixels':int(np.sum(mask[top:]&np.all(arr[top:]==ref[top:],axis=2)))}
for act in ['walk','sprint','jump','sprint_jump','fight_left','fight_right']:
 poses=json.loads((S/(act+'_poses.json')).read_text());root=A/('fight/'+act.split('_')[1] if act.startswith('fight_') else act);rows={};changed=[]
 for d,m in M.items():
  rows[d]=[]
  for i,pose in enumerate(poses[d]):
   row={'frame':i,'legs':{}}
   for n,p in m['parts'].items():
    im=Image.open(S/pose['parts_directory']/(n+'.png'));arr=np.array(im);mask=arr[:,:,3]>0;ys,xs=np.where(mask)
    check(len(components(im))==1,act+d+str(i)+n+' disconnected calf/sole')
    check(not internal_holes(im),act+d+str(i)+n+' hole')
    check(all(np.any(mask[y]) for y in range(int(ys.min()),int(ys.max())+1)),act+d+str(i)+n+' missing scanline')
    repair=pose.get('leg_pixel_repairs',{}).get(n)
    if repair:
     top=repair['foot_top_y'];dx,dy=repair['foot_translation_px'];source=Image.open(S/R[d]['parts'][n]);sole=np.array(source);sole[:top]=0;expected=Image.new('RGBA',(256,256));expected.alpha_composite(Image.fromarray(sole),(dx,dy));e=np.array(expected);em=e[:,:,3]>0
     check(np.all(arr[em]==e[em]),act+d+str(i)+n+' foot texels changed')
     join=top+dy;above=mask[join-1];below=mask[join]
     check(np.any(above&below),act+d+str(i)+n+' sole seam has no vertical overlap')
    row['legs'][n]={'bbox_xyxy_exclusive':list(im.getbbox()),'components':1,'holes':0,'opaque_pixels':int(mask.sum()),'rigid_foot':repair}
   rows[d].append(row)
 for d in R:
  for i in range(8):
   p=root/d/'frames'/f'frame_{i:02}.png';old=A.parent/'quality_v3'/p.relative_to(A)
   if p.read_bytes()!=old.read_bytes():changed.append(f'{d}/{i:02}')
 check(all(s.split('/')[0] in ['east','west'] for s in changed),act+' unrelated direction changed')
 report['frames'][act]=rows;report['changed_frames'][act]=changed
(S/'side_gait_pixel_validation.json').write_text(json.dumps(report,indent=2)+'\n')
print('SIDE GAIT PIXEL REVIEW:',report['checks'],'checks passed;',sum(map(len,report['changed_frames'].values())),'changed frames; other six directions byte-identical')
