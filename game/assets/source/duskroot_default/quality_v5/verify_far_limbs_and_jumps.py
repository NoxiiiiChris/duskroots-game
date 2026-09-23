"""Measure complete versus occluded limbs, and prove rigid torso/joint parenting."""
from pathlib import Path
from PIL import Image
import numpy as np,json,hashlib
from audit import components,internal_holes
S=Path(__file__).resolve().parent;A=S.parent;R=json.loads((S/'composition.json').read_text());out={'checks':0,'source_comparison':{},'frame_comparison':{},'rigid_jump_torsos':{}}
def check(ok,msg):
 out['checks']+=1
 if not ok:raise AssertionError(msg)
def metrics(im,bones=None):
 a=np.array(im);mask=a[:,:,3]>0;v=a[:,:,:3].max(axis=2);mat=mask&(v<150);detail=mat&(v>=25)
 bb=im.getbbox();cols=np.array([mask[y].sum() for y in range(bb[1]+3,bb[3]-3)])
 boundary=mask.copy();inside=mask.copy();inside[1:-1,1:-1]=mask[1:-1,1:-1]&mask[:-2,1:-1]&mask[2:,1:-1]&mask[1:-1,:-2]&mask[1:-1,2:];boundary&=~inside
 widths=[];runs=[]
 if bones:
  for start,end in zip(bones,bones[1:]):
   p,q=np.array(start,float),np.array(end,float);unit=q-p;unit/=np.linalg.norm(unit);normal=np.array([-unit[1],unit[0]])
   for f in [.25,.5,.75]:
    center=p*(1-f)+q*f;coords=np.rint(center+np.arange(-36,37)[:,None]*normal).astype(int);hits=np.array([mask[y,x] if 0<=x<256 and 0<=y<256 else False for x,y in coords]);ids=np.where(hits)[0]
    if len(ids):
     widths.append(float(ids[-1]-ids[0]+1))
     for seq in [range(ids[0],ids[-1]+1),range(ids[-1],ids[0]-1,-1)]:
      n=0
      for k in seq:
       x,y=coords[k]
       if v[y,x]>12:break
       n+=1
      if 0<n<12:runs.append(n)
 return {'bbox_xyxy_exclusive':list(bb),'opaque_pixels':int(mask.sum()),'material_colors':len(set(map(tuple,a[mat]))),'material_pixels':int(mat.sum()),'shading_detail_pixels':int(detail.sum()),'emissive_pixels':int((mask&(v>=150)).sum()),'median_horizontal_scanline_width':float(np.median(cols)),'bone_cross_section_widths_px':widths,'median_bone_width_px':float(np.median(widths)) if widths else None,'dark_boundary_fraction':round(float((boundary&(v<=12)).sum()/max(1,boundary.sum())),4),'median_outline_run_px':float(np.median(runs)) if runs else None}
for d in ['east','west']:
 near='right' if d=='east' else 'left';far='left' if d=='east' else 'right';out['source_comparison'][d]={}
 for kind in ['arm','leg']:
  names=[kind+'_'+near,kind+'_'+far];ims=[Image.open(S/R[d]['parts'][n]).convert('RGBA') for n in names];m=[metrics(im,R[d]['bones'][n]) for im,n in zip(ims,names)];ratio=m[1]['median_bone_width_px']/m[0]['median_bone_width_px']
  check(.85<=ratio<=1.2,d+kind+' full part thickness mismatch '+str(ratio));check(m[1]['material_colors']>=.8*m[0]['material_colors'],d+kind+' insufficient material shades');check(m[1]['shading_detail_pixels']>=.8*m[0]['shading_detail_pixels'],d+kind+' sparse material detail');check(all(len(components(im))==1 and not internal_holes(im) for im in ims),d+kind+' bad source shape')
  out['source_comparison'][d][kind]={'near':m[0],'far':m[1],'far_near_bone_width_ratio':ratio,'anatomical_near':near,'anatomical_far':far}
