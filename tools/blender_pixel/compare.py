"""Side-by-side comparison page for build variants (e.g. 128x2 vs 256x1) and the reference views.

    python3 tools/blender_pixel/compare.py rifthollow rifthollow_256
    -> build/sprites/compare.html (serve build/sprites/ over http and open it)

Each column is one build directory under build/sprites/; the last column shows
the reference rotation for the selected direction. Playback is synchronised.
"""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]
SPRITES = REPO / "build" / "sprites"
REF_DIR = "game/assets/references/style/rifthollow_default_8view_v1"
REF_NAMES = {"N": "north", "NE": "north-east", "E": "east", "SE": "south-east",
             "S": "south", "SW": "south-west", "W": "west", "NW": "north-west"}

PAGE = r"""<!doctype html><html lang="de"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Rifthollow Vergleich</title>
<style>
:root{--bg:#1d241d;--panel:#273027;--text:#e4e8df;--muted:#9aa596;--accent:#c9f06b}
body{margin:0;background:var(--bg);color:var(--text);font:14px/1.4 system-ui,sans-serif}
header{position:sticky;top:0;z-index:2;background:var(--panel);padding:10px 16px;display:flex;flex-wrap:wrap;gap:8px 16px;align-items:center;border-bottom:1px solid #394439}
header h1{font-size:15px;margin:0 8px 0 0}
label{color:var(--muted)} select,button{background:#1a201a;color:var(--text);border:1px solid #465246;border-radius:6px;padding:4px 8px;font:inherit;cursor:pointer}
button.on{border-color:var(--accent);color:var(--accent)}
.dirs button{min-width:38px}
main{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:12px;padding:12px}
figure{margin:0;background:var(--panel);border-radius:10px;padding:10px}
figcaption{font-weight:600;margin-bottom:6px} figcaption small{color:var(--muted);font-weight:400;margin-left:6px}
canvas{display:block;width:100%;height:auto;image-rendering:pixelated;border-radius:6px}
#info{color:var(--muted)}
</style></head><body>
<header>
 <h1>Rifthollow Vergleich</h1>
 <label>Animation <select id="anim"></select></label>
 <span class="dirs" id="dirs"></span>
 <button id="play" class="on">Pause</button>
 <button id="step">Frame +1</button>
 <label>Zoom <select id="zoom"><option>1</option><option selected>2</option><option>3</option><option>4</option></select></label>
 <label>Hintergrund <select id="bg"><option value="#586c58">Gras</option><option value="#2a2f36">Nacht</option><option value="#c8c2b0">Hell</option><option value="checker">Karo</option></select></label>
 <button id="crop" class="on">Ausschnitt</button>
 <button id="glow">Glow-Vorschau</button>
 <button id="cyc">Richtungen durchlaufen</button>
 <span id="info"></span>
</header>
<main id="cols"></main>
<script>
const DATA=__DATA__;
const ORDER=["N","NE","E","SE","S","SW","W","NW"];
let crop=true;
const CROP=[48,44,160,168]; // x, y, w, h of the 256 frame around the character
let anim=null, dir="S", frame=0, playing=true, zoom=2, bg="#586c58", glow=false, cycle=false, last=0;
const cols=[], sheets={}, glows={}, refs={};
function load(src){const i=new Image();i.src=src;return i}
for(const v of DATA.variants){for(const a in v.anims){sheets[v.key+a]=load(v.anims[a].sheet);glows[v.key+a]=load(v.anims[a].glow)}}
for(const d in DATA.refs) refs[d]=load(DATA.refs[d]);
const animSel=document.getElementById("anim");
for(const a of DATA.animations) animSel.add(new Option(a,a));
anim=DATA.animations.includes("walk")?"walk":DATA.animations[0]; animSel.value=anim;
animSel.onchange=()=>{anim=animSel.value;frame=0};
const dirsEl=document.getElementById("dirs");
for(const d of ORDER){const b=document.createElement("button");b.textContent=d;b.onclick=()=>{dir=d;mark()};dirsEl.append(b)}
function mark(){for(const b of dirsEl.children)b.classList.toggle("on",b.textContent===dir)}
mark();
const main=document.getElementById("cols");
for(const v of [...DATA.variants,{key:"__ref",label:"Referenz",note:"PixelLab-Rotation, 256 nativ"}]){
 const f=document.createElement("figure"),cap=document.createElement("figcaption"),c=document.createElement("canvas");
 cap.textContent=v.label;const s=document.createElement("small");s.textContent=v.note||"";cap.append(s);
 f.append(cap,c);main.append(f);cols.push({v,c,ctx:c.getContext("2d")});
}
const tog=(id,fn)=>{const b=document.getElementById(id);b.onclick=()=>{fn(b)}};
tog("play",b=>{playing=!playing;b.textContent=playing?"Pause":"Abspielen";b.classList.toggle("on",playing)});
tog("step",()=>{frame++});
tog("crop",b=>{crop=!crop;b.classList.toggle("on",crop)});
tog("glow",b=>{glow=!glow;b.classList.toggle("on",glow)});
tog("cyc",b=>{cycle=!cycle;b.classList.toggle("on",cycle)});
document.getElementById("zoom").onchange=e=>{zoom=+e.target.value};
document.getElementById("bg").onchange=e=>{bg=e.target.value};
function paintBg(ctx,w,h){
 if(bg!=="checker"){ctx.fillStyle=bg;ctx.fillRect(0,0,w,h);return}
 for(let y=0;y<h;y+=16)for(let x=0;x<w;x+=16){ctx.fillStyle=((x+y)/16)%2?"#9a9a9a":"#bdbdbd";ctx.fillRect(x,y,16,16)}
}
function meta(){return DATA.variants[0].anims[anim].meta}
function tick(ts){
 const m=meta();
 if(playing && ts-last>1000/m.fps){last=ts;frame++;
  if(cycle && frame%m.frames_per_direction===0){dir=ORDER[(ORDER.indexOf(dir)+1)%8];mark()}}
 const fi=frame%m.frames_per_direction;
 for(const col of cols){
  const {v,c,ctx}=col;
  const [cx,cy,cw,ch]=crop?CROP:[0,0,256,256], W=cw*zoom, H=ch*zoom;
  if(c.width!==W||c.height!==H){c.width=W;c.height=H}
  ctx.imageSmoothingEnabled=false; paintBg(ctx,W,H);
  const blit=(img,sx,sy)=>ctx.drawImage(img,sx+cx,sy+cy,cw,ch,0,0,W,H);
  if(v.key==="__ref"){const r=refs[dir]; if(r&&r.complete) blit(r,0,0); continue}
  const a=v.anims[anim]; if(!a) continue;
  const row=a.meta.directions.indexOf(dir), sh=sheets[v.key+anim];
  if(sh.complete) blit(sh,fi*256,row*256);
  const g=glows[v.key+anim];
  if(glow && g.complete){ctx.save();ctx.globalCompositeOperation="lighter";
   ctx.filter=`blur(${1.5*zoom}px)`;ctx.globalAlpha=.9;blit(g,fi*256,row*256);
   ctx.filter="none";ctx.globalAlpha=.55;blit(g,fi*256,row*256);ctx.restore()}
  if(!crop){ctx.fillStyle="#f44";ctx.fillRect((128-3)*zoom,192*zoom,7*zoom,zoom)}
 }
 document.getElementById("info").textContent=`${anim} · ${dir} · Frame ${fi+1}/${m.frames_per_direction} · ${m.fps} fps`;
 requestAnimationFrame(tick);
}
requestAnimationFrame(tick);
</script></body></html>"""


