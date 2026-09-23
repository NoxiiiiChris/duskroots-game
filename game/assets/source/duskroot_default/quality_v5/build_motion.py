from pathlib import Path
from PIL import Image,ImageDraw
import math,json,hashlib,collections
import numpy as np
SRC=Path(__file__).resolve().parent
ANIM=SRC.parent
ROOT=Path('/Users/christiandreger/Desktop/Websites - Projekte/Farming')
PARTS=ANIM.parent
DIRS=['south','southwest','west','northwest','north','northeast','east','southeast']
REFN=dict(zip(DIRS,['south','south-west','west','north-west','north','north-east','east','south-east']))
VEC=dict(zip(DIRS,[(0,.55),(-.707,.389),(-1,0),(-.707,-.389),(0,-.55),(.707,-.389),(1,0),(.707,.389)]))
NEAR={'southwest':'left','west':'left','northwest':'left','northeast':'right','east':'right','southeast':'right'}
NAMES=['leg_right','leg_left','torso','arm_right','arm_left','head']
DARK=(6,5,5,255)
def dump(p,v):p.write_text(json.dumps(v,ensure_ascii=False,indent=2)+'\n')
def blank():return Image.new('RGBA',(256,256))
def shift(im,x,y):
 out=blank();out.alpha_composite(im,(round(x),round(y)));return out

def compose(parts,order):
 out=blank()
 for n in order:out.alpha_composite(parts[n])
 return out

def pts(im):
 a=np.array(im)[:,:,3];ys,xs=np.where(a>0);return list(zip(xs.tolist(),ys.tolist()))
def cap(im,c,r,color=DARK):
 ImageDraw.Draw(im).ellipse((round(c[0]-r),round(c[1]-r),round(c[0]+r),round(c[1]+r)),fill=color)
