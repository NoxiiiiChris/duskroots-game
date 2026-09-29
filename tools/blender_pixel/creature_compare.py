"""Comparison page for mobs and animals: reference views, build variants and element colouring.

    python3 tools/blender_pixel/compare.py --creature slime
    -> build/sprites/compare_slime.html (serve build/sprites/ over http)
    python3 tools/blender_pixel/compare.py --creatures glutkaefer,eisschnepfe,kieselmolch --name fragment_mobs
    -> build/sprites/compare_fragment_mobs.html: one page with a mob switcher, animations only (no reference row)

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


def _creature_data(creature: str, with_refs: bool) -> dict:
    char = json.loads((TOOLS / "characters" / creature / "character.json").read_text())
    game = REPO / "game" if (REPO / "game").exists() else REPO.parent / "Farming" / "game"
    tints = parse_element_tints((game / "scripts/entities/entity.gd").read_text())
    ref_out = SPRITES / f"_reference_{creature}"
    ref_out.mkdir(parents=True, exist_ok=True)
    refs = {}
    for d, name in REF_FILES.items() if with_refs else ():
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
    order = list(char.get("animations", {}))  # clips in character.json order, the rest after
    animations.sort(key=lambda a: order.index(a) if a in order else len(order))
    game_meta = {a: spec.get("game", {}) for a, spec in char.get("animations", {}).items()}
    view = {**SLIME_VIEW, **char.get("compare", {})}
    if view.get("elements"):
        tints = {e: t for e, t in tints.items() if e in view["elements"]}
    glow = None
    if view.get("colour_mode") == "glow":  # full-colour creature: the element tints only the energy lines
        glow = char["bands"][char["style"]["energy_band"]]
    return {"creature": creature, "title": view.get("title", creature.capitalize()), "refs": refs,
            "variants": variants, "animations": animations, "tints": tints,
            "ramp": char.get("palette_ramp", RAMP), "game": game_meta, "view": view, "glow": glow}


def build_creature_compare(creature: str) -> Path:
    return build_group_compare(creature, [creature], with_refs=True)


def build_group_compare(name: str, creatures: list[str], with_refs: bool = False) -> Path:
    """One page for several creatures (a mob switcher when there is more than one)."""
    mobs = [_creature_data(c, with_refs) for c in creatures]
    title = mobs[0]["title"] if len(mobs) == 1 else " · ".join(m["title"] for m in mobs)
    out = SPRITES / f"compare_{name}.html"
    out.write_text(PAGE.replace("__DATA__", json.dumps({"mobs": mobs})).replace("__TITLE__", title))
    return out


PAGE = r"""<!doctype html><html lang="de"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>__TITLE__</title>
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
 <h1>__TITLE__</h1>
 <span class="grp" id="mobgrp"><label>Mob</label><select id="mob"></select></span>
 <span class="grp"><label>Animation</label><select id="anim"></select></span>
 <span class="grp"><label>Richtung</label><select id="dir"><option value="all">alle 8</option></select></span>
 <span class="grp"><button id="play" class="on">Pause</button><button id="step">Frame +1</button></span>
 <span class="grp"><label>Zoom</label><select id="zoom"><option>1</option><option selected>2</option><option>3</option><option>4</option><option>6</option></select>
  <button id="lift" title="Hebt die Frames um height_px aus character.json (so bewegt das Spiel den Slime bei Hop und Sprung)">Spiel-Höhe</button>
  <label>Hintergrund</label><select id="bg"><option value="#586c58">Gras</option><option value="#1c2330">Nacht</option><option value="#c8c2b0">Hell</option><option value="checker">Karo</option></select></span>
 <span class="grp"><label>Element</label><select id="element"><option value="">Rohdaten</option></select><button id="allel">alle Elemente</button></span>
