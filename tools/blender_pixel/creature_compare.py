"""Comparison page for mobs and animals: reference views, build variants and element colouring.

    python3 tools/blender_pixel/compare.py --creature slime
    -> build/sprites/compare_slime.html (serve build/sprites/ over http)

Rows: the approved reference (character.json "reference_dir"), the active build
build/sprites/<creature>/ and every variant build/sprites/<creature>_<name>/.
Labels and notes come from build/variants/<creature>_variants.json
({name: {"label": ..., "note": ...}}). Element colouring previews the palette-ramp
mapping (grey band -> element ramp, ELEMENT_TINTS of entity.gd) with character.json
"palette_ramp" (RAMP is only the fallback for creatures without one).
"""
from __future__ import annotations

import json
import re
import shutil
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]
SPRITES = REPO / "build" / "sprites"
REF_FILES = {"N": "north", "NE": "northeast", "E": "east", "SE": "southeast",
             "S": "south", "SW": "southwest", "W": "west", "NW": "northwest"}

# Palette ramp (user decision 2026-09-25, constants pending review): grey value g of a
# band -> t in [0,1] between `lo` and `hi`; t=0 -> tint*dark, t=mid -> tint,
# t=1 -> tint mixed towards white by `white`. Outline (g < outline_max) stays black,
# eyes (g >= eye_min) stay white and glow.
# Page view per creature (character.json "compare" overrides): crop [x, y, w, h] of the frame,
# the ground row drawn under the pivot, the reference title, colour mode ("ramp" = grey bands
# through the palette ramp, "glow" = full colour, element tints the energy lines only).
SLIME_VIEW = {"crop": [6, 0, 84, 80], "ground_row": 73, "colour_mode": "ramp",
              "reference_title": "Referenz (slime_v2 idle, South kanonisch)",
              "reference_note": "Verbindliche Designreferenz; Laufzeit-Einfärbung heute: Multiply mit body_tint."}
RAMP = {"lo": 36, "hi": 216, "dark": 0.28, "mid": 0.5, "white": 0.75, "outline_max": 8, "eye_min": 240}


def parse_element_tints(entity_src: str) -> dict:
    block = entity_src[entity_src.index("const ELEMENT_TINTS"):]
    block = block[:block.index("}") + 1]
    return dict(re.findall(r'"(\w+)":Color\("([0-9a-fA-F]{6})"\)', block))


def _read_anims(vdir: Path) -> dict:
    anims = {}
    for mp in sorted((vdir / "exports" / "metadata").glob("*.json")):
        if mp.stem.endswith("_qa"):
            continue
        meta = json.loads(mp.read_text())
        anims[meta["animation"]] = {"sheet": f"{vdir.name}/exports/sheets/{meta['sheet']}",
                                    "directions": meta["directions"], "frames": meta["frames_per_direction"],
                                    "durations": meta.get("frame_durations_ms"), "fps": meta.get("fps"),
                                    "loop": meta.get("loop"), "size": meta["frame_size"]}
    return anims


def build_creature_compare(creature: str) -> Path:
    char = json.loads((TOOLS / "characters" / creature / "character.json").read_text())
    game = REPO / "game" if (REPO / "game").exists() else REPO.parent / "Farming" / "game"
    tints = parse_element_tints((game / "scripts/entities/entity.gd").read_text())
    ref_out = SPRITES / f"_reference_{creature}"
    ref_out.mkdir(parents=True, exist_ok=True)
    refs = {}
    for d, name in REF_FILES.items():
        src = REPO / char["reference_dir"] / f"{name}.png"
        if src.exists():
            shutil.copyfile(src, ref_out / f"{name}.png")
            refs[d] = f"{ref_out.name}/{name}.png"
    labels_file = REPO / "build" / "variants" / f"{creature}_variants.json"
    labels = json.loads(labels_file.read_text()) if labels_file.exists() else {}
    variants = []
    active = SPRITES / creature
    if (active / "exports" / "metadata").exists():
        lab = labels.get("", {})
        variants.append({"id": creature, "label": lab.get("label", "aktiv (Master)"), "note": lab.get("note", ""),
                         "anims": _read_anims(active)})
    for vdir in sorted(SPRITES.glob(f"{creature}_*")):
        if not (vdir / "exports" / "metadata").exists():
            continue
        name = vdir.name[len(creature) + 1:]
        lab = labels.get(name, {})
        variants.append({"id": vdir.name, "label": lab.get("label", name), "note": lab.get("note", ""),
                         "anims": _read_anims(vdir)})
    animations = []
    for v in variants:
        for a in v["anims"]:
            if a not in animations:
                animations.append(a)
    game_meta = {a: spec.get("game", {}) for a, spec in char.get("animations", {}).items()}
    view = {**SLIME_VIEW, **char.get("compare", {})}
    if view.get("elements"):
        tints = {e: t for e, t in tints.items() if e in view["elements"]}
    glow = None
    if view.get("colour_mode") == "glow":  # full-colour creature: the element tints only the energy lines
        glow = char["bands"][char["style"]["energy_band"]]
    data = {"creature": creature, "refs": refs, "variants": variants, "animations": animations,
            "tints": tints, "ramp": char.get("palette_ramp", RAMP), "game": game_meta, "view": view,
            "glow": glow}
    out = SPRITES / f"compare_{creature}.html"
    out.write_text(PAGE.replace("__DATA__", json.dumps(data)).replace("__TITLE__", creature.capitalize()))
    return out