def make_sources():
 bm=json.loads((ANIM/'breathing_idle/manifest.json').read_text());master=json.loads((PARTS/'manifest.json').read_text());records={}
 for d in DIRS:
  info=bm['directions'][d];ref=Image.open(info['reference']).convert('RGBA');layers={};joints={};order=NAMES[:];dy=info['static_normalization_translation_px'][1]
  if d in master['directions']:
   rec=master['directions'][d];order=rec['layer_order_back_to_front']
   for r in rec['parts']:
    n=Path(r['file']).stem;layers[n]=shift(Image.open(PARTS/r['file']).convert('RGBA'),*r['placement_top_left_character_px']);joints[n]=r['pivot_character_px']
  elif d=='south':
   mapping={'arms/right':'arm_left','arms/left':'arm_right','legs/right':'leg_left','legs/left':'leg_right'}
   for r in info['sources']:
    path=Path(r['file']);reg=str(path.parent.relative_to(ROOT/'game/art/2d/characters/player/duskroot/rigging_test/body_parts'));n=mapping.get(reg,reg);layers[n]=shift(Image.open(path).convert('RGBA'),*r['placement_top_left_character_px'])
   joints={'head':[128,133],'torso':[128,165],'arm_left':[139,134],'arm_right':[115,134],'leg_left':[138,165],'leg_right':[117,165]}
  else:
   spec=info['sources'][0]['mask_geometry'];layers={n:blank() for n in NAMES};masks={}
   for n,poly in spec['arms'].items():
    m=Image.new('1',(256,256));ImageDraw.Draw(m).polygon(poly,fill=1);masks[n]=m
   for x,y in pts(ref):
    if y<spec['head_y']:n='head'
    else:
     n=next((k for k,m in masks.items() if m.getpixel((x,y))),None)
     if d=='north' and 133<=y<=168 and x<110:n='arm_left'
     if d=='north' and 133<=y<=168 and x>146:n='arm_right'
     if d=='west' and 141<=y<=168 and x>=141:n='arm_left'
     if d=='east' and 140<=y<=167 and x<=109:n='arm_right'
     if n is None:
      if y>=spec['leg_y']:
       n='leg_left' if (x<128 if d=='north' else x>128) else 'leg_right'
      else:n='torso'
    layers[n].putpixel((x,y),ref.getpixel((x,y)))
   fill=blank();ImageDraw.Draw(fill).polygon(spec['torso'],fill=(18,16,16,255));fill.alpha_composite(layers['torso']);layers['torso']=fill
   if d=='north':
    joints={'head':[128,134],'torso':[128,167],'arm_left':[108,139],'arm_right':[149,139],'leg_left':[118,167],'leg_right':[141,167]}
   elif d=='west':
    joints={'head':[125,131],'torso':[127,168],'arm_left':[133,139],'arm_right':[119,137],'leg_left':[133,167],'leg_right':[119,166]}
   else:joints={'head':[129,131],'torso':[129,168],'arm_right':[119,139],'arm_left':[135,137],'leg_right':[124,167],'leg_left':[136,166]}
   # Hidden far-side limb is locally drawn from this view's material; never mirrored.
   if d in ['east','west']:
    far='left' if d=='east' else 'right';im=layers['arm_'+far];draw=ImageDraw.Draw(im);x,y=joints['arm_'+far]
    draw.rounded_rectangle((x-5,y-3,x+5,y+23),radius=5,fill=DARK);draw.rounded_rectangle((x-3,y-1,x+3,y+21),radius=3,fill=(18,16,16,255));draw.line((x-2,y+4,x-2,y+16),fill=(25,23,23,255),width=2)
   far='right' if NEAR.get(d)=='left' else 'left';near=NEAR.get(d,'left');order=['arm_'+far,'leg_'+far,'leg_'+near,'torso','arm_'+near,'head'] if d!='north' else ['leg_left','leg_right','torso','arm_left','arm_right','head']
  # Restore every visible baseline pixel to its binding reference; only working copies.
  combined=compose(layers,order)
  for y in range(256):
   for x in range(256):
    a=ref.getpixel((x,y));b=combined.getpixel((x,y))
    if a[3] and a!=b:
     n=next((n for n in reversed(order) if layers[n].getpixel((x,y))[3]),'torso')
     if not b[3] and d=='south' and x<106 and y<172:n='arm_right'
     if not b[3] and d=='southeast' and y>=172:n='leg_right'
     layers[n].putpixel((x,y),a)
    elif b[3] and not a[3]:
     for n in NAMES:layers[n].putpixel((x,y),(0,0,0,0))
  # Complete small hidden caps after reference correction, behind visible original surfaces.
  for n in NAMES:
   if n=='head':continue
   underneath=blank();r=7 if n.startswith('leg') else 5 if n.startswith('arm') else 8;cap(underneath,joints[n],r);underneath.alpha_composite(layers[n]);layers[n]=underneath
  palette=[c for _,c in ref.getcolors(100000) if c[3]]
  for n,im in layers.items():
   for x,y in pts(im):
    c=im.getpixel((x,y))
    if c not in palette:im.putpixel((x,y),min(palette,key=lambda q:sum((q[j]-c[j])**2 for j in range(3))))
   layers[n]=shift(im,0,dy);joints[n]=[joints[n][0],joints[n][1]+dy]
  # A source baseline remains exactly the approved reference after hidden caps.
  reference=shift(ref,0,dy);assembled=compose(layers,order)
  for y in range(256):
   for x in range(256):
    a=reference.getpixel((x,y));b=assembled.getpixel((x,y))
    if not a[3] and b[3]:
     for n in NAMES:layers[n].putpixel((x,y),(0,0,0,0))
    elif a[3] and a!=b:
     owner=next(n for n in reversed(order) if layers[n].getpixel((x,y))[3]);layers[owner].putpixel((x,y),a)
  folder=SRC/'parts'/d;folder.mkdir(parents=True,exist_ok=True)
  for n,im in layers.items():im.save(folder/f'{n}.png')
  joints3={}
  for n in NAMES:
   if n in ['head','torso']:continue
   points=pts(layers[n]);bottom=max(y for x,y in points);distal=[(x,y) for x,y in points if y>=bottom-4];end=[round(sum(x for x,y in distal)/len(distal)),bottom-3];start=joints[n];mid=[round(start[0]*.5+end[0]*.5),round(start[1]*.5+end[1]*.5)];joints3[n]=[start,mid,end]
  rec={'reference':info['reference'],'reference_sha256':info['reference_sha256'],'normalization':[0,dy],'order':order,'pivots':joints,'bones':joints3,'parts':{n:f'parts/{d}/{n}.png' for n in NAMES},'source_records':info['sources']};records[d]=rec
  compose(layers,order).save(folder/'assembled.png')
 dump(SRC/'composition.json',records)
 return records



