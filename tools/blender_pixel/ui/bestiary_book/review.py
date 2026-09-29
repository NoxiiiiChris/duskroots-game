"""Review page of the bestiary book: build/book/review.html (serve build/book).

    python3 tools/blender_pixel/ui/bestiary_book/review.py

Composites the demo cards (cards.py) onto every frame through its UV map,
the way the game will draw real entries later: each page pixel takes its
card texel, shaded with the pixel's tone step through the same C+ ramp as
the book (so a card bends and darkens with a turning page). Writes
card_NNN.png next to each frame and one HTML player (clips, variants,
native size and zoom, cards on or off, glow preview, the whole sequence).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
sys.path.insert(0, str(HERE.parents[1] / "props"))
import world_props  # noqa: E402
sys.path.insert(0, str(HERE))
from post import BASE_TONE, TONE_CODE  # noqa: E402

SPEC = json.loads((HERE / "book.json").read_text())
BOOK = REPO / "build/book"
FRAMES = BOOK / "frames"
CARDS = BOOK / "cards"
STEP_OF_CODE = {code: step for step, code in TONE_CODE.items()}
SEQUENCE = [("static_closed", 1), ("open", 1), ("idle", 2), ("turn_fwd", 1), ("idle", 1), ("turn_back", 1),
            ("flip_fwd", 1), ("idle", 1), ("flip_back", 1), ("close", 1), ("static_closed", 1)]
HOLD_MS = 800   # static frames inside the sequence


def composite_clip(clip: str, pages: dict, roles: dict) -> None:
    meta = json.loads((FRAMES / clip / "clip.json").read_text())
    shade: dict = {}
    for i in range(meta["frames"]):
        art = Image.open(FRAMES / clip / f"frame_{i:03d}.png").convert("RGBA")
        uv = Image.open(FRAMES / clip / f"uv_{i:03d}.png").convert("RGBA")
        out, U = art.load(), uv.load()
        for y in range(art.height):
            for x in range(art.width):
                r, g, slot, code = U[x, y]
                if not code:
                    continue
                role = meta["slot_roles"].get(str(slot))
                page = pages.get(roles.get(role, ""))
                if page is None:
                    continue
                c = page[r, g]
                if c[3] < 128:
                    continue
                key = (c[:3], code)
                if key not in shade:
                    shade[key] = tuple(world_props.ramp(c[:3])[BASE_TONE + STEP_OF_CODE[code]])
                out[x, y] = shade[key] + (255,)
        art.save(FRAMES / clip / f"card_{i:03d}.png")


def page_html(clips: dict) -> str:
    present = {name.split("@")[0] for name in clips}
    data = json.dumps({"clips": clips, "sequence": [s for s in SEQUENCE if s[0] in present], "hold": HOLD_MS,
                       "defaults": SPEC["default_variants"]})
    return """<!doctype html>
