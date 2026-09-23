"""Continuous nearest-neighbour strip skinning with rounded elbow transition."""
import numpy as np
from PIL import Image

def warp_arm(im,bones,target):
 a,b,c=np.asarray(bones,float);ta,tb,tc=np.asarray(target,float)
 u=c-a;length=np.linalg.norm(u);u/=length;normal=np.array([-u[1],u[0]])
 def centre(t):
  if t<.4:return ta+(tb-ta)*(2*t)
  if t>.6:return tb+(tc-tb)*(2*t-1)
  q=(t-.4)/.2;p0=ta+(tb-ta)*.8;p2=tb+(tc-tb)*.2
  return (1-q)**2*p0+2*(1-q)*q*tb+q*q*p2
 def section(t):
  p=centre(t);v=centre(t+.001)-centre(t-.001);v/=max(np.linalg.norm(v),.001);n=np.array([-v[1],v[0]])
  return [p-n*20,p+n*20]
 values=np.linspace(-.5,1.5,65);dest=[section(t) for t in values];src=[[a+u*(length*t)-normal*20,a+u*(length*t)+normal*20] for t in values]
 rgba=np.array(im);out=np.zeros_like(rgba)
 for j in range(len(values)-1):
  for indices in [((j,0),(j,1),(j+1,0)),((j,1),(j+1,1),(j+1,0))]:
   dp=np.array([dest[k][l] for k,l in indices]);sp=np.array([src[k][l] for k,l in indices]);M=np.column_stack((dp[1]-dp[0],dp[2]-dp[0]))
   if abs(np.linalg.det(M))<1e-6:continue
   lo=np.maximum(0,np.floor(dp.min(axis=0)).astype(int));hi=np.minimum(255,np.ceil(dp.max(axis=0)).astype(int))
   if np.any(hi<lo):continue
   yy,xx=np.mgrid[lo[1]:hi[1]+1,lo[0]:hi[0]+1];xy=np.stack((xx,yy),axis=-1);uv=(xy-dp[0])@np.linalg.inv(M).T;inside=(uv[:,:,0]>=-1e-7)&(uv[:,:,1]>=-1e-7)&(uv.sum(axis=-1)<=1.0000001)
   spos=sp[0]+uv[:,:,0,None]*(sp[1]-sp[0])+uv[:,:,1,None]*(sp[2]-sp[0]);spos=np.rint(spos).astype(int);inside&=(spos.min(axis=-1)>=0)&(spos.max(axis=-1)<256);spos=np.clip(spos,0,255);colors=rgba[spos[:,:,1],spos[:,:,0]];inside&=colors[:,:,3]>0
   out[yy[inside],xx[inside]]=colors[inside]
 image=Image.fromarray(out)
 from audit import components,internal_holes
 repairs={'filled_sampling_pinholes':[],'removed_detached_sampling_pixels':[]}
 # Only enclosed sampling pinholes, never open elbow/torso negative spaces.
 holes=internal_holes(image)
 if len(holes)<=3:
  for x,y in holes:
   neighbors=[image.getpixel((xx,yy)) for yy in range(max(0,y-1),min(256,y+2)) for xx in range(max(0,x-1),min(256,x+2)) if image.getpixel((xx,yy))[3]]
   color=sorted(neighbors,key=lambda c:sum(c[:3]))[len(neighbors)//2]
   image.putpixel((x,y),color);repairs['filled_sampling_pinholes'].append([x,y])
 for group in components(image)[1:]:
  if len(group)<=2:
   for point in group:image.putpixel(point,(0,0,0,0));repairs['removed_detached_sampling_pixels'].append(list(point))
 return image,repairs