def affine(im,start,end,newstart,newend):
 a=np.array(start,float);b=np.array(end,float);c=np.array(newstart,float);d=np.array(newend,float);v=b-a;w=d-c
 lv=np.linalg.norm(v);lw=np.linalg.norm(w)
 if lv<.1 or lw<.1:return blank()
 u=v/lv;n=np.array([-u[1],u[0]]);t=w/lw;nt=np.array([-t[1],t[0]])
 # Length changes model foreshortening; preserve the original cross-section.
 M=np.column_stack((u*lv/lw,n)) @ np.column_stack((t,nt)).T
 bias=a-M@c
 return im.transform((256,256),Image.Transform.AFFINE,tuple(M[0])+tuple([bias[0]])+tuple(M[1])+tuple([bias[1]]),Image.Resampling.NEAREST)

def limb(im,bones,target):
 a,b,c=map(lambda x:np.array(x,float),bones);ta,tb,tc=map(lambda x:np.array(x,float),target)
 arr=np.array(im);yy,xx=np.indices((256,256));v=c-a;fraction=((xx-a[0])*v[0]+(yy-a[1])*v[1])/max(np.dot(v,v),1);split=np.dot(b-a,v)/max(np.dot(v,v),1)
 upper=arr.copy();lower=arr.copy();upper[fraction>split+.10]=0;lower[fraction<split-.10]=0
 out=affine(Image.fromarray(upper),a,b,ta,tb);out.alpha_composite(affine(Image.fromarray(lower),b,c,tb,tc))
 return out

def torso_transform(im,pivot,sx,sy,lean,bob):
 px,py=pivot;shear=-lean/34
 M=np.array([[sx,shear],[0,sy]],float);inv=np.linalg.inv(M);o=np.array([px,py]);bias=o-inv@(o+np.array([0,bob]))
 return im.transform((256,256),Image.Transform.AFFINE,(inv[0,0],inv[0,1],bias[0],inv[1,0],inv[1,1],bias[1]),Image.Resampling.NEAREST)

