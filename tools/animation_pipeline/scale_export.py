#!/usr/bin/env python3
"""Explicitly requested rational raster reduction; no new pose authoring."""
import argparse
import json
import shutil
from pathlib import Path
from PIL import Image, ImageDraw
import qa

def verify_preview(path, frames, durations):
    """Validate decoded pixels over time, including encoder-merged hold slots."""
    decoded=[];time=0
    with Image.open(path) as apng:
        for i in range(apng.n_frames):
            apng.seek(i);duration=apng.info['duration']
            decoded.append((time,time+duration,apng.convert('RGBA').tobytes()))
            time+=duration
    if time!=sum(durations): raise ValueError('preview duration differs: '+str(path))
    time=0
    for frame,duration in zip(frames,durations):
        samples=[pixels for start,end,pixels in decoded if start<time+duration and end>time]
        if not samples or any(pixels!=frame.tobytes() for pixels in samples):
            raise ValueError('preview pixels differ at %s ms: %s' % (time,path))
        time+=duration

def run(source, output, factor, numerator=1):
    if not 0 < numerator < factor: raise ValueError('require 0 < numerator < denominator')
    manifests=sorted(source.glob('*/manifest.json'))
    if not manifests: raise ValueError('no clip manifests')
    output=qa.new_target(output)
    provenance={'operation':'nearest-neighbor rational reduction of existing composed frames',
                'scale':[numerator,factor],'pivot_rounding':'nearest integer, half up','source':str(source.resolve()),'source_hashes':{},
                'new_pose_authoring':False,'source_parts_reconstructed':False}
    for manifest in manifests:
        data=json.loads(manifest.read_text());clip=manifest.parent.name;dest=output/clip
        size=data['frame_size'];pivot=data['pivot']
        if any((v*numerator)%factor for v in size): raise ValueError('scaled canvas must be integral')
        newsize=[v*numerator//factor for v in size];dest.mkdir()
        data['frame_size']=newsize;data['pivot']=[int(v*numerator/factor+.5) for v in pivot]
        data['extra_files']=[];data.pop('local_parts',None)
        data['quality_status']='derived raster; requires fresh review';data['user_approved']=False
        data['integration_authorized']=False
        contact=Image.new('RGB',(newsize[0]*data['frame_count'],(newsize[1]+16)*len(data['directions'])),(60,64,70));draw=ImageDraw.Draw(contact)
        for row,(direction,spec) in enumerate(data['directions'].items()):
            frames=[];times=spec.get('durations_ms',data['durations_ms'])
            for i,rel in enumerate(spec['frames']):
                src=qa.safe_path(manifest.parent,rel);target=qa.safe_path(dest,rel);target.parent.mkdir(parents=True,exist_ok=True)
                im=Image.open(src).convert('RGBA').resize(tuple(newsize),Image.Resampling.NEAREST)
                im.save(target);frames.append(im)
                original=output/'source-frames'/clip/rel;original.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(src,original)
                provenance['source_hashes'][str(src.relative_to(source))]=qa.digest(src)
                contact.paste(im,(i*newsize[0],row*(newsize[1]+16)+16),im)
            draw.text((2,row*(newsize[1]+16)+2),direction,fill='white')
            sheet=Image.new('RGBA',(newsize[0]*len(frames),newsize[1]))
            for i,im in enumerate(frames):sheet.paste(im,(i*newsize[0],0))
            sheet.save(qa.safe_path(dest,spec['sheet']))
            preview=spec.get('preview',direction+'/preview.apng');spec['preview']=preview
            frames[0].save(qa.safe_path(dest,preview),save_all=True,append_images=frames[1:],duration=times,loop=0,disposal=0,blend=0)
            verify_preview(qa.safe_path(dest,preview),frames,times)
            data['extra_files'].append(preview)
        contact.save(dest/'contact.png');data['extra_files'].append('contact.png')
        qa.write_json(dest/'manifest.json',data)
        provenance['source_hashes'][str(manifest.relative_to(source))]=qa.digest(manifest)
    shutil.copy2(__file__,output/'scale_export.py')
    qa.write_json(output/'derivation.json',provenance)
    return output

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--source',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
    p.add_argument('--factor',type=int,default=2,help='scale denominator')
    p.add_argument('--numerator',type=int,default=1);a=p.parse_args()
    print(run(a.source,a.output,a.factor,a.numerator))
