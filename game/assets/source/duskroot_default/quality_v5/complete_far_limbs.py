"""Restore hidden side limbs from the same view's material/width reference."""
from pathlib import Path
from PIL import Image
import numpy as np,json,shutil,hashlib
from arm_mesh import warp_arm
S=Path(__file__).resolve().parent;R=json.loads((S/'composition.json').read_text());report={}
if not (S/'parts_before_quality_v5').exists():shutil.copytree(S/'parts',S/'parts_before_quality_v5');shutil.copy2(S/'composition.json',S/'composition_before_quality_v5.json')
def material(im,reference):
 a=np.array(im);src=a.copy();palette=[c for _,c in reference.getcolors(100000) if c[3] and max(c[:3])<150]
 ys,xs=np.where((a[:,:,3]>0)&(a[:,:,:3].max(axis=2)<150)&(a[:,:,:3].max(axis=2)>=18));clean=[]
 for y,x in np.argwhere((a[:,:,3]>0)&(a[:,:,:3].max(axis=2)>=150)):
  ds=(xs-x)**2+(ys-y)**2;ix=np.argsort(ds)[:5];sample=np.median(src[ys[ix],xs[ix]],axis=0);c=min(palette,key=lambda c:sum((float(c[k])-sample[k])**2 for k in range(3)));a[y,x]=c;clean.append([int(x),int(y)])
 return Image.fromarray(a),clean
for d in ['east','west']:
 r=R[d];near='right' if d=='east' else 'left';far='left' if d=='east' else 'right';ref=Image.open(r['reference']).convert('RGBA');report[d]={}
 # Rigid own-view leg geometry: no reflection or scale reduction for the far side.
 nl=Image.open(S/'parts_before_quality_v5'/d/f'leg_{near}.png').convert('RGBA');shade,removed=material(nl,ref);dx,dy=(3,-5) if d=='east' else (-5,-5);fl=Image.new('RGBA',(256,256));fl.alpha_composite(shade,(dx,dy));arr=np.array(fl)
 aligned=Image.new('RGBA',(256,256));aligned.alpha_composite(ref,tuple(r['normalization']));orig=np.array(aligned);measure=json.loads((S/'side_gait_measurements.json').read_text())[d];bounds=measure['overlap_boundary_by_y'];restored=[]
 for y in range(177,188):
  for x in range(100,151):
   bound=int(bounds[str(y)]);is_far=x>bound if d=='east' else x<bound
   if orig[y,x,3] and is_far:arr[y,x]=orig[y,x];restored.append([x,y])
 fl=Image.fromarray(arr);fl.save(S/r['parts']['leg_'+far]);r['bones']['leg_'+far]=[[x+dx,y+dy] for x,y in r['bones']['leg_'+near]];r['pivots']['leg_'+far]=r['bones']['leg_'+far][0];r['foot_rigid_top_y']['leg_'+far]=r['foot_rigid_top_y']['leg_'+near]+dy
 report[d]['leg']={'near':'leg_'+near,'far':'leg_'+far,'own_view_translation':[dx,dy],'scale':1,'mirrored':False,'exposed_original_pixels_restored':restored,'emissive_pixels_replaced_with_adjacent_material':removed,'note':'Hidden leg has the same physical width as its near counterpart; depth is represented by overlap and static floor offset.'}
 # Same-view complete arm proportions, individually placed posterior shoulder.
 na=Image.open(S/'parts_before_quality_v5'/d/f'arm_{near}.png').convert('RGBA');shade,removed=material(na,ref)
 targets=[[130,139],[131,152],[133,166]] if d=='east' else [[123,140],[122,154],[121,167]]
 fa,repair=warp_arm(shade,r['bones']['arm_'+near],targets);fa.save(S/r['parts']['arm_'+far]);r['bones']['arm_'+far]=targets;r['pivots']['arm_'+far]=targets[0]
 report[d]['arm']={'near':'arm_'+near,'far':'arm_'+far,'target_bones':targets,'scale':1,'mirrored':False,'same_view_material_provenance':r['parts']['arm_'+near],'emissive_pixels_replaced_with_adjacent_material':removed,'sampling_repair':repair,'note':'Material highlights retained; no new luminous fissure pattern invented on an undocumented hidden arm.'}
(S/'composition.json').write_text(json.dumps(R,indent=2)+'\n');(S/'far_limb_reconstruction.json').write_text(json.dumps(report,indent=2)+'\n')
print('Completed 4 far limbs from same-view full-width material references, preserving exposed source texels.')