for action in ['walk','sprint','jump','sprint_jump','fight_left','fight_right']:
 rows=json.loads((S/(action+'_poses.json')).read_text());out['frame_comparison'][action]={}
 for d in ['east','west']:
  out['frame_comparison'][action][d]=[]
  for i,p in enumerate(rows[d]):
   row={};masks={n:np.array(Image.open(S/p['parts_directory']/(n+'.png')))[:,:,3]>0 for n in p['layer_order']}
   for n in ['arm_left','arm_right','leg_left','leg_right']:
    im=Image.open(S/p['parts_directory']/(n+'.png')).convert('RGBA');check(len(components(im))==1 and not internal_holes(im),f'{action}/{d}/{i}/{n} damaged complete part');m=metrics(im,p['targets'][n]);occluder=np.zeros((256,256),bool)
    for later in p['layer_order'][p['layer_order'].index(n)+1:]:occluder|=masks[later]
    visible=masks[n]&~occluder;a=np.array(im);m['visible_pixels']=int(visible.sum());m['occluded_pixels']=int((masks[n]&occluder).sum());m['visible_material_colors']=len(set(map(tuple,a[visible&(a[:,:,:3].max(axis=2)<150)])));row[n]=m
   out['frame_comparison'][action][d].append(row)
# Compare homologous gait phases, not the simultaneously opposing legs.
out['matched_phase_comparison']={}
for action, directions in out['frame_comparison'].items():
 out['matched_phase_comparison'][action]={}
 for d, rows in directions.items():
  near='right' if d=='east' else 'left';far='left' if d=='east' else 'right';pairs=[]
  for i,row in enumerate(rows):
   other_action=('fight_right' if action=='fight_left' else 'fight_left') if action.startswith('fight') else action
   j=(i+4)%8 if action in ['walk','sprint'] else i
   other=out['frame_comparison'][other_action][d][j]
   for kind in ['arm','leg']:
    a=row[kind+'_'+far];b=other[kind+'_'+near]
    width=a['median_bone_width_px']/b['median_bone_width_px'];detail=a['shading_detail_pixels']/b['shading_detail_pixels']
    check(.85<=width<=1.2,f'{action}/{d}/{i}/{kind} matched-phase width mismatch')
    check(detail>=.8,f'{action}/{d}/{i}/{kind} matched-phase shading loss')
    pairs.append({'frame':i,'kind':kind,'near_comparison_action':other_action,'near_comparison_frame':j,'far_near_width_ratio':width,'far_near_shading_pixel_ratio':detail,'far_near_material_color_ratio':a['material_colors']/b['material_colors'],'far_outline_run_px':a['median_outline_run_px'],'near_outline_run_px':b['median_outline_run_px']})
  out['matched_phase_comparison'][action][d]=pairs
for action in ['jump','sprint_jump']:
 rows=json.loads((S/(action+'_poses.json')).read_text());out['rigid_jump_torsos'][action]={}
 for d,poses in rows.items():
  reference=None;source=Image.open(S/R[d]['parts']['torso']).convert('RGBA');stats=[]
  for i,p in enumerate(poses):
   im=Image.open(S/p['parts_directory']/'torso.png').convert('RGBA');dx,dy=p['torso']['translation_px'];unshift=Image.new('RGBA',(256,256));unshift.alpha_composite(im,(-dx,-dy))
   if reference is None:reference=unshift.tobytes()
   check(unshift.tobytes()==reference,f'{action}/{d}/{i} belly deformation');check(p['torso']['scale']==[1,1],f'{action}/{d}/{i} torso scale changed')
   for n in ['arm_left','arm_right','leg_left','leg_right']:
    root=np.array(p['targets'][n][0]);base=np.array(poses[0]['targets'][n][0]);check(np.allclose(root-base,[dx,dy]),f'{action}/{d}/{i}/{n} joint detached from torso')
    limb=Image.open(S/p['parts_directory']/(n+'.png')).convert('RGBA');mask=np.array(limb)[:,:,3]>0;tm=np.array(im)[:,:,3]>0;check(np.any(mask&tm),f'{action}/{d}/{i}/{n} joint has no torso overlap')
   check(not p['closed_core_pixels'] and not p['removed_isolated_resampling_pixels'],f'{action}/{d}/{i} per-frame filler or removed fragment')
   stats.append({'frame':i,'torso_bbox':list(im.getbbox()),'translation_px':[dx,dy],'opaque_area_px':int((np.array(im)[:,:,3]>0).sum()),'normalized_texture_sha256':hashlib.sha256(unshift.tobytes()).hexdigest()})
  out['rigid_jump_torsos'][action][d]=stats
(S/'far_limb_and_jump_validation.json').write_text(json.dumps(out,indent=2)+'\n');print('FAR LIMBS / RIGID JUMPS:',out['checks'],'checks passed');print(json.dumps(out['source_comparison'],indent=2))
