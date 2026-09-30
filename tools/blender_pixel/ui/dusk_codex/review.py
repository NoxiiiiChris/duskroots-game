"""Review page of the Dämmerkodex: build/codex/review.html (serve build/codex).

    python3 tools/blender_pixel/ui/dusk_codex/review.py

A canvas player that preloads every frame (no image swaps while playing,
user 2026-09-29: the page turn flickered) and draws the demo cards
(cards.py) into each frame through its UV map, the way the game will draw
real entries: each page pixel takes its card texel, shaded with the pixel's
tone step through the book's C+ ramp (cards.py shade.json), so a card bends
and darkens with a turning page. The player tracks the open spread: a turn
or flip moves it, and the next clip shows the pages that are really open.
Animated pages (the element matrix) keep running, and each chapter tab shows
on the side its chapter lies on (a chapter left of the open spread has its
tab on the left block), the way the game will switch them: a turn or flip
that crosses a chapter carries its tab with the page's outer edge
(clip.json tab_path), opening and closing carry the front half's tabs with
the cover's edge, and the closed book shows all tabs.
"""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parents[1] / "props"))
import geometry  # noqa: E402
import tab_motion  # noqa: E402
import world_props  # noqa: E402
from codes import BASE_TONE, SLOT_BITS, TONE_INDEX  # noqa: E402

SPEC = json.loads((HERE / "codex.json").read_text())
BOOK = REPO / "build/codex"
FRAMES = BOOK / "frames"
CARDS = BOOK / "cards"
SEQUENCE = [("static_closed", 1), ("open", 1), ("idle", 2), ("turn_fwd", 1), ("idle", 1), ("turn_back", 1),
            ("flip_fwd", 1), ("idle", 1), ("turn_fwd", 2), ("idle", 3), ("turn_fwd", 1), ("idle", 2), ("turn_fwd", 1),
            ("idle", 2), ("flip_back", 1), ("idle", 1), ("close", 1), ("static_closed", 1)]
HOLD_MS = 800   # static frames inside the sequence
ATLAS = REPO / SPEC["textures"] / "tabs.png"
TAB_MIN_AREA = 4.0   # px^2: a carried tab seen edge-on is not drawn
# Spread change per clip and the page index (relative to the open spread's left page 2s) of every slot role.
SPREAD_STEP = {"turn_fwd": 1, "turn_back": -1, "flip_fwd": 4, "flip_back": -4}
ROLE_PAGE = {
    "*": {"left": 0, "right": 1, "left_old": 0, "right_old": 1},
    "turn_fwd": {"left_new": 2, "right_new": 3},
    "turn_back": {"left_new": -2, "right_new": -1},
    "flip_fwd": {**{f"between_{k}": 1 + k for k in range(1, 7)}, "left_new": 8, "right_new": 9},
    "flip_back": {**{f"between_{k}": -k for k in range(1, 7)}, "right_new": -7, "left_new": -8},
}
# Where a clip starts when played on its own (a backward turn needs a spread behind it).
SOLO_SPREAD = {"turn_back": 1, "flip_back": 4}


