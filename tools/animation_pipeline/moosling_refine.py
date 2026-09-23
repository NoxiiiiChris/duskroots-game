#!/usr/bin/env python3
"""Moosling: existing rig, individual clip counts, 85-percent raster and outline."""
import argparse
import json
import math
import shutil
from pathlib import Path
from PIL import Image, ImageDraw
import qa
from slime import outline_layer
from scale_export import verify_preview

def scaled(im):
    # 112 * .85 = 95.2, rounded to 95 pixels in a 96-pixel padded cell.
    out=Image.new('RGBA',(96,96))
    out.paste(im.resize((95,95),Image.Resampling.NEAREST),(0,0))
    return out

def transformed(im,dx,dy,angle,pivot):
    if angle:im=im.rotate(angle,Image.Resampling.NEAREST,center=pivot)
    out=Image.new('RGBA',(112,112));out.alpha_composite(im,(dx,dy));return out

def build(source,output):
    output=qa.new_target(output)
    shutil.copytree(source/'parts',output/'source-parts')
    source_hashes={str(p.relative_to(source)):qa.digest(p) for p in (source/'parts').rglob('*') if p.is_file()}
    summaries={}
    for clip,count,ms in [('idle',8,300),('walk',12,80)]:
        original=json.loads((source/clip/'manifest.json').read_text())
        target=output/clip;target.mkdir();directions={};extras=[]
        contact=Image.new('RGB',(96*count,114*8),(60,64,70));draw=ImageDraw.Draw(contact)
        for row,direction in enumerate(original['expected_directions']):
            rig=json.loads((output/'source-parts'/direction/'composition.json').read_text())
            names=rig['layer_order'];parts={n+'_'+kind:Image.open(output/'source-parts'/direction/(n+'_'+kind+'.png')).convert('RGBA') for kind in ['hidden','visible'] for n in names}
            base=Image.new('RGBA',(112,112))
            for im in parts.values():base.alpha_composite(im)
            reference=source/'idle'/direction/'frames/frame_00.png'
            assert base.tobytes()==Image.open(reference).convert('RGBA').tobytes(),direction+' source reconstruction'
            q=output/'reference'/direction;q.mkdir(parents=True,exist_ok=True)
            shutil.copy2(reference,q/'original.png');base.save(q/'reconstructed.png');source_hashes[str(reference.relative_to(source))]=qa.digest(reference)
            folder=target/direction;(folder/'frames').mkdir(parents=True);(folder/'layers').mkdir()
            frames=[];poses=[]
            for f in range(count):
                t=f*math.tau/count;transforms={};layers={}
                for name in names:
                    dx=dy=angle=0
                    if clip=='idle':
                        if name in ('head','torso','arm_left','arm_right'):dy=-[0,0,1,1,1,1,1,0][f]
                    else:
                        fx,fy=rig['forward']
                        if name in ('head','torso','arm_left','arm_right'):dx=round(.6*math.sin(t))
                        if name.startswith('leg'):
                            phase=t+(0 if name=='leg_left' else math.pi);stride=math.cos(phase);lift=max(0,-math.sin(phase))
                            dx=round(fx*2*stride);dy=round(fy*1.5*stride-2*lift);angle=round(-fx*4*lift)
                        if name.startswith('arm'):
                            sign=1 if name=='arm_left' else -1
                            dx+=round(-sign*fx*math.cos(t));dy=round(-sign*fy*.75*math.cos(t));angle=round(sign*2*math.cos(t))
                    transforms[name]={'translation':[dx,dy],'angle':angle,'pivot':rig['parts'][name]['attachment']}
                for key,part in parts.items():
                    n=key.rsplit('_',1)[0];tr=transforms[n]
                    layers[key]=scaled(transformed(part,*tr['translation'],tr['angle'],tuple(tr['pivot'])))
                frame=Image.new('RGBA',(96,96))
                for im in layers.values():frame.alpha_composite(im)
                outline=outline_layer(frame);outlined=outline.copy();outlined.alpha_composite(frame)
                layers={'outline':outline,**layers}
                rebuilt=Image.new('RGBA',(96,96))
                for key,im in layers.items():
                    rebuilt.alpha_composite(im);im.save(folder/'layers'/f'{f:02d}-{key}.png')
                assert rebuilt.tobytes()==outlined.tobytes()
                outlined.save(folder/'frames'/f'frame_{f:02d}.png');frames.append(outlined)
                contact.paste(outlined,(f*96,row*114+18),outlined)
                poses.append({'frame':f,'cycle_fraction':f/count,'duration_ms':ms,'source_canvas':[112,112],'parts':transforms,'layer_order':list(layers),'postprocess':'95/112 nearest neighbor in 96x96 cell; external 1px black outline'})
            draw.text((4,row*114+3),direction,fill='white')
            sheet=Image.new('RGBA',(96*count,96))
            for f,im in enumerate(frames):sheet.paste(im,(96*f,0))
            sheet.save(folder/'sheet.png')
            frames[0].save(folder/'preview.apng',save_all=True,append_images=frames[1:],duration=[ms]*count,loop=0,disposal=0,blend=0)
            verify_preview(folder/'preview.apng',frames,[ms]*count)
            qa.write_json(folder/'poses.json',poses)
            directions[direction]={'frames':[f'{direction}/frames/frame_{f:02d}.png' for f in range(count)],'sheet':f'{direction}/sheet.png','preview':f'{direction}/preview.apng'}
            summaries[clip+'/'+direction]={'slots':count,'unique_poses':len({im.tobytes() for im in frames}),'duration_ms':ms*count}
        contact.save(target/'contact.png')
        primary={v for d in directions.values() for v in d['frames']+[d['sheet']]}
        extras=[str(p.relative_to(target)) for p in target.rglob('*') if p.is_file() and str(p.relative_to(target)) not in primary]
        palette=original['palette'];palette=palette if [0,0,0] in palette else palette+[[0,0,0]]
        qa.write_json(target/'manifest.json',{'schema_version':1,'character':'moosling','animation':clip,'frame_count':count,'frame_size':[96,96],'pivot':[48,87],'durations_ms':[ms]*count,'loop':True,'allowed_alpha':[0,255],'palette':palette,'expected_directions':original['expected_directions'],'directions':directions,'extra_files':extras,'frame_count_reason':'match Slime '+clip+' count; preserve Moosling cycle duration'})
    qa.write_json(output/'derivation.json',{'source':str(source.resolve()),'source_hashes':source_hashes,'scale_requested':.85,'raster_scale':95/112,'canvas':[96,96],'pivot':[48,87],'summaries':summaries,'motion':'existing continuous rig formulas resampled at 12 walk phases; idle unchanged before scaling','outline':'external black one native pixel','runtime_integration':False})
    shutil.copy2(__file__,output/'moosling_refine.py')
    return output

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--source',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();print(build(a.source,a.output))
