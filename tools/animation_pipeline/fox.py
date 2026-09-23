#!/usr/bin/env python3
"""Direction-specific fox reconstruction and quadruped clip authoring."""
import argparse,json,math,shutil
from collections import deque
from pathlib import Path
from PIL import Image,ImageDraw,ImageChops,ImageFilter
import qa
from scale_export import verify_preview
SIZE=128
DIRS=['south','southwest','west','northwest','north','northeast','east','southeast']
VECTOR={'south':(0,1),'southwest':(-.7,.7),'west':(-1,0),'northwest':(-.7,-.7),'north':(0,-1),'northeast':(.7,-.7),'east':(1,0),'southeast':(.7,.7)}
# Coordinates are in the independently rasterized direction reference, before registration.
SPECS={
'south':{'head':[(8,34),(11,15),(20,28),(27,34),(36,15),(42,30),(44,46),(39,54),(28,58),(16,56),(8,47)],'tail':[(23,4),(36,7),(36,24),(28,34),(22,28)],'torso':[12,54,41,74],'legs':[[15,62,24,83],[29,62,39,83],[10,62,19,77],[36,62,44,77]],'floor':83},
'southwest':{'head':[(5,28),(12,6),(21,21),(32,6),(39,8),(40,32),(33,43),(25,47),(12,42),(5,34)],'tail':[(47,42),(60,34),(66,24),(66,8),(59,6),(65,3),(74,11),(79,22),(78,40),(70,50),(58,55),(49,52)],'torso':[25,39,59,63],'legs':[[27,48,39,79],[18,48,29,73],[51,51,64,77],[40,53,52,71]],'floor':79},
'west':{'head':[(4,43),(10,36),(15,15),(22,7),(25,18),(32,10),(37,23),(36,43),(30,50),(17,50),(5,47)],'tail':[(59,48),(71,43),(80,32),(81,18),(73,12),(73,6),(84,13),(91,25),(93,42),(87,52),(78,59),(66,59),(58,54)],'torso':[27,42,68,62],'legs':[[25,48,40,77],[41,50,51,74],[55,51,70,77],[47,51,60,72]],'floor':77},
'northwest':{'head':[(9,33),(16,22),(23,8),(27,24),(43,14),(43,33),(39,45),(29,51),(16,47),(10,41)],'tail':[(58,60),(67,52),(67,37),(59,30),(65,30),(76,42),(79,56),(75,68),(64,73),(55,70)],'torso':[29,43,64,72],'legs':[[24,49,39,73],[36,51,47,71],[47,62,62,86],[55,60,67,79]],'floor':86},
'north':{'head':[(8,28),(12,7),(19,19),(26,20),(37,7),(43,9),(46,30),(39,38),(28,43),(15,40),(9,35)],'tail':[(22,56),(34,56),(37,69),(35,79),(29,90),(22,85),(19,73)],'torso':[15,36,40,73],'legs':[[15,44,24,68],[31,44,41,68],[11,58,24,78],[32,58,45,78]],'floor':78},
'northeast':{'head':[(38,12),(44,8),(53,23),(62,9),(68,14),(72,30),(67,40),(57,45),(43,42),(38,31)],'tail':[(31,61),(22,54),(21,40),(25,33),(16,32),(10,43),(7,56),(9,66),(19,73),(31,72),(38,66)],'torso':[32,41,62,66],'legs':[[54,48,68,73],[46,47,57,66],[36,57,51,83],[28,57,41,77]],'floor':83},
'east':{'head':[(55,15),(64,7),(73,21),(79,10),(83,22),(86,35),(92,42),(90,46),(79,49),(66,47),(57,39)],'tail':[(39,50),(26,42),(21,28),(28,15),(36,8),(29,8),(19,14),(11,26),(5,39),(8,50),(18,59),(30,61),(40,57)],'torso':[34,42,74,63],'legs':[[63,49,77,76],[74,47,84,70],[32,50,47,75],[46,51,58,72]],'floor':75},
'southeast':{'head':[(43,29),(49,9),(57,24),(67,11),(73,10),(78,30),(78,43),(68,53),(58,53),(46,44)],'tail':[(31,51),(20,44),(15,30),(17,20),(25,10),(15,12),(7,21),(4,37),(8,49),(19,58),(33,60),(40,54)],'torso':[28,44,65,66],'legs':[[53,52,67,79],[65,51,75,74],[29,55,43,76],[40,54,54,74]],'floor':79}}
PARTS=['head','tail','fore_left','fore_right','hind_left','hind_right','torso']
CELLS={'head':1,'torso':2,'tail':3,'fore_left':4,'fore_right':5,'hind_left':6,'hind_right':7}
def blank(size=(SIZE,SIZE)):return Image.new('RGBA',size)
def mask(size,points,rectangle=False):
    im=Image.new('L',size);d=ImageDraw.Draw(im)
    if rectangle:d.rectangle(points,fill=255)
    else:d.polygon(points,fill=255)
    return im
