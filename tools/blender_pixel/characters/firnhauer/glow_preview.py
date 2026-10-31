"""Preview of the Firnhauer's and the calf's light from inside before the game integration (plain Python): the
stance in four directions with each crystal stepping on its own (character.json runtime "glow": flicker_ms, the
calm and threat gains) and a hint of the real light's reach on a dark and a snow ground, calm beside threat.

    python3 tools/blender_pixel/characters/firnhauer/glow_preview.py <creature>
    -> build/sprites/<creature>/glow_preview/index.html (open it in Safari; render the stance first:
       gait_preview.py <creature> render stance)

The picture is the posted body frame, the numbers its pixel/glow_id frame (creature_cplus.glow_id_image). A
step multiplies a crystal's colour by its gain, as the game's shader will; the light is only a soft disc of the
range and colour the game will use, not the game's light.
"""
from __future__ import annotations

import base64
import io
import json
import math
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
sys.path.insert(0, str(TOOLS))
import build  # noqa: E402
import creature_layers  # noqa: E402

CLIP = "stance"
DIRECTIONS = ("se", "e", "s", "ne")
PAD = 2


def reach_px(range_m: float, game_pixel_size: float) -> float:
    """A light's range in sprite pixels along the ground across the screen."""
    return range_m / game_pixel_size


def _png(img: Image.Image) -> str:
    out = io.BytesIO()
    img.save(out, "PNG")
    return "data:image/png;base64," + base64.b64encode(out.getvalue()).decode()


def page(creature: str) -> Path:
    char, prof = build.load(creature)
    pixel = creature_layers.SPRITES / creature / "pixel"
    glow = char["runtime"]["glow"]
    figures = []
    for d in DIRECTIONS:
        body = sorted((pixel / "main" / CLIP / d).glob("*.png"))
        ids = sorted((pixel / creature_layers.GLOW_ID_DIR / CLIP / d).glob("*.png"))
        if not body or not ids:
            raise SystemExit(f"{creature} {CLIP} {d}: no frames: gait_preview.py {creature} render {CLIP}")
        image = Image.open(body[0]).convert("RGBA")
        box = image.getbbox()
        box = (max(box[0] - PAD, 0), max(box[1] - PAD, 0), min(box[2] + PAD, image.width), min(box[3] + PAD, image.height))
        anchor = prof["frame_anchor"]
        figures.append({"dir": d, "image": _png(image.crop(box)), "ids": _png(Image.open(ids[0]).convert("RGBA").crop(box)),
                        "anchor": [anchor[0] - box[0], anchor[1] - box[1]]})
    size = char["source_model"]["game_pixel_size"]
    light = glow.get("light")
    reach = {"calm": reach_px(light["calm_range_m"], size), "threat": reach_px(light["threat_range_m"], size)} if light else {}
    data = {"figures": figures, "glow": glow, "reach": reach,
            "sin": math.sin(math.radians(prof["camera_elevation_deg"])),
            "name": char["character"]}
    out = creature_layers.SPRITES / creature / "glow_preview" / "index.html"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(PAGE.replace("__DATA__", json.dumps(data)))
    return out