</header>
<div id="rows"></div>
<script>
const DATA=__DATA__;
let M=DATA.mobs[0];
const ORDER=["S","SE","E","NE","N","NW","W","SW"];
const $=id=>document.getElementById(id);
const imgs={};
function img(src){if(!imgs[src]){const i=new Image();i.src=src;i.onload=draw;imgs[src]=i}return imgs[src]}
DATA.mobs.forEach((m,i)=>{const o=document.createElement("option");o.value=i;o.textContent=m.title;$("mob").append(o)});
if(DATA.mobs.length<2)$("mobgrp").hidden=true;
function mobOptions(){
 $("anim").innerHTML="";$("element").innerHTML='<option value="">Rohdaten</option>';
 {const o=document.createElement("option");o.value="*";o.textContent="alle Clips";$("anim").append(o)}
 for(const a of M.animations.filter(a=>a!=="static")){const o=document.createElement("option");o.textContent=a;$("anim").append(o)}
 if(M.animations.length<=2)$("anim").selectedIndex=1;
 for(const e of Object.keys(M.tints)){const o=document.createElement("option");o.value=e;o.textContent=e;$("element").append(o)}}
mobOptions();
$("mob").onchange=()=>{M=DATA.mobs[+$("mob").value];mobOptions();build()};
for(const d of ORDER){const o=document.createElement("option");o.value=d;o.textContent=d;$("dir").append(o)}
// one clock for every cell; each cell finds its own frame from its clip's durations
let playing=true,clock=0,last=performance.now(),allEl=false,lift=false;
const STEP_MS=100;
$("lift").onclick=()=>{lift=!lift;$("lift").classList.toggle("on",lift);draw(true)};
$("play").onclick=()=>{playing=!playing;$("play").textContent=playing?"Pause":"Play";$("play").classList.toggle("on",playing)};
$("step").onclick=()=>{clock+=STEP_MS;draw()};
function frameAt(ds){if(!ds||!ds.length)return 0;const total=ds.reduce((a,b)=>a+b,0);let t=clock%total,i=0;while(t>=ds[i]){t-=ds[i];i++}return i}
$("allel").onclick=()=>{allEl=!allEl;$("allel").classList.toggle("on",allEl);build()};
for(const id of ["anim","dir","zoom","bg","element"])$(id).onchange=build;
function hex(h){return[parseInt(h.slice(0,2),16),parseInt(h.slice(2,4),16),parseInt(h.slice(4,6),16)]}
function ramp(g,tint){const R=M.ramp;
 if(g<R.outline_max)return[0,0,0];if(g>=R.eye_min)return[255,255,255];
 const t=Math.min(1,Math.max(0,(g-R.lo)/(R.hi-R.lo)));
 if(t<R.mid){const k=R.dark+(1-R.dark)*t/R.mid;return tint.map(c=>c*k)}
 const k=R.white*(t-R.mid)/(1-R.mid);return tint.map(c=>c+(255-c)*k)}
function tinted(src,element){
 if(!element)return src;if(M.glow)return glowed(src,element);const key=src.src+"|"+element;if(tinted.c[key])return tinted.c[key];
 if(!src.complete||!src.naturalWidth)return src;
 const c=document.createElement("canvas");c.width=src.naturalWidth;c.height=src.naturalHeight;const x=c.getContext("2d");x.drawImage(src,0,0);
 const d=x.getImageData(0,0,c.width,c.height),p=d.data,tint=hex(M.tints[element]);
 for(let i=0;i<p.length;i+=4){if(!p[i+3])continue;const o=ramp(p[i],tint);p[i]=o[0];p[i+1]=o[1];p[i+2]=o[2]}
 x.putImageData(d,0,0);return tinted.c[key]=c}
tinted.c={};
// full-colour creatures: energy-line pixels (exact band colour) take the element tint and a soft halo;
// an approximation of the game glow shader, only for judging the colour per element
function glowed(src,element){const key=src.src+"|g|"+element;if(tinted.c[key])return tinted.c[key];
 if(!src.complete||!src.naturalWidth)return src;
 const w=src.naturalWidth,h=src.naturalHeight,tint=hex(M.tints[element]);
 const m=document.createElement("canvas");m.width=w;m.height=h;const mx=m.getContext("2d");mx.drawImage(src,0,0);
 const d=mx.getImageData(0,0,w,h),p=d.data;
 for(let i=0;i<p.length;i+=4){const on=p[i+3]&&p[i]===M.glow[0]&&p[i+1]===M.glow[1]&&p[i+2]===M.glow[2];
  if(on){p[i]=tint[0]+(255-tint[0])*.45;p[i+1]=tint[1]+(255-tint[1])*.45;p[i+2]=tint[2]+(255-tint[2])*.45}else p[i+3]=0}
 mx.putImageData(d,0,0);
 const c=document.createElement("canvas");c.width=w;c.height=h;const x=c.getContext("2d");x.drawImage(src,0,0);
 x.globalCompositeOperation="lighter";x.globalAlpha=.55;x.filter="blur(1.5px)";x.drawImage(m,0,0);
 x.filter="none";x.globalAlpha=1;x.globalCompositeOperation="source-over";x.drawImage(m,0,0);
 return tinted.c[key]=c}