def rig_pose(d,rec,action,i):
 if action in ['jump','sprint_jump']:
  from jump_rebuild import jump_pose
  import sys
  return jump_pose(d,rec,action,i,sys.modules[__name__])
 source={n:Image.open(SRC/rec['parts'][n]).convert('RGBA') for n in NAMES};piv=rec['pivots'];bones=rec['bones'];vx,vy=VEC[d];near=NEAR.get(d);phase=math.pi*i/4;q=math.cos(phase)
 if action=='jump' and i==7:
  return compose(source,rec['order']),source,{'targets':bones,'torso':{'pivot':piv['torso'],'scale':[1,1],'lean_x':0,'body_bob_y':0},'head_translation':[0,0],'layer_order':rec['order']}
 if action=='sprint_jump' and i==0:return rig_pose(d,rec,'sprint',0)
 targets={};sx=sy=1.;lean=bob=heady=headx=0.;kind=action
 if action in ['jump','sprint_jump']:
  sx=[1.04,1.08,.98,.94,.97,1.02,1.12,1][i];sy=[.95,.90,1.04,1.10,1.06,.98,.85,1][i]
  heady=[0,2,0,-2,-2,-1,3,0][i]
  lift=[0,0,2,4,4,2,0,0][i];armangle=[6,12,65,110,92,55,20,0][i];legangle=[0,0,8,15,13,8,-10,0][i]
  if action=='sprint_jump':lean=5*vx;headx=6*vx;heady=1.5*vy+[0,2,0,-2,-2,-1,3,0][i]
  for n,abc in bones.items():
   a,b,c=map(lambda p:np.array(p,float),abc);ta=a.copy();tb=b.copy();tc=c.copy()
   if n.startswith('arm'):
    side=-1 if a[0]<piv['torso'][0] else 1
    projection=.65+.35*abs(vy/.55);screen_raise=side if abs(vx)<.8 else (1 if vx>0 else -1);ang=-screen_raise*armangle*projection*math.pi/180
    mat=np.array([[math.cos(ang),-math.sin(ang)],[math.sin(ang),math.cos(ang)]]);ta+=np.array([lean*.8,0]);tb=ta+mat@(b-a);tc=ta+mat@(c-a)
    if action=='sprint_jump':tb+=np.array([vx*(4 if n.endswith('left') else -3),vy*(4 if n.endswith('left') else -3)-1]);tc+=np.array([vx*(7 if n.endswith('left') else -5),vy*(7 if n.endswith('left') else -5)-2])
   else:
    side=-1 if a[0]<piv['torso'][0] else 1;ang=side*legangle*math.pi/180;mat=np.array([[math.cos(ang),-math.sin(ang)],[math.sin(ang),math.cos(ang)]]);ta=a+np.array([0,-lift]);tb=ta+mat@(b-a);tc=ta+mat@(c-a)
    if action=='sprint_jump':sign=1 if n.endswith('left') else -1;tb+=np.array([vx*sign*5,vy*sign*5-2]);tc+=np.array([vx*sign*7,vy*sign*7-(4 if sign==1 else 1)])
   targets[n]=[ta.tolist(),tb.tolist(),tc.tolist()]
  if action=='sprint_jump' and i==7:return rig_pose(d,rec,'sprint',0)
 elif action in ['walk','sprint']:
  fast=action=='sprint';stride=13 if fast else 7;armstride=12 if fast else 6
  bob=([0,1,-2,-3,0,1,-2,-3] if fast else [0,1,0,-1,0,1,0,-1])[i];lean=(5 if fast else 1)*vx;headx=(6 if fast else 1)*vx;heady=bob+(2*vy if fast else .5*vy)
  sx=1;sy=1
  for n,abc in bones.items():
   a,b,c=map(lambda p:np.array(p,float),abc);sign=1 if n.endswith('left') else -1;ph=phase+(0 if sign==1 else math.pi);f=math.cos(ph);swing=max(0,-math.sin(ph));ta=a+np.array([lean*(.8 if n.startswith('arm') else 0),bob]);tb=b.copy();tc=c.copy()
   if n.startswith('leg'):
    flight=(2 if i in [2,3,6,7] else 0) if fast else 0
    lift_height=(6 if fast else 4) if d in ['east','west'] else (9 if fast else 5)
    tc=c+np.array([vx*stride*f,vy*stride*f-lift_height*swing-flight]);tb=(ta+tc)/2+np.array([vx*(3 if fast else 2)*swing,-(2 if fast else 1)*swing]) if d in ['east','west'] else (ta+tc)/2+np.array([vx*(5 if fast else 2)*swing,-(4 if fast else 1)*swing])
   else:
    tc=c+np.array([-vx*armstride*f+lean*.8,-vy*armstride*f+bob-(8 if fast else 1)]);tb=(ta+tc)/2+np.array([-vx*(4 if fast else 1),0]);
   targets[n]=[ta.tolist(),tb.tolist(),tc.tolist()]
 elif action.startswith('fight_'):
  punching=action.split('_')[1];punch=[0,-2,8,22,25,13,4,0][i];lean=vx*[0,-1,1,4,5,2,0,0][i];headx=lean*.7;bob=vy*[0,-1,1,3,4,1,0,0][i];heady=bob;sy=[.98,.96,.99,1,1,.98,.98,.98][i]
  for n,abc in bones.items():
   a,b,c=map(lambda p:np.array(p,float),abc);ta=a.copy();tb=b.copy();tc=c.copy()
   if n.startswith('arm'):
    ta+=np.array([lean*.8,bob*.8]);active=n.endswith(punching);reach=punch if active else 0
    screen_side=1 if a[0]>piv['torso'][0] else -1
    tc=ta+np.array([vx*(8+reach)-screen_side*(1-abs(vx))*5,12+vy*(5+reach)])
    delta=tc-ta;dist=np.linalg.norm(delta);unit=delta/max(dist,.1);perp=np.array([-unit[1],unit[0]])
    bend=(1 if vx>0 else -1) if abs(vx)>.8 else -screen_side
    length=max(13,dist/2+.1);height=math.sqrt(max(0,length*length-dist*dist/4))
    tb=(ta+tc)/2+perp*height*bend
   else:
    sign=1 if n.endswith('left') else -1;tc=c+np.array([vx*sign*3,vy*sign*3]);tb=(ta+tc)/2
   if d=='north' and n.startswith('arm'):
    w=[0,0,.65,.92,1,.78,.55,0][i] if active else 0
    ta=a+np.array([0,bob*.8-2*w])
    guard=np.array([-screen_side*4,9.])
    strike=np.array([screen_side*2,-24.])
    tc=ta+guard*(1-w)+strike*w
    guard_elbow=np.array([screen_side*10,7.])
    strike_elbow=np.array([screen_side*8,-10.])
    tb=ta+guard_elbow*(1-w)+strike_elbow*w
   targets[n]=[ta.tolist(),tb.tolist(),tc.tolist()]
 else:raise ValueError(action)
 torso_pivot=piv['torso'][:]
 if action in ['jump','sprint_jump']:
  bbox=source['torso'].getbbox();torso_pivot=[piv['torso'][0],round((bbox[1]+bbox[3])/2)]
 layers={'head':shift(source['head'],headx,heady),'torso':torso_transform(source['torso'],torso_pivot,sx,sy,lean,bob)}
 from arm_mesh import warp_arm
 from leg_skin import warp_leg
 arm_repairs={};leg_repairs={}
 for n,target in targets.items():
  if n.startswith('arm'):layers[n],arm_repairs[n]=warp_arm(source[n],bones[n],target)
  else:layers[n],leg_repairs[n]=warp_leg(source[n],bones[n],target,rec['foot_rigid_top_y'][n])
 # Dark material behind the rotated shoulder caps keeps joints closed.
 for n,target in targets.items():
  if not n.startswith('arm'):continue
  a=np.array(target[0]);points=np.array(pts(layers['torso']))
  nearest=points[np.argmin(np.sum((points-a)**2,axis=1))]
  if np.linalg.norm(nearest-a)>2:
   connector=blank();draw=ImageDraw.Draw(connector);draw.line([tuple(nearest),tuple(a)],fill=DARK,width=9);cap(connector,a,4)
   draw.line([tuple(nearest),tuple(a)],fill=(18,16,16,255),width=5);connector.alpha_composite(layers['torso']);layers['torso']=connector
 neck=np.array(piv['head'])+np.array([round(headx),round(heady)])
 points=np.array(pts(layers['torso']));nearest=points[np.argmin(np.sum((points-neck)**2,axis=1))]
 neck_radius=round(6+4*abs(vy/.55))
 connector=blank();ImageDraw.Draw(connector).line([tuple(nearest),tuple(neck)],fill=DARK,width=neck_radius*2+1);cap(connector,neck,neck_radius);connector.alpha_composite(layers['torso']);layers['torso']=connector
 order=rec['order'][:]
 if action.startswith('fight_') and d=='north' and i in [2,3,4,5,6]:
  active_arm='arm_'+action.split('_')[1];order.remove(active_arm);order.insert(0,active_arm)
 # Keep head as the uppermost original surface; preserve rear/near overlap.
 out=compose(layers,order)
 from audit import components,internal_holes
 closed_core=[];radius=max(6,abs(piv['arm_left'][0]-piv['arm_right'][0])/2-4)
 for x,y in internal_holes(out):
  upper=piv['head'][1]+round(heady);lower=piv['torso'][1]+bob
  center=piv['torso'][0]+lean*max(0,min(1,(lower-y)/34))
  if upper<=y<=lower and abs(x-center)<radius:
   color=DARK if y<upper+7 or abs(x-center)>radius-3 else (18,16,16,255)
   layers['torso'].putpixel((x,y),color);closed_core.append([x,y])
 out=compose(layers,order)
 groups=components(out)
 removed=[]
 for g in groups[1:]:
  if len(g)<=3:
   for p in g:
    for n in layers:layers[n].putpixel(p,(0,0,0,0))
   removed.extend(g)
 out=compose(layers,order)
 return out,layers,{'leg_pixel_repairs':leg_repairs,'arm_pixel_repairs':arm_repairs,'closed_core_pixels':closed_core,'removed_isolated_resampling_pixels':removed,'targets':targets,'torso':{'pivot':torso_pivot,'scale':[sx,sy],'lean_x':lean,'body_bob_y':bob},'head_translation':[round(headx),round(heady)],'layer_order':order}

