"""Review page for the eight Ancients' Blender masters (plain Python; renders through Blender on demand).

    python3 tools/blender_pixel/ancients_preview.py [--render | --post] [--only sylvaroth,...] [--jobs N]
    -> build/sprites/ancients_preview.html (open directly or serve build/sprites/ over http)

The canon (name, force, title, principle) comes from game/scripts/entities/ancient_registry.gd, the force
colours from entity.gd ELEMENT_TINTS. An Ancient counts as built once tools/blender_pixel/characters/<id>/
character.json exists: the page then shows its clips (every direction, stepped at frame_durations_ms, with the
pose semantics), the rest pose, the rig (bones, clay stress sheet) and its decisions. The frames are the pixel
sprites of creature_layers.py: the body in every character.json style variant (the user picks one), the FX
layer in look C+; --render renders every clip, the rest pose and the clay sheet again and posts them, --post
posts every clip's renders again (after a change of the look), otherwise only what is missing is rendered and
only the clips whose pixel frames are older than their renders are posted. Unbuilt Ancients
show their source reference image, if any. Every layer (a body look, the FX layer, each ground variant) is
cropped to the union of its visible pixels and stored as one strip per direction (columns = poses, logical
pixels); the page loads only the strips it shows and draws them unsmoothed at whole-number zoom.
"""
from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image

from build import BLENDER, render_raw
from creature_compare import parse_element_tints
import creature_layers
from creature_layers import FX_DIR, GROUND_INFIX, pixel_frame, post_character
from model_gate import ORDER

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]
SPRITES = REPO / "build" / "sprites"
GAME = REPO / "game"
REGISTRY = GAME / "scripts" / "entities" / "ancient_registry.gd"
STATIC = "static"
STANCE = "stance"         # a creature's natural standing pose; the rest pose shown instead of the rig's A-pose
RIG_GATE = "rig_stress"
CLAY_ANGLES = "0,45,90,180"
CLAY_SIZE = 256


def registry() -> dict[str, dict]:
    """AncientRegistry.ANCIENTS in declaration order: id -> force, category, title, principle."""
    src = REGISTRY.read_text()
    pat = re.compile(r'"(\w+)":\{"force":"(\w+)","category":(\w+),"title":"([^"]+)","principle":"([^"]+)"')
    found = {m[0]: {"force": m[1], "category": m[2].lower(), "title": m[3], "principle": m[4]}
             for m in pat.findall(src)}
    declared = re.findall(r'^\s*"(\w+)":\{"force"', src, re.M)
    if not found or len(found) != len(declared):
        raise ValueError(f"{REGISTRY.name}: parsed {sorted(found)} of {declared}; the ANCIENTS line format changed")
    return found


def _clips(char: dict) -> list[str]:
    """The rest pose (the stance clip, else the static rig rest) and every clip but the rig gate."""
    rest = [] if STANCE in char["animations"] else [STATIC]
    return [*rest, *(a for a in char["animations"] if a != RIG_GATE)]


def render(ancient: str, char: dict, force: bool, jobs: int = 1) -> None:
    """Raw frames (and FX layers) of every clip and the clay rig-stress sheet (only missing ones unless force),
    `jobs` Blender renders at a time."""
    raw = SPRITES / ancient / "renders" / "raw"
    todo = []                                   # (clip, ground set or None)
    for anim in _clips(char):
        if force or not (raw / anim / "manifest.json").exists():
            todo.append((anim, None))
        for ground in _ground_variants(char, anim):
            if force or not (raw / f"{anim}{GROUND_INFIX}{ground}" / "manifest.json").exists():
                todo.append((anim, ground))
    with ThreadPoolExecutor(max_workers=max(1, jobs)) as pool:   # each render is its own Blender process
        list(pool.map(lambda job: render_raw(ancient, job[0], raw, fx_ground=job[1]), todo))
    clay = SPRITES / ancient / f"clay_{RIG_GATE}.png"
    if RIG_GATE in char["animations"] and (force or not clay.exists()):
        if "clay_framing" not in char:  # clay_poses.py's defaults frame a small creature, not a colossus
            raise ValueError(f"{ancient}: character.json needs clay_framing {{ortho, centre_z}} (master metres)")
        framing = char["clay_framing"]
        cmd = [BLENDER, "--background", str(REPO / char["blend"]), "--python", str(TOOLS / "clay_poses.py"), "--",
               "--character", ancient, "--animation", RIG_GATE, "--out", str(clay), "--angles", CLAY_ANGLES,
               "--size", str(CLAY_SIZE), "--ortho", str(framing["ortho"]), "--centre-z", str(framing["centre_z"])]
        proc = subprocess.run(cmd, capture_output=True, text=True)
        if proc.returncode != 0 or "CLAY_POSES" not in proc.stdout:
            raise RuntimeError(f"clay sheet failed for {ancient}:\n{(proc.stdout + proc.stderr)[-3000:]}")


