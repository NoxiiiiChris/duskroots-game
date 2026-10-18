"""A self-contained flight preview of the bolts for the user's art gate (pure), Documentation/plan/spells.md §5.

    python3 tools/blender_pixel/spells/flight.py <out.html> <element>=<build root> [...]

Plays a bolt as the game will (values from ElementBolt and the spell data, read below): the Rifthollow casts
(cast_flick_right, east), at its contact pose the launch burst plays at its right hand (hands.json) and the core
leaves it at 14 m/s for 9 m, moving smoothly while its frames step at the world's 100 ms beat, the aura just
behind it, a trail puff set down every 0.35 m of its way that plays its poses where it was left; at its range the bolt is
gone and the cast repeats. Everything is drawn at the creature texel grid (the player scaled from its 3.4 m per
192 px), at a chosen scale on a chosen ground. A build root holds a post.py folder per clip (fly, aura, trail,
launch).
"""
from __future__ import annotations

import argparse
import base64
import io
import json
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import effects  # noqa: E402

REPO = HERE.parents[2]
RUNTIME = REPO / "game/assets/runtime/characters/rifthollow/v6"
CAST, FACING, CONTACT = "cast_flick_right", "east", 1
CREATURE_M = 0.0079            # ElementBolt.PIXEL_SIZE
SPEED_MPS = 14.0               # game/data/spells element_bolt speed_mps (spells.md §2)
RANGE_M = 9.0
# a trail puff every so many metres of the way (proposed to the game: by distance, not by time, so the puffs join
# into one trail at any speed; ElementBolt sheds its particles every 0.04 s)
TRAIL_STEP_M = 0.35
CLIPS = ("fly", "aura", "trail_a", "trail_b", "trail_c", "launch")
IMPACT_CLIPS = ("hit", "mark")
# the break's ground point below the bolt on screen: its flight height (impacts.HIT_Z, 0.7 game m) at 25 degrees
HIT_DROP_PX = 0.7 * 0.9063 / CREATURE_M
GROUNDS = {"Gras": "#4e7038", "Höhle": "#1e1c26", "Schnee": "#d6dee6", "Sand": "#c8a870"}

PAGE = """<!doctype html><html lang="de"><head><meta charset="utf-8"><title>Zauber im Flug</title>
<style>
body{margin:0;background:#121216;color:#e8e8ea;font:14px/1.4 -apple-system,system-ui,sans-serif}
header{padding:12px 16px;border-bottom:1px solid #2c2c34;display:flex;flex-wrap:wrap;gap:12px;align-items:center}
h1{font-size:16px;margin:0 16px 0 0}
button,select{background:#1d1d24;color:#e8e8ea;border:1px solid #2c2c34;border-radius:6px;padding:4px 10px;font:inherit}
button.on{border-color:#c9a45c;color:#f3d79a}
main{padding:16px;overflow-x:auto}canvas{image-rendering:pixelated;display:block}
p{color:#9a9aa4;max-width:900px}
</style></head><body>
<header><h1>Zauber im Flug</h1><span id="els"></span><span id="grounds"></span>
<span>Größe <select id="scale"><option value="0.6">0,6 (Standardzoom)</option><option value="1" selected>1</option><option value="2">2</option></select></span>
<span>Aura <select id="aura"><option value="1">deckend</option><option value="0.5" selected>halb durchsichtig</option><option value="0">aus</option></select></span>
<span>Tempo <select id="speed"><option value="1" selected>Spieltempo</option><option value="0.25">ein Viertel</option></select></span>
</header><main><canvas id="c"></canvas>
<p>Kern 14 m/s über 9 m, ein Schweif-Puff alle 0,35 m Weg (drei Formen im Wechsel; Vorschlag fürs Spiel), am Ende der Einschlag auf dem Boden unter der Bruchstelle und die Bodenmarke. Bilder im 100-ms-Takt. Größe 1 = ein Kreatur-Texel ein Bildschirmpixel; 0,6 ≈ Standardzoom (nächster Texel je Bildschirmpixel, wie die GPU). </p></main>
<script>
const D=%(data)s, GROUNDS=%(grounds)s;
const img=s=>{const i=new Image();i.src="data:image/png;base64,"+s;return i;};
const P={frames:D.player.frames.map(img),hand:D.player.hand,size:D.player.size};
const E={};for(const [e,clips] of Object.entries(D.bolts)){E[e]={};for(const [c,fr] of Object.entries(clips))E[e][c]=fr.map(img);}
const I={};for(const [e,clips] of Object.entries(D.impacts)){I[e]={};for(const [c,fr] of Object.entries(clips))I[e][c]=fr.map(img);}
let el=Object.keys(E)[0], ground=Object.keys(GROUNDS)[0];
function buttons(id,items,cur,set){const b=document.getElementById(id);b.innerHTML="";for(const k of items){const x=document.createElement("button");x.textContent=k;if(k===cur)x.className="on";x.onclick=()=>{set(k);buttons(id,items,k,set);};b.appendChild(x);}}
buttons("els",Object.keys(E),el,k=>{el=k;t0=performance.now();});
buttons("grounds",Object.keys(GROUNDS),ground,k=>ground=k);
const c=document.getElementById("c"),ctx=c.getContext("2d");
const W=Math.round(D.range_px+P.size[0]+200),H=Math.max(P.size[1],160)+120;
let t0=performance.now(),scale=1;
const AN=D.anchor,FR=D.frame;
function frameAt(list,t,loop){const i=Math.floor(t/0.1);if(loop)return list[i%%list.length];return i<list.length?list[i]:null;}
function frameTimed(list,t,ms){let a=0;for(let i=0;i<list.length;i++){a+=ms[i]/1000;if(t<a)return list[i];}return null;}
function draw(now){scale=+document.getElementById("scale").value;const sp=+document.getElementById("speed").value;
  const auraA=+document.getElementById("aura").value;
  c.width=Math.round(W*scale);c.height=Math.round(H*scale);ctx.imageSmoothingEnabled=false;
  ctx.fillStyle=GROUNDS[ground];ctx.fillRect(0,0,c.width,c.height);
  const t=((now-t0)/1000*sp);const fly=D.range_px/D.speed_px, cycle=0.1+fly+2.6;
  const tc=t%%cycle;const px=40, py=20;
  const pose=Math.min(Math.floor(tc/0.1),P.frames.length-1);
  const pf=tc<0.4?P.frames[pose]:P.frames[0];
  const S=v=>Math.round(v*scale);
  const hand=[px+P.hand[0],py+P.hand[1]];
  const draw1=(im,x,y,a)=>{if(!im)return;ctx.globalAlpha=a===undefined?1:a;ctx.drawImage(im,S(x-AN[0]),S(y-AN[1]),S(FR[0]),S(FR[1]));ctx.globalAlpha=1;};
  const drawI=(im,x,y)=>{if(!im)return;ctx.drawImage(im,S(x-D.impact_anchor[0]),S(y-D.impact_anchor[1]),S(D.impact_frame[0]),S(D.impact_frame[1]));};
  ctx.drawImage(pf,S(px),S(py),S(P.size[0]),S(P.size[1]));
  const ts=tc-0.1;   // the bolt leaves at the contact pose
  if(ts>=0){draw1(frameAt(E[el].launch,ts,false),hand[0],hand[1]);
    const flown=Math.min(ts*D.speed_px,D.range_px);
    for(let k=0;k*D.trail_step<=flown&&k*D.trail_step<D.range_px;k++){const born=k*D.trail_step/D.speed_px;
      draw1(frameAt(E[el][["trail_a","trail_b","trail_c"][k%%3]],ts-born,false),hand[0]+k*D.trail_step,hand[1]);}
    const tb=ts-fly;   // the bolt breaks at its range: the impact on the ground below, then its mark
    if(tb>=0){const gx=hand[0]+D.range_px, gy=hand[1]+D.hit_drop;
      drawI(frameTimed(I[el].mark,tb,D.mark_ms),gx,gy);drawI(frameAt(I[el].hit,tb,false),gx,gy);}
    if(ts*D.speed_px<D.range_px){if(auraA>0)draw1(frameAt(E[el].aura,ts,true),hand[0]+flown,hand[1],auraA);
      draw1(frameAt(E[el].fly,ts,true),hand[0]+flown,hand[1]);}}
  requestAnimationFrame(draw);}
requestAnimationFrame(draw);
</script></body></html>"""


