"""Complete only the heel cut planes exposed by independent side-view steps."""
from pathlib import Path
from PIL import Image,ImageDraw
import json,numpy as np
S=Path(__file__).resolve().parent
R=json.loads((S/'composition.json').read_text());report={}
# Separate own-view contours; neither the figure nor the complete foot is scaled.
fixes={'west':('leg_right',[(126,177),(129,178),(131,180),(133,183),(134,186),(134,189),(132,191),(126,191)]),'east':('leg_left',[(131,177),(128,178),(126,181),(124,184),(123,188),(124,190),(126,191),(131,191)])}
for d,(n,poly) in fixes.items():
 im=Image.open(S/'parts_before_quality_v3'/d/f'{n}.png').convert('RGBA');arr=np.array(im);before=arr.copy();mask=Image.new('1',im.size);ImageDraw.Draw(mask).polygon(poly,fill=1);m=np.array(mask)
 ref=Image.open(R[d]['reference']).convert('RGBA');aligned=Image.new('RGBA',im.size);aligned.alpha_composite(ref,tuple(R[d]['normalization']));own=np.array(aligned)
 palette=np.array([c for _,c in ref.getcolors(100000) if c[3] and max(c[:3])<80]);ys,xs=np.where(arr[:,:,3]>0)
 for y,x in np.argwhere(m):
  border=any(not m[y+dy,x+dx] for dx,dy in [(1,0),(-1,0),(0,1),(0,-1)])
  # Preserve the joining edge; only the new external heel gets a dark contour.
  external=(x>=129 if d=='west' else x<=128) and border
  if external and (x==np.where(m[y])[0][-1] if d=='west' else x==np.where(m[y])[0][0]):color=np.array([6,5,5,255])
  elif own[y,x,3] and max(own[y,x,:3])<80:color=own[y,x]
  else:
   dist=(xs-x)**2+(ys-y)**2;ids=np.argsort(dist);samples=[before[ys[k],xs[k]] for k in ids[:20] if max(before[ys[k],xs[k],:3])<80][:5]
   value=np.mean(samples,axis=0);color=palette[np.argmin(np.sum((palette-value)**2,axis=1))]
  if y==191:color=np.array([6,5,5,255])
  arr[y,x]=color
 Image.fromarray(arr).save(S/R[d]['parts'][n]);changed=np.argwhere(np.any(arr!=before,axis=2));report[d]={'part':n,'cut_column':128 if d=='west' else 129,'local_polygon':poly,'changed_pixels':[[int(x),int(y)] for y,x in changed],'reference':R[d]['reference'],'added_pixels':int(np.sum((arr[:,:,3]>0)&(before[:,:,3]==0))),'whole_foot_scale_changed':False}
(S/'side_heel_reconstruction.json').write_text(json.dumps(report,indent=2)+'\n')
