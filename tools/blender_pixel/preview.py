"""Lightweight sprite preview: self-contained HTML (animation, direction, play, 1x/2x/4x, cycle directions).

    python3 tools/blender_pixel/preview.py rifthollow   -> build/sprites/rifthollow/preview.html
"""
from __future__ import annotations

import base64
import json
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]

PAGE = """<!doctype html><html><head><meta charset="utf-8"><title>__CHAR__ sprite preview</title>
<style>body{background:#2b3a2b;color:#dde;font:14px system-ui;margin:16px}
canvas{image-rendering:pixelated;background:#586c58;display:block;margin-top:12px}
button,select{margin:2px;font:inherit}</style></head><body>
<select id=anim></select><select id=dir></select>
<button onclick="play=!play">play/pause</button>
<button onclick="z=1;fit()">1x</button><button onclick="z=2;fit()">2x</button><button onclick="z=4;fit()">4x</button>
<label><input type=checkbox id=cyc> cycle directions</label>
<span id=info></span><canvas id=c></canvas>
<script>
const DATA=__DATA__;let play=true,z=2,f=0,t=0,img={};
const A=document.getElementById('anim'),D=document.getElementById('dir'),c=document.getElementById('c'),x=c.getContext('2d');
for(const k in DATA){A.add(new Option(k));const i=new Image();i.src=DATA[k].src;img[k]=i}
function meta(){return DATA[A.value].meta}
function dirs(){D.replaceChildren();for(const d of meta().directions)D.add(new Option(d));D.value=meta().directions.includes('S')?'S':meta().directions[0]}
function fit(){const m=meta();c.width=m.frame_size[0]*z;c.height=m.frame_size[1]*z}
A.onchange=()=>{dirs();fit();f=0};dirs();fit();
function tick(ts){const m=meta();if(play&&ts-t>1000/m.fps){t=ts;f=(f+1)%m.frames_per_direction;
 if(f==0&&document.getElementById('cyc').checked){const d=m.directions;D.value=d[(d.indexOf(D.value)+1)%d.length]}}
 const r=m.directions.indexOf(D.value),[w,h]=m.frame_size;x.imageSmoothingEnabled=false;x.clearRect(0,0,c.width,c.height);
 x.drawImage(img[A.value],f*w,r*h,w,h,0,0,w*z,h*z);
 document.getElementById('info').textContent=` frame ${f+1}/${m.frames_per_direction} @ ${m.fps} fps, anchor ${m.anchor}`;
 const [ax,ay]=m.anchor;x.fillStyle='#f44';x.fillRect(ax*z-3,ay*z,7,1);requestAnimationFrame(tick)}
requestAnimationFrame(tick);
</script></body></html>"""


def build_preview(character: str, out_root: Path | None = None) -> Path:
    out_root = out_root or REPO / "build" / "sprites" / character
    exp = out_root / "exports"
    data = {}
    for meta_path in sorted((exp / "metadata").glob(f"{character}_*.json")):
        if meta_path.stem.endswith("_qa"):
            continue
        meta = json.loads(meta_path.read_text())
        png = (exp / "sheets" / meta["sheet"]).read_bytes()
        data[meta["animation"]] = {"meta": meta, "src": "data:image/png;base64," + base64.b64encode(png).decode()}
    out = out_root / "preview.html"
    out.write_text(PAGE.replace("__CHAR__", character).replace("__DATA__", json.dumps(data)))
    return out


if __name__ == "__main__":
    print(build_preview(sys.argv[1] if len(sys.argv) > 1 else "rifthollow"))