PAGE = """<!doctype html>
<html lang="de"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Dämmerkodex Vorschau</title>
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
#wrap{position:relative;line-height:0}canvas{image-rendering:pixelated;display:block}
#glow{position:absolute;left:0;top:0;mix-blend-mode:screen;filter:blur(3px) brightness(1.4);opacity:0;pointer-events:none}
#wrap.glow #glow{opacity:.55}
#info{position:absolute;left:16px;bottom:12px;color:var(--dim);font-size:12px;line-height:1.5;max-width:60%}
#load{position:absolute;inset:0;display:flex;align-items:center;justify-content:center;color:var(--dim)}
@media (max-width:760px){main{grid-template-columns:1fr}aside{border-right:0;border-bottom:1px solid var(--line)}}
</style></head><body>
<header><h1>Dämmerkodex · Buch-Vorschau</h1><span>Blender-Master → gestufte Posen → Duskroot-C+-Pixel-Post · 432×360 nativ · im Spiel 2×</span></header>
<main><aside>
<h2>Ablauf</h2><div class="row"><button id="seq">Gesamter Ablauf ▶</button></div>
<h2>Clips</h2><div class="row" id="clips"></div>
<h2>Wiedergabe</h2><div class="row"><button id="play">Pause</button><button id="prev">◀</button><button id="next">▶</button></div>
<h2>Zoom</h2><div class="row" id="zoom"></div>
<h2>Seiten</h2><div class="row"><button id="cards" class="on">Karten</button><button id="glowbtn">Glow</button></div>
<h2>Hintergrund</h2><div class="row" id="bgs"></div>
</aside>
<section id="stage" class="space"><div id="load">Lade Frames …</div><div id="wrap"><canvas id="view"></canvas><canvas id="glow"></canvas></div><div id="info"></div></section>
</main>
<script>
const D=__DATA__;
const view=document.getElementById('view'), glowC=document.getElementById('glow'), info=document.getElementById('info');
let clip=null, frame=0, spread=0, playing=true, zoom=2, cards=true, timer=null, seq=null;
const pix={}, pages={}, cache={};
const CONTENT_TICK=D.pages.reduce((m,p)=>Math.min(m,p.ms),1e9);
function src(c,i,k){return 'frames/'+encodeURIComponent(c)+'/'+k+'_'+String(i).padStart(3,'0')+'.png';}
function load(url){return new Promise((ok,bad)=>{const im=new Image();im.onload=()=>{const c=document.createElement('canvas');
  c.width=im.width;c.height=im.height;const x=c.getContext('2d');x.drawImage(im,0,0);ok(x.getImageData(0,0,im.width,im.height));};
  im.onerror=()=>bad(url);im.src=url;});}
async function preload(){const jobs=[];
  for(const [c,m] of Object.entries(D.clips)){pix[c]=[];for(let i=0;i<m.frames;i++){pix[c][i]={};
    for(const k of ['frame','uv','glow','tabs'])jobs.push(load(src(c,i,k)).then(d=>pix[c][i][k]=d));}}
  D.pages.forEach(p=>p.frames.forEach(f=>jobs.push(load('cards/'+f+'.png').then(d=>pages[f]=d))));
  await Promise.all(jobs);document.getElementById('load').remove();}
function pageFor(c,role,s,tick){const off=(D.rolePage[c]||{})[role]??D.rolePage['*'][role];
  if(off===undefined)return null;const i=2*s+off;if(i<0||i>=D.pages.length)return null;
  const p=D.pages[i];return pages[p.frames[tick%p.frames.length]];}
const SHEETS=['A','B','C','D'];
let atlas=null;
// A carried tab in perspective: fill its screen parallelogram (o + a u + b v) from the tab
// atlas (nearest texel, chamfered free end), shade it, then ring it with the navy outline.
function warpTab(out,chapter,q){const drawn=new Set();
  fillFace(out,chapter,q,q.w,q.tone_side,drawn,true);fillFace(out,chapter,q,q.v,q.tone,drawn,false);
  const W=out.width,H=out.height;
  for(const k of drawn){const x=k%W,y=(k-x)/W;for(const [dx,dy] of [[1,0],[-1,0],[0,1],[0,-1]]){const X=x+dx,Y=y+dy;
    if(X<0||Y<0||X>=W||Y>=H||drawn.has(Y*W+X))continue;const i=(Y*W+X)*4;
    out.data[i]=D.tab.outline[0];out.data[i+1]=D.tab.outline[1];out.data[i+2]=D.tab.outline[2];out.data[i+3]=255;}}}
// one face of a carried tab: the top samples the atlas, the front edge its seam colour
function fillFace(out,chapter,q,v,tone,drawn,edge){const det=q.u[0]*v[1]-q.u[1]*v[0];if(Math.abs(det)<D.tab.minArea)return;
  const W=out.width,H=out.height,xs=[0,q.u[0],v[0],q.u[0]+v[0]],ys=[0,q.u[1],v[1],q.u[1]+v[1]];
  const x0=Math.max(0,Math.floor(q.o[0]+Math.min(...xs))),x1=Math.min(W-1,Math.ceil(q.o[0]+Math.max(...xs)));
  const y0=Math.max(0,Math.floor(q.o[1]+Math.min(...ys))),y1=Math.min(H-1,Math.ceil(q.o[1]+Math.max(...ys)));
  const tw=atlas.width-D.tab.tex0, th=D.tab.h, cu=D.tab.chamfer/tw, cv=D.tab.chamfer/th;
  for(let y=y0;y<=y1;y++)for(let x=x0;x<=x1;x++){const px=x+0.5-q.o[0],py=y+0.5-q.o[1];
    const a=(px*v[1]-py*v[0])/det,b=(q.u[0]*py-q.u[1]*px)/det;if(a<0||a>=1||b<0||b>=1)continue;
    if(edge?a>1-cu:(1-a)/cu+Math.min(b,1-b)/cv<1)continue;  // chamfered free end (the band stops where it starts)
    const tx=edge?0:D.tab.tex0+Math.floor(a*tw),ty=chapter*th+(edge?0:Math.min(th-1,Math.floor((1-b)*th))),t=(ty*atlas.width+tx)*4;
    const col=D.tabShade[atlas.data[t]+','+atlas.data[t+1]+','+atlas.data[t+2]][tone],i=(y*W+x)*4;
    out.data[i]=col[0];out.data[i+1]=col[1];out.data[i+2]=col[2];out.data[i+3]=255;drawn.add(y*W+x);}}
function closedPose(c,i){return c==='static_closed'||c==='close'||(c==='open'&&i<D.clips[c].frames-1);}
// chapter index -> sheet whose page carries its tab across the spine in this clip
const HINGED=['static_closed','open','close'];
function carried(c,s){const out={};D.chapters.forEach((ch,k)=>{const st=ch.start_spread;
  if(HINGED.includes(c)&&s>=1&&st<=s)out[k]='front';  // the tab lives on the front half: it rides the cover
  if(c==='turn_fwd'&&st===s+1)out[k]='A';if(c==='turn_back'&&st===s)out[k]='A';
  SHEETS.forEach((sh,j)=>{if(c==='flip_fwd'&&st===s+j+1)out[k]=sh;if(c==='flip_back'&&st===s-j)out[k]=sh;});});return out;}
// moving: chapter -> its carried tab this frame: a quad to warp, or {rest: side} (show the rendered tab)
function tabShown(t,s,closed,moving){const k=t-1, n=D.chapters.length, left=k>=n, m=moving[k%n];
  if(m)return m.rest?(m.rest==='left')===left:false;if(closed)return !left;
  return left===(s>=1&&D.chapters[k%n].start_spread<=s);}
function composite(c,i,s,tick){const key=c+'|'+i+'|'+s+'|'+cards+'|'+tick;if(cache[key])return cache[key];
  const f=pix[c][i].frame, uv=pix[c][i].uv.data, tb=pix[c][i].tabs.data, out=new ImageData(new Uint8ClampedArray(f.data),f.width,f.height);
  const closed=closedPose(c,i), path=D.clips[c].tab_path[i]||{}, moving={};
  for(const [k,sh] of Object.entries(carried(c,s)))if(path[sh])moving[k]=path[sh].rest?path[sh]:path[sh][k];
  for(let p=0;p<tb.length;p+=4){if(tb[p]&&!tabShown(tb[p],s,closed,moving))out.data[p+3]=0;}
  if(cards){const roles=D.clips[c].slot_roles, o=out.data, pageOf={};
    for(let p=0;p<uv.length;p+=4){if(!uv[p+3])continue;const slot=uv[p+2]&D.slotMask, tone=(uv[p+2]>>D.slotBits)-1;
      if(!(slot in pageOf))pageOf[slot]=pageFor(c,roles[String(slot)],s,tick);const pg=pageOf[slot];if(!pg)continue;
      const t=(uv[p+1]*pg.width+uv[p])*4;if(pg.data[t+3]<128)continue;
      const col=D.shade[pg.data[t]+','+pg.data[t+1]+','+pg.data[t+2]][tone];
      o[p]=col[0];o[p+1]=col[1];o[p+2]=col[2];o[p+3]=255;}}
  for(const [k,q] of Object.entries(moving))if(!q.rest)warpTab(out,+k,q);
  return cache[key]=out;}
function contentTick(){return Math.floor(performance.now()/CONTENT_TICK);}
function show(){const m=D.clips[clip];view.width=glowC.width=m.frame_size[0];view.height=glowC.height=m.frame_size[1];
  view.getContext('2d').putImageData(composite(clip,frame,spread,contentTick()%8),0,0);glowC.getContext('2d').putImageData(pix[clip][frame].glow,0,0);
  for(const c of [view,glowC]){c.style.width=m.frame_size[0]*zoom+'px';c.style.height=m.frame_size[1]*zoom+'px';}
  info.innerHTML='<b>'+clip+'</b> · Frame '+(frame+1)+'/'+m.frames+' · '+m.durations_ms[frame]+' ms'+(m.loop?' · Loop':'')+' · Doppelseite '+(spread+1)+'<br>'+(m.rationale||'');}
function advance(){const m=D.clips[clip];if(frame<m.frames-1){frame++;return;}
  if(seq){spread+=D.spreadStep[clip]||0;seq.i=(seq.i+1)%seq.list.length;if(seq.i===0)spread=0;clip=seq.list[seq.i];frame=0;mark();return;}
  frame=0;}
function tick(){clearTimeout(timer);if(!playing)return;const m=D.clips[clip];const d=(seq&&m.frames===1)?D.hold:m.durations_ms[frame];
  timer=setTimeout(()=>{advance();show();tick();},d);}
function select(n){seq=null;clip=n;frame=0;spread=D.solo[n]||0;mark();show();tick();}
function mark(){document.querySelectorAll('[data-clip]').forEach(b=>b.classList.toggle('on',!seq&&b.dataset.clip===clip));
  document.getElementById('seq').classList.toggle('on',!!seq);}
function startSeq(){const list=[];D.sequence.forEach(([b,n])=>{for(let k=0;k<n;k++)list.push(b);});
  seq={list,i:0};clip=list[0];frame=0;spread=0;playing=true;document.getElementById('play').textContent='Pause';mark();show();tick();}
function stop(){playing=false;document.getElementById('play').textContent='Play';clearTimeout(timer);}
document.getElementById('seq').onclick=startSeq;
Object.keys(D.clips).forEach(n=>{const bt=document.createElement('button');bt.dataset.clip=n;bt.textContent=n;
  bt.onclick=()=>select(n);document.getElementById('clips').appendChild(bt);});
document.getElementById('play').onclick=e=>{playing=!playing;e.target.textContent=playing?'Pause':'Play';tick();};
document.getElementById('prev').onclick=()=>{stop();frame=(frame-1+D.clips[clip].frames)%D.clips[clip].frames;show();};
document.getElementById('next').onclick=()=>{stop();frame=(frame+1)%D.clips[clip].frames;show();};
[1,2,3].forEach(z=>{const b=document.createElement('button');b.textContent=z+'×';b.onclick=()=>{zoom=z;
  document.querySelectorAll('#zoom button').forEach(x=>x.classList.toggle('on',x===b));show();};if(z===zoom)b.classList.add('on');document.getElementById('zoom').appendChild(b);});
document.getElementById('cards').onclick=e=>{cards=!cards;e.target.classList.toggle('on',cards);show();};
document.getElementById('glowbtn').onclick=e=>{const on=document.getElementById('wrap').classList.toggle('glow');e.target.classList.toggle('on',on);};
[['space','Weltraum'],['grey','Grau'],['check','Raster']].forEach(([k,l])=>{const b=document.createElement('button');b.textContent=l;
  b.onclick=()=>{document.getElementById('stage').className=k;document.querySelectorAll('#bgs button').forEach(x=>x.classList.toggle('on',x===b));};
  if(k==='space')b.classList.add('on');document.getElementById('bgs').appendChild(b);});
setInterval(()=>{if(clip&&pix[clip])view.getContext('2d').putImageData(composite(clip,frame,spread,contentTick()%8),0,0);},CONTENT_TICK/2);
preload().then(()=>load('tabs.png')).then(a=>{atlas=a;}).then(startSeq).catch(u=>{document.getElementById('load').textContent='Fehlt: '+u;});
</script></body></html>
"""


