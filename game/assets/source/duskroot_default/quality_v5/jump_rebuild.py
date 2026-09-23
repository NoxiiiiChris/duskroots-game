"""Fresh jump poses from parts and parented joints; no old jump frame is reused."""
import math,hashlib
import numpy as np
from PIL import Image
from arm_mesh import warp_arm
from leg_skin import warp_leg

def jump_pose(d,rec,action,i,b):
 source={n:Image.open(b.SRC/rec['parts'][n]).convert('RGBA') for n in b.NAMES}
 bones=rec['bones'];piv=rec['pivots'];vx,vy=b.VEC[d];fast=action=='sprint_jump'
 # Sprint entry/exit is recomposed from current source gait parts, never from
 # the previous jump. This also provides a fixed forward-lean torso reference.
 if fast:
  entry,entry_layers,entry_pose=b.rig_pose(d,rec,'sprint',0)
  baseline=entry_pose['targets'];torso_base=entry_layers['torso'];head_base=np.array(entry_pose['head_translation'],float)
 else:
  baseline=bones;torso_base=source['torso'];head_base=np.zeros(2)
 bob=([0,2,-1,-1,-1,0,2,0] if fast else [0,3,-1,0,0,0,3,0])[i]
 shift=np.array([round(vx*([0,0,1,1,1,0,0,0][i] if fast else 0)),bob],float)
 head_follow=[0,0,-1,-1,0,1,0,0][i];head_move=head_base+shift+np.array([0,head_follow])
 layers={'torso':b.shift(torso_base,*shift),'head':b.shift(source['head'],*head_move)};targets={};arm_repairs={};leg_repairs={}
 for n,abc in bones.items():
  a,bb,c=map(lambda x:np.array(x,float),abc);base_a,base_b,base_c=map(lambda x:np.array(x,float),baseline[n]);ta=base_a+shift
  if n.startswith('arm'):
   side=-1 if a[0]<piv['torso'][0] else 1;raise_sign=side if abs(vx)<.8 else (1 if vx>0 else -1)
   degrees=([0,25,64,92,78,44,15,0] if fast else [4,10,60,95,82,45,15,0])[i]
   angle=-raise_sign*degrees*(.75+.25*abs(vy/.55))*math.pi/180
   rot=np.array([[math.cos(angle),-math.sin(angle)],[math.sin(angle),math.cos(angle)]])
   target_b=ta+rot@(bb-a);target_c=ta+rot@(c-a)
   if fast:
    weight=[0,.35,.85,1,1,.8,.35,0][i];tb=(base_b+shift)*(1-weight)+target_b*weight;tc=(base_c+shift)*(1-weight)+target_c*weight
   else:tb=target_b;tc=target_c
  else:
   sign=1 if n.endswith('left') else -1
   if fast:
    stride=[13,10,8,5,4,8,11,13][i];lift=[0,1,3,5,5,2,0,0][i]+(1 if sign<0 and i in [2,3,4,5] else 0)
    tc=c+np.array([vx*sign*stride,vy*sign*stride-lift])
    tb=(ta+tc)/2+np.array([vx*[0,2,2,3,3,2,2,0][i],-[0,0,1,2,2,1,0,0][i]])
    if i in [0,7]:tb=base_b.copy();tc=base_c.copy()
   else:
    lift=[0,0,1,4,4,2,0,0][i];side=-1 if a[0]<piv['torso'][0] else 1
    tc=c+np.array([0,-lift]);tb=bb+np.array([vx*[0,2,1,3,2,1,3,0][i]+side*(1-abs(vx))*[0,1,0,-1,-1,0,1,0][i],bob*.5-lift*.65])
  targets[n]=[p.tolist() for p in [ta,tb,tc]]
  if n.startswith('arm'):layers[n],arm_repairs[n]=warp_arm(source[n],abc,targets[n])
  else:layers[n],leg_repairs[n]=warp_leg(source[n],abc,targets[n],rec['foot_rigid_top_y'][n])
 # Head and each shoulder/hip are parented to exactly the same rigid torso
 # translation. There are no animated belly scales, per-frame filler strokes,
 # detached upper-arm PNG overlaps, or whole-sprite height arcs.
 order=rec['order'][:];frame=b.compose(layers,order)
 metadata={'targets':targets,'torso':{'pivot':piv['torso'],'scale':[1,1],'lean_x':5*vx if fast else 0,'body_bob_y':bob,'translation_px':shift.astype(int).tolist(),'rigid_texture':True,'baseline_sha256':hashlib.sha256(torso_base.tobytes()).hexdigest()},'head_translation':head_move.round().astype(int).tolist(),'layer_order':order,'leg_pixel_repairs':leg_repairs,'arm_pixel_repairs':arm_repairs,'closed_core_pixels':[],'removed_isolated_resampling_pixels':[],'workflow':'fresh parented joint poses from complete parts; old jump clips used only as external movement reference'}
 if fast and i in [0,7]:
  # The baseline gait's parented arm targets and strip mesh reproduce its pose.
  assert frame.tobytes()==entry.tobytes(),(d,i,'Sprint transition drift')
 return frame,layers,metadata
