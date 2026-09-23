"""Local arm reconstructions. Existing texture pixels stay unchanged; no mirroring."""
from pathlib import Path
from PIL import Image, ImageDraw
import json, shutil, hashlib
import numpy as np
S=Path(__file__).resolve().parent
# Per-view polygons in registered character coordinates, drawn individually.
# Hidden inner contours are completed toward the torso, not expanded outward.
SHAPES={
'south':{'arm_left':[(143,131),(148,131),(153,139),(157,149),(159,160),(157,166),(151,168),(146,165),(142,156),(140,144),(140,136)],'arm_right':[(108,130),(113,132),(115,139),(113,149),(109,160),(105,167),(99,168),(95,164),(96,155),(100,143)]},
'southwest':{'arm_left':[(139,130),(145,131),(150,138),(153,148),(154,157),(152,164),(146,167),(140,165),(137,159),(137,150),(135,141),(135,135)],'arm_right':[(110,129),(116,130),(118,136),(115,144),(113,153),(114,159),(111,164),(105,165),(101,162),(101,154),(103,143),(106,135)]},
'west':{'arm_left':[(129,134),(137,135),(142,141),(144,151),(141,160),(139,168),(134,172),(127,172),(122,168),(121,162),(124,155),(123,148),(124,140)],'arm_right':[(117,135),(123,136),(127,141),(127,149),(125,154),(127,162),(126,167),(122,170),(116,169),(112,165),(112,159),(114,153),(113,146),(113,140)]},
'northwest':{'arm_left':[(117,133),(122,133),(125,139),(123,147),(119,156),(116,165),(111,169),(105,169),(102,166),(103,159),(108,153),(111,143),(112,137)],'arm_right':[(139,131),(144,132),(148,138),(151,146),(151,155),(152,160),(149,165),(143,165),(139,162),(139,157),(140,150),(138,142),(136,136)]},
'north':{'arm_left':[(108,134),(114,135),(116,140),(114,148),(112,157),(110,164),(106,168),(100,168),(96,165),(96,158),(99,148),(102,139)],'arm_right':[(145,134),(151,134),(155,139),(158,148),(160,158),(160,164),(156,168),(150,168),(145,165),(143,157),(142,147),(140,140)]},
'northeast':{'arm_left':[(111,130),(117,130),(120,135),(118,142),(115,150),(115,157),(116,162),(112,166),(106,166),(103,162),(104,156),(104,147),(107,137)],'arm_right':[(133,132),(140,132),(145,138),(145,146),(149,156),(153,163),(151,168),(145,170),(139,167),(135,159),(132,150),(130,141)]},
'east':{'arm_left':[(131,134),(137,134),(142,138),(143,145),(141,153),(143,160),(142,166),(138,169),(132,168),(128,164),(127,159),(129,152),(128,145),(128,139)],'arm_right':[(118,133),(123,133),(127,139),(126,147),(127,155),(132,162),(132,167),(127,171),(119,171),(114,167),(112,159),(112,151),(111,143),(113,137)]},
'southeast':{'arm_left':[(139,129),(145,129),(150,136),(153,144),(154,153),(156,159),(153,164),(147,165),(143,162),(143,156),(144,149),(141,142),(136,136)],'arm_right':[(116,129),(121,131),(123,137),(120,146),(118,155),(116,166),(112,169),(106,169),(102,166),(103,160),(106,150),(109,141),(111,133)]}}

def complete():
 recs=json.loads((S/'composition.json').read_text());qa={}
 for d,rec in recs.items():
  before=S/'baseline_parts'/d;before.mkdir(parents=True,exist_ok=True)
  # Immutable baseline snapshot is used only for the exact Jump -> approved Idle handoff.
  if not (before/'head.png').exists():
   for n,p in rec['parts'].items():shutil.copy2(S/p,before/f'{n}.png')
  ref=Image.open(rec['reference']).convert('RGBA');palette=np.array([c for _,c in ref.getcolors(100000) if c[3]],int)
  darkpal=palette[np.max(palette[:,:3],axis=1)<75];qa[d]={}
  for n in ['arm_left','arm_right']:
   original=Image.open(before/f'{n}.png').convert('RGBA');arr=np.array(original);mask=Image.new('L',(256,256));ImageDraw.Draw(mask).polygon(SHAPES[d][n],fill=255);wanted=np.array(mask)>0
   absent=(d=='east' and n=='arm_left') or (d=='west' and n=='arm_right')
   if absent:
    # These parts were fully occluded; replace the temporary flat placeholder.
    arr[:]=0
    material=np.array(Image.open(before/f'arm_{"right" if n=="arm_left" else "left"}.png').convert('RGBA'))
   else:material=arr
   my,mx=np.where((material[:,:,3]>0)&(np.max(material[:,:,:3],axis=2)<75));samples=material[my,mx,:3]
   added=[]
   for y,x in np.argwhere(wanted & (arr[:,:,3]==0)):
    row=np.flatnonzero(wanted[y]);left,right=row[0],row[-1];u=(x-left)/max(1,right-left)
    edge=min(x-left,right-x)
    if edge==0:value=np.array([6,5,5])
    else:
     # Use the original view's low-frequency material, with a rounded shadow side.
     if absent:
      value=np.quantile(samples,.70,axis=0)+np.array([12,12,12])*max(0,1-abs(u-.34)*2)-np.array([8,8,8])*u*u
      sample=samples[(int(y)*3+int(u*8))%len(samples)];value=value*.85+np.minimum(sample,35)*.15
     else:
      dist=(mx-x)**2+(my-y)**2;idx=np.argsort(dist)[:5];weight=1/(dist[idx]+1);value=np.average(samples[idx],axis=0,weights=weight)
      value=value*.8+np.array([20,18,18])*.2
      value-=np.array([5,5,5])*max(0,(u-.55)*2)
     if edge==1:value=value*.7
    value=np.r_[np.clip(value,5,65),255];color=darkpal[np.argmin(np.sum((darkpal-value)**2,axis=1))];arr[y,x]=color;added.append([int(x),int(y)])
   out=Image.fromarray(arr);out.save(S/rec['parts'][n]);bbox=out.getbbox();ys,xs=np.where(arr[:,:,3]>0)
   # Centre of complete distal mass, without changing shoulder registration.
   bottom=max(ys);distal=xs[ys>=bottom-4];end=[round(float(np.mean(distal))),int(bottom-3)];start=rec['pivots'][n];mid=[round((start[0]+end[0])/2),round((start[1]+end[1])/2)];rec['bones'][n]=[start,mid,end]
   qa[d][n]={'added_pixels':added,'replaces_occluded_placeholder':absent,'polygon':SHAPES[d][n],'preserved_existing_texture':not absent,'colors':len(out.getcolors(100000))-1,'bbox':bbox,'sha256':hashlib.sha256((S/rec['parts'][n]).read_bytes()).hexdigest()}
  assembled=Image.new('RGBA',(256,256))
  for n in rec['order']:assembled.alpha_composite(Image.open(S/rec['parts'][n]).convert('RGBA'))
  assembled.save(S/'parts'/d/'assembled.png')
 (S/'composition.json').write_text(json.dumps(recs,indent=2)+'\n');(S/'arm_reconstruction.json').write_text(json.dumps(qa,indent=2)+'\n')
if __name__=='__main__':complete()
