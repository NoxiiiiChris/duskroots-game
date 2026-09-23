from pathlib import Path
from PIL import Image,ImageDraw
import json,math,hashlib,collections,shutil
ROOT=Path('/Users/christiandreger/Desktop/Websites - Projekte/Farming')
PARTS=Path('/Users/christiandreger/Desktop/Duskroot_Rigging_Final')
WORK=Path('/tmp/duskroot-breathing-work')
REFS=ROOT/'game/art/references/character/Idle/rotations'
DIRECTIONS=['south','southwest','west','northwest','north','northeast','east','southeast']
REFNAME={'north':'north','east':'east','west':'west','south':'south','southwest':'south-west','southeast':'south-east','northwest':'north-west','northeast':'north-east'}
UPPER={'north':134,'east':132,'west':132,'south':133,'southwest':131,'southeast':131,'northwest':131,'northeast':132}
PELVIS={'north':167,'east':168,'west':168,'south':165,'southwest':165,'southeast':166,'northwest':166,'northeast':166}
CENTER={'north':128,'east':128,'west':126,'south':128,'southwest':125,'southeast':129,'northwest':129,'northeast':127}
MOTION=[{'torso_lift':l,'chest_expansion':w,'arm_lift':a,'head_lift':h} for l,w,a,h in [(0,0,0,0),(1,0,0,0),(2,0,1,0),(2,1,1,1),(3,1,1,1),(2,1,1,1),(2,0,1,0),(1,0,0,0)]]
FRAME_MS=300

def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def dump(p,v):p.write_text(json.dumps(v,ensure_ascii=False,indent=2)+'\n')
def translate(im,dx,dy):
 out=Image.new('RGBA',(256,256));out.alpha_composite(im,(dx,dy));return out

def compose(parts,order):
 out=Image.new('RGBA',(256,256))
 for n in order:out.alpha_composite(parts[n])
 return out

def pixels(im):return {(x,y) for y in range(im.height) for x in range(im.width) if im.getpixel((x,y))[3]}
def components(points):
 remaining=set(points);sizes=[]
 while remaining:
  todo=[remaining.pop()];size=1
  while todo:
   x,y=todo.pop()
   for dx in [-1,0,1]:
    for dy in [-1,0,1]:
     p=(x+dx,y+dy)
     if p in remaining:remaining.remove(p);todo.append(p);size+=1
  sizes.append(size)
 return sorted(sizes,reverse=True)

def reference_parts(ref,dr):
 # Per-view working masks are hand-defined from the inspected original artwork.
 # Hidden bodies are completed locally; no mirrored or rotated view is used.
 shapes={
 'north':{'head_y':133,'leg_y':166,'arms':{
  'arm_left':[(105,135),(113,133),(116,141),(113,150),(111,159),(112,164),(107,167),(94,166),(91,155),(95,141)],
  'arm_right':[(144,133),(152,136),(161,144),(165,156),(162,167),(148,167),(142,160),(141,149),(139,140)]},
  'torso':[(114,130),(126,128),(141,130),(148,135),(150,144),(149,159),(143,167),(137,171),(118,171),(109,166),(106,158),(105,144),(109,135)]},
 'east':{'head_y':130,'leg_y':168,'arms':{'arm_right':[(118,130),(126,131),(129,137),(126,143),(127,149),(134,158),(131,165),(125,168),(114,167),(109,155),(108,145),(112,135)]},
  'torso':[(120,127),(131,127),(138,132),(142,141),(142,157),(137,167),(121,169),(116,165),(115,154),(114,143),(115,134)]},
 'west':{'head_y':130,'leg_y':168,'arms':{'arm_left':[(126,130),(138,131),(143,139),(142,151),(143,162),(136,168),(127,168),(120,161),(122,153),(124,147),(120,140)]},
  'torso':[(118,127),(132,127),(139,132),(141,143),(140,157),(136,166),(124,170),(116,166),(112,156),(111,143),(114,133)]}}
 spec=shapes[dr];order=['lower_body','torso']+list(spec['arms'])+['head'];layers={n:Image.new('RGBA',(256,256)) for n in order};masks={}
 for n,poly in spec['arms'].items():
  m=Image.new('1',(256,256));ImageDraw.Draw(m).polygon(poly,fill=1);masks[n]=m.load()
 rp=ref.load()
 for x,y in pixels(ref):
  if y<spec['head_y']:n='head'
  else:
   n=next((k for k,m in masks.items() if m[x,y]),None)
   if dr=='north' and 133<=y<=168 and x<110:n='arm_left'
   if dr=='north' and 133<=y<=168 and x>146:n='arm_right'
   if n is None:n='lower_body' if y>=spec['leg_y'] else 'torso'
  layers[n].putpixel((x,y),rp[x,y])
 # Fill only torso areas occluded by the head/arm or fixed lower body.
 m=Image.new('1',(256,256));ImageDraw.Draw(m).polygon(spec['torso'],fill=1);mp=m.load();tp=layers['torso'].load();opaque_torso=pixels(layers['torso'])
 for x,y in pixels(ref):
  if mp[x,y] and not tp[x,y][3]:
   if layers['lower_body'].getpixel((x,y))[3]:color=rp[x,y]
   elif y<=spec['head_y']:color=(6,5,5,255)
   else:
    boundary=not all(0<=x+dx<256 and 0<=y+dy<256 and mp[x+dx,y+dy] for dx,dy in [(1,0),(-1,0),(0,1),(0,-1)])
    color=(6,5,5,255) if boundary else (12,10,10,255) if y<=spec['head_y']+5 else (18,16,16,255)
   tp[x,y]=color
 assembled=compose(layers,order)
 assert all(assembled.getpixel(p)==ref.getpixel(p) for p in pixels(ref))
 return layers,order,spec