<html lang="de"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Bestiarium Vorschau</title>
<style>
:root{--bg:#0d1020;--panel:#161a2c;--line:#2a3150;--text:#e1dccb;--dim:#9a96a8;--accent:#e1c682;--teal:#3fc9b8}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--text);font:14px/1.4 system-ui,sans-serif}
header{padding:12px 16px;border-bottom:1px solid var(--line);display:flex;gap:16px;align-items:baseline;flex-wrap:wrap}
h1{font-size:18px;margin:0;color:var(--accent)}header span{color:var(--dim)}
main{display:grid;grid-template-columns:260px 1fr;min-height:calc(100vh - 50px)}
aside{border-right:1px solid var(--line);padding:12px;background:var(--panel)}
aside h2{font-size:12px;text-transform:uppercase;letter-spacing:.08em;color:var(--dim);margin:14px 0 6px}
button{background:#20263e;color:var(--text);border:1px solid var(--line);border-radius:4px;padding:5px 9px;cursor:pointer;font:inherit}
button.on{border-color:var(--accent);color:var(--accent)}button:hover{border-color:var(--teal)}
.clip{display:flex;gap:4px;flex-wrap:wrap;margin-bottom:6px;align-items:center}.clip>b{width:100%;font-weight:500}
.row{display:flex;gap:6px;flex-wrap:wrap;margin-bottom:6px}
#stage{display:flex;align-items:center;justify-content:center;overflow:auto;padding:16px;position:relative}
#stage.space{background:radial-gradient(ellipse at 50% 40%,#1c2344 0,#0b0e1c 70%)}#stage.grey{background:#3a3d46}
#stage.check{background:repeating-conic-gradient(#2b2e38 0 25%,#353945 0 50%) 0 0/16px 16px}
#wrap{position:relative;line-height:0}#wrap img{image-rendering:pixelated;display:block}
#glow{position:absolute;left:0;top:0;mix-blend-mode:screen;filter:blur(3px) brightness(1.4);opacity:.0;pointer-events:none}
#wrap.glow #glow{opacity:.55}
#info{position:absolute;left:16px;bottom:12px;color:var(--dim);font-size:12px;line-height:1.5;max-width:60%}
@media (max-width:760px){main{grid-template-columns:1fr}aside{border-right:0;border-bottom:1px solid var(--line)}}
</style></head><body>
<header><h1>Bestiarium · Buch-Vorschau</h1><span>Blender-Master → gestufte Posen → Duskroot-C+-Pixel-Post · 432×360 nativ · im Spiel 2×</span></header>
<main><aside>
<h2>Ablauf</h2><div class="row"><button id="seq">Gesamter Ablauf ▶</button></div>
<h2>Clips</h2><div id="clips"></div>
<h2>Wiedergabe</h2><div class="row"><button id="play">Pause</button><button id="prev">◀</button><button id="next">▶</button></div>
<h2>Zoom</h2><div class="row" id="zoom"></div>
<h2>Seiten</h2><div class="row"><button id="cards" class="on">Karten</button><button id="glowbtn">Glow</button></div>
<h2>Hintergrund</h2><div class="row" id="bgs"></div>
</aside>
<section id="stage" class="space"><div id="wrap"><img id="img" alt="Buch-Frame"><img id="glow" alt=""></div><div id="info"></div></section>
</main>
<script>
const D=__DATA__;
let clip=null, frame=0, playing=true, zoom=2, cards=true, timer=null, seq=null;
const img=document.getElementById('img'), glow=document.getElementById('glow'), info=document.getElementById('info');
function variant(base){const names=Object.keys(D.clips).filter(n=>n.split('@')[0]===base);
  return names.find(n=>n.endsWith('@'+(D.defaults[base]||'')))||names[0];}
function src(c,i,kind){return 'frames/'+encodeURIComponent(c)+'/'+kind+'_'+String(i).padStart(3,'0')+'.png';}
function show(){const c=D.clips[clip];img.src=src(clip,frame,cards?'card':'frame');glow.src=src(clip,frame,'glow');
  const w=c.frame_size[0]*zoom,h=c.frame_size[1]*zoom;img.style.width=glow.style.width=w+'px';img.style.height=glow.style.height=h+'px';
  info.innerHTML='<b>'+clip+'</b> · Frame '+(frame+1)+'/'+c.frames+' · '+c.durations_ms[frame]+' ms'+(c.loop?' · Loop':'')+'<br>'+(c.rationale||'');}
function tick(){clearTimeout(timer);if(!playing)return;const c=D.clips[clip];let d=c.durations_ms[frame];
  if(seq&&c.frames===1)d=D.hold;
  timer=setTimeout(()=>{if(frame<c.frames-1){frame++;}else if(seq){nextSeq();return;}else{frame=0;}show();tick();},d);}
function select(name){seq=null;clip=name;frame=0;mark();show();tick();}
function mark(){document.querySelectorAll('[data-clip]').forEach(b=>b.classList.toggle('on',b.dataset.clip===clip));
  document.getElementById('seq').classList.toggle('on',!!seq);}
function nextSeq(){seq.i++;if(seq.i>=seq.list.length){seq.i=0;}clip=seq.list[seq.i];frame=0;mark();show();tick();}
document.getElementById('seq').onclick=()=>{const list=[];D.sequence.forEach(([b,n])=>{for(let k=0;k<n;k++)list.push(variant(b));});
  seq={list,i:0};clip=list[0];frame=0;playing=true;document.getElementById('play').textContent='Pause';mark();show();tick();};
const groups={};Object.keys(D.clips).forEach(n=>{const b=n.split('@')[0];(groups[b]=groups[b]||[]).push(n);});
const box=document.getElementById('clips');
Object.entries(groups).forEach(([b,names])=>{const div=document.createElement('div');div.className='clip';
  div.innerHTML='<b>'+b+'</b>';names.forEach(n=>{const bt=document.createElement('button');bt.dataset.clip=n;
  bt.textContent=n.includes('@')?n.split('@')[1]:'abspielen';bt.onclick=()=>select(n);div.appendChild(bt);});box.appendChild(div);});
document.getElementById('play').onclick=e=>{playing=!playing;e.target.textContent=playing?'Pause':'Play';tick();};
document.getElementById('prev').onclick=()=>{playing=false;document.getElementById('play').textContent='Play';frame=(frame-1+D.clips[clip].frames)%D.clips[clip].frames;show();};
document.getElementById('next').onclick=()=>{playing=false;document.getElementById('play').textContent='Play';frame=(frame+1)%D.clips[clip].frames;show();};
[1,2,3].forEach(z=>{const b=document.createElement('button');b.textContent=z+'×';b.onclick=()=>{zoom=z;
  document.querySelectorAll('#zoom button').forEach(x=>x.classList.toggle('on',x===b));show();};if(z===zoom)b.classList.add('on');document.getElementById('zoom').appendChild(b);});
document.getElementById('cards').onclick=e=>{cards=!cards;e.target.classList.toggle('on',cards);show();};
document.getElementById('glowbtn').onclick=e=>{const on=document.getElementById('wrap').classList.toggle('glow');e.target.classList.toggle('on',on);};
[['space','Weltraum'],['grey','Grau'],['check','Raster']].forEach(([k,l])=>{const b=document.createElement('button');b.textContent=l;
  b.onclick=()=>{document.getElementById('stage').className=k;document.querySelectorAll('#bgs button').forEach(x=>x.classList.toggle('on',x===b));};
  if(k==='space')b.classList.add('on');document.getElementById('bgs').appendChild(b);});
document.getElementById('seq').click();
</script></body></html>
""".replace("__DATA__", data)


def main() -> None:
    roles = json.loads((CARDS / "roles.json").read_text())
    pages = {p.stem: Image.open(p).convert("RGBA").load() for p in CARDS.glob("*.png")}
    clips = {}
    for clip in SPEC["clips"]:
        meta_path = FRAMES / clip / "clip.json"
        if not meta_path.exists():
            continue
        composite_clip(clip, pages, roles)
        meta = json.loads(meta_path.read_text())
        clips[clip] = {k: meta[k] for k in ("frames", "durations_ms", "loop", "rationale", "frame_size", "slot_roles")}
    (BOOK / "review.html").write_text(page_html(clips))
    print(f"review -> {BOOK / 'review.html'}")


if __name__ == "__main__":
    main()