let cells=[];
function section(title,note){const s=document.createElement("section");s.innerHTML=`<h2>${title}</h2>${note?`<p>${note}</p>`:""}<div class="row"></div>`;$("rows").append(s);return s.lastChild}
function cell(row,cap,draw,ds){const f=document.createElement("figure");const c=document.createElement("canvas");f.append(c);
 const fc=document.createElement("figcaption");fc.textContent=cap;f.append(fc);row.append(f);cells.push({c,draw,ds,f:-1})}
function build(){
 $("rows").innerHTML="";cells=[];
 const sel=$("anim").value,dsel=$("dir").value,dirs=dsel==="all"?ORDER:[dsel];
 const els=allEl?[""].concat(Object.keys(M.tints)):[$("element").value];
 const rowsFor=(title,note,fn,ds)=>{
  if(allEl){for(const d of dirs){const r=section(`${title} · ${d}`,note);for(const e of els)cell(r,e||"Rohdaten",(c,f)=>fn(c,d,e,f),ds)}}
  else{const r=section(title,note);for(const d of dirs)cell(r,d,(c,f)=>fn(c,d,els[0],f),ds)}};
 if(Object.keys(M.refs).length)rowsFor(M.view.reference_title,M.view.reference_note,(c,d,e)=>{
  const s=M.refs[d];if(!s)return;const i=img(s);blit(c,M.glow?i:tinted(i,e),0,0,i.naturalWidth||96,i.naturalHeight||96)},null);
 const anims=sel==="*"?M.animations.filter(a=>a!=="static"):[sel];
 for(const anim of anims){for(const v of M.variants){const a=v.anims[anim]||(sel==="*"?null:v.anims.static);if(!a)continue;
  const title=sel==="*"?`${anim} · ${v.label}`:v.label;
  rowsFor(title,v.note,(c,d,e,f)=>{const i=img(a.sheet);const r=a.directions.indexOf(d);if(r<0)return;
   const [w,h]=a.size,g=(M.game[anim]||{}).height_px;blit(c,tinted(i,e),(f%a.frames)*w,r*h,w,h,lift&&g?g[f%a.frames]:0)},a.durations)}}
 draw(true)}
function blit(c,src,sx,sy,w,h,up=0){
 const z=+$("zoom").value,[ox,oy,cw,ch]=M.view.crop; // up = game lift in px
 c.width=cw*z;c.height=ch*z;const x=c.getContext("2d");x.imageSmoothingEnabled=false;
 const bg=$("bg").value;
 if(bg==="checker"){for(let yy=0;yy<ch;yy+=4)for(let xx=0;xx<cw;xx+=4){x.fillStyle=((xx+yy)/4)%2?"#777":"#999";x.fillRect(xx*z,yy*z,4*z,4*z)}}
 else{x.fillStyle=bg;x.fillRect(0,0,c.width,c.height)}
 x.fillStyle="rgba(0,0,0,.25)";x.fillRect(0,(M.view.ground_row-oy)*z,cw*z,z); // ground row under the pivot
 x.drawImage(src,sx+ox,sy+oy,cw,ch,0,-up*z,cw*z,ch*z)}
function draw(force){for(const k of cells){const f=frameAt(k.ds);if(force||f!==k.f){k.f=f;k.draw(k.c,f)}}}
function tick(t){const dt=t-last;last=t;if(playing){clock+=dt;draw()}requestAnimationFrame(tick)}
build();requestAnimationFrame(tick);
</script></body></html>"""