def load_sources():
 master=json.loads((PARTS/'manifest.json').read_text());data={}
 for dr in DIRECTIONS:
  refpath=REFS/(REFNAME[dr]+'.png');ref=Image.open(refpath).convert('RGBA');layers={};records=[]
  if dr=='south':
   align=json.loads((WORK/'south_alignment.json').read_text());names={'head':'head','torso':'torso','arms/right':'arm_left','arms/left':'arm_right','legs/right':'leg_left','legs/left':'leg_right'}
   for n,r in align.items():
    im=Image.new('RGBA',(256,256));im.alpha_composite(Image.open(r['source']).convert('RGBA'),tuple(r['offset']));layers[names[n]]=im;records.append({'file':r['source'],'sha256':sha(r['source']),'placement_top_left_character_px':r['offset'],'aligned_exact_source_pixels':r['exact'],'source_opaque_pixels':r['opaque']})
   order=['leg_right','leg_left','torso','arm_right','arm_left','head']
  elif dr in ['north','east','west']:
   layers,order,spec=reference_parts(ref,dr);records.append({'file':str(refpath),'sha256':sha(refpath),'method':'direction-specific pixel masks and minimal hidden torso completion','mask_geometry':spec})
  else:
   info=master['directions'][dr];order=info['layer_order_back_to_front']
   for r in info['parts']:
    p=PARTS/r['file'];assert sha(p)==r['output_sha256'];im=Image.new('RGBA',(256,256));im.alpha_composite(Image.open(p).convert('RGBA'),tuple(r['placement_top_left_character_px']));layers[p.stem]=im;records.append({'file':str(p),'sha256':sha(p),'placement_top_left_character_px':r['placement_top_left_character_px']})
  original=compose(layers,order);fixed=collections.Counter()
  # Resolve only observed reference mismatches, in working copies. Original files remain untouched.
  for y in range(256):
   for x in range(256):
    a=ref.getpixel((x,y));b=original.getpixel((x,y))
    if a[3] and b[3] and a!=b:
     owner=next(n for n in reversed(order) if layers[n].getpixel((x,y))[3]);layers[owner].putpixel((x,y),a);fixed['visible_rgb_restored']+=1
    elif not a[3] and b[3]:
     for n in order:
      if layers[n].getpixel((x,y))[3]:layers[n].putpixel((x,y),(0,0,0,0))
     fixed['stray_alpha_removed']+=1
    elif a[3] and not b[3]:
     owner='arm_right' if dr=='south' else 'leg_right';layers[owner].putpixel((x,y),a);fixed['missing_reference_pixel_restored']+=1
  palette={c for count,c in ref.getcolors(1000000) if c[3]}
  for n,im in layers.items():
   ip=im.load()
   for y in range(256):
    for x in range(256):
     c=ip[x,y]
     if c[3] and c not in palette:
      ip[x,y]=min(palette,key=lambda q:sum((a-b)**2 for a,b in zip(c[:3],q[:3])));fixed['hidden_material_palette_corrected']+=1
  rebuilt=compose(layers,order);assert rebuilt.getchannel('A').tobytes()==ref.getchannel('A').tobytes()
  assert all(rebuilt.getpixel(p)==ref.getpixel(p) for p in pixels(ref))
  # Normalize the support line once per direction, never per frame.
  dy=191-(ref.getbbox()[3]-1);layers={n:translate(im,0,dy) for n,im in layers.items()};ref=translate(ref,0,dy)
  data[dr]={'layers':layers,'order':order,'reference':ref,'reference_path':str(refpath),'reference_sha256':sha(refpath),'normalization_px':[0,dy],'sources':records,'baseline_corrections':dict(fixed)}
 return data

