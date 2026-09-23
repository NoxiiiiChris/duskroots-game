#!/usr/bin/env python3
"""Build a portable synchronized review from candidate-v1 snapshots; never approves art."""
import argparse
import json
from pathlib import Path
import sys
import qa


HTML = r'''<!doctype html><html lang="de"><meta charset="utf-8"><title>Duskroot Sichtprüfung</title>
<style>body{background:#20232a;color:#eee;font:15px system-ui;margin:20px}button,select,input{font:inherit;margin:5px}article{background:#30343d;padding:12px;border-radius:8px;overflow:auto}.clips{display:flex;gap:16px;align-items:flex-start;flex-wrap:wrap}canvas{image-rendering:pixelated;background:repeating-conic-gradient(#454955 0% 25%,#393d48 0% 50%) 0/16px 16px;display:block}.directions{display:flex;gap:8px;flex-wrap:wrap}.direction{border:1px solid #626773;padding:6px}small{display:block}header{position:sticky;top:0;background:#20232a;padding:8px;z-index:2}</style>
<header><h1>Duskroot Sichtprüfung — REVIEW</h1><p>Alle Clips teilen denselben Zeitursprung; verschiedene Dauern/Framezahlen sind keine identischen Bewegungsphasen. Pro Clip ist jedes tatsächliche Frame auswählbar. PNGs und QA-Eingänge sind gehasht; Beobachtung ist keine automatische Freigabe.</p>
<button id="play">Abspielen</button><button id="reset">Zeit auf 0</button><label>Zoom <select id="zoom"><option value="1">1× nativ</option><option value="2">2× NN</option><option value="4">4× NN</option></select></label><label>Tempo <select id="speed"><option value="1">1×</option><option value="0.5">0,5×</option><option value="0.25">0,25×</option></select></label><output id="clock">0 ms</output></header><main class="clips" id="clips"></main>
<script>
const clips=__DATA__;
let running=false,elapsed=0,last=null;
const views=[];
for(const clip of clips){
 const article=document.createElement('article');
 const title=document.createElement('h2');title.textContent=clip.label;article.append(title);
 const info=document.createElement('p');info.textContent=`${clip.frame_count} Frames; ${clip.durations_ms.join(', ')} ms; ${clip.loop?'Loop':'One-Shot'}; QA ${clip.technical_status} / REVIEW`;article.append(info);
 const control=document.createElement('label');control.textContent='Exaktes Frame (pausiert alle Clips): ';
 const select=document.createElement('select');for(let i=0;i<clip.frame_count;i++){let op=document.createElement('option');op.value=i;op.textContent=`${i.toString().padStart(2,'0')} — ${clip.durations_ms[i]} ms`;select.append(op)}control.append(select);article.append(control);
 const state=document.createElement('output');article.append(state);
 const container=document.createElement('div');container.className='directions';article.append(container);
 const view={clip,select,state,images:[],override:null};views.push(view);
 for(const [name,paths] of Object.entries(clip.directions)){
  const panel=document.createElement('div');panel.className='direction';const label=document.createElement('small');label.textContent=name;panel.append(label);
  const canvas=document.createElement('canvas');canvas.width=clip.frame_size[0];canvas.height=clip.frame_size[1];panel.append(canvas);container.append(panel);
  const images=paths.map(path=>{const image=new Image();image.src=path;image.onload=()=>draw();image.onerror=()=>{label.textContent=name+' — IMAGE LOAD ERROR'};return image});view.images.push({canvas,images});
 }
 select.onchange=()=>{running=false;document.querySelector('#play').textContent='Abspielen';view.override=Number(select.value);draw()};document.querySelector('#clips').append(article);
}
function frameAt(clip,time){let total=clip.durations_ms.reduce((a,b)=>a+b,0);if(!clip.loop&&time>=total)return clip.frame_count-1;let t=clip.loop?time%total:time;let sum=0;for(let i=0;i<clip.frame_count;i++){sum+=clip.durations_ms[i];if(t<sum)return i}return clip.frame_count-1}
function draw(){const zoom=Number(document.querySelector('#zoom').value);document.querySelector('#clock').textContent=`${elapsed.toFixed(1)} ms`;
 for(const view of views){const i=view.override??frameAt(view.clip,elapsed);view.select.value=i;view.state.textContent=` Frame ${i}${view.override!==null?' (Einzelauswahl)':''}`;
  for(const {canvas,images} of view.images){canvas.style.width=canvas.width*zoom+'px';canvas.style.height=canvas.height*zoom+'px';const ctx=canvas.getContext('2d');ctx.imageSmoothingEnabled=false;ctx.clearRect(0,0,canvas.width,canvas.height);if(images[i].complete&&images[i].naturalWidth)ctx.drawImage(images[i],0,0)}
 }
}
document.querySelector('#play').onclick=()=>{running=!running;last=null;if(running)for(const v of views)v.override=null;document.querySelector('#play').textContent=running?'Pause':'Abspielen';draw()};
document.querySelector('#reset').onclick=()=>{elapsed=0;last=null;for(const v of views)v.override=null;draw()};document.querySelector('#zoom').onchange=draw;
function tick(time){if(running&&last!==null)elapsed+=(time-last)*Number(document.querySelector('#speed').value);last=time;if(running)draw();requestAnimationFrame(tick)}draw();requestAnimationFrame(tick);
</script></html>'''


def build(roots, output):
    # Validate all sources before creating output; malformed candidates never yield a misleading page.
    reports=[qa.check(root) for root in roots]
    target=qa.new_target(output)
    clips=[];sources=[]
    for i,(root,report) in enumerate(zip(roots,reports)):
        destination=qa.transfer(root,list(report['hashes']),target/f'candidate-{i:02d}','visual-review-snapshot')
        transfer=json.loads((destination/'transfer-manifest.json').read_text())
        if transfer['hashes']!=report['hashes']:raise ValueError('candidate changed after QA')
        manifest=json.loads((destination/'manifest.json').read_text())
        if any(row['method'] in ('manifest_contract','frame_count','rgba_dimensions','read_frame','direction_coverage') and row['status']=='FAIL' for row in report['checks']):
            raise ValueError('candidate cannot be played accurately; consult QA before retrying')
        qa.save_report(report,destination)
        clips.append(dict(label=f"{manifest['character']} / {manifest['animation']} / {root.name}",
            frame_count=manifest['frame_count'],frame_size=manifest['frame_size'],durations_ms=manifest['durations_ms'],loop=manifest['loop'],technical_status=report['technical_status'],
            directions={direction:[f'candidate-{i:02d}/{name}' for name in clip['frames']] for direction,clip in manifest['directions'].items()}))
        sources.append(dict(source=str(root.absolute()),snapshot=f'candidate-{i:02d}',hashes=report['hashes']))
    # Escape script-ending tags and HTML-sensitive characters in untrusted labels/paths.
    data=json.dumps(clips,ensure_ascii=True).replace('<','\\u003c').replace('>','\\u003e').replace('&','\\u0026')
    (target/'index.html').write_text(HTML.replace('__DATA__',data))
    qa.write_json(target/'review-manifest.json',{'schema_version':1,'visual_status':'REVIEW','sources':sources,'page_sha256':qa.digest(target/'index.html'),'generator_sha256':qa.digest(Path(__file__))})
    return target


def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('roots',nargs='+',type=Path);parser.add_argument('--output',required=True,type=Path)
    args=parser.parse_args()
    try:print(build(args.roots,args.output)/'index.html');return 0
    except (OSError,ValueError,KeyError,TypeError) as error:print(f'ERROR: {error}',file=sys.stderr);return 2

if __name__=='__main__':sys.exit(main())
