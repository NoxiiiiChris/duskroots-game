#!/usr/bin/env python3
"""Slime-specific deterministic authoring adapter; candidate-only, no activation.

Uses the existing qa.py contract. The source atlas is snapshotted, never edited.
Native raster is an explicitly chosen reconstruction, not a recovered original grid.
"""
import argparse
import hashlib
import json
import math
import re
from pathlib import Path
import shutil
from PIL import Image, ImageDraw, ImageChops, __version__ as PIL_VERSION
import qa

DIRS = ['south','southwest','west','northwest','north','northeast','east','southeast']
CENTERS = [247,416,584,754,922,1090,1260,1428]
FULL = [108,298,490,679,867,1060,1247,1440]
PALETTE = [0,12,20,28,36,44,52,64,80,100,124,152,184,216,248]
SIZE = 96
ANCHOR = [48,72]
EYES = {'south':[(37,56,40,64),(57,56,60,64)],
        'southwest':[(27,55,29,62),(40,56,43,64)],
        'west':[(26,55,29,63)],'northwest':[],'north':[], 'northeast':[],
        'east':[(67,55,70,63)],'southeast':[(53,56,56,64),(67,55,69,62)]}

def save_json(path,value):
    path.parent.mkdir(parents=True,exist_ok=True)
    qa.write_json(path,value)

def empty(): return Image.new('RGBA',(SIZE,SIZE))

def raster(im, factor=2):
    # Explicit alpha classification, never a black/color key. Grayscale is fixed,
    # shared across the entire library; no per-frame histogram normalization.
    im=im.resize((round(im.width/factor),round(im.height/factor)),Image.Resampling.NEAREST)
    result=Image.new('RGBA',im.size)
    result.putdata([(v,v,v,255) if a>=160 else (0,0,0,0)
                    for r,g,b,a in qa.pixel_data(im)
                    for v in [min(PALETTE,key=lambda x:abs(x-(r+g+b)/3))]])
    return result