def stale(ancient: str, char: dict) -> list[str]:
    """The clips whose pixel frames are missing or older than one of their renders (the clip's own or a ground
    variant's), so a failed or interrupted run is caught up by the next one."""
    raw = SPRITES / ancient / "renders" / "raw"
    pixel = SPRITES / ancient / "pixel" / next(iter(creature_layers.looks(char)))
    out = []
    for anim in _clips(char):
        renders = [raw / anim / "manifest.json", *raw.glob(f"{anim}{GROUND_INFIX}*/manifest.json")]
        made = [m.stat().st_mtime for m in renders if m.exists()]
        if made and (not (pixel / anim).exists() or (pixel / anim).stat().st_mtime < max(made)):
            out.append(anim)
    return out


def _ground_variants(char: dict, anim: str) -> list[str]:
    """The extra terrain sets a clip's ground-torn FX are previewed in (the default set is in its FX layer)."""
    if not char["animations"][anim].get("fx_ground"):
        return []
    cfg = char["fx_ground"]
    return [g for g in cfg["preview_sets"] if g != cfg["default"]]


def strips(frames: dict[str, list[Path]], out_dir: Path, stem: str) -> dict:
    """A layer as per-direction strips of its logical frames, cropped to the union of the visible pixels over
    every direction and pose. Returns {"box": [x, y, w, h], "strips": {dir: url}}."""
    frames = {d: frames[d] for d in ORDER if d in frames}
    imgs = {d: [Image.open(p).convert("RGBA") for p in ps] for d, ps in frames.items()}
    boxes = [b for ims in imgs.values() for im in ims if (b := im.getbbox())]
    x0, y0 = min((b[0] for b in boxes), default=0), min((b[1] for b in boxes), default=0)
    x1, y1 = max((b[2] for b in boxes), default=1), max((b[3] for b in boxes), default=1)
    w, h = x1 - x0, y1 - y0
    out_dir.mkdir(parents=True, exist_ok=True)
    urls = {}
    for d, ims in imgs.items():
        strip = Image.new("RGBA", (w * len(ims), h))
        for c, im in enumerate(ims):
            strip.alpha_composite(im.crop((x0, y0, x1, y1)), (c * w, 0))
        path = out_dir / f"{stem}_{d.lower()}.png"
        strip.save(path, optimize=True)
        urls[d] = _rel(path)
    return {"box": [x0, y0, w, h], "strips": urls}


def _rel(path: str | Path) -> str:
    """Page-relative URL with the file's mtime, so a re-render is never hidden by a cached sheet."""
    p = Path(path)
    p = p if p.is_absolute() else REPO / p
    return f"{p.relative_to(SPRITES).as_posix()}?v={int(p.stat().st_mtime)}"


def _bones(char: dict) -> list[str]:
    cfg = char.get("rig_setup", {})
    names = [cfg.get("root_bone", "ROOT")] + [b[0] for b in cfg.get("bones", [])]
    for leg in cfg.get("legs", []):
        names += [leg["ik"], leg["pole"]]
    return names


def _pixel(ancient: str, layer: str, frames: dict[str, list[str]]) -> dict[str, list[Path]]:
    """The logical frames of a layer's raw frames (creature_layers.pixel_frame)."""
    return {d: [pixel_frame(ancient, layer, p) for p in ps] for d, ps in frames.items()}


