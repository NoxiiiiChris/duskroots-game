"""Clips page of a creature's runtime exports: clips played as the game plays them, in the game's colours.

    python3 tools/blender_pixel/runtime_clips_page.py slime [--out build/gait_review/slime/clips.html]
    -> build/gait_review/<creature>/clips.html (serve the folder over http, or open the file)

Beside gait_review.py (the planned gaits) this shows what that page does not: the keyed clips of the old
runtime beside the same clips of the new one (a changed input invalidates its review: re-rendered clips are
shown again), the new clips, and, where a creature has forms, each form. Every row plays one clip in all
eight directions at its exported timing, lifted by its height_px and moved by its travel_m (the old Slime:
by its movement weights, as the game played it); a creature whose export has a palette_ramp is drawn through
that ramp in the element colour picked on the page (Entity.ELEMENT_TINTS; the same mapping as
dr_creature_palette_ramp.gdshader).

The rows come from character.json "clips_page":
  {"sections": [{"title": "...", "note": "...", "rows": [
      {"label": "...", "version": "v4", "clip": "attack"},                       # a clip of that export
      {"label": "...", "version": "v3", "clip": "attack", "weights_mps": 4.0}   # old: weights x pace, lerped height
  ]}]}
A row may name "root" (a folder under game/assets/runtime/creatures/) instead of the creature's own, a fixed
"tint" (an element) and "compare": {"version", "clip"} (its frames are compared pixel by pixel, the count of
differing frames is added to the label). A row with "form" (an id of character.json "forms") shows that form:
its own export (<version>_<form>, or the plain one for a plain form) in its element's colour, dressed as the
game dresses it (the form's "game" block: the glow band running in waves at the world's beat, the ring of
light; SlimeForm, dr_creature_palette_ramp.gdshader, dr_creature_crack_halo.gdshader). The real light a form
emits shows in the game alone.
"""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path

from PIL import Image, ImageChops, ImageFilter

import gait_review

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]
CREATURES = REPO / "game" / "assets" / "runtime" / "creatures"
END_REST_MS = 500   # a one-shot's last pose is held this long before the row starts again
BEAT_S = 0.1        # the world's beat: a glow's wave steps on with it (dr_creature_palette_ramp FLOW_BEAT)
# dr_creature_palette_ramp.gdshader: glow_wave_texels, glow_steps, FLOW_SWAY; dr_creature_crack_halo: halo_steps
WAVE_TEXELS, GLOW_STEPS, FLOW_SWAY, HALO_STEPS = 16.0, 3.0, 0.18, 3.0


def _glow_mask(grey: Image.Image, ramp: dict) -> Image.Image:
    """The pixels of a grey sheet in the glow band (the encoded grey, as the shader reads it)."""
    table = [255 if ramp["glow_lo"] <= math.floor(gait_review._srgb_encode(g / 255.0) * 255.0 + 0.5) <= ramp["glow_hi"] else 0
             for g in range(256)]
    red, _g, _b, alpha = grey.convert("RGBA").split()
    return ImageChops.multiply(red.point(table), alpha.point(lambda a: 255 if a > 127 else 0))


def _lit(sheet: Image.Image, source: Image.Image, colour: tuple, radius: int, strength: float, outside: bool) -> Image.Image:
    """A ring of light round `source` (a mask) added to a sheet as the halo pass adds it: stepped rings out to
    `radius` texels, over the body too unless `outside` (a silhouette's ring)."""
    out = sheet.copy()
    reached = source
    for r in range(1, radius + 1):
        grown = source.filter(ImageFilter.MaxFilter(2 * r + 1))
        ring = ImageChops.subtract(grown, reached)
        reached = grown
        falloff = math.ceil((1.0 - r / (radius + 1.0)) * HALO_STEPS) / HALO_STEPS * strength
        # additive light: over the body it brightens the colour, beside it the ring shows by its own strength
        body = out.getchannel("A").point(lambda a: 255 if a > 127 else 0)
        if not outside:
            glow = Image.new("RGBA", out.size, tuple(round(c * falloff) for c in colour) + (0,))
            added = ImageChops.add(out, glow)
            out.paste(added, mask=ImageChops.multiply(ring, body))
        beside = ImageChops.multiply(ring, ImageChops.invert(body))
        out.paste(Image.new("RGBA", out.size, tuple(colour) + (round(255 * falloff),)), mask=beside)
    return out