def tab_shade() -> dict:
    """Every tab atlas colour through the book's C+ ramp (deep, shadow, base, light), like post.py."""
    from PIL import Image
    low = BASE_TONE + min(TONE_INDEX)
    colours = {c[:3] for c in Image.open(ATLAS).convert("RGBA").get_flattened_data()}
    return {"%d,%d,%d" % c: [list(t) for t in world_props.ramp(c)[low:low + len(TONE_INDEX)]] for c in sorted(colours)}


def main() -> None:
    clips = {}
    for clip in SPEC["clips"]:
        meta_path = FRAMES / clip / "clip.json"
        meta = json.loads(meta_path.read_text()) if meta_path.exists() else {}
        if meta and meta.get("tab_format") != tab_motion.FORMAT:
            raise SystemExit(f"{meta_path}: posted by an older post.py, re-run post.py (build.py --post-only)")
        if meta:
            clips[clip] = {k: meta[k] for k in ("frames", "durations_ms", "loop", "rationale", "frame_size", "slot_roles",
                                                "tab_path")}
    present = set(clips)
    book = json.loads((CARDS / "pages.json").read_text())
    data = {"clips": clips, "sequence": [s for s in SEQUENCE if s[0] in present], "hold": HOLD_MS,
            "pages": book["pages"], "chapters": book["chapters"],
            "shade": json.loads((CARDS / "shade.json").read_text()), "rolePage": ROLE_PAGE,
            "spreadStep": SPREAD_STEP, "solo": SOLO_SPREAD,
            "slotBits": SLOT_BITS, "slotMask": (1 << SLOT_BITS) - 1, "tabShade": tab_shade(),
            "tab": {"tex0": tab_motion.TEX0, "h": SPEC["layout"]["tab_h"], "chamfer": geometry.TAB_CHAMFER,
                    "outline": SPEC["post"]["outline"], "minArea": TAB_MIN_AREA}}
    shutil.copy(ATLAS, BOOK / "tabs.png")
    (BOOK / "review.html").write_text(PAGE.replace("__DATA__", json.dumps(data)))
    print(f"review -> {BOOK / 'review.html'}")


if __name__ == "__main__":
    main()