def built(ancient: str, char: dict) -> dict:
    raw = SPRITES / ancient / "renders" / "raw"
    pages = SPRITES / ancient / "preview"
    shutil.rmtree(pages, ignore_errors=True)  # no strips of renamed or removed clips linger
    looks = creature_layers.looks(char)
    clips = []
    for anim, spec in char["animations"].items():
        if anim in (RIG_GATE, STANCE) or not (raw / anim / "manifest.json").exists():
            continue
        manifest = json.loads((raw / anim / "manifest.json").read_text())
        frames = manifest["frames"]
        stale = sorted(d for d, ps in frames.items() if len(ps) != len(spec["frame_durations_ms"]))
        if stale:
            raise ValueError(f"{ancient}/{anim}: rendered frames do not match frame_durations_ms ({stale}); "
                             "run ancients_preview.py --render")
        clip = {"id": anim, "action": spec["action"], "loop": spec["loop"],
                "durations": spec["frame_durations_ms"], "semantics": spec.get("frame_semantics", []),
                "rationale": spec.get("frame_count_rationale", ""),
                "looks": {k: strips(_pixel(ancient, f"{k}/{anim}", frames), pages, f"{anim}_{k}") for k in looks}}
        if "fx" in manifest:  # the FX layer: its own canvas, the character frame placed at "offset" in it
            offset = manifest["fx"]["frame_offset"]
            clip["fx"] = {**strips(_pixel(ancient, f"{FX_DIR}/{anim}", manifest["fx"]["frames"]), pages,
                                   f"{anim}_fx"), "offset": offset}
            if spec.get("fx_ground"):
                grounds = {char["fx_ground"]["default"]: clip["fx"]}
                for ground in _ground_variants(char, anim):
                    layer = f"{anim}{GROUND_INFIX}{ground}"
                    var = raw / layer / "manifest.json"
                    if var.exists():
                        vframes = json.loads(var.read_text())["fx"]["frames"]
                        grounds[ground] = {**strips(_pixel(ancient, f"{FX_DIR}/{layer}", vframes), pages,
                                                    f"{anim}_fx_{ground}"), "offset": offset}
                clip["grounds"] = grounds
        clips.append(clip)
    rest = STANCE if (raw / STANCE / "manifest.json").exists() else STATIC
    static = raw / rest / "manifest.json"
    still = {}
    if static.exists():
        first = {d: ps[:1] for d, ps in json.loads(static.read_text())["frames"].items()}
        still = {k: strips(_pixel(ancient, f"{k}/{rest}", first), pages, f"{rest}_{k}") for k in looks}
    clay = SPRITES / ancient / f"clay_{RIG_GATE}.png"
    return {"clips": clips, "static": still,
            "looks": [{"id": k, "label": v["label"], "note": v["note"]} for k, v in looks.items()],
            "look": next(iter(looks)), "ground": char.get("fx_ground", {}).get("default", ""),
            "clay": _rel(clay) if clay.exists() else "",
            "stress": char["animations"].get(RIG_GATE, {}).get("frame_semantics", []),
            "bones": _bones(char), "rig_note": char.get("rig_setup", {}).get("note", ""),
            "decisions": {k: v for k, v in char.get("decisions", {}).items() if k != "note"},
            "clay_angles": CLAY_ANGLES.split(",")}


def reference(ancient: str) -> str:
    src = REPO / "art" / "blender" / "ancients" / ancient / "source" / f"{ancient}_reference.png"
    if not src.exists():
        return ""
    out = SPRITES / "_ancients" / src.name
    out.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(src, out)
    return _rel(out)


def build_page(render_all: bool = False, only: set[str] | None = None, post: bool = False, jobs: int = 1) -> Path:
    tints = parse_element_tints((GAME / "scripts" / "entities" / "entity.gd").read_text())
    ancients = []
    for aid, canon in registry().items():
        char_file = TOOLS / "characters" / aid / "character.json"
        entry = {"id": aid, "name": aid.capitalize(), **canon, "tint": "#" + tints[canon["force"]]}
        if char_file.exists():
            char = json.loads(char_file.read_text())
            if only is None or aid in only:
                render(aid, char, render_all, jobs)
                todo = _clips(char) if post else stale(aid, char)   # a clip's pixels depend only on its renders
                if todo:
                    profile = json.loads((TOOLS / "profiles" / f"{char['profile']}.json").read_text())
                    post_character(aid, char, profile, todo)
            entry["master"] = built(aid, char)
        else:
            entry["reference"] = reference(aid)
        ancients.append(entry)
    out = SPRITES / "ancients_preview.html"
    out.parent.mkdir(parents=True, exist_ok=True)
    grounds = sorted({g for a in ancients for c in a.get("master", {}).get("clips", []) for g in c.get("grounds", {})})
    data = json.dumps({"ancients": ancients, "order": ORDER, "grounds": grounds}).replace("</", "<\\/")
    out.write_text(PAGE.replace("__DATA__", data))
    return out


