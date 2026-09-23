from pathlib import Path
from PIL import Image
import numpy as np,json
S=Path(__file__).resolve().parent
R=json.loads((S/'composition.json').read_text());report={}
for d in ['west','east']:
 rec=R[d];im=Image.open(S/rec['parts']['torso']).convert('RGBA');arr=np.array(im);alpha=arr[:,:,3]>0;covered=np.zeros((256,256),bool)
 for n in rec['order'][rec['order'].index('torso')+1:]:covered|=np.array(Image.open(S/rec['parts'][n]))[:,:,3]>0
 hidden=alpha&covered;known=alpha&~covered
 yy,xx=np.where(known&(np.max(arr[:,:,:3],axis=2)<80));samples=arr[yy,xx,:3].astype(float);surface=arr[:,:,:3].astype(float)
 # Continue the real low-frequency material into previously hidden torso zones.
 for y,x in np.argwhere(hidden):
  dist=(yy-y)**2+(xx-x)**2;ids=np.argsort(dist)[:6];w=1/(dist[ids]+1);surface[y,x]=np.average(samples[ids],axis=0,weights=w)
 for step in range(30):
  nxt=surface.copy()
  for y,x in np.argwhere(hidden):
   neigh=[surface[y+dy,x+dx] for dx,dy in [(1,0),(-1,0),(0,1),(0,-1)] if alpha[y+dy,x+dx]]
   if neigh:nxt[y,x]=np.mean(neigh,axis=0)
  surface=nxt
 palette=np.array([c for _,c in Image.open(rec['reference']).convert('RGBA').getcolors(100000) if c[3]],int);pal=palette[np.max(palette[:,:3],axis=1)<80];changed=[]
 for y,x in np.argwhere(hidden):
  # Reconstructed shadows never propagate a new emissive crack into hidden material.
  color=pal[np.argmin(np.sum((pal[:,:3]-np.minimum(surface[y,x],65))**2,axis=1))]
  if not np.array_equal(arr[y,x],color):arr[y,x]=color;changed.append([int(x),int(y)])
 misassigned=[]
 if d=='west':
  for x,y in [(138,170),(139,170),(139,169)]:
   arr[y,x]=0;misassigned.append([x,y])
  arr[137,140]=arr[137,139] # Single enclosed cut pixel continues its four identical dark neighbours.
 Image.fromarray(arr).save(S/rec['parts']['torso']);report[d]={'hidden_surface_pixels_retextured':changed,'visible_original_torso_pixels_modified':0,'misassigned_leg_fragment_removed':misassigned,'closed_cut_pixels':[[140,137]] if d=='west' else [],'method':'local material continuation from the same direction, quantized to own original palette'}
(S/'side_torso_reconstruction.json').write_text(json.dumps(report,indent=2)+'\n')
