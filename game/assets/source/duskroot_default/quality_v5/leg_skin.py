"""Continuous calf deformation ending in an intact, rigid foot texture."""
from PIL import Image
import numpy as np

def smooth(t):return t*t*(3-2*t)
def warp_leg(im,bones,target,foot_top):
 a,b,c=np.asarray(bones,float);ta,tb,tc=np.asarray(target,float);delta0=ta-a;delta1=tb-b;delta2=np.rint(tc-c)
 if foot_top<=b[1]:raise ValueError('Rigid sole boundary must lie below the knee; otherwise the calf map jumps at the cut')
 # Skin bands join the rigid foot with zero slope. No two cut PNG halves.
 def offset(y):
  if y<=a[1]:return delta0
  if y<=b[1]:q=smooth(np.clip((y-a[1])/max(b[1]-a[1],1),0,1));return delta0*(1-q)+delta1*q
  if y<foot_top:q=smooth(np.clip((y-b[1])/max(foot_top-b[1],1),0,1));return delta1*(1-q)+delta2*q
  return delta2
 ys=np.arange(0,257,dtype=float);off=np.array([offset(y) for y in ys]);mapped=ys+off[:,1]
 # Backtrack-free vertical mapping avoids folded texels in compressed knees.
 for i in range(1,len(mapped)):
  if mapped[i]<=mapped[i-1]+.05:mapped[i]=mapped[i-1]+.05
 array=np.array(im);array[foot_top:]=0;out=np.zeros_like(array)
 for dy in range(256):
  sy=float(np.interp(dy,mapped,ys));iy=int(round(sy))
  if not 0<=iy<256:continue
  dx=offset(sy)[0];xx=np.arange(256);sx=np.rint(xx-dx).astype(int);good=(sx>=0)&(sx<256);out[dy,xx[good]]=array[iy,sx[good]]
 # Preserve every source foot pixel by an exact integer translation. The skin
 # above converges on that same transform; no rotation/scaling of the sole.
 foot=im.copy();foot_array=np.array(foot);foot_array[:foot_top]=0;foot=Image.fromarray(foot_array);result=Image.fromarray(out);result.alpha_composite(foot,(int(delta2[0]),int(delta2[1])))
 from audit import internal_holes
 holes=internal_holes(result)
 if len(holes)>3:raise ValueError('Unexpected calf sampling gap')
 for x,y in sorted(holes):
  neighbours=[result.getpixel((x+dx,y+dy)) for dx,dy in [(-1,0),(1,0),(0,-1),(0,1)] if result.getpixel((x+dx,y+dy))[3]]
  result.putpixel((x,y),max(neighbours,key=neighbours.count))
 return result,{'closed_sampling_pixels':[list(p) for p in sorted(holes)],'foot_top_y':int(foot_top),'foot_translation_px':delta2.astype(int).tolist(),'sole_resampled':False,'continuous_calf_skin':True}