def _png(img: Image.Image) -> str:
    buf = io.BytesIO()
    img.save(buf, "PNG")
    return base64.b64encode(buf.getvalue()).decode()


def _player() -> dict:
    hands = json.loads((RUNTIME / "hands.json").read_text())
    k = hands["pixel_size"] / CREATURE_M
    frames = []
    for path in sorted((RUNTIME / "animations" / CAST / FACING).glob("frame_*.png")):
        f = Image.open(path).convert("RGBA")
        frames.append(f.resize((round(f.width * k), round(f.height * k)), Image.NEAREST))
    x, y = hands["clips"][CAST][FACING][CONTACT]["right"][:2]
    return {"frames": [_png(f) for f in frames], "hand": [x * k, y * k], "size": list(frames[0].size)}


def _clip(root: Path, clip: str) -> list[str]:
    table = json.loads((root / clip / "pixel" / "frames.json").read_text())
    return [base64.b64encode(Path(p).read_bytes()).decode() for p in table["e"]]


def page(builds: list[tuple[str, Path]]) -> str:
    bolts, impacts = {}, {}
    for element, root in builds:
        bolts[element] = {clip: _clip(root, clip) for clip in CLIPS}
        impact = root.parent.parent / f"impact_{element}" / root.name
        impacts[element] = {clip: _clip(impact, clip) for clip in IMPACT_CLIPS}
    hit = Image.open(json.loads((impact / "hit" / "pixel" / "frames.json").read_text())["e"][0])
    first = Image.open(json.loads((builds[0][1] / "fly" / "pixel" / "frames.json").read_text())["e"][0])
    data = {"player": _player(), "bolts": bolts, "speed_px": SPEED_MPS / CREATURE_M, "range_px": RANGE_M / CREATURE_M,
            "trail_step": TRAIL_STEP_M / CREATURE_M, "impacts": impacts, "hit_drop": HIT_DROP_PX,
            "impact_frame": list(hit.size), "impact_anchor": list(effects.IMPACT_ANCHOR),
            "mark_ms": effects.durations(f"impact_{builds[0][0]}", "mark"), "frame": list(first.size), "anchor": [48, 64]}
    return PAGE % {"data": json.dumps(data), "grounds": json.dumps(GROUNDS)}


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("out", type=Path)
    ap.add_argument("builds", nargs="+")
    a = ap.parse_args()
    pairs = [(b.split("=", 1)[0], Path(b.split("=", 1)[1])) for b in a.builds]
    a.out.parent.mkdir(parents=True, exist_ok=True)
    a.out.write_text(page(pairs))
    print(a.out)
