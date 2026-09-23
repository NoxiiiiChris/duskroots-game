"""Targeted completion of separated legs, feet and side torso overlaps."""
from pathlib import Path
from PIL import Image,ImageDraw
import json
import numpy as np
S=Path(__file__).resolve().parent
# Individual shapes in each view, not reflected from another direction.
# Correct the originally bisected side-view feet and local calf cut-outs.
SHAPES={
 'west':{'leg_left':[(118,164),(124,164),(128,169),(129,177),(127,183),(126,188),(122,191),(111,191),(108,188),(109,184),(114,181),(115,175),(114,169)],'leg_right':[(132,164),(137,165),(140,170),(139,178),(140,185),(138,190),(132,191),(124,190),(122,187),(124,183),(126,181),(127,172)]},
 'east':{'leg_right':[(135,163),(140,165),(143,170),(140,176),(140,182),(146,185),(148,188),(146,191),(135,191),(130,188),(130,181),(130,171)],'leg_left':[(119,164),(125,164),(129,169),(129,177),(128,182),(132,184),(134,188),(132,191),(120,191),(115,188),(115,181),(116,171)]},
 'south':{'leg_left':[(136,162),(144,162),(146,169),(146,180),(151,185),(151,189),(147,191),(135,191),(131,189),(131,183),(133,177),(132,169)],'leg_right':[(110,162),(119,162),(123,168),(121,178),(123,184),(123,190),(117,191),(106,191),(103,188),(104,183),(108,179),(107,170)]},
 'southwest':{'leg_left':[(132,160),(140,160),(145,168),(147,177),(147,184),(144,190),(132,191),(126,188),(126,183),(130,180),(129,171)],'leg_right':[(113,159),(120,159),(123,167),(120,177),(120,184),(116,187),(105,187),(102,184),(104,180),(108,178),(108,169)]},
 'northwest':{'leg_left':[(115,166),(122,166),(126,172),(125,182),(125,187),(121,191),(107,191),(104,188),(105,183),(110,181),(110,173)],'leg_right':[(135,164),(141,164),(145,170),(142,177),(144,184),(141,188),(131,188),(128,185),(130,179),(130,171)]},
 'north':{'leg_left':[(114,163),(122,163),(125,169),(121,176),(120,185),(118,191),(107,191),(103,188),(104,183),(108,180),(108,171)],'leg_right':[(137,163),(144,163),(148,169),(147,176),(148,183),(153,187),(151,191),(138,191),(133,188),(133,180),(134,172)]},
 'northeast':{'leg_left':[(113,163),(120,163),(123,169),(122,178),(124,184),(121,188),(111,188),(109,185),(111,179),(110,171)],'leg_right':[(132,164),(140,164),(145,171),(145,178),(147,184),(152,187),(149,191),(137,191),(129,188),(128,181),(129,173)]},
 'southeast':{'leg_left':[(136,160),(143,160),(148,167),(147,175),(148,180),(153,183),(152,187),(139,187),(133,183),(132,177),(131,168)],'leg_right':[(116,162),(123,162),(127,169),(125,177),(127,185),(125,191),(112,191),(109,188),(110,181),(111,172)]}}

def fill_material(im,poly,reference):
 arr=np.array(im);mask=Image.new('1',(256,256));ImageDraw.Draw(mask).polygon(poly,fill=1);wanted=np.array(mask);ys,xs=np.where(arr[:,:,3]>0);colors=arr[ys,xs];pal=np.array([c for _,c in reference.getcolors(100000) if c[3]],int);dark=pal[np.max(pal[:,:3],axis=1)<90];new=[]
 for y,x in np.argwhere(wanted & (arr[:,:,3]==0)):
  dist=(xs-x)**2+(ys-y)**2;ids=np.argsort(dist);material=[int(k) for k in ids[:18] if max(colors[k,:3])<90][:5]
  row=np.flatnonzero(wanted[y]);edge=min(x-row[0],row[-1]-x)
  if edge==0:value=np.array([6,5,5,255])
  elif material:
   v=colors[material];w=1/(dist[material]+1);value=np.average(v,axis=0,weights=w)
   # Small surface continuation from adjacent original shades, with dark outline.
   if edge==1:value[:3]*=.8
  else:value=np.array([18,16,16,255])
  bottom=max(p[1] for p in poly)
  if edge>1 and bottom-9<=y<=bottom-5 and dist[ids[0]]>=4:
   value[:3]=value[:3]*.35+np.array([33,30,31])*.65
  c=dark[np.argmin(np.sum((dark-value)**2,axis=1))];arr[y,x]=c;new.append([int(x),int(y)])
 return Image.fromarray(arr),new

def run():
 recs=json.loads((S/'composition_before_quality_v2.json').read_text());report={}
 for d,rec in recs.items():
  ref=Image.open(rec['reference']).convert('RGBA');parts={n:Image.open(S/'parts_before_quality_v2'/d/f'{n}.png').convert('RGBA') for n in rec['parts']};report[d]={}
  for n in ['leg_left','leg_right']:
   shape_name=('leg_right' if n=='leg_left' else 'leg_left') if d in ['east','west'] else n
   result,added=fill_material(parts[n],SHAPES[d][shape_name],ref)
   # Source calf cut-out closures are shaded from the same foot, not another view.
   result.save(S/rec['parts'][n]);rec['foot_rigid_top_y']=rec.get('foot_rigid_top_y',{});rec['foot_rigid_top_y'][n]=result.getbbox()[3]-10
   report[d][n]={'added_pixels':added,'own_direction_polygon':SHAPES[d][shape_name],'rigid_foot_top_y':rec['foot_rigid_top_y'][n],'anatomical_assignment_preserved':True}
  # Retain torso texture; remove only the narrow side-view lower spur now owned by legs.
  if d in ['east','west']:
   torso=parts['torso'];removed=[];bottom=174
   for y in range(bottom,256):
    for x in range(256):
     if torso.getpixel((x,y))[3]:torso.putpixel((x,y),(0,0,0,0));removed.append([x,y])
   torso.save(S/rec['parts']['torso']);report[d]['torso']={'lower_leg_pixels_removed_from_torso':removed,'reason':'Rigid torso previously retained a thin lower foot/leg strip after feet moved.'}
 (S/'composition.json').write_text(json.dumps(recs,indent=2)+'\n');(S/'lower_body_reconstruction.json').write_text(json.dumps(report,indent=2)+'\n')
if __name__=='__main__':run()