TIMES={'jump':[50,60,60,80,90,60,90,110],'sprint_jump':[30,40,50,70,70,40,70,80],'walk':[100]*8,'sprint':[70]*8,'sleep':[450]*8,'fight_left':[60,60,40,40,50,60,70,80],'fight_right':[60,60,40,40,50,60,70,80]}
def preview_frames(action,d,frames,out):
 pv=out/'_preview';pv.mkdir(exist_ok=True);t=TIMES[action]
 frames[0].save(pv/f'{d}.apng',format='PNG',save_all=True,append_images=frames[1:],duration=t,loop=0,disposal=0,blend=0)
 bg=[]
 for f in frames:
  x=Image.new('RGB',(256,256),(77,83,94));x.paste(f,(0,0),f);bg.append(x)
 colors=sorted(set(c for f in bg for _,c in f.getcolors(100000)));pal=Image.new('P',(1,1));flat=[v for c in colors for v in c];pal.putpalette(flat+[0]*(768-len(flat)));gf=[f.quantize(palette=pal,dither=Image.Dither.NONE) for f in bg];gf[0].save(pv/f'{d}.gif',save_all=True,append_images=gf[1:],duration=t,loop=0,disposal=2,optimize=False)
 contact=Image.new('RGB',(2048,384),(77,83,94));draw=ImageDraw.Draw(contact);draw.fontmode='1'
 for i,f in enumerate(frames):
  draw.text((i*256+5,8),f'{action} / {d} / {i:02}',fill='white');crop=f.crop((64,48,192,208));crop=crop.resize((256,320),Image.Resampling.NEAREST);contact.paste(crop,(i*256,32),crop)
 contact.save(pv/f'{d}_frames.png')