def palette_for(work):
    samples=[]
    for d in DIRS:
        im=Image.open(work/'reference'/d/'raster-4.png').convert('RGBA')
        samples.extend((r,g,b) for r,g,b,a in qa.pixel_data(im) if a and max(r,g,b)-min(r,g,b)<85)
    sample=Image.new('RGB',(len(samples),1));sample.putdata(samples)
    return sample.quantize(colors=32,method=Image.Quantize.MEDIANCUT,dither=Image.Dither.NONE)
def quantize(im,palette):
    out=im.convert('RGB').quantize(palette=palette,dither=Image.Dither.NONE).convert('RGBA');out.putalpha(im.getchannel('A'))
    out.putdata([(r,g,b,a) if a else (0,0,0,0) for r,g,b,a in qa.pixel_data(out)]);return out
def donor(atlas,index):
    w,h=atlas.size;c=index%3;r=index//3
    im=atlas.crop((round(c*w/3)+4,round(r*h/3)+4,round((c+1)*w/3)-4,round((r+1)*h/3)-4)).convert('RGBA')
    # Generated checkers are bright neutral; fur is dark, ivory is chromatic.
    im.putalpha(Image.new('L',im.size));im.putdata([(red,green,blue,255 if max(red,green,blue)<150 or (red-blue>18 and red>=green>=blue) else 0) for red,green,blue,a in qa.pixel_data(im)])
    # A cell can contain a clipped fragment from the adjacent generated cell.
    # Isolate the single intended cutout, not that unrelated atlas fragment.
    pixels=im.load();seen=set();groups=[]
    for yy in range(im.height):
        for xx in range(im.width):
            if not pixels[xx,yy][3] or (xx,yy) in seen:continue
            group=[];queue=deque([(xx,yy)]);seen.add((xx,yy))
            while queue:
                x,y=queue.popleft();group.append((x,y))
                for dx,dy in [(-1,0),(1,0),(0,-1),(0,1),(-1,-1),(1,1),(-1,1),(1,-1)]:
                    q=(x+dx,y+dy)
                    if 0<=q[0]<im.width and 0<=q[1]<im.height and q not in seen and pixels[q][3]:seen.add(q);queue.append(q)
            groups.append(group)
    if not groups:raise ValueError('no generated cutout')
    keep=Image.new('L',im.size);k=keep.load()
    for xy in max(groups,key=len):k[xy]=255
    im.putalpha(keep)
    b=im.getbbox()
    if not b:raise ValueError('empty generated donor cell')
    return im.crop(b)