def build_compare(variants: list[str]) -> Path:
    refs_out = SPRITES / "_reference"
    refs_out.mkdir(parents=True, exist_ok=True)
    refs = {}
    for d, name in REF_NAMES.items():
        shutil.copyfile(REPO / REF_DIR / f"{name}.png", refs_out / f"{name}.png")
        refs[d] = f"_reference/{name}.png"
    data = {"variants": [], "refs": refs, "animations": []}
    for key in variants:
        meta_dir = SPRITES / key / "exports" / "metadata"
        anims = {}
        for mp in sorted(meta_dir.glob("*.json")):
            if mp.stem.endswith("_qa"):
                continue
            meta = json.loads(mp.read_text())
            a = meta["animation"]
            anims[a] = {"meta": meta, "sheet": f"{key}/exports/sheets/{meta['sheet']}",
                        "glow": f"{key}/exports/sheets/{meta.get('glow_sheet', meta['sheet'])}"}
            if a not in data["animations"]:
                data["animations"].append(a)
        any_meta = next(iter(anims.values()))["meta"]
        lw, sc = any_meta["logical_render_size"][0], any_meta["integer_scale"]
        data["variants"].append({"key": key, "anims": anims, "label": f"{lw}×{lw} ×{sc}",
                                 "note": "aktiv" if key == variants[0] else "Alternative"})
    out = SPRITES / "compare.html"
    out.write_text(PAGE.replace("__DATA__", json.dumps(data)))
    return out


if __name__ == "__main__":
    print(build_compare(sys.argv[1:] or ["rifthollow", "rifthollow_256"]))