PAGE = r"""<!doctype html><html lang="de"><head><meta charset="utf-8"><title>Leuchten Vorschau</title><style>
body{margin:0;background:#1c1f26;color:#e6e8ec;font:13px/1.4 system-ui,sans-serif}
header{position:sticky;top:0;z-index:2;background:#262a33;padding:8px 12px;display:flex;gap:14px;align-items:center}
main{display:flex;flex-wrap:wrap;gap:10px;padding:10px} figure{margin:0;position:relative;overflow:hidden;border-radius:8px}
figcaption{position:absolute;left:6px;top:4px;font-size:11px;color:#111;background:#fff8;padding:1px 5px;border-radius:4px}
canvas{display:block;image-rendering:pixelated}
</style></head><body><header><strong id="t"></strong>
<label>Boden <select id="ground"><option value="#222634">dunkel</option><option value="#cbd8ee">Schnee</option></select></label>
<label>Zoom <select id="zoom"><option>0.25</option><option selected>0.5</option><option>1</option></select></label></header><main id="main"></main><script>
const D=__DATA__,G=D.glow;document.getElementById('t').textContent=D.name+': Licht von innen';
const load=src=>new Promise(r=>{const i=new Image();i.onload=()=>r(i);i.src=src;});
const states=[['ruhig',G.calm_gains,D.reach.calm,G.light&&G.light.calm_energy],
              ...(G.light?[['Drohen, Sturm, Frost',G.threat_gains,D.reach.threat,G.light.threat_energy]]:[])];
let tiles=[];
function hex(c,a){return `rgba(${c[0]},${c[1]},${c[2]},${a})`;}
async function build(){
  const main=document.getElementById('main');main.replaceChildren();tiles=[];
  const z=+document.getElementById('zoom').value,ground=document.getElementById('ground').value;
  for(const [label,gains,range,energy] of states)for(const f of D.figures){
    const [im,ids]=await Promise.all([load(f.image),load(f.ids)]);const w=im.width,h=im.height;
    const margin=range?Math.ceil(range):8,W=w+2*margin,H=h+2*margin;
    const c=document.createElement('canvas');c.width=W;c.height=H;c.style.width=W*z+'px';c.style.height=H*z+'px';
    const fig=document.createElement('figure');const cap=document.createElement('figcaption');cap.textContent=label+' · '+f.dir;fig.append(c,cap);main.append(fig);
    const a=document.createElement('canvas');a.width=w;a.height=h;const ax=a.getContext('2d',{willReadFrequently:true});ax.drawImage(im,0,0);
    const b=document.createElement('canvas');b.width=w;b.height=h;const bx=b.getContext('2d',{willReadFrequently:true});bx.drawImage(ids,0,0);
    const base=ax.getImageData(0,0,w,h),num=bx.getImageData(0,0,w,h).data,crystals=new Map();
    for(let i=0;i<w*h;i++){if(num[i*4+3]<128)continue;const n=num[i*4]+256*num[i*4+1];if(!crystals.has(n))crystals.set(n,{px:[],gain:1,next:0});crystals.get(n).px.push(i);}
    tiles.push({c,ctx:c.getContext('2d'),a,ax,base,live:new ImageData(new Uint8ClampedArray(base.data),w,h),crystals,gains,range,energy,margin,f,ground,w,h});
  }
}
function step(t,now){let changed=false;for(const k of t.crystals.values()){if(now>=k.next){k.gain=t.gains[Math.floor(Math.random()*t.gains.length)];
    k.next=now+G.flicker_ms[0]+Math.random()*(G.flicker_ms[1]-G.flicker_ms[0]);changed=true;
    for(const i of k.px){for(let e=0;e<3;e++)t.live.data[i*4+e]=Math.min(255,t.base.data[i*4+e]*k.gain);}}}return changed;}
function draw(t,now){if(!step(t,now)&&t.drawn)return;t.drawn=true;t.ax.putImageData(t.live,0,0);const x=t.ctx;x.fillStyle=t.ground;x.fillRect(0,0,t.c.width,t.c.height);
  if(t.range){const gx=t.margin+t.f.anchor[0],gy=t.margin+t.f.anchor[1],r=t.range,avg=[...t.crystals.values()].reduce((s,k)=>s+k.gain,0)/t.crystals.size;
    x.save();x.translate(gx,gy);x.scale(1,D.sin);const g=x.createRadialGradient(0,0,0,0,0,r);g.addColorStop(0,hex(G.colour,Math.min(.6,.35*t.energy*avg)));g.addColorStop(1,hex(G.colour,0));
    x.fillStyle=g;x.beginPath();x.arc(0,0,r,0,7);x.fill();x.restore();}
  x.imageSmoothingEnabled=false;x.drawImage(t.a,t.margin,t.margin);}
function tick(now){tiles.forEach(t=>draw(t,now));requestAnimationFrame(tick);}
document.getElementById('ground').onchange=document.getElementById('zoom').onchange=build;
build().then(()=>requestAnimationFrame(tick));
</script></body></html>"""


if __name__ == "__main__":
    print("PAGE", page(sys.argv[1]))