def prepare(work,out):
    out=qa.new_target(out);pal=palette_for(work);pal.save(out/'palette.png');reviews={}
    overview=Image.new('RGB',(8*128,4*148),(65,68,75));text=ImageDraw.Draw(overview)
    for col,d in enumerate(DIRS):
        folder=out/d;folder.mkdir();src=quantize(Image.open(work/'reference'/d/'raster-4.png').convert('RGBA'),pal);sp=SPECS[d]
        bbox=src.getbbox();shift=(64-(bbox[0]+bbox[2])//2,104-sp['floor'])
        ref=blank();ref.paste(src,shift);ref.save(folder/'reference.png');taken=Image.new('L',src.size)
        atlas=Image.open(work/'imagegen'/(d+'-v1.png'));rig={'direction':d,'canvas':[128,128],'pivot':[64,104],'registration_shift':shift,'parts':{},'visible_order':PARTS,'source_atlas_sha256':qa.digest(work/'imagegen'/(d+'-v1.png'))}
        visible={};hidden={}
        for name in PARTS:
            if name=='head':region=mask(src.size,sp['head'])
            elif name=='tail':region=mask(src.size,sp['tail'])
            elif name=='torso':region=ImageChops.invert(taken)
            else:region=mask(src.size,sp['legs'][['fore_left','fore_right','hind_left','hind_right'].index(name)],True)
            if name!='torso':region=region.filter(ImageFilter.MaxFilter(5 if name in ['head','tail'] else 3))
            region=ImageChops.multiply(ImageChops.subtract(region,taken),src.getchannel('A'))
            taken=ImageChops.lighter(taken,region);part=src.copy();part.putalpha(region)
            vis=blank();vis.paste(part,shift);visible[name]=vis
            raw=donor(atlas,CELLS[name]);raw.save(folder/(name+'-generated-donor.png'))
            if name=='torso':target=sp['torso']
            elif name in ('head','tail'):
                b=region.getbbox();target=[b[0],b[1],b[2],b[3]+(3 if name=='head' else 1)]
                if name=='tail' and d=='south':target=[22,6,39,69]
            else:target=sp['legs'][['fore_left','fore_right','hind_left','hind_right'].index(name)]
            patch=quantize(raw.resize((target[2]-target[0],target[3]-target[1]),Image.Resampling.NEAREST),pal)
            # Only infer covered material; never replace visible original markings.
            if name=='torso':
                patch.putdata([(min(rr,58),min(gg,54),min(bb,64),aa) if max(rr,gg,bb)>110 else (rr,gg,bb,aa) for rr,gg,bb,aa in qa.pixel_data(patch)])
                patch=quantize(patch,pal)
            complete=blank();complete.paste(patch,(target[0]+shift[0],target[1]+shift[1]));complete.alpha_composite(vis)
            hid=complete.copy();hidden_mask=ImageChops.subtract(complete.getchannel('A'),vis.getchannel('A'))
            if name in ['head','tail']:
                # These reference parts already have full outer geometry; repair only
                # the covered attachment, not a second generated ear or tail edge.
                hidden_mask=ImageChops.multiply(hidden_mask,ref.getchannel('A'))
            hid.putalpha(hidden_mask)
            complete=hid.copy();complete.alpha_composite(vis);hidden[name]=hid
            for suffix,im in [('visible',vis),('hidden',hid),('complete',complete)]:im.save(folder/(name+'-'+suffix+'.png'))
            pivot=((target[0]+target[2])//2+shift[0],target[1]+3+shift[1])
            if name=='head':pivot=((target[0]+target[2])//2+shift[0],target[3]-5+shift[1])
            if name=='tail':
                root={'south':(27,67),'southwest':(51,50),'west':(63,53),'northwest':(59,67),'north':(27,56),'northeast':(35,64),'east':(37,56),'southeast':(32,56)}[d]
                pivot=(root[0]+shift[0],root[1]+shift[1])
            rig['parts'][name]={'pivot':pivot,'target_rect':target,'visible_pixels':sum(a>0 for a in vis.getchannel('A').getdata()),'hidden_pixels':sum(a>0 for a in hid.getchannel('A').getdata())}
        # Resolve residual edge pixels at the manually mapped part boundaries.
        # Torso ownership is limited to its observed chest/back/belly region;
        # outlying ear/tail/paw contour pixels follow the closest mapped cutout.
        tx0,ty0,tx1,ty1=sp['torso'];sx,sy=shift
        points={n:[(x,y) for y in range(SIZE) for x in range(SIZE) if visible[n].getpixel((x,y))[3]] for n in PARTS if n!='torso'}
        orphan_count=0
        for y in range(SIZE):
            for x in range(SIZE):
                color=visible['torso'].getpixel((x,y))
                if not color[3] or tx0+sx-2<=x<=tx1+sx+2 and ty0+sy-2<=y<=ty1+sy+2:continue
                candidates={n:min((x-a)**2+(y-b)**2 for a,b in ps) for n,ps in points.items() if ps}
                owner=min(candidates,key=candidates.get)
                visible[owner].putpixel((x,y),color);visible['torso'].putpixel((x,y),(0,0,0,0));orphan_count+=1
        # The ivory back/chest marking is torso-owned; paw highlights stay on paws.
        for name in ['fore_left','fore_right','hind_left','hind_right']:
            foot_bottom=rig['parts'][name]['target_rect'][3]+sy
            for y in range(SIZE):
                for x in range(SIZE):
                    color=visible[name].getpixel((x,y))
                    if color[3] and max(color[:3])>115 and y<foot_bottom-5:
                        visible['torso'].putpixel((x,y),color);visible[name].putpixel((x,y),(0,0,0,0))
        remaining={(x,y) for y in range(SIZE) for x in range(SIZE) if visible['torso'].getpixel((x,y))[3]};groups=[]
        while remaining:
            seed=remaining.pop();queue=[seed];group={seed}
            while queue:
                x,y=queue.pop()
                for dx in [-1,0,1]:
                    for dy in [-1,0,1]:
                        q=(x+dx,y+dy)
                        if q in remaining:remaining.remove(q);group.add(q);queue.append(q)
            groups.append(group)
        if groups:
            main=max(groups,key=len)
            for group in groups:
                if group is main:continue
                for x,y in group:
                    candidates={n:min((x-a)**2+(y-b)**2 for a,b in ps) for n,ps in points.items() if ps}
                    owner=min(candidates,key=candidates.get);visible[owner].putpixel((x,y),visible['torso'].getpixel((x,y)));visible['torso'].putpixel((x,y),(0,0,0,0))
        for name in PARTS:
            visible[name].save(folder/(name+'-visible.png'));complete=hidden[name].copy();complete.alpha_composite(visible[name]);complete.save(folder/(name+'-complete.png'))
        rig['boundary_pixels_reassigned']=orphan_count
        rebuilt=blank()
        for im in hidden.values():rebuilt.alpha_composite(im)
        for im in visible.values():rebuilt.alpha_composite(im)
        visible_reconstruction=blank()
        for im in visible.values():visible_reconstruction.alpha_composite(im)
        assert visible_reconstruction.tobytes()==ref.tobytes()
        rebuilt.save(folder/'reconstructed.png');diff=ImageChops.difference(rebuilt,ref);diff.save(folder/'difference.png');Image.blend(rebuilt,ref,.5).save(folder/'overlay.png')
        qa.write_json(folder/'rig.json',rig)
        extra=sum(a==0 and b>0 for a,b in zip(ref.getchannel('A').getdata(),rebuilt.getchannel('A').getdata()))
        reviews[d]={'visible_reconstruction_exact':True,'additional_hidden_silhouette_pixels':extra,'status':'REVIEW'}
        for row,im in enumerate([ref,rebuilt,visible_reconstruction]):overview.paste(im,(col*128,row*148+20),im)
        text.text((col*128+4,4),d,fill='white')
    overview.save(out/'reconstruction-review.png');qa.write_json(out/'review.json',reviews);return out

COUNTS={'idle':8,'walk':12,'run':10,'attack':14,'hit':6,'death':16}
TIMES={'idle':[200]*8,'walk':[80]*12,'run':[60]*10,'attack':[100,90,90,70,60,50,50,50,60,70,80,80,80,70],'hit':[60,60,80,80,80,60],'death':[90]*16}

def pose(clip,f,d,rig):
    fx,fy=VECTOR[d];n=COUNTS[clip];t=math.tau*f/n;result={};height=0
    if clip=='run':height=[0,0,2,4,6,4,2,0,0,0][f]
    bob=0
    if clip=='idle':bob=[0,0,-1,-1,-1,-1,0,0][f]
    elif clip=='walk':bob=round(-.8*(1-math.cos(2*t)))
    elif clip=='run':bob=round(1.5*math.cos(t))
    for name in PARTS:
        dx=dy=angle=0
        if name in ['head','torso','tail']:dy=bob
        if clip=='idle' and name=='tail':angle=round(3*math.sin(t))
        if clip in ['walk','run']:
            if name.startswith(('fore','hind')):
                if clip=='walk':offset={'fore_left':0,'fore_right':math.pi,'hind_left':math.pi/2,'hind_right':math.pi*1.5}[name]
                else:offset={'fore_left':0,'fore_right':.3,'hind_left':math.pi,'hind_right':math.pi+.3}[name]
                ph=t+offset;stride=math.cos(ph);lift=max(0,math.sin(ph));speed=1 if clip=='walk' else 1.6
                dx=round(fx*3*stride*speed);dy=round(fy*2*stride-(2 if clip=='walk' else 5)*lift)
                angle=round(-fx*(12 if clip=='walk' else 23)*stride)
            elif name=='tail':angle=round((4 if clip=='walk' else 8)*math.sin(t-.6))
            elif name=='head':angle=round(fx*2*math.sin(t))
        if clip=='attack':
            lean=[0,-1,-2,-2,0,3,6,6,4,2,1,0,0,0][f]
            if name=='head':dx=round(fx*lean);dy=round(fy*lean*.4);angle=round(-fx*lean*2)
            elif name=='torso':dx=round(fx*lean*.4);dy=round(abs(lean)*.25)
            elif name=='tail':angle=round(fx*lean*2)
            elif name.startswith('fore'):dx=round(fx*lean*.6);dy=-round(max(0,lean)*.6);angle=round(-fx*lean*3)
            else:angle=round(fx*lean)
        if clip=='hit':
            recoil=[0,2,4,3,1,0][f]
            if name in ['head','torso','tail']:dx=-round(fx*recoil);dy=-round(fy*recoil*.5)
            if name=='head':angle=round(fx*recoil*3)
        if clip=='death':
            q=min(1,max(0,(f-1)/12));q=q*q*(3-2*q);side=fx if abs(fx)>.1 else 1
            if name=='torso':dy=round(14*q);angle=round(-side*8*q)
            elif name=='head':dy=round(14*q);angle=round(-side*52*q)
            elif name=='tail':dy=round(14*q);angle=round(side*66*q)
            else:dy=round(5*q);angle=round(side*(52 if name.startswith('fore') else -48)*q)
        result[name]={'translation':[dx,dy],'angle_degrees':angle,'pivot':rig['parts'][name]['pivot']}
    return {'parts':result,'visual_height_px':height,'frame':f,'phase_fraction':f/n}

def transform_part(im,tr):
    out=blank((160,160));out.paste(im,(16,16));pivot=tuple(v+16 for v in tr['pivot'])
    if tr['angle_degrees']:out=out.rotate(tr['angle_degrees'],Image.Resampling.NEAREST,center=pivot)
    moved=blank((160,160));moved.alpha_composite(out,tuple(tr['translation']));return moved

def build(work,sources,out):
    gate=json.loads((sources/'source-review.json').read_text())
    if gate['status']!='agent_reviewed':raise ValueError('source review missing')
    for rel,hash_value in gate['hashes'].items():
        if qa.digest(sources/rel)!=hash_value:raise ValueError('reviewed sources changed')
    out=qa.new_target(out);shutil.copytree(sources,out/'sources');summaries={}
    palette=Image.open(sources/'palette.png').getpalette();allowed=[palette[i:i+3] for i in range(0,96,3)]
    for clip,count in COUNTS.items():
        root=out/clip;root.mkdir();directions={};times=TIMES[clip]
        contact=Image.new('RGB',(count*160,8*178),(65,68,75));draw=ImageDraw.Draw(contact)
        for row,d in enumerate(DIRS):
            rig=json.loads((sources/d/'rig.json').read_text());parts={name+'_'+kind:Image.open(sources/d/(name+'-'+kind+'.png')).convert('RGBA') for kind in ['hidden','visible'] for name in PARTS}
            folder=root/d;folder.mkdir();(folder/'layers').mkdir();(folder/'hd').mkdir();frames=[];previews=[];poses=[]
            order=['hind_right','fore_right','tail','torso','hind_left','fore_left','head'] if d not in ['north','northeast','northwest'] else ['head','fore_right','fore_left','hind_right','torso','hind_left','tail']
            for f in range(count):
                p=pose(clip,f,d,rig);layers={}
                for kind in ['hidden','visible']:
                    for name in order:
                        key=name+'_'+kind;part=parts[key]
                        if clip=='death' and f>=8 and name=='head':
                            part=part.copy();dark=min(allowed,key=lambda c:sum((a-b)**2 for a,b in zip(c,[32,29,36])))
                            part.putdata([(*dark,a) if a and min(r,g,b)>140 else (r,g,b,a) for r,g,b,a in qa.pixel_data(part)])
                        layers[key]=transform_part(part,p['parts'][name])
                frame=blank((160,160))
                for key,im in layers.items():frame.alpha_composite(im);im.save(folder/'layers'/f'{f:02d}-{key}.png')
                frame.save(folder/f'frame_{f:02d}.png');frame.resize((640,640),Image.Resampling.NEAREST).save(folder/'hd'/f'frame_{f:02d}.png');frames.append(frame)
                preview=Image.new('RGBA',(160,160),(65,68,75,255));preview.alpha_composite(frame,(0,-p['visual_height_px']));previews.append(preview)
                contact.paste(preview,(f*160,row*178+18));p['layer_order']=list(layers);p['duration_ms']=times[f];poses.append(p)
            draw.text((row%2*0+4,row*178+3),d,fill='white')
            sheet=blank((count*160,160))
            for f,im in enumerate(frames):sheet.paste(im,(f*160,0))
            sheet.save(folder/'sheet.png');sheet.resize((count*640,640),Image.Resampling.NEAREST).save(folder/'hd'/'sheet.png')
            previews[0].save(folder/'preview.png',save_all=True,append_images=previews[1:],duration=times,loop=0,disposal=0,blend=0);verify_preview(folder/'preview.png',previews,times)
            qa.write_json(folder/'poses.json',poses)
            directions[d]={'frames':[f'{d}/frame_{f:02d}.png' for f in range(count)],'sheet':f'{d}/sheet.png','preview':f'{d}/preview.png'}
            summaries[clip+'/'+d]={'frames':count,'unique_poses':len({im.tobytes() for im in frames}),'duration_ms':sum(times)}
        contact.save(root/'contact.png');primary={v for spec in directions.values() for v in spec['frames']+[spec['sheet']]}
        extras=[str(p.relative_to(root)) for p in root.rglob('*') if p.is_file() and str(p.relative_to(root)) not in primary]
        qa.write_json(root/'manifest.json',{'schema_version':1,'character':'fox','animation':clip,'expected_directions':DIRS,'frame_size':[160,160],'pivot':[80,120],'frame_count':count,'durations_ms':times,'loop':clip in ['idle','walk','run'],'allowed_alpha':[0,255],'palette':allowed,'directions':directions,'extra_files':extras,'ground_shadow':False,'height_rule':'run height in poses only; apply exactly once in presentation'})
    qa.write_json(out/'library.json',{'character':'fox','directions':DIRS,'frame_size':[160,160],'pivot':[80,120],'timing_ms':TIMES,'height_px':{c:[pose(c,i,'south',json.loads((sources/'south/rig.json').read_text()))['visual_height_px'] for i in range(n)] for c,n in COUNTS.items()},'summaries':summaries,'status':'candidate; visual review required','neutral_tameable':'design role only, no AI implementation'})
    shutil.copy2(__file__,out/'fox.py');return out

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('command',choices=['prepare','build']);p.add_argument('--work',type=Path,required=True);p.add_argument('--sources',type=Path);p.add_argument('--output',type=Path,required=True);a=p.parse_args();print(prepare(a.work,a.output) if a.command=='prepare' else build(a.work,a.sources,a.output))