def torso_warp(im,dr,motion,dy):
 if motion['torso_lift']==0:return im.copy()
 out=Image.new('RGBA',(256,256));op=out.load();ip=im.load();pelvis=PELVIS[dr]+dy;upper=UPPER[dr]+dy;cx=CENTER[dr];stretch=1+motion['torso_lift']/(pelvis-upper)
 # Inverse nearest-neighbor mapping: stretch only above the fixed pelvis.
 for y in range(256):
  sy=pelvis+(y-pelvis)/stretch if y<pelvis else y
  weight=max(0,1-abs(sy-(145+dy))/22)
  sxscale=1+motion['chest_expansion']*weight/17
  for x in range(256):
   sx=cx+(x-cx)/sxscale
   xx=int(math.floor(sx+.5));yy=int(math.floor(sy+.5))
   if 0<=xx<256 and 0<=yy<256:op[x,y]=ip[xx,yy]
 return out

def enclosed_transparency(im):
 bb=im.getbbox();a=im.getchannel('A')
 remaining={(x,y) for y in range(bb[1]-1,bb[3]+1) for x in range(bb[0]-1,bb[2]+1) if not a.getpixel((x,y))}
 todo=[(bb[0]-1,bb[1]-1)];remaining.remove(todo[0])
 while todo:
  x,y=todo.pop()
  for p in [(x-1,y),(x+1,y),(x,y-1),(x,y+1)]:
   if p in remaining:remaining.remove(p);todo.append(p)
 return remaining

def render_frame(dr,d,index):
 m=MOTION[index];layers={}
 for n,im in d['layers'].items():
  if n=='torso':layers[n]=torso_warp(im,dr,m,d['normalization_px'][1])
  elif n=='head':layers[n]=translate(im,0,-m['head_lift'])
  elif n.startswith('arm_'):
   near={'southwest':'arm_left','southeast':'arm_right','northwest':'arm_left','northeast':'arm_right'}.get(dr)
   lift=m['arm_lift'] if near is None or n==near else (1 if index==4 else 0)
   layers[n]=translate(im,0,-lift)
  else:layers[n]=im.copy()
 # Close newly exposed internal joint seams using the existing dark contour color.
 # Preserve reference-authored transparent spaces and every fixed foot pixel.
 composed=compose(layers,d['order'])
 for p in enclosed_transparency(composed):
  if p[1]<172 and d['reference'].getpixel(p)[3]:
   layers['torso'].putpixel(p,(6,5,5,255))
 return compose(layers,d['order']),layers

def contact(dr,frames,out):
 sheet=Image.new('RGB',(1792,700),(77,83,94));draw=ImageDraw.Draw(sheet)
 for i,im in enumerate(frames):
  x=i*224;draw.text((x+8,10),f'{dr} / {i:02d}',fill='white');crop=im.crop((82,64,174,196));up=crop.resize((184,264),Image.Resampling.NEAREST);sheet.paste(up,(x+20,35),up);sheet.paste(im,(x-16,335),im)
  draw.text((x+8,610),f'lift {MOTION[i]["torso_lift"]} / head {MOTION[i]["head_lift"]}',fill='white')
 draw.text((10,660),'Top: 2x nearest-neighbor | Bottom: original 1x | Foot support line fixed at y=191 | 300 ms/frame',fill='white');sheet.save(out/f'{dr}_frames.png')