def registered(im, width=None, height=None):
    bbox=im.getbbox()
    if not bbox: raise ValueError('empty source part')
    part=im.crop(bbox)
    if width is not None: part=part.resize((width,height),Image.Resampling.NEAREST)
    out=empty(); out.paste(part,(48-part.width//2,73-part.height)); return out

def compose(parts):
    out=empty()
    for name in ['outline','body','hem','eyes']:
        if name not in parts: continue
        out.alpha_composite(parts[name])
    return out

def outline_layer(frame):
    """One native pixel, four-connected external black rim; retain source pixels."""
    alpha=frame.getchannel('A'); expanded=Image.new('L',frame.size)
    for dx,dy in [(-1,0),(1,0),(0,-1),(0,1)]:
        shifted=Image.new('L',frame.size);shifted.paste(alpha,(dx,dy))
        expanded=ImageChops.lighter(expanded,shifted)
    outside=alpha.copy();ImageDraw.floodfill(outside,(0,0),128)
    outside=outside.point(lambda v:255 if v==128 else 0)
    rim=empty();rim.putalpha(ImageChops.multiply(ImageChops.subtract(expanded,alpha),outside));return rim

TIMING = {'idle':[175]*8,'walk':[80,70,45,50,60,75,65,45,50,60,70,80],
          'attack':[100,100,100,100,45,45,65,75,65,45,60,60,60,60,60,60],
          'death':[85]*16}
HEIGHT = {'idle':[0]*8,'walk':[0,0,1,5,9,11,8,3,0,0,0,0],
          'attack':[0,0,0,0,2,10,19,22,15,5,0,0,0,0,0,0],'death':[0]*16}
MOVE = {'idle':[0]*8,'walk':[0,0,.3,1,1,1,1,.7,.1,0,0,0],
        'attack':[0,0,0,0,.3,1,1,1,1,.8,.2,0,0,0,0,0],'death':[0]*16}
HEIGHT_SCALE = {'idle':[1,.99,.97,.95,.945,.955,.975,.995],
                'walk':[1,.82,.98,1.18,1.12,1.03,.99,.90,.74,.84,1.025,1],
                'attack':[1,.89,.76,.68,.92,1.24,1.11,.94,.89,.70,.58,.74,.88,.96,1.02,1]}

def pose_data(clip,i,direction):
    sideways={'south':0,'southwest':-.7,'west':-1,'northwest':-.7,
              'north':0,'northeast':.7,'east':1,'southeast':.7}[direction]
    h=HEIGHT_SCALE.get(clip,[1]*16)[i]
    attack_lean=[0,0,-1,-2,0,3,6,8,8,4,0,-1,0,0,0,0]
    walk_lean=[0,-.3,0,1,2,2,1,0,-1,-.5,0,0]
    lean=sideways*(attack_lean[i] if clip=='attack' else walk_lean[i] if clip=='walk' else 0)
    return {'height_scale':h,'spread':(1/math.sqrt(h)-1)*.9,'lean':lean,
            'tip_lag':(math.sin(i*math.tau/len(TIMING[clip])-.7)*(.6 if clip=='idle' else 1.5)) if clip!='death' and i not in [0,len(TIMING[clip])-1] else 0,
            'eye_tension':.75 if clip=='attack' and 1<=i<=8 else 1,
            'direction':direction,'frame':i,'clip':clip}

def warp(part,p):
    out=empty();src=part.load();dst=out.load()
    height=44*p['height_scale']
    for y in range(max(0,int(73-height)-3),76):
        u=max(0,min(1,(73-y)/max(1,height)))
        # Non-affine mass distribution: shoulders and basal bulge react differently.
        width=1+p['spread']*(.6+1.2*math.sin(math.pi*u))
        shift=p['lean']*u*u + p['tip_lag']*u**5
        sy=round(73-(73-y)/p['height_scale'])
        for x in range(8,88):
            sx=round(48+(x-48-shift)/width)
            if 0<=sx<SIZE and 0<=sy<SIZE: dst[x,y]=src[sx,sy]
    return out

# Independently authored contour keys, indexed around the perimeter. Collapsing
# apex folds left, shoulders spread at different rates; final puddle is asymmetric.
DEATH_KEYS = {
    2:[(-25,0),(-25,-12),(-22,-26),(-15,-37),(-6,-42),(5,-41),(16,-34),(23,-21),(26,-7),(24,2),(12,3),(-8,3)],
    5:[(-28,0),(-26,-10),(-24,-20),(-18,-27),(-12,-29),(-4,-23),(12,-23),(26,-14),(29,-5),(27,3),(13,4),(-9,4)],
    8:[(-31,0),(-31,-6),(-26,-10),(-20,-14),(-13,-17),(-5,-12),(14,-13),(28,-9),(32,-3),(28,4),(13,5),(-12,4)],
    11:[(-34,0),(-34,-4),(-29,-6),(-21,-8),(-14,-9),(-4,-7),(15,-8),(30,-5),(35,-1),(30,4),(13,5),(-14,4)],
    14:[(-36,0),(-34,-3),(-29,-5),(-20,-6),(-13,-7),(-4,-5),(16,-6),(31,-4),(36,0),(30,4),(12,5),(-15,4)],
    15:[(-36,0),(-34,-3),(-29,-5),(-20,-6),(-13,-7),(-4,-5),(16,-6),(31,-4),(36,0),(30,4),(12,5),(-15,4)]}

def collapse(parts,i,direction):
    if i<2:
        p={'height_scale':1-.045*i,'spread':.025*i,'lean':-.5*i,'tip_lag':-i}
        layers={k:warp(v,p) for k,v in parts.items()};return compose(layers),layers
    low=max(k for k in DEATH_KEYS if k<=i);high=min(k for k in DEATH_KEYS if k>=i)
    t=0 if low==high else (i-low)/(high-low)
    poly=[(48+round(a[0]+(b[0]-a[0])*t),70+round(a[1]+(b[1]-a[1])*t)) for a,b in zip(DEATH_KEYS[low],DEATH_KEYS[high])]
    # Round authored corner transitions on the integer grid, without alpha smoothing.
    rounded=[]
    for j,b in enumerate(poly):
        a=poly[j-1];c=poly[(j+1)%len(poly)]
        start=((a[0]+b[0])/2,(a[1]+b[1])/2);end=((b[0]+c[0])/2,(b[1]+c[1])/2)
        for t2 in [0,.25,.5,.75]:
            rounded.append(tuple(round((1-t2)**2*start[k]+2*(1-t2)*t2*b[k]+t2*t2*end[k]) for k in [0,1]))
    poly=rounded
    mask=Image.new('L',(SIZE,SIZE));md=ImageDraw.Draw(mask);md.polygon(poly,fill=255)
    out=empty();pd=out.load();src=parts['body'];bbox=mask.getbbox()
    # Material is sampled from the direction's own full body, with no random texture.
    for y in range(bbox[1],bbox[3]):
        xs=[x for x in range(bbox[0],bbox[2]) if mask.getpixel((x,y))]
        for x in xs:
            u=(x-xs[0])/max(1,xs[-1]-xs[0]);v=(y-bbox[1])/max(1,bbox[3]-bbox[1]-1)
            sy=round(30+v*42)
            source_xs=[xx for xx in range(SIZE) if src.getpixel((xx,sy))[3]]
            sx=round(source_xs[0]+u*(source_xs[-1]-source_xs[0])) if source_xs else 48
            color=src.getpixel((sx,sy))
            if color[3]==0: color=(36,36,36,255)
            pd[x,y]=color
    # Deliberate rim clusters and folding ledge, with a stable dark interior.
    dr=ImageDraw.Draw(out);dr.line(poly+[poly[0]],fill=(80,80,80,255),width=1)
    if i>=5:
        yy=bbox[1]+max(2,(bbox[3]-bbox[1])//3)
        dr.line([(29,yy+2),(33,yy),(39,yy)],fill=(124,124,124,255),width=1)
        dr.line([(39,yy+2),(45,yy+3),(51,yy+2)],fill=(44,44,44,255),width=1)
    eyes=empty()
    if i<8:
        ed=ImageDraw.Draw(eyes)
        for x0,y0,x1,y1 in EYES[direction]:
            yy=round(58+(i-2)*2)
            ed.rectangle((x0,yy,x1-1,yy+max(0,6-i)),fill=(248,248,248,255))
        eyes.putalpha(ImageChops.multiply(eyes.getchannel('A'),mask))
    layers={'body':out,'hem':empty(),'eyes':eyes}
    return compose(layers),layers

def preview_frame(frame,height,bg=(74,77,84,255)):
    out=Image.new('RGBA',(SIZE,SIZE),bg)
    out.alpha_composite(frame,(0,-round(height)))
    return out

def build(sources,output,directions_to_build=None):
    selected=directions_to_build or DIRS
    if any(d not in DIRS for d in selected) or len(selected)!=len(set(selected)): raise ValueError('invalid directions')
    review=json.loads((sources/'source-review.json').read_text())
    if review.get('status')!='agent_source_review_passed': raise ValueError('Source review is required')
    for rel,h in review['hashes'].items():
        if qa.digest(qa.safe_path(sources,rel))!=h: raise ValueError('source changed after review')
    output=qa.new_target(output);shutil.copytree(sources,output/'sources')
    all_hashes={};summaries={}
    for clip,times in TIMING.items():
        root=output/clip;root.mkdir();extras=[];directions={}
        contact=Image.new('RGB',(len(times)*SIZE,len(selected)*(SIZE+18)),(74,77,84));cd=ImageDraw.Draw(contact)
        for row,direction in enumerate(selected):
            parts={k:Image.open(sources/direction/f'{k}.png').convert('RGBA') for k in ['body','hem','eyes']}
            folder=root/direction;folder.mkdir();(folder/'layers').mkdir();(folder/'hd').mkdir()
            frames=[];poses=[];previews=[]
            for i in range(len(times)):
                pose=pose_data(clip,i,direction)
                if clip=='death': frame,layers=collapse(parts,i,direction)
                else:
                    layers={k:warp(v,pose) for k,v in parts.items()}
                    if pose['eye_tension']!=1:
                        eye=layers['eyes'];b=eye.getbbox()
                        if b:
                            shortened=eye.crop(b).resize((b[2]-b[0],max(1,round((b[3]-b[1])*pose['eye_tension']))),Image.Resampling.NEAREST)
                            layers['eyes']=empty();layers['eyes'].paste(shortened,(b[0],b[1]))
                    frame=compose(layers)
                layers['outline']=outline_layer(frame)
                frame=compose(layers)
                frame.save(folder/f'frame_{i:02d}.png')
                frame.resize((SIZE*4,SIZE*4),Image.Resampling.NEAREST).save(folder/'hd'/f'frame_{i:02d}.png')
                for k,im in layers.items(): im.save(folder/'layers'/f'{i:02d}-{k}.png')
                assert compose(layers).tobytes()==frame.tobytes()
                poses.append(pose);frames.append(frame)
                previews.append(preview_frame(frame,HEIGHT[clip][i]))
                contact.paste(previews[-1],(i*SIZE,row*(SIZE+18)+18))
            cd.text((4,row*(SIZE+18)+3),direction,fill='white')
            sheet=Image.new('RGBA',(len(times)*SIZE,SIZE))
            for i,im in enumerate(frames):sheet.paste(im,(i*SIZE,0))
            sheet.save(folder/'sheet.png');sheet.resize((sheet.width*4,SIZE*4),Image.Resampling.NEAREST).save(folder/'hd'/'sheet.png')
            previews[0].save(folder/'preview.png',save_all=True,append_images=previews[1:],duration=times,loop=0,disposal=0,blend=0)
            save_json(folder/'poses.json',poses)
            directions[direction]={'frames':[f'{direction}/frame_{i:02d}.png' for i in range(len(times))], 'sheet':f'{direction}/sheet.png'}
            summaries[clip+'_'+direction]={'frames':len(frames),'distinct_poses':len({im.tobytes() for im in frames}),
                'duration_ms':sum(times),'loop':clip in ['idle','walk'], 'layer_recomposition_equal':True}
        contact.save(root/'contact.png')
        extras=[str(p.relative_to(root)) for p in root.rglob('*') if p.is_file() and str(p.relative_to(root)) not in {v for d in directions.values() for v in d['frames']+[d['sheet']]}]
        save_json(root/'manifest.json',{'schema_version':1,'character':'slime','animation':clip,'expected_directions':selected,
            'directions':directions,'frame_size':[SIZE,SIZE],'pivot':ANCHOR,'frame_count':len(times),
            'durations_ms':times,'loop':clip in ['idle','walk'],'allowed_alpha':[0,255],
            'palette':[[v,v,v] for v in PALETTE],'extra_files':extras,
            'height_px':HEIGHT[clip],'movement_weights':MOVE[clip],
            'events':({'anticipation':0,'takeoff':400,'active_start':630,'impact':740,'active_end':800,'recovery_end':sum(times)} if clip=='attack' else {}),
            'presentation':{'jump_height':'visual only; applied once by controller; PNGs contain deformation only',
                            'preview_apng':'exact millisecond timing, loops for inspection; one-shots still non-looping in runtime'}})
    shutil.copy2(Path(__file__),output/'slime.py')
    save_json(output/'library.json',{'schema_version':1,'character':'slime','frame_size':[SIZE,SIZE],'pivot':ANCHOR,
        'directions':selected,'timing_ms':TIMING,'height_px':HEIGHT,'movement_weights':MOVE,
        'events':{'attack':{'anticipation':0,'takeoff':400,'active_start':630,'impact':740,'active_end':800,'recovery_end':sum(TIMING['attack'])}},
        'summaries':summaries,'status':'candidate; pending animation visual review','source_review_sha256':qa.digest(sources/'source-review.json')})
    template=Path(__file__).with_name('slime-review.html')
    shutil.copy2(template,output/'slime-review.html')
    (output/'index.html').write_text(template.read_text().replace('__DATA__',(output/'library.json').read_text()))
    all_hashes={str(p.relative_to(output)):qa.digest(p) for p in output.rglob('*') if p.is_file()}
    save_json(output/'hashes.json',all_hashes)
    return output

def install_lab(library,project,version='v1'):
    """Install only into an isolated lab resource namespace; never promote registry."""
    data=json.loads((library/'library.json').read_text())
    if data['directions']!=DIRS: raise ValueError('all eight directions required')
    for clip in TIMING:
        report=qa.check(library/clip)
        if report['technical_status']!='PASS': raise ValueError('technical QA failed: '+clip)
    if not re.fullmatch(r'v[1-9][0-9]*',version): raise ValueError('invalid version')
    target=project/'game/assets/runtime/creatures/slime'/version
    if target.exists(): raise ValueError('lab version already exists; never overwrite')
    target.mkdir(parents=True)
    records={}
    for clip in TIMING:
        for direction in DIRS:
            dest=target/clip/direction;dest.mkdir(parents=True)
            for i in range(len(TIMING[clip])):
                name=f'frame_{i:02d}.png';src=library/clip/direction/name
                shutil.copy2(src,dest/name)
                assert qa.digest(src)==qa.digest(dest/name)
                records[str((dest/name).relative_to(project))]=qa.digest(src)
    shutil.copy2(library/'library.json',target/'library.json')
    save_json(target/'lab-provenance.json',{'status':'isolated_lab_candidate','main_world_activation':False,
        'visual_approval':False,'source':str(library.resolve()),'frame_hashes':records,
        'shadow':'no authored shadow; game shader owns ground shadow',
        'restore':'Only newly created manifest-listed paths belong to this lab. No registry or main scene was replaced.'})
    return target

def prepare(source,output):
    output=qa.new_target(output)
    shutil.copy2(source,output/'original.png')
    assert qa.digest(source)==qa.digest(output/'original.png')
    original=Image.open(source).convert('RGBA')
    sheet=Image.new('RGB',(8*288,320),(92,94,99)); draw=ImageDraw.Draw(sheet)
    evidence={}
    for i,direction in enumerate(DIRS):
        dest=output/direction;dest.mkdir()
        cx=CENTERS[i]
        # Separate original body parts provide the complete material under the face.
        crop=original.crop((cx-59,355,cx+59,443)); crop.save(dest/'original-body-crop.png')
        native=raster(crop)
        # Independent complete view anchors the reconstruction dimensions.
        refcrop=original.crop((FULL[i]-72,98,FULL[i]+72,203))
        refcrop.save(dest/'original-full-crop.png')
        ref=registered(raster(refcrop));ref.save(dest/'independent-reference.png')
        body=registered(native,52,44)
        # Lower perimeter is a complete surface on the original body; a local
        # overlap layer preserves registration without stacking two whole bodies.
        hem=empty();hem.paste(body.crop((0,67,SIZE,73)),(0,67))
        eyes=empty();ed=ImageDraw.Draw(eyes)
        for box in EYES[direction]: ed.rectangle((box[0],box[1],box[2]-1,box[3]-1),fill=(248,248,248,255))
        parts={'body':body,'hem':hem,'eyes':eyes}
        for name,im in parts.items(): im.save(dest/f'{name}.png')
        pose=compose(parts);pose.save(dest/'reference-pose.png')
        assert compose({k:Image.open(dest/f'{k}.png') for k in parts}).tobytes()==pose.tobytes()
        overlay=Image.blend(ref,pose,.5);overlay.save(dest/'overlay.png')
        ImageChops.difference(ref,pose).save(dest/'difference.png')
        for factor in [2,3]:
            raster(crop,factor).resize((236,172),Image.Resampling.NEAREST).save(dest/f'grid-{factor}-probe.png')
        for j,im in enumerate([ref,pose,body]):
            bg=Image.new('RGBA',im.size,(92,94,99,255));bg.alpha_composite(im)
            sheet.paste(bg.resize((96,96),Image.Resampling.NEAREST),(i*288+j*96,24))
        big=Image.new('RGBA',pose.size,(38,40,46,255));big.alpha_composite(pose)
        sheet.paste(big.resize((192,192),Image.Resampling.NEAREST),(i*288+48,124))
        draw.text((i*288+8,6),direction+' | reference / parts / body',fill='white')
        evidence[direction]={'source_body_crop':[cx-59,355,cx+59,443],
            'source_full_crop':[FULL[i]-72,98,FULL[i]+72,203],
            'body_native_dimensions':[52,44], 'eye_rectangles':EYES[direction],
            'layers':['body','hem','eyes'],'part_recomposition_pixel_equal':True,
            'visual_status':'REVIEW','deviations':['body part registered to common 52x44 scale',
                'face layout corrected from camera-relative brief; NW/N/NE fully occluded',
                'decorative floating bubbles omitted; body contour retained'],
            'hashes':{p.name:qa.digest(p) for p in dest.glob('*.png')}}
    sheet.save(output/'reference-review.png')
    save_json(output/'source-contract.json',{'source_sha256':qa.digest(source),'source_size':list(original.size),
        'native_source_grid':'unknown: antialiased irregular source; 2px working sample compared with 3px',
        'chosen_raster':'96x96 native cell, body 52x44; 4x integer NN HD only',
        'source_alpha':{'zero':sum(p[3]==0 for p in qa.pixel_data(original)),
            'opaque':sum(p[3]==255 for p in qa.pixel_data(original))},
        'alpha_threshold':160,'allowed_alpha':[0,255],'palette':PALETTE,'pivot':ANCHOR,
        'directions':evidence,'tools':{'Pillow':PIL_VERSION,'adapter_sha256':qa.digest(Path(__file__))}})
    return output

def main():
    p=argparse.ArgumentParser(description=__doc__);sub=p.add_subparsers(dest='command',required=True)
    a=sub.add_parser('prepare');a.add_argument('--source',type=Path,required=True);a.add_argument('--output',type=Path,required=True)
    a=sub.add_parser('build');a.add_argument('--sources',type=Path,required=True);a.add_argument('--output',type=Path,required=True);a.add_argument('--direction',action='append')
    a=sub.add_parser('install-lab');a.add_argument('--library',type=Path,required=True);a.add_argument('--project',type=Path,required=True);a.add_argument('--version',default='v1')
    a=p.parse_args()
    if a.command=='prepare': print(prepare(a.source,a.output))
    elif a.command=='build': print(build(a.sources,a.output,a.direction))
    elif a.command=='install-lab': print(install_lab(a.library,a.project,a.version))

if __name__=='__main__':main()