PAGE = r"""<!doctype html><html lang="de"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Ancients Vorschau</title>
<style>
:root{--bg:#1d241d;--panel:#273027;--line:#394439;--text:#e4e8df;--muted:#9aa596;--accent:#c9f06b}
*{box-sizing:border-box}
body{margin:0;background:var(--bg);color:var(--text);font:13px/1.45 system-ui,sans-serif}
header{position:sticky;top:0;z-index:2;background:var(--panel);border-bottom:1px solid var(--line);padding:8px 12px}
header h1{font-size:14px;margin:0 0 6px}
.tabs{display:flex;flex-wrap:wrap;gap:6px}
.tab{display:flex;align-items:center;gap:6px;background:#1a201a;color:var(--text);border:1px solid #465246;border-radius:8px;
 padding:4px 9px;font:inherit;cursor:pointer}
.tab .dot{width:9px;height:9px;border-radius:50%}
.tab.off{color:var(--muted);opacity:.7}.tab.on{border-color:var(--accent);color:var(--accent)}
.tab small{color:var(--muted);font-size:10px}
.ctl{display:flex;flex-wrap:wrap;gap:6px 14px;align-items:center;margin-top:8px}
.grp{display:flex;gap:4px;align-items:center;flex-wrap:wrap}
label{color:var(--muted)}
select,button.b{background:#1a201a;color:var(--text);border:1px solid #465246;border-radius:6px;padding:3px 7px;font:inherit;cursor:pointer}
button.b.on{border-color:var(--accent);color:var(--accent)}
main{padding:0 10px 30px}
section{margin:10px 0;background:var(--panel);border-radius:10px;padding:10px 12px}
section h2{font-size:14px;margin:0 0 2px;display:flex;gap:10px;align-items:baseline;flex-wrap:wrap}
section h2 span{font-weight:400;color:var(--muted);font-size:12px}
p.note{margin:2px 0 8px;color:var(--muted);max-width:980px}
.profile{display:grid;grid-template-columns:repeat(auto-fit,minmax(260px,1fr));gap:6px 18px}
.profile div b{display:block;color:var(--muted);font-weight:500;font-size:11px;text-transform:uppercase;letter-spacing:.04em}
.row{display:flex;flex-wrap:wrap;gap:8px}
figure{margin:0;max-width:100%;overflow-x:auto}figcaption{color:var(--muted);font-size:11px;text-align:center}
canvas{display:block;border-radius:6px;image-rendering:pixelated}
.strip{display:flex;flex-wrap:wrap;gap:3px;margin:4px 0 8px}
.pose{border:1px solid var(--line);border-radius:5px;padding:2px 6px;font-size:11px;color:var(--muted);cursor:pointer}
.pose.on{border-color:var(--accent);color:var(--accent)}
.pose i{font-style:normal;opacity:.7}
.bones{columns:4 160px;font:11px/1.5 ui-monospace,monospace;color:var(--muted)}
img.sheet{max-width:min(100%,1024px);border-radius:6px;background:#000}
.empty{color:var(--muted);padding:14px 0}
</style></head><body>
<header>
 <h1>Duskroot · Ancients · Blender-Master-Vorschau</h1>
 <div class="tabs" id="tabs"></div>
 <div class="ctl" id="ctl">
  <span class="grp"><label>Clip</label><select id="clip"></select></span>
  <span class="grp"><label>Richtung</label><select id="dir"><option value="all">alle 8</option></select></span>
  <span class="grp"><button class="b on" id="play">Pause</button><button class="b" id="step">Pose +1</button><button class="b on" id="fxon" title="Die selbst modellierten Effekte als eigene Ebene (doppelte Leinwand) über der Figur">FX-Ebene</button></span>
  <span class="grp" id="lookgrp"><label>Look</label><select id="look" title="Pixel-Look der Figur (die FX tragen immer C+, den verbindlichen Prop-Look)"></select></span>
  <span class="grp"><label>Zoom</label><select id="zoom"><option value="1">1×</option><option value="2" selected>2×</option><option value="3">3×</option><option value="4">4×</option></select></span>
  <span class="grp" id="groundgrp"><label>Boden</label><select id="ground" title="Die Boden-Textur, die herausgerissene FX-Teile (Schollen, Brocken, Hügel) tragen"></select></span>
  <span class="grp"><label>Hintergrund</label><select id="bg"><option value="#586c58">Gras</option><option value="#1c2330">Nacht</option><option value="#c8c2b0">Hell</option></select></span>
 </div>
</header>
<main id="main"></main>
<script>
const DATA=__DATA__;
const ONE_SHOT_HOLD_MS=1200;  // a one-shot holds its last pose this long before it restarts
const LOOK_KEY="ancients_look"; // the picked body look survives a reload
const REFERENCE_MAX_PX=520;   // source reference image width of an unbuilt Ancient
const OVERVIEW_DIR="S";       // "alle Clips" shows one direction: all eight of every clip would load too much
const ORDER=DATA.order;
const $=id=>document.getElementById(id);
const imgs={};
const RETRY_MS=400;            // a strip the plain http.server dropped is requested again after this
function img(src){if(!imgs[src]){const i=new Image();i.onload=()=>draw(true);
 i.onerror=()=>setTimeout(()=>{if(imgs[src]===i)delete imgs[src]},RETRY_MS);i.src=src;imgs[src]=i}return imgs[src]}
function ready(i){return i.complete&&i.naturalWidth>0}
function esc(s){return String(s).replace(/[&<>]/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;"}[c]))}
let A=DATA.ancients.find(a=>a.master)||DATA.ancients[0];
try{const k=localStorage.getItem("ancients_tab");const f=DATA.ancients.find(a=>a.id===k);if(f)A=f}catch(e){}
for(const d of ORDER){const o=document.createElement("option");o.value=d;o.textContent=d;$("dir").append(o)}
function lookOptions(){$("look").innerHTML="";if(!A.master)return;$("lookgrp").hidden=A.master.looks.length<2;
 for(const l of A.master.looks){const o=document.createElement("option");o.value=l.id;o.textContent=l.label;o.title=l.note;$("look").append(o)}
 let v=A.master.look;try{const k=localStorage.getItem(LOOK_KEY);if(A.master.looks.some(l=>l.id===k))v=k}catch(e){}
 $("look").value=v}
function look(){return A.master.looks.find(l=>l.id===$("look").value)}
function groundDefault(){if(A.master&&DATA.grounds.includes(A.master.ground))$("ground").value=A.master.ground}
function tabs(){$("tabs").innerHTML="";for(const a of DATA.ancients){const b=document.createElement("button");
 b.className="tab"+(a===A?" on":"")+(a.master?"":" off");
 b.innerHTML=`<span class="dot" style="background:${a.tint}"></span>${esc(a.name)}<small>${a.master?"Master":"offen"}</small>`;
 b.onclick=()=>{A=a;try{localStorage.setItem("ancients_tab",a.id)}catch(e){}tabs();clipOptions();lookOptions();groundDefault();build()};$("tabs").append(b)}}
function clipOptions(){$("clip").innerHTML="";if(!A.master){$("ctl").style.visibility="hidden";return}
 $("ctl").style.visibility="visible";
 for(const c of A.master.clips){const o=document.createElement("option");o.value=c.id;o.textContent=c.action;$("clip").append(o)}
 const all=document.createElement("option");all.value="*";all.textContent="alle Clips (eine Richtung)";$("clip").append(all)}
// one clock for every canvas; each clip finds its pose from its own durations (stepped, no in-betweens)
let playing=true,fxOn=true,clock=0,last=performance.now(),cells=[],poseStrips=[];
function poseAt(c){const ds=c.durations,total=ds.reduce((a,b)=>a+b,0);
 let t=c.loop?clock%total:Math.min(clock%(total+ONE_SHOT_HOLD_MS),total-1),i=0;while(i<ds.length-1&&t>=ds[i]){t-=ds[i];i++}return i}
function pause(){playing=false;$("play").textContent="Play";$("play").classList.remove("on")}
$("play").onclick=()=>{playing=!playing;$("play").textContent=playing?"Pause":"Play";$("play").classList.toggle("on",playing)};
$("step").onclick=()=>{pause();const c=cells.find(k=>k.clip);if(!c)return;const ds=c.clip.durations,i=poseAt(c.clip);
 let t=0;for(let k=0;k<=i;k++)t+=ds[k];clock=t%ds.reduce((a,b)=>a+b,0);draw(true)};
for(const g of DATA.grounds){const o=document.createElement("option");o.value=g;o.textContent=g;$("ground").append(o)}
if(!DATA.grounds.length)$("groundgrp").hidden=true;
for(const id of ["clip","dir","zoom","bg","ground"])$(id).onchange=build;
$("look").onchange=()=>{try{localStorage.setItem(LOOK_KEY,$("look").value)}catch(e){}build()};
$("fxon").onclick=()=>{fxOn=!fxOn;$("fxon").classList.toggle("on",fxOn);build()};
function sec(title,sub,note){const s=document.createElement("section");
 s.innerHTML=`<h2>${esc(title)}${sub?`<span>${esc(sub)}</span>`:""}</h2>${note?`<p class="note">${esc(note)}</p>`:""}`;$("main").append(s);return s}
function profile(){const a=A,s=sec(a.name,`${a.title} · ${a.force} · ${a.category==="celestial"?"himmlisch":"irdisch"}`);
 const g=document.createElement("div");g.className="profile";
 const rows=[["Prinzip",a.principle],["Status",a.master?"Blender-Master mit Pixel-Look (Sprites, nicht im Spiel)":"noch nicht gebaut"]];
 if(a.master){const l=look();rows.push(["Look",`${l.label}: ${l.note}`]);for(const [k,v] of Object.entries(a.master.decisions))rows.push([k,v])}
 g.innerHTML=rows.map(([k,v])=>`<div><b>${esc(k)}</b>${esc(v)}</div>`).join("");s.append(g)}
function figure(row,w,h,caption){const f=document.createElement("figure"),cv=document.createElement("canvas");cv.width=w;cv.height=h;
 f.append(cv);const cap=document.createElement("figcaption");cap.textContent=caption;f.append(cap);row.append(f);return cv}
function clipSection(c,dirs){const total=c.durations.reduce((a,b)=>a+b,0);
 const s=sec(c.action,`${c.durations.length} Posen · ${(total/1000).toFixed(1)} s · ${c.loop?"Loop":"einmalig"}`,c.rationale);
 const strip=document.createElement("div");strip.className="strip";
 c.durations.forEach((d,i)=>{const p=document.createElement("span");p.className="pose";
  p.innerHTML=`${i+1} ${esc(c.semantics[i]||"")} <i>${d} ms</i>`;
  p.onclick=()=>{pause();let t=0;for(let k=0;k<i;k++)t+=c.durations[k];clock=t;draw(true)};
  strip.append(p)});s.append(strip);poseStrips.push({clip:c,el:strip});
 const row=document.createElement("div");row.className="row";s.append(row);
 const ground=c.grounds&&c.grounds[$("ground").value],char=c.looks[$("look").value],z=+$("zoom").value;
 for(const d of dirs){if(!char.strips[d])continue;
  const fx=fxOn&&c.fx&&c.fx.strips[d]?(ground&&ground.strips[d]?ground:c.fx):null,view=viewBox(char,fx);
  cells.push({cv:figure(row,view[2]*z,view[3]*z,fx?d+" · mit FX":d),clip:c,dir:d,char,fx,view,z,last:-1})}}
// the drawn area: the body strip's box, with an FX layer the union with the FX box (the body sits at fx.offset)
function viewBox(char,fx){const [x,y,w,h]=char.box;if(!fx)return [x,y,w,h];const [ox,oy]=fx.offset,[fx0,fy0,fw,fh]=fx.box;
 const x0=Math.min(fx0,x+ox),y0=Math.min(fy0,y+oy);return [x0,y0,Math.max(fx0+fw,x+ox+w)-x0,Math.max(fy0+fh,y+oy+h)-y0]}
function staticSection(){const still=A.master.static[$("look").value];if(!still)return;
 const s=sec("Ruhepose","natürliche Grundhaltung (Stance), 8 Richtungen, Pixel-Look");const row=document.createElement("div");row.className="row";s.append(row);
 const z=+$("zoom").value,view=viewBox(still,null);
 for(const d of ORDER){if(!still.strips[d])continue;
  cells.push({cv:figure(row,view[2]*z,view[3]*z,d),dir:d,char:still,view,z,col:0,last:-1})}}
function rigSection(){const m=A.master,s=sec("Rig",`${m.bones.length} Bones`,m.rig_note);
 const b=document.createElement("div");b.className="bones";b.innerHTML=m.bones.map(esc).join("<br>");s.append(b);
 if(m.clay){const t=document.createElement("p");t.className="note";
  t.textContent="Rig-Gate: Clay-Stressposen (Zeilen) aus "+m.clay_angles.map(a=>a+"°").join(", ")+": "+m.stress.join(" · ");s.append(t);
  const i=document.createElement("img");i.className="sheet";i.src=m.clay;s.append(i)}}
function build(){$("main").innerHTML="";cells=[];poseStrips=[];
 profile();
 if(!A.master){const s=sec("Noch nicht gebaut","","Folgt nach dem Review des Piloten über die Blender-Pipeline.");
  if(A.reference){const i=document.createElement("img");i.className="sheet";i.src=A.reference;i.style.maxWidth=REFERENCE_MAX_PX+"px";s.append(i)}
  else{const e=document.createElement("div");e.className="empty";e.textContent="Kein Referenzbild vorhanden.";s.append(e)}return}
 const pick=$("clip").value,dir=$("dir").value;
 const dirs=pick==="*"?[dir==="all"?OVERVIEW_DIR:dir]:(dir==="all"?ORDER:[dir]);
 for(const c of A.master.clips)if(pick==="*"||pick===c.id)clipSection(c,dirs);
 staticSection();rigSection();draw(true)}
// a layer strip holds the poses side by side, cropped to layer.box ([x, y, w, h] in its canvas); off = where
// its canvas sits in the FX canvas (the character frame), view = the drawn part of that canvas
function drawLayer(x,layer,dir,col,z,off,view){const im=img(layer.strips[dir]);if(!ready(im))return false;
 const [bx,by,bw,bh]=layer.box;x.drawImage(im,col*bw,0,bw,bh,(off[0]+bx-view[0])*z,(off[1]+by-view[1])*z,bw*z,bh*z);return true}
function draw(force){const bg=$("bg").value;
 for(const k of cells){const col=k.clip?poseAt(k.clip):k.col;if(!force&&col===k.last)continue;
  const x=k.cv.getContext("2d");x.imageSmoothingEnabled=false;x.fillStyle=bg;x.fillRect(0,0,k.cv.width,k.cv.height);
  let ok=drawLayer(x,k.char,k.dir,col,k.z,k.fx?k.fx.offset:[0,0],k.view);
  if(k.fx)ok=drawLayer(x,k.fx,k.dir,col,k.z,[0,0],k.view)&&ok;  // the FX layer already holds out the body
  if(ok)k.last=col}
 for(const s of poseStrips){const i=poseAt(s.clip);[...s.el.children].forEach((p,j)=>p.classList.toggle("on",i===j))}}
function tick(ts){if(playing)clock+=ts-last;last=ts;draw(false);requestAnimationFrame(tick)}
tabs();clipOptions();lookOptions();groundDefault();build();requestAnimationFrame(tick);
</script></body></html>"""


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--render", action="store_true", help="render every built Ancient's frames and clay sheet again")
    ap.add_argument("--post", action="store_true",
                    help="post every clip's renders again (without it only the clips with stale pixel frames)")
    ap.add_argument("--only", help="comma-separated Ancient ids to (re)render; the page always lists all eight")
    ap.add_argument("--jobs", type=int, default=1, help="Blender renders at a time (each clip is its own process)")
    a = ap.parse_args()
    print(build_page(a.render, set(a.only.split(",")) if a.only else None, a.post, a.jobs))


if __name__ == "__main__":
    main()