def action_dir(action):return ANIM/'fight'/action.split('_')[1] if action.startswith('fight_') else ANIM/action

def build_actions(actions):
 recs=json.loads((SRC/'composition.json').read_text())
 for action in actions:
  out=action_dir(action);out.mkdir(parents=True,exist_ok=True);poses={};checks={}
  for d,rec in recs.items():
   folder=out/d/'frames';folder.mkdir(parents=True,exist_ok=True);frames=[];poses[d]=[];checks[d]=[]
   for i in range(8):
    frame,layers,pose=rig_pose(d,rec,action,i);file=folder/f'frame_{i:02}.png';frame.save(file);saved=Image.open(file).convert('RGBA');assert saved.tobytes()==frame.tobytes();frames.append(saved)
    pf=SRC/'poses'/action/d/f'frame_{i:02}';pf.mkdir(parents=True,exist_ok=True)
    for n,im in layers.items():im.save(pf/f'{n}.png')
    pose['parts_directory']=str(pf.relative_to(SRC));poses[d].append(pose);checks[d].append({'bbox':frame.getbbox(),'sha256':hashlib.sha256(file.read_bytes()).hexdigest()})
   sheet=blank().resize((2048,256))
   for i,f in enumerate(frames):sheet.paste(f,(i*256,0))
   sheet.save(out/d/f'{action}_{d}_8f.png');preview_frames(action,d,frames,out)
  dump(SRC/f'{action}_poses.json',poses);dump(out/'checks.json',checks)
  dump(out/'manifest.json',{'animation':action,'directions':DIRS,'frame_count':8,'frame_dimensions':[256,256],'frame_durations_ms':TIMES[action],'total_duration_ms':sum(TIMES[action]),'loop':action in ['walk','sprint','sleep'],'anchor':[128,192],'world_motion_baked':False,'source_composition':'../_source/composition.json','frame_poses':f'../_source/{action}_poses.json','preview_repeats_one_shots':True})
  print('Built',action,flush=True)