def form_sheets(grey: Image.Image, tint: str, ramp: dict, look: dict, frame: list[int]) -> list[Image.Image]:
    """A form's sheet as the game shows it, one sheet per beat of its glow's wave (one sheet when nothing
    flows): the palette ramp in its element's colour, the glow band between ember and glow, the ring of light."""
    base = gait_review.tinted(grey, tint, ramp)
    glow = tuple(look["glow"]) if "glow" in look else tuple(int(tint[i:i + 2], 16) for i in (0, 2, 4))
    ember = tuple(look.get("ember", glow))
    flow = float(look.get("flow", 0.0))
    band = _glow_mask(grey, ramp) if "glow" in look else None
    spots = [(i % grey.width, i // grey.width) for i, v in enumerate(band.tobytes()) if v] if band else []
    halo = look.get("halo")
    sheets = []
    for phase in range(round(1.0 / (flow * BEAT_S)) if flow > 0.0 else 1):
        sheet = base.copy()
        pixels = sheet.load()
        for x, y in spots:
            wave = 0.5 + 0.5 * math.sin(2.0 * math.pi * ((y % frame[1]) / WAVE_TEXELS - phase * BEAT_S * flow
                                                         + math.sin((x % frame[0]) * 0.9) * FLOW_SWAY))
            level = math.floor(wave * GLOW_STEPS + 0.5) / GLOW_STEPS if flow > 0.0 else 1.0
            pixels[x, y] = tuple(round(e + (g - e) * level) for e, g in zip(ember, glow)) + (255,)
        if halo and halo["source"] == "silhouette":
            sheet = _lit(sheet, sheet.getchannel("A").point(lambda a: 255 if a > 127 else 0), glow, int(halo["radius"]),
                         float(halo["strength"]), True)
        elif halo and band:
            sheet = _lit(sheet, band, glow, int(halo["radius"]), float(halo["strength"]), False)
        sheets.append(sheet)
    return sheets


def _differing(a_root: Path, a_clip: str, b_root: Path, b_clip: str, poses: int) -> tuple[int, int]:
    """Frames of two clips whose decoded pixels differ, and the most pixels one of them differs by."""
    frames = worst = 0
    for direction in gait_review.DIRECTIONS:
        for pose in range(poses):
            a = Image.open(a_root / a_clip / direction / f"frame_{pose:02d}.png").convert("RGBA")
            b = Image.open(b_root / b_clip / direction / f"frame_{pose:02d}.png").convert("RGBA")
            if a.tobytes() != b.tobytes():
                frames += 1
                worst = max(worst, sum(1 for p, q in zip(a.get_flattened_data(), b.get_flattened_data()) if p != q))
    return frames, worst


def build(creature: str, out: Path | None) -> Path:
    char = json.loads((TOOLS / "characters" / creature / "character.json").read_text())
    spec = char.get("clips_page")
    if not spec:
        raise SystemExit(f"{creature}: character.json has no clips_page block")
    out = out or gait_review.OUT / creature / "clips.html"
    tints = gait_review.element_tints()
    libraries: dict[str, dict] = {}
    sheets: dict[str, object] = {}

    def library(root: str, version: str) -> dict:
        key = f"{root}/{version}"
        if key not in libraries:
            libraries[key] = json.loads((CREATURES / root / version / "library.json").read_text())
        return libraries[key]

    sections = []
    for section in spec["sections"]:
        rows = []
        for row in section["rows"]:
            root, version, clip = row.get("root", creature), row["version"], row["clip"]
            form = char.get("forms", {}).get(row.get("form", ""), {})
            if form and not form.get("plain"):
                version = f"{version}_{row['form']}"
            lib = library(root, version)
            timing = lib["timing_ms"][clip]
            src = f"clips/{root}_{version}_{clip}.png"
            phases = 0
            if form:
                # a form: its own sheets, in its element's colour, dressed as the game dresses it
                src = f"clips/form_{row['form']}_{clip}.png"
                phases = sheets.get(src, 0)
                if not phases:
                    grey_path = out.parent / "clips" / f"{root}_{version}_{clip}.png"
                    gait_review._sheet(CREATURES / root / version, clip, len(timing), lib["frame_size"], grey_path)
                    dressed = form_sheets(Image.open(grey_path), tints[form["element"]], lib["palette_ramp"], form.get("game", {}),
                                          lib["frame_size"])
                    for k, image in enumerate(dressed):
                        image.save(out.parent / src.replace(".png", f"_{k}.png"))
                    phases = sheets[src] = len(dressed)
            elif src not in sheets:
                gait_review._sheet(CREATURES / root / version, clip, len(timing), lib["frame_size"], out.parent / src)
                sheets[src] = src
                # the page reads no pixels (a file:// page may not): each element's look is its own sheet
                if lib.get("palette_ramp"):
                    grey = Image.open(out.parent / src)
                    for name, colour in tints.items():
                        gait_review.tinted(grey, colour, lib["palette_ramp"]).save(out.parent / src.replace("clips/", f"clips/{name}_"))
            label = row["label"]
            if "compare" in row:
                other = row["compare"]
                frames, worst = _differing(CREATURES / root / version, clip, CREATURES / other.get("root", root) / other["version"],
                                           other["clip"], len(timing))
                total = len(timing) * len(gait_review.DIRECTIONS)
                label += (f" · alle {total} Bilder pixelgleich zu {other['version']}" if frames == 0 else
                          f" · abweichende Bilder gegenüber {other['version']}: {frames} von {total} (höchstens {worst} Pixel)")
            side = lib.get("travel_side_m", {}).get(clip)
            travel = [[forward, side[i] if side else 0.0] for i, forward in enumerate(lib.get("travel_m", {}).get(clip, []))]
            rows.append({"label": label, "src": src, "ms": timing, "loop": bool(lib["loop"].get(clip, False)),
                         "height": lib.get("height_px", {}).get(clip, [0] * len(timing)),
                         "travel": travel, "weights": lib.get("movement_weights", {}).get(clip, []),
                         "weights_mps": row.get("weights_mps", 0.0), "tint": row.get("tint", ""), "phases": phases,
                         "pivot": lib["pivot"], "frame": lib["frame_size"], "ramp": bool(lib.get("palette_ramp")) and not form,
                         "pixel_size": lib.get("pixel_size", char["source_model"]["game_pixel_size"])})
        sections.append({"title": section["title"], "note": section.get("note", ""), "rows": rows})
    profile = json.loads((TOOLS / "profiles" / f"{char['profile']}.json").read_text())
    data = {"title": f"{creature.capitalize()} · Clips", "directions": gait_review.DIRECTIONS,
            "angles": [gait_review.ANGLES[d] for d in gait_review.DIRECTIONS],
            "elevation": profile["camera_elevation_deg"], "tints": list(tints), "rest": END_REST_MS, "beat": round(BEAT_S * 1000),
            "sections": sections}
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(PAGE.replace("__DATA__", json.dumps(data)).replace("__TITLE__", data["title"]))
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
section h2{font-size:14px;margin:0 0 4px} section h3{font-size:12px;margin:8px 0 3px;color:var(--muted);font-weight:600}
.note{margin:2px 0 6px;color:var(--muted);max-width:980px}
.row{display:flex;flex-wrap:wrap;gap:6px}
figure{margin:0} figcaption{color:var(--muted);font-size:11px;text-align:center}
canvas{display:block;image-rendering:pixelated;border-radius:6px}
</style></head><body>
<header>
 <h1>__TITLE__</h1>
 <span class="grp"><label>Abschnitt</label><select id="section"><option value="">alle</option></select></span>
 <span class="grp"><label>Richtung</label><select id="dir"><option value="">alle 8</option></select></span>
 <span class="grp"><label>Element</label><select id="tint"></select></span>
 <span class="grp"><button id="play" class="on">Pause</button><button id="step">Pose +1</button>
  <label>Tempo</label><select id="speed"><option value="1">1×</option><option value="0.5">½×</option><option value="0.25">¼×</option></select></span>
 <span class="grp"><label>Zoom</label><select id="zoom"><option value="1">1 (Originalgröße)</option><option value="2" selected>2</option><option value="3">3</option><option value="4">4</option></select></span>
 <span class="grp"><button id="place" title="Ohne Weg und Höhe: die Pose auf der Stelle">auf der Stelle</button></span>
</header>
<div id="rows"></div>
<script>
const D=__DATA__;
const $=id=>document.getElementById(id);
const SIN=Math.sin(D.elevation*Math.PI/180),GRID_M=0.25,MARGIN=8,HEADROOM=34,RETRY_MS=400,RETRIES=20;
const mod=(a,n)=>((a%n)+n)%n;
D.sections.forEach((s,i)=>{const o=document.createElement("option");o.value=i;o.textContent=s.title;$("section").append(o)});
D.directions.forEach((d,i)=>{const o=document.createElement("option");o.value=i;o.textContent=d;$("dir").append(o)});
for(const name of ["",...D.tints]){const o=document.createElement("option");o.value=name;o.textContent=name||"grau (Rohbild)";$("tint").append(o)}
$("tint").value=D.tints.includes("nature")?"nature":"";
// A row's sheet in an element's colours (written by the tool through the palette ramp); grey without one.
const loaded={};
function sheet(row,tint){
 // a form's sheets: one per beat of its glow's wave (the one shown falls back to the first until it is there)
 const src=row.phases?row.src.replace(".png","_"+(Math.floor(clock/D.beat)%row.phases)+".png")
  :tint&&row.ramp?row.src.replace("clips/","clips/"+tint+"_"):row.src;
 // A sheet the small review server dropped under the page's burst of requests is asked for again.
 if(!loaded[src]){const i=new Image();i.onload=()=>draw(true);let left=RETRIES;
  i.onerror=()=>{if(left-->0)setTimeout(()=>{i.src=src+"?retry="+Date.now()},RETRY_MS)};i.src=src;loaded[src]=i}
 const i=loaded[src];if(i.complete&&i.naturalWidth)return i;
 const first=row.phases?loaded[row.src.replace(".png","_0.png")]:null;return first&&first.complete&&first.naturalWidth?first:null}
function ground(row,f,right,forward){const a=D.angles[f]*Math.PI/180,x=Math.cos(a),y=Math.sin(a);
 return[(x*forward-y*right)/row.pixel_size,(y*forward+x*right)*SIN/row.pixel_size]}
// A row in direction b: per pose the body's place at its start, and the end; the old look moves by its weights.
function path(row,b){let p=[0,0];const at=[];
 row.ms.forEach((ms,i)=>{at.push(p);const t=row.weights_mps?[row.weights_mps*(row.weights[i]||0)*ms/1000,0]:(row.travel[i]||[0,0]);
  const g=ground(row,b,t[1],t[0]);p=[p[0]+g[0],p[1]+g[1]]});
 return{at,end:p,ms:row.ms.reduce((a,c)=>a+c,0)+(row.loop?0:D.rest)}}
let cells=[],playing=true,clock=0,last=performance.now(),inPlace=false;
$("place").onclick=()=>{inPlace=!inPlace;$("place").classList.toggle("on",inPlace);build()};
$("play").onclick=()=>{playing=!playing;$("play").textContent=playing?"Pause":"Play";$("play").classList.toggle("on",playing)};
$("step").onclick=()=>{clock=(Math.floor(clock/100)+1)*100;draw(true)};
for(const id of ["section","dir","zoom"])$(id).onchange=build;
$("tint").onchange=()=>draw(true);
function build(){
 $("rows").replaceChildren();cells=[];
 const only=$("section").value,dsel=$("dir").value,dirs=dsel===""?D.directions.map((_,i)=>i):[+dsel];
 const order=dirs.slice().sort((a,b)=>mod(4-a,8)-mod(4-b,8));
 D.sections.forEach((s,si)=>{if(only!==""&&+only!==si)return;
  const sec=document.createElement("section"),title=document.createElement("h2");title.textContent=s.title;sec.append(title);
  if(s.note){const n=document.createElement("p");n.className="note";n.textContent=s.note;sec.append(n)}
  $("rows").append(sec);
  for(const row of s.rows){
   const h=document.createElement("h3");h.textContent=row.label;sec.append(h);
   const line=document.createElement("div");line.className="row";sec.append(line);
   for(const b of order){const f=document.createElement("figure"),c=document.createElement("canvas");f.append(c);
    const cap=document.createElement("figcaption");cap.textContent=D.directions[b];f.append(cap);line.append(f);
    const p=path(row,b),spots=inPlace?[[0,0]]:p.at.concat([p.end]),xs=spots.map(q=>q[0]),ys=spots.map(q=>q[1]);
    const [FW,FH]=row.frame,x0=Math.floor(Math.min(...xs)),y0=Math.floor(Math.min(...ys));
    const size=[Math.ceil(Math.max(...xs))-x0+FW+2*MARGIN,Math.ceil(Math.max(...ys))-y0+FH+2*MARGIN+(inPlace?0:HEADROOM)];
    cells.push({c,row,b,p,size,origin:[MARGIN+FW/2-x0,MARGIN+row.pivot[1]-y0+(inPlace?0:HEADROOM)],key:""})}}});
 draw(true)}
function state(k){const row=k.row,t=clock%k.p.ms;let i=0,left=t;
 while(i<row.ms.length-1&&left>=row.ms[i]){left-=row.ms[i];i++}
 const share=Math.min(1,left/row.ms[i]),next=k.p.at[i+1]||k.p.end;
 // The old look glides and rises between two poses (as the game played it); the new one steps with the pose.
 if(row.weights_mps){const h0=row.height[i]||0,h1=row.height[Math.min(i+1,row.ms.length-1)]||0;
  return{pose:i,at:[k.p.at[i][0]+(next[0]-k.p.at[i][0])*share,k.p.at[i][1]+(next[1]-k.p.at[i][1])*share],up:h0+(h1-h0)*share}}
 return{pose:i,at:k.p.at[i],up:row.height[i]||0}}
function draw(force){
 const z=+$("zoom").value,hex=$("tint").value;
 for(const k of cells){const row=k.row,s=state(k),at=inPlace?[0,0]:[Math.round(s.at[0]),Math.round(s.at[1])],up=inPlace?0:Math.round(s.up);
  const tint=row.tint||hex,key=[s.pose,at,up,z,tint,row.phases?Math.floor(clock/D.beat)%row.phases:0].join("|");if(!force&&key===k.key)continue;k.key=key;
  const c=k.c,[w,h]=k.size,[ox,oy]=k.origin,[FW,FH]=row.frame;c.width=w*z;c.height=h*z;
  const x=c.getContext("2d");x.imageSmoothingEnabled=false;x.fillStyle="#586c58";x.fillRect(0,0,c.width,c.height);
  if(!inPlace){x.fillStyle="rgba(255,255,255,.16)";const gx=GRID_M/row.pixel_size,gy=GRID_M*SIN/row.pixel_size;
   for(let yy=mod(oy,gy)-gy;yy<h;yy+=gy)for(let xx=mod(ox,gx)-gx;xx<w;xx+=gx)x.fillRect(Math.round(xx)*z,Math.round(yy)*z,z,z)}
  const i=sheet(row,tint);if(i)x.drawImage(i,s.pose*FW,k.b*FH,FW,FH,(ox+at[0]-row.pivot[0])*z,(oy+at[1]-row.pivot[1]-up)*z,FW*z,FH*z)}}
function tick(t){const dt=t-last;last=t;if(playing){clock+=dt*(+$("speed").value);draw()}requestAnimationFrame(tick)}
build();requestAnimationFrame(tick);
</script></body></html>"""


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("creature")
    parser.add_argument("--out", type=Path, help="the page to write (default build/gait_review/<creature>/clips.html)")
    args = parser.parse_args()
    print(build(args.creature, args.out))


if __name__ == "__main__":
    main()
