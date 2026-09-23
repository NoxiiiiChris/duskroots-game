"""Measured E/W segmentation along actual overlap, never a vertical midpoint cut."""
from pathlib import Path
from PIL import Image,ImageDraw
import numpy as np,json,hashlib
S=Path(__file__).resolve().parent
R=json.loads((S/'composition.json').read_text());report={}
def blank():return Image.new('RGBA',(256,256))
def color_for(v,palette):return min(palette,key=lambda c:abs(int(max(c[:3]))-int(v)))
for d in ['east','west']:
 rec=R[d];ref=blank();ref.alpha_composite(Image.open(rec['reference']).convert('RGBA'),tuple(rec['normalization']));a=np.array(ref);near='leg_right' if d=='east' else 'leg_left';far='leg_left' if d=='east' else 'leg_right'
 # This is the original contour separating the two overlapping boots.
 if d=='east':
  bounds={y:137 for y in range(166,177)};bounds.update({y:135 for y in range(177,182)});bounds[182]=136;bounds.update({183:138,184:138,185:139,186:139});bounds.update({y:148 for y in range(187,192)})
  cap_poly=[(120,159),(128,159),(133,162),(136,166),(136,170),(116,172),(116,166)]
  far_poly=[(129,160),(135,161),(137,165),(137,173),(138,176),(140,178),(143,180),(143,184),(141,186),(128,186),(125,184),(125,176),(125,168),(126,163)]
  near_bones=[[125,166],[125,177],[127,188]];far_bones=[[131,164],[131,173],[133,183]]
 else:
  bounds={y:116 for y in range(167,177)};bounds.update({y:119 for y in range(177,183)});bounds.update({183:117,184:117,185:115,186:115,187:115});bounds.update({y:105 for y in range(188,192)})
  cap_poly=[(126,160),(134,160),(138,163),(140,168),(139,172),(118,172),(119,166),(122,162)]
  far_poly=[(121,160),(128,161),(131,165),(131,174),(130,181),(129,184),(126,187),(114,187),(110,184),(110,181),(112,178),(117,175),(117,168),(118,164)]
  near_bones=[[130,167],[130,178],[127,188]];far_bones=[[124,164],[124,173],[120,183]]
 palette=[c for _,c in ref.getcolors(100000) if c[3] and max(c[:3])<90]
 mask=Image.new('1',(256,256));ImageDraw.Draw(mask).polygon(cap_poly,fill=1);m=np.array(mask);near_a=np.zeros_like(a)
 # Cap only fills surfaces originally hidden by hip/arm. Actual visible lower
 # contour and texture are copied 1:1 from this same direction's reference.
 for y,x in np.argwhere(m):
  center=125 if d=='east' else 130;value=18+15*max(0,1-abs(x-center)/10);near_a[y,x]=color_for(value,palette)
 visible=np.zeros((256,256),bool)
 for y,bound in bounds.items():
  for x in range(100,151):
   take=x<=bound if d=='east' else x>=bound
   if take and a[y,x,3]:near_a[y,x]=a[y,x];visible[y,x]=True
 # The dark horizontal line under the original resting arm is an occlusion
 # edge, not an ankle/skin feature. Reconstruct only that hidden hip seam.
 for y in range(166 if d=='east' else 167,170 if d=='east' else 171):
  for x in range(100,151):
   if near_a[y,x,3]:
    edge=any(near_a[y,x+dx,3]==0 for dx in [-1,1])
    sample=a[171 if d=='east' else 172,x]
    near_a[y,x]=color_for(6 if edge else min(40,max(18,max(sample[:3]))),palette)
    visible[y,x]=False
 near_im=Image.fromarray(near_a)
 # Complete the hidden far calf/heel with a compact own-view silhouette and
 # adjacent shadow palette. Restore every exposed far-boot pixel afterward.
 fm=Image.new('1',(256,256));ImageDraw.Draw(fm).polygon(far_poly,fill=1);fa=np.array(fm);far_a=np.zeros_like(a)
 for y,x in np.argwhere(fa):
  edge=any(not fa[y+dy,x+dx] for dx,dy in [(1,0),(-1,0),(0,1),(0,-1)])
  center=(131 if d=='east' else 124)+(max(0,y-176)*(.25 if d=='east' else -.4))
  value=6 if edge else 12+18*max(0,1-abs(x-center)/9)
  far_a[y,x]=color_for(value,palette)
 # Visible far foot belongs wholly to the far leg, not the bright front shin.
 far_visible=np.zeros((256,256),bool)
 for y in range(177,188):
  for x in range(100,151):
   if a[y,x,3] and not visible[y,x]:far_a[y,x]=a[y,x];far_visible[y,x]=True
 far_im=Image.fromarray(far_a)
 outdir=S/'side_gait_parts'/d;outdir.mkdir(parents=True,exist_ok=True);near_im.save(outdir/(near+'.png'));far_im.save(outdir/(far+'.png'))
 # Assignment overlay and exact measurements for independent pixel review.
 overlay=np.array(ref);overlay[visible]=[70,200,235,255];overlay[far_visible]=[235,150,60,255];Image.fromarray(overlay).save(outdir/'reference_assignment.png');ref.save(outdir/'reference_aligned.png')
 report[d]={'reference':rec['reference'],'reference_sha256':hashlib.sha256(Path(rec['reference']).read_bytes()).hexdigest(),'normalization':rec['normalization'],'near':near,'far':far,'overlap_boundary_by_y':bounds,'parts':{near:{'path':str((outdir/(near+'.png')).relative_to(S)),'bbox':near_im.getbbox(),'bones':near_bones,'foot_rigid_top_y':182,'retained_reference_pixels':int(visible.sum())},far:{'path':str((outdir/(far+'.png')).relative_to(S)),'bbox':far_im.getbbox(),'bones':far_bones,'foot_rigid_top_y':177,'retained_reference_pixels':int(far_visible.sum()),'hidden_polygon':far_poly}},'old_error':'vertical x128 mask split one near foot between two separately moving limbs','mirrored':False}
(S/'side_gait_measurements.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps({d:{n:v['bbox'] for n,v in r['parts'].items()} for d,r in report.items()}))