SLEEP_POLY={
'south':[(111,145),(138,140),(146,164),(139,173),(111,171)],
'southwest':[(122,136),(140,128),(157,137),(164,156),(150,165),(130,153)],
'west':[(118,146),(141,143),(143,165),(133,175),(119,168)],
'northwest':[(122,139),(143,134),(152,154),(153,170),(139,175),(128,157)],
'north':[(112,139),(143,139),(148,158),(141,172),(115,172),(109,157)],
'northeast':[(110,135),(132,140),(129,159),(117,176),(105,171),(104,154)],
'east':[(113,145),(135,146),(142,168),(127,176),(112,165)],
'southeast':[(98,138),(118,128),(133,137),(125,154),(106,166),(90,156)]}
def build_sleep():
 out=ANIM/'sleep';out.mkdir(exist_ok=True);records={};checks={}
 for d in DIRS:
  path=ROOT/'game/art/references/character/Sleep/rotations'/f'{REFN[d]}.png';raw=Image.open(path).convert('RGBA');palette=[c for _,c in Image.open(ROOT/'game/art/references/character/Idle/rotations'/f'{REFN[d]}.png').convert('RGBA').getcolors(100000) if c[3]]
  for p in pts(raw):
   c=raw.getpixel(p)
   if c not in palette:raw.putpixel(p,min(palette,key=lambda q:sum((c[k]-q[k])**2 for k in range(3))))
  dy=191-(raw.getbbox()[3]-1);base=shift(raw,0,dy);torso=blank();fixed=base.copy();mask=Image.new('1',(256,256));ImageDraw.Draw(mask).polygon([(x,y+dy) for x,y in SLEEP_POLY[d]],fill=1)
  for p in pts(base):
   if mask.getpixel(p):torso.putpixel(p,base.getpixel(p));fixed.putpixel(p,(0,0,0,0))
  # Preserve authored resting surfaces and head; fill under its fixed overlaps.
  bbox=torso.getbbox();cx=(bbox[0]+bbox[2])/2;cy=bbox[3]-2
  folder=SRC/'sleep_parts'/d;folder.mkdir(parents=True,exist_ok=True);fixed.save(folder/'resting_head_arms_legs.png');torso.save(folder/'torso.png');base.save(folder/'baseline.png')
  frames=[];records[d]={'reference':str(path),'reference_sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'normalization':[0,dy],'torso_polygon':SLEEP_POLY[d],'closed_eyes':'authored in own direction source','poses':[]};checks[d]=[];fd=out/d/'frames';fd.mkdir(parents=True,exist_ok=True)
  for i,(wide,lift) in enumerate([(0,0),(0,1),(1,1),(1,2),(2,2),(1,2),(1,1),(0,1)]):
   warp=torso_transform(torso,(cx,cy),1+wide/(18 if d=='west' else 26),1+lift/30,0,0);frame=warp.copy();frame.alpha_composite(fixed)
   # Close vacated seam inside original torso, retain all authored exterior spaces.
   for p in pts(torso):
    if not frame.getpixel(p)[3]:warp.putpixel(p,torso.getpixel(p))
   frame=warp.copy();frame.alpha_composite(fixed);file=fd/f'frame_{i:02}.png';frame.save(file);frames.append(Image.open(file).convert('RGBA'))
   pf=SRC/'poses/sleep'/d/f'frame_{i:02}';pf.mkdir(parents=True,exist_ok=True);warp.save(pf/'torso.png');fixed.save(pf/'resting_head_arms_legs.png');records[d]['poses'].append({'parts_directory':str(pf.relative_to(SRC)),'pivot':[cx,cy],'scale':[1+wide/(18 if d=='west' else 26),1+lift/30],'layer_order':['torso','resting_head_arms_legs']});checks[d].append({'bbox':frame.getbbox(),'sha256':hashlib.sha256(file.read_bytes()).hexdigest()})
  sheet=Image.new('RGBA',(2048,256))
  for i,f in enumerate(frames):sheet.paste(f,(i*256,0))
  sheet.save(out/d/f'sleep_{d}_8f.png');preview_frames('sleep',d,frames,out)
 dump(SRC/'sleep_poses.json',records);dump(out/'checks.json',checks);dump(out/'manifest.json',{'animation':'sleep','directions':DIRS,'frame_count':8,'frame_dimensions':[256,256],'frame_durations_ms':TIMES['sleep'],'total_duration_ms':3600,'loop':True,'anchor':[128,192],'source_composition':'../_source/sleep_poses.json','support_surfaces':'Head, folded resting arms and legs stay fixed. Own authored reclined view per direction.','world_motion_baked':False})
 print('Built sleep',flush=True)