def build(out):
 out.mkdir(parents=True,exist_ok=False);pv=out/'_preview';pv.mkdir();qa=out/'_qa';qa.mkdir();(qa/'baseline').mkdir();data=load_sources();report={}
 for dr,d in data.items():
  folder=out/dr;fd=folder/'frames';fd.mkdir(parents=True);frames=[];checks=[];baseline=compose(d['layers'],d['order']);baseline.save(qa/'baseline'/f'{dr}.png');foot=baseline.crop((0,172,256,256)).tobytes();refpal={c for count,c in d['reference'].getcolors(1000000) if c[3]}
  for i in range(8):
   im,layers=render_frame(dr,d,i);file=fd/f'frame_{i:02d}.png';im.save(file);disk=Image.open(file).convert('RGBA');assert disk.tobytes()==im.tobytes()
   assert im.crop((0,172,256,256)).tobytes()==foot,(dr,i,'foot moved')
   assert {v for count,v in im.getchannel('A').getcolors()}=={0,255}
   assert {c for count,c in im.getcolors(1000000) if c[3]}<=refpal
   bb=im.getbbox();assert bb[0]>0 and bb[1]>0 and bb[2]<256 and bb[3]<256
   head=translate(d['layers']['head'],0,-MOTION[i]['head_lift']);assert all(im.getpixel(p)==head.getpixel(p) for p in pixels(head))
   sets={n:pixels(v) for n,v in layers.items()};comps=components(pixels(im));overlap={n:len(s & sets['torso']) for n,s in sets.items() if n!='torso'}
   assert len(comps)==1,(dr,i,'detached component',comps)
   checks.append({'frame':i,'bbox':list(bb),'sha256':sha(file),'composite_components':comps,'joint_overlap_pixels':overlap,'feet_unchanged':True,'head_pixels_rigidly_preserved':True,'new_enclosed_holes_inside_reference':len([p for p in enclosed_transparency(im) if d['reference'].getpixel(p)[3]])});frames.append(disk)
  assert frames[0].tobytes()==d['reference'].tobytes() or all(frames[0].getpixel(p)==d['reference'].getpixel(p) for p in pixels(d['reference']))
  # Construct the sheet exclusively from the saved/reopened final frames.
  sheet=Image.new('RGBA',(2048,256))
  for i,im in enumerate(frames):sheet.paste(im,(i*256,0))
  sheet.save(folder/f'breathing_idle_{dr}_8f.png')
  for i,im in enumerate(frames):assert sheet.crop((i*256,0,(i+1)*256,256)).tobytes()==im.tobytes()
  frames[0].save(pv/f'{dr}.apng',format='PNG',save_all=True,append_images=frames[1:],duration=[FRAME_MS]*8,loop=0,disposal=0,blend=0)
  bgframes=[]
  for im in frames:
   bg=Image.new('RGBA',(256,256),(77,83,94,255));bg.alpha_composite(im);bgframes.append(bg.convert('RGB'))
  colors=sorted(set(c for im in bgframes for count,c in im.getcolors(1000000)));pal=Image.new('P',(1,1));palette=[v for c in colors for v in c];pal.putpalette(palette+[0]*(768-len(palette)))
  gif=[im.quantize(palette=pal,dither=Image.Dither.NONE) for im in bgframes];gif[0].save(pv/f'{dr}.gif',save_all=True,append_images=gif[1:],duration=[FRAME_MS]*8,loop=0,optimize=False,disposal=2)
  contact(dr,frames,pv)
  transitions=[sum(a!=b for a,b in zip(frames[i].getdata(),frames[(i+1)%8].getdata())) for i in range(8)]
  report[dr]={'sources':d['sources'],'reference':d['reference_path'],'reference_sha256':d['reference_sha256'],'normalization_translation_px':d['normalization_px'],'baseline_corrections':d['baseline_corrections'],'unique_frames':len({im.tobytes() for im in frames}),'transition_changed_pixels':transitions,'frames':checks}
  print(dr,'unique',report[dr]['unique_frames'],'transitions',transitions,'components',[x['composite_components'] for x in checks],'minimum overlap',min(min(x['joint_overlap_pixels'].values()) for x in checks))
 dump(qa/'checks.json',report);dump(qa/'motion.json',{'frame_ms':FRAME_MS,'motion':MOTION,'torso_anchors':PELVIS,'torso_upper':UPPER,'center_x':CENTER})
 return data,report

if __name__=='__main__':
 import sys
 build(Path(sys.argv[1]))
