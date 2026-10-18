"""A self-contained page that plays the feel pass 2 flipbooks composed as the game would (pure), for the user's art
gate, Documentation/plan/spells.md §5 (user 2026-10-18).

    python3 tools/blender_pixel/spells/compose.py <out.html> <build root> [--v1-root build/spells]

<build root> holds post.py folders as build.py writes them (<root>/<library>/chunky/<clip>); the v1 root holds
package 3's builds (the bolts as they were, the impacts). Scenes, each in the eight aim directions on a chosen
ground (values from game/data/spells/combat.json, proposals marked):

- Glutatem: the Rifthollow charges in, holds (cast_charge_hold) for the full 1.5 s and lets go; the tongue loops
  at its hands, and every beat (100 ms) fire balls are set at the hands and move out along the 60 degree cone
  (proposal, approved by the user: two balls a beat, the variants in turn, each ball's angle off the aim by a fixed
  sequence within the spread, its way eased out over the travel time toward the cone's 3 m, each drawn in the
  direction nearest its own heading).
- Erdstoß: the Rifthollow slams (cast_slam, contact at pose 3); at the contact the clusters rise over the 2 m area
  1.5 m ahead, each on its ground mark (proposal: five clusters, the outer ones a beat later).
- Riss-Rauch: the smoke cloud where the Rissentladung's line ends, 6 m ahead (the lightning itself is the game's).
- Bruchwelle: dust bursts round the 3 m circle's rim at the target 5 m ahead, each leaning outward.
- Bolzen: the Rifthollow flicks (cast_flick_right, contact at pose 1), the core leaves its right hand at 14 m/s for
  9 m and breaks into its impact (package 3's); the comet tail with its loose sparks (proposal: one every 0.3 to
  0.7 m of the way by a fixed sequence, set beside the path) beside package 3's puffs every 0.35 m.

Everything is drawn on the creature texel grid (0.0079 m a pixel; the player scaled from its 0.0177 m), sprites
sorted by their ground point as the game's y-sort; the camera's 25 degrees put the ground's north up the screen.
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
CREATURE_M = 0.0079
DIRS = ["n", "ne", "e", "se", "s", "sw", "w", "nw"]
PLAYER_DIRS = {"n": "north", "ne": "north-east", "e": "east", "se": "south-east", "s": "south", "sw": "south-west",
               "w": "west", "nw": "north-west"}
PLAYER_CLIPS = ("cast_charge_in", "cast_charge_hold", "cast_charge_release", "cast_slam", "cast_flick_right")
GROUNDS = {"Gras": "#4e7038", "Höhle": "#1e1c26", "Schnee": "#d6dee6", "Sand": "#c8a870"}
SCENE_CLIPS = {
    "glutatem": ("tongue", "ball_a", "ball_b", "ball_c"),
    "erdstoss_spikes": ("spike_a", "spike_b", "spike_c", "cracks"),
    "rift_smoke": ("burst",),
    "break_dust": ("burst_a", "burst_b"),
}
BOLT_V1_CLIPS = ("fly", "aura", "trail_a", "trail_b", "trail_c", "launch")
BOLT_V1_ANCHOR = (48, 64)
BOLT_CLIPS = ("fly", "aura", "spark_a", "spark_b", "launch")
IMPACT_CLIPS = ("hit", "mark")


def _png(img: Image.Image) -> str:
    buf = io.BytesIO()
    img.save(buf, "PNG")
    return base64.b64encode(buf.getvalue()).decode()


def _player() -> dict:
    hands = json.loads((RUNTIME / "hands.json").read_text())
    k = hands["pixel_size"] / CREATURE_M
    pivot = hands["pivot"]
    out: dict = {"clips": {}, "hold_hand": {}, "pivot": [pivot[0] * k, pivot[1] * k]}
    for clip in PLAYER_CLIPS:
        out["clips"][clip] = {}
        for tok, name in PLAYER_DIRS.items():
            frames = []
            for path in sorted((RUNTIME / "animations" / clip / name).glob("frame_*.png")):
                f = Image.open(path).convert("RGBA")
                frames.append(_png(f.resize((round(f.width * k), round(f.height * k)), Image.NEAREST)))
            out["clips"][clip][tok] = frames
    out["flick_hand"] = {}
    for tok, name in PLAYER_DIRS.items():
        pose = hands["clips"]["cast_charge_hold"][name][0]
        out["hold_hand"][tok] = [(pose["left"][0] + pose["right"][0]) / 2 * k, (pose["left"][1] + pose["right"][1]) / 2 * k]
        flick = hands["clips"]["cast_flick_right"][name][1]["right"]
        out["flick_hand"][tok] = [flick[0] * k, flick[1] * k]
    first = Image.open(next((RUNTIME / "animations" / "cast_slam" / "east").glob("frame_*.png")))
    out["size"] = [round(first.width * k), round(first.height * k)]
    return out


def _library(root: Path, library: str, wanted: tuple, anchor: tuple | None = None) -> dict | None:
    """A build's clips for the page; `anchor` for a build whose library is no longer in effects.py (package 3's
    bolts, every pose 100 ms)."""
    spec = None if anchor else effects.EFFECTS.get(library)
    clips = {}
    for clip in wanted:
        table = root / library / "chunky" / clip / "pixel" / "frames.json"
        if not table.exists():
            continue
        frames = json.loads(table.read_text())
        clips[clip] = {d: [base64.b64encode(Path(p).read_bytes()).decode() for p in frames[d]] for d in DIRS}
    if not clips or (spec is None and anchor is None):
        return None
    timing = {c: effects.durations(library, c) if spec else [effects.BEAT_MS] * len(clips[c]["e"]) for c in clips}
    first = Image.open(json.loads((root / library / "chunky" / next(iter(clips)) / "pixel" / "frames.json")
                                  .read_text())["e"][0])
    return {"frame": list(first.size), "anchor": list(spec["anchor"] if spec else anchor), "clips": clips,
            "timing": timing}


PAGE = """<!doctype html><html lang="de"><head><meta charset="utf-8"><title>Zauber zusammengesetzt</title>
<style>
body{margin:0;background:#121216;color:#e8e8ea;font:14px/1.4 -apple-system,system-ui,sans-serif}
header{padding:10px 16px;border-bottom:1px solid #2c2c34;display:flex;flex-wrap:wrap;gap:10px;align-items:center}
h1{font-size:16px;margin:0 12px 0 0}
button,select{background:#1d1d24;color:#e8e8ea;border:1px solid #2c2c34;border-radius:6px;padding:4px 9px;font:inherit}
button.on{border-color:#c9a45c;color:#f3d79a}
main{padding:16px;overflow:auto}canvas{image-rendering:pixelated;display:block}
p{color:#9a9aa4;max-width:1000px}
</style></head><body>
<header><h1>Zauber zusammengesetzt</h1><span id="scenes"></span></header>
<header id="candrow"><span>Kandidat <span id="cands"></span></span><span id="elrow">Element <span id="els"></span></span></header>
<header><span>Richtung <span id="dirs"></span></span><span>Boden <span id="grounds"></span></span>
<span>Größe <select id="scale"><option value="0.6">0,6 (Standardzoom)</option><option value="1" selected>1</option><option value="2">2</option><option value="3">3</option></select></span>
<span>Tempo <select id="speed"><option value="1" selected>Spieltempo</option><option value="0.25">ein Viertel</option></select></span>
<span id="breathopts">Flugzeit <select id="travel"><option value="0.5">0,5 s</option><option value="0.7" selected>0,7 s</option><option value="0.9">0,9 s</option></select>
Ballen je Takt <select id="density"><option value="1" selected>1</option><option value="2">2</option></select>
Streuung <select id="spread"><option value="15">±15°</option><option value="25" selected>±25°</option><option value="30">±30°</option></select></span>
<button id="play">Pause</button></header>
<main><canvas id="c"></canvas><p id="note"></p></main>
<script>
const D=%(data)s, GROUNDS=%(grounds)s;
const M=%(m)s, SIN=Math.sin(25*Math.PI/180), COS=Math.cos(25*Math.PI/180);
const img=s=>{const i=new Image();i.src="data:image/png;base64,"+s;return i;};
const PL={};for(const [c,dirs] of Object.entries(D.player.clips)){PL[c]={};for(const [d,fr] of Object.entries(dirs))PL[c][d]=fr.map(img);}
const L={};for(const [lib,v] of Object.entries(D.libs)){if(!v)continue;L[lib]={frame:v.frame,anchor:v.anchor,timing:v.timing,clips:{}};
  for(const [c,dirs] of Object.entries(v.clips)){L[lib].clips[c]={};for(const [d,fr] of Object.entries(dirs))L[lib].clips[c][d]=fr.map(img);}}
const DIRS=["e","ne","n","nw","w","sw","s","se"], ANG={e:0,ne:45,n:90,nw:135,w:180,sw:225,s:270,se:315};
const NOTES={glutatem:"Glutatem: 1,5 s halten. Zunge an den Händen (Schleife), je Takt (100 ms) ein oder zwei Feuerbälle (a, b, c im Wechsel), der über die Flugzeit auf 3 m hinaus gleitet und dabei wächst, abkühlt und zu Rauch wird. Winkel je Ball aus einer festen Folge innerhalb der Streuung; jeder Ball in der Richtung, die seinem eigenen Flug am nächsten liegt.",
 erdstoss_spikes:"Erdstoß: Kontakt bei Pose 3 des Schlags; fünf Stachelgruppen über der 2-m-Fläche 1,5 m voraus (Mitte zuerst, die äußeren einen Takt später), jede auf ihrer Rissmarke.",
 rift_smoke:"Riss-Rauch: dort, wo die Linie der Rissentladung 6 m voraus endet (der Blitz selbst kommt aus dem Spiel).",
 break_dust:"Bruchwelle: Staubstöße rund um den Rand des 3-m-Kreises am Ziel 5 m voraus, jeder nach außen geneigt.",
 bolt:"Bolzen: Wurf mit der rechten Hand, der Kern fliegt 14 m/s über 9 m und zerbricht im Einschlag (Paket 3). Neu: Kometenschweif im Flugclip, dazu lose Funken alle 0,3 bis 0,7 m neben der Bahn. Zum Vergleich: bisher ein Puff alle 0,35 m. Die Aura ist halb durchsichtig."};
const CANDS={bolt:[["new","Neu: Komet + Funken"],["v1","Bisher: Puffs"]]};
let cand={bolt:"new"}, elem=D.elements[0];
let scene=Object.keys(L)[0], dir="e", ground="Gras", playing=true, T=0, last=performance.now();
function buttons(id,items,cur,set,label){const b=document.getElementById(id);b.innerHTML="";for(const k of items){const x=document.createElement("button");x.textContent=label?label(k):k;if(k===cur)x.className="on";x.onclick=()=>{set(k);buttons(id,items,k,set,label);T=0;};b.appendChild(x);}}
const SN={glutatem:"Glutatem",erdstoss_spikes:"Erdstoß",rift_smoke:"Riss-Rauch",break_dust:"Bruchwelle",bolt:"Bolzen"};
const SCENE_KEYS=["glutatem","erdstoss_spikes","rift_smoke","break_dust","bolt"].filter(k=>k==="bolt"?L["bolt_"+elem]:L[k]);
function setScene(k){scene=k;document.getElementById("note").textContent=NOTES[k];document.getElementById("breathopts").style.display=k==="glutatem"?"":"none";
  const cr=document.getElementById("candrow");cr.style.display=CANDS[k]?"":"none";document.getElementById("elrow").style.display=k==="bolt"?"":"none";
  if(CANDS[k])buttons("cands",CANDS[k].map(c=>c[0]),cand[k],v=>cand[k]=v,v=>CANDS[k].find(c=>c[0]===v)[1]);}
buttons("scenes",SCENE_KEYS,scene,setScene,k=>SN[k]);
buttons("els",D.elements,elem,k=>elem=k);
setScene(scene);
buttons("dirs",["n","ne","e","se","s","sw","w","nw"],dir,k=>dir=k,k=>k.toUpperCase());
buttons("grounds",Object.keys(GROUNDS),ground,k=>ground=k);
document.getElementById("play").onclick=e=>{playing=!playing;e.target.textContent=playing?"Pause":"Abspielen";};
const c=document.getElementById("c"),ctx=c.getContext("2d");
// the view follows each scene: its middle lies this far (m) ahead of the caster along the aim
const W=1280,H=800, FOCUS={glutatem:1.3,erdstoss_spikes:1.2,rift_smoke:3.2,break_dust:4.2,bolt:4.6};
let OX=W/2, OY=H/2;
function aimView(){const a=ANG[dir]*Math.PI/180, f=FOCUS[scene]||0;OX=W/2-Math.cos(a)*f/M;OY=H/2+90+Math.sin(a)*f*SIN/M;}
function octant(a){a=((a%%360)+360)%%360;return DIRS[Math.round(a/45)%%8];}
function scr(x,y,z){return [OX+x/M, OY-y*SIN/M-(z||0)*COS/M];}
function frameOf(list,ms,t,loop){if(!list)return null;let total=0;for(const v of ms)total+=v;let u=t*1000;if(u<0)return null;
  if(loop)u%%=total;let a=0;for(let i=0;i<list.length;i++){a+=ms[i];if(u<a)return list[i];}return null;}
function sprite(list,lib,clip,d,t,loop,gx,gy,z,key,alpha){const v=L[lib];if(!v||!v.clips[clip])return;const fr=frameOf(v.clips[clip][d],v.timing[clip],t,loop);if(!fr)return;
  list.push({key:key===undefined?gy:key,draw:(S)=>{const [sx,sy]=scr(gx,gy,z);ctx.globalAlpha=alpha===undefined?1:alpha;ctx.drawImage(fr,S(sx-v.anchor[0]),S(sy-v.anchor[1]),S(v.frame[0]),S(v.frame[1]));ctx.globalAlpha=1;}});}
function player(list,clip,t,loop,hold){const fr=PL[clip][dir];let i=Math.floor(t/0.1);i=loop?i%%fr.length:Math.min(i,fr.length-1);
  if(hold!==undefined)i=hold;const f=fr[i];list.push({key:0,draw:(S)=>{const [sx,sy]=scr(0,0,0);ctx.drawImage(f,S(sx-D.player.pivot[0]),S(sy-D.player.pivot[1]),S(D.player.size[0]),S(D.player.size[1]));}});}
function glutatem(list,t){const a=ANG[dir]*Math.PI/180, travel=+document.getElementById("travel").value, spread=+document.getElementById("spread").value;
  const nin=PL.cast_charge_in[dir].length*0.1, hold=1.5, nrel=PL.cast_charge_release[dir].length*0.1, cycle=nin+hold+nrel+1.6;
  const tc=t%%cycle;
  if(tc<nin)player(list,"cast_charge_in",tc,false);else if(tc<nin+hold)player(list,"cast_charge_hold",tc-nin,true);
  else player(list,"cast_charge_release",tc-nin-hold,false,tc-nin-hold<nrel?undefined:PL.cast_charge_release[dir].length-1);
  const hh=D.player.hold_hand[dir], hx=(hh[0]-D.player.pivot[0])*M, hz=(D.player.pivot[1]-hh[1])*M/COS;
  const th=tc-nin;
  if(th>=0&&th<hold){const front=Math.sin(a)<0.1;sprite(list,"glutatem","tongue",dir,th,true,hx,0,hz,front?-0.01:0.01);}
  const per=+document.getElementById("density").value, n=Math.floor(Math.min(th,hold-0.001)/0.1)*per+per-1;
  for(let k=0;k<=n&&th>=0;k++){const age=th-Math.floor(k/per)*0.1;if(age<0)continue;
    const off=((k*0.618+0.3)%%1)*2-1, b=a+off*spread*Math.PI/180;
    const s=Math.min(age/travel,1), dist=0.25+2.35*(1-Math.pow(1-s,1.6));
    const gx=hx+Math.cos(b)*dist, gy=Math.sin(b)*dist;
    sprite(list,"glutatem",["ball_a","ball_b","ball_c"][k%%3],octant(b*180/Math.PI),age,false,gx,gy,hz,gy-0.0001*k);}}
function erdstoss(list,t){const a=ANG[dir]*Math.PI/180, cycle=0.3+3.2, tc=t%%cycle;
  player(list,"cast_slam",tc,false);const tb=tc-0.3;if(tb<0)return;
  const cx=Math.cos(a)*1.5, cy=Math.sin(a)*1.5, spots=[[0,0,0,"spike_a"],[0.62,0.1,0.1,"spike_b"],[-0.6,0.25,0.1,"spike_c"],[0.15,0.62,0.1,"spike_c"],[0.05,-0.6,0.1,"spike_b"]];
  for(const [u,v,delay,clip] of spots){const gx=cx+Math.cos(a)*u-Math.sin(a)*v, gy=cy+Math.sin(a)*u+Math.cos(a)*v;
    const lib="erdstoss_spikes";sprite(list,lib,"cracks",dir,tb-delay,false,gx,gy,0,99);
    sprite(list,lib,clip,dir,tb-delay,false,gx,gy,0,gy);}}
function riftsmoke(list,t){const a=ANG[dir]*Math.PI/180, cycle=3.0, tc=t%%cycle;player(list,"cast_charge_release",tc,false,tc<0.3?undefined:2);
  sprite(list,"rift_smoke","burst",dir,tc-0.1,false,Math.cos(a)*6,Math.sin(a)*6,0,Math.sin(a)*6);}
function breakdust(list,t){const a=ANG[dir]*Math.PI/180, cycle=0.3+2.4, tc=t%%cycle;player(list,"cast_slam",tc,false);const tb=tc-0.3;if(tb<0)return;
  const cx=Math.cos(a)*5, cy=Math.sin(a)*5, n=20;
  for(let k=0;k<n;k++){const b=2*Math.PI*k/n;const gx=cx+Math.cos(b)*3, gy=cy+Math.sin(b)*3;
    sprite(list,"break_dust",k%%2?"burst_b":"burst_a",octant(b*180/Math.PI),tb-((k*0.37)%%1)*0.1,false,gx,gy,0,gy);}}
function bolt(list,t){const a=ANG[dir]*Math.PI/180, fly=9/14, cycle=0.1+fly+2.8, tc=t%%cycle;
  player(list,"cast_flick_right",tc,false,tc<0.4?undefined:0);
  const fh=D.player.flick_hand[dir], hx=(fh[0]-D.player.pivot[0])*M, hz=(D.player.pivot[1]-fh[1])*M/COS;
  const ts=tc-0.1;if(ts<0)return;const c=cand.bolt, v1="bolt_v1_"+elem, lib=c==="v1"?v1:"bolt_"+elem;
  sprite(list,lib,"launch",dir,ts,false,hx,0,hz,-0.02);
  const flown=Math.min(ts*14,9), at=d=>[hx+Math.cos(a)*d,Math.sin(a)*d];
  if(c==="v1"){for(let k=0;k*0.35<=flown&&k*0.35<9;k++){const [gx,gy]=at(k*0.35);sprite(list,v1,["trail_a","trail_b","trail_c"][k%%3],dir,ts-k*0.35/14,false,gx,gy,hz,gy+0.001);}}
  if(c==="new"){let d=0.4;for(let k=0;d<=flown&&d<9;k++){const side=(((k*0.618+0.2)%%1)-0.5)*0.24, [gx,gy]=at(d);
    sprite(list,lib,k%%2?"spark_b":"spark_a",dir,ts-d/14,false,gx-Math.sin(a)*side,gy+Math.cos(a)*side,hz+side*0.5,gy+0.001);d+=0.3+((k*0.382+0.1)%%1)*0.4;}}
  if(ts*14<9){const [gx,gy]=at(flown);sprite(list,lib,"aura",dir,ts,true,gx,gy,hz,gy+0.0005,0.5);
    sprite(list,lib,"fly",dir,ts,true,gx,gy,hz,gy);}
  else{const [gx,gy]=at(9);const tb=ts-fly;sprite(list,"impact_"+elem,"mark",dir,tb,false,gx,gy,0,99);sprite(list,"impact_"+elem,"hit",dir,tb,false,gx,gy,0,gy);}}
const SCENES={glutatem:glutatem,erdstoss_spikes:erdstoss,rift_smoke:riftsmoke,break_dust:breakdust,bolt:bolt};
function draw(now){const dt=(now-last)/1000;last=now;if(playing)T+=dt*(+document.getElementById("speed").value);
  const scale=+document.getElementById("scale").value;c.width=Math.round(W*scale);c.height=Math.round(H*scale);ctx.imageSmoothingEnabled=false;
  ctx.fillStyle=GROUNDS[ground];ctx.fillRect(0,0,c.width,c.height);
  const S=v=>Math.round(v*scale);const list=[];aimView();
  SCENES[scene](list,T);
  list.sort((p,q)=>q.key-p.key);for(const s of list)s.draw(S);
  requestAnimationFrame(draw);}
requestAnimationFrame(draw);
</script></body></html>"""


def page(root: Path, v1_root: Path) -> str:
    libs = {lib: _library(root, lib, clips) for lib, clips in SCENE_CLIPS.items()}
    for element in effects.ELEMENTS:
        libs[f"bolt_v1_{element}"] = _library(v1_root, f"bolt_{element}", BOLT_V1_CLIPS, BOLT_V1_ANCHOR)
        libs[f"impact_{element}"] = _library(v1_root, f"impact_{element}", IMPACT_CLIPS)
        libs[f"bolt_{element}"] = _library(root, f"bolt_{element}", BOLT_CLIPS)
    data = {"player": _player(), "libs": libs, "elements": list(effects.ELEMENTS)}
    return PAGE % {"data": json.dumps(data), "grounds": json.dumps(GROUNDS), "m": CREATURE_M}


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("out", type=Path)
    ap.add_argument("root", type=Path)
    ap.add_argument("--v1-root", type=Path, default=REPO / "build" / "spells")
    a = ap.parse_args()
    a.out.parent.mkdir(parents=True, exist_ok=True)
    a.out.write_text(page(a.root, a.v1_root))
    print(a.out, round(a.out.stat().st_size / 1e6, 1), "MB")