PAGE = r"""<!doctype html><html lang="de"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>__TITLE__ Vergleich</title>
<style>
:root{--bg:#1d241d;--panel:#273027;--text:#e4e8df;--muted:#9aa596;--accent:#c9f06b}
body{margin:0;background:var(--bg);color:var(--text);font:13px/1.4 system-ui,sans-serif}
header{position:sticky;top:0;z-index:2;background:var(--panel);padding:8px 12px;display:flex;flex-wrap:wrap;gap:6px 14px;align-items:center;border-bottom:1px solid #394439}
header h1{font-size:14px;margin:0 6px 0 0}
.grp{display:flex;gap:4px;align-items:center;flex-wrap:wrap}
label{color:var(--muted)} select,button{background:#1a201a;color:var(--text);border:1px solid #465246;border-radius:6px;padding:3px 7px;font:inherit}
button{cursor:pointer} button.on{border-color:var(--accent);color:var(--accent)}
section{margin:10px;background:var(--panel);border-radius:10px;padding:8px 10px}
section h2{font-size:13px;margin:0 0 2px} section p{margin:0 0 6px;color:var(--muted);max-width:900px}
.row{display:flex;flex-wrap:wrap;gap:8px}
figure{margin:0} figcaption{color:var(--muted);font-size:11px;text-align:center}
canvas{display:block;image-rendering:pixelated;border-radius:6px}
</style></head><body>
<header>
 <h1>__TITLE__ Vergleich</h1>
 <span class="grp"><label>Animation</label><select id="anim"></select></span>
 <span class="grp"><label>Richtung</label><select id="dir"><option value="all">alle 8</option></select></span>
 <span class="grp"><button id="play" class="on">Pause</button><button id="step">Frame +1</button></span>
 <span class="grp"><label>Zoom</label><select id="zoom"><option>2</option><option selected>3</option><option>4</option><option>6</option></select>
  <button id="lift" class="on" title="Hebt die Frames um height_px aus character.json (so bewegt das Spiel den Slime bei Hop und Sprung)">Spiel-Höhe</button>
  <label>Hintergrund</label><select id="bg"><option value="#586c58">Gras</option><option value="#1c2330">Nacht</option><option value="#c8c2b0">Hell</option><option value="checker">Karo</option></select></span>
 <span class="grp"><label>Element</label><select id="element"><option value="">Rohdaten</option></select><button id="allel">alle Elemente</button></span>
</header>
<div id="rows"></div>
<script>
const D=__DATA__;
const ORDER=["S","SE","E","NE","N","NW","W","SW"];
const $=id=>document.getElementById(id);
const imgs={};
function img(src){if(!imgs[src]){const i=new Image();i.src=src;i.onload=draw;imgs[src]=i}return imgs[src]}
for(const a of D.animations){const o=document.createElement("option");o.textContent=a;$("anim").append(o)}
for(const d of ORDER){const o=document.createElement("option");o.value=d;o.textContent=d;$("dir").append(o)}
for(const e of Object.keys(D.tints)){const o=document.createElement("option");o.value=e;o.textContent=e;$("element").append(o)}
let playing=true,frame=0,last=performance.now(),acc=0,allEl=false,lift=true;
$("lift").onclick=()=>{lift=!lift;$("lift").classList.toggle("on",lift);draw()};
$("play").onclick=()=>{playing=!playing;$("play").textContent=playing?"Pause":"Play";$("play").classList.toggle("on",playing)};
$("step").onclick=()=>{frame++;draw()};
$("allel").onclick=()=>{allEl=!allEl;$("allel").classList.toggle("on",allEl);build()};
for(const id of ["anim","dir","zoom","bg","element"])$(id).onchange=build;
function hex(h){return[parseInt(h.slice(0,2),16),parseInt(h.slice(2,4),16),parseInt(h.slice(4,6),16)]}
function ramp(g,tint){const R=D.ramp;
 if(g<R.outline_max)return[0,0,0];if(g>=R.eye_min)return[255,255,255];
 const t=Math.min(1,Math.max(0,(g-R.lo)/(R.hi-R.lo)));
 if(t<R.mid){const k=R.dark+(1-R.dark)*t/R.mid;return tint.map(c=>c*k)}
 const k=R.white*(t-R.mid)/(1-R.mid);return tint.map(c=>c+(255-c)*k)}
function tinted(src,element){
 if(!element)return src;if(D.glow)return glowed(src,element);const key=src.src+"|"+element;if(tinted.c[key])return tinted.c[key];
 if(!src.complete||!src.naturalWidth)return src;
 const c=document.createElement("canvas");c.width=src.naturalWidth;c.height=src.naturalHeight;const x=c.getContext("2d");x.drawImage(src,0,0);
 const d=x.getImageData(0,0,c.width,c.height),p=d.data,tint=hex(D.tints[element]);
 for(let i=0;i<p.length;i+=4){if(!p[i+3])continue;const o=ramp(p[i],tint);p[i]=o[0];p[i+1]=o[1];p[i+2]=o[2]}
 x.putImageData(d,0,0);return tinted.c[key]=c}
tinted.c={};
// full-colour creatures: energy-line pixels (exact band colour) take the element tint and a soft halo;
// an approximation of the game glow shader, only for judging the colour per element
function glowed(src,element){const key=src.src+"|g|"+element;if(tinted.c[key])return tinted.c[key];
 if(!src.complete||!src.naturalWidth)return src;
 const w=src.naturalWidth,h=src.naturalHeight,tint=hex(D.tints[element]);
 const m=document.createElement("canvas");m.width=w;m.height=h;const mx=m.getContext("2d");mx.drawImage(src,0,0);
 const d=mx.getImageData(0,0,w,h),p=d.data;
 for(let i=0;i<p.length;i+=4){const on=p[i+3]&&p[i]===D.glow[0]&&p[i+1]===D.glow[1]&&p[i+2]===D.glow[2];
  if(on){p[i]=tint[0]+(255-tint[0])*.45;p[i+1]=tint[1]+(255-tint[1])*.45;p[i+2]=tint[2]+(255-tint[2])*.45}else p[i+3]=0}
 mx.putImageData(d,0,0);
 const c=document.createElement("canvas");c.width=w;c.height=h;const x=c.getContext("2d");x.drawImage(src,0,0);
 x.globalCompositeOperation="lighter";x.globalAlpha=.55;x.filter="blur(1.5px)";x.drawImage(m,0,0);
 x.filter="none";x.globalAlpha=1;x.globalCompositeOperation="source-over";x.drawImage(m,0,0);
 return tinted.c[key]=c}
let cells=[];
function section(title,note){const s=document.createElement("section");s.innerHTML=`<h2>${title}</h2>${note?`<p>${note}</p>`:""}<div class="row"></div>`;$("rows").append(s);return s.lastChild}
function cell(row,cap,draw){const f=document.createElement("figure");const c=document.createElement("canvas");f.append(c);
 const fc=document.createElement("figcaption");fc.textContent=cap;f.append(fc);row.append(f);cells.push({c,draw})}
function build(){
 $("rows").innerHTML="";cells=[];
 const anim=$("anim").value,dsel=$("dir").value,dirs=dsel==="all"?ORDER:[dsel];
 const els=allEl?[""].concat(Object.keys(D.tints)):[$("element").value];
 const rowsFor=(title,note,fn)=>{
  if(allEl){for(const d of dirs){const r=section(`${title} · ${d}`,note);for(const e of els)cell(r,e||"Rohdaten",(c,f)=>fn(c,d,e,f))}}
  else{const r=section(title,note);for(const d of dirs)cell(r,d,(c,f)=>fn(c,d,els[0],f))}};
 rowsFor(D.view.reference_title,D.view.reference_note,(c,d,e)=>{
  const s=D.refs[d];if(!s)return;const i=img(s);blit(c,D.glow?i:tinted(i,e),0,0,i.naturalWidth||96,i.naturalHeight||96)});
 for(const v of D.variants){const a=v.anims[anim]||v.anims.static;if(!a)continue;
  rowsFor(v.label,v.note,(c,d,e,f)=>{const i=img(a.sheet);const r=a.directions.indexOf(d);if(r<0)return;
   const [w,h]=a.size,g=(D.game[anim]||{}).height_px;blit(c,tinted(i,e),(f%a.frames)*w,r*h,w,h,lift&&g?g[f%a.frames]:0)})}
 draw()}
function blit(c,src,sx,sy,w,h,up=0){
 const z=+$("zoom").value,[ox,oy,cw,ch]=D.view.crop; // up = game lift in px
 c.width=cw*z;c.height=ch*z;const x=c.getContext("2d");x.imageSmoothingEnabled=false;
 const bg=$("bg").value;
 if(bg==="checker"){for(let yy=0;yy<ch;yy+=4)for(let xx=0;xx<cw;xx+=4){x.fillStyle=((xx+yy)/4)%2?"#777":"#999";x.fillRect(xx*z,yy*z,4*z,4*z)}}
 else{x.fillStyle=bg;x.fillRect(0,0,c.width,c.height)}
 x.fillStyle="rgba(0,0,0,.25)";x.fillRect(0,(D.view.ground_row-oy)*z,cw*z,z); // ground row under the pivot
 x.drawImage(src,sx+ox,sy+oy,cw,ch,0,-up*z,cw*z,ch*z)}
function draw(){for(const k of cells)k.draw(k.c,frame)}
function durations(){const anim=$("anim").value;for(const v of D.variants){const a=v.anims[anim];if(a&&a.durations)return a.durations}return null}
function tick(t){const dt=t-last;last=t;
 if(playing){const ds=durations();if(ds){acc+=dt;while(acc>=ds[frame%ds.length]){acc-=ds[frame%ds.length];frame++;draw()}}}
 requestAnimationFrame(tick)}
build();requestAnimationFrame(tick);
</script></body></html>"""
