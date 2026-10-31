"""Locomotion review of the Firnhauer and its calf before their export (plain Python driver).

    python3 tools/blender_pixel/characters/firnhauer/gait_preview.py <creature> render [<clip> ...]
    python3 tools/blender_pixel/characters/firnhauer/gait_preview.py <creature> page [<row> ...]

render: every planned clip of character.json (the ones with "travel", and the stance) rendered from the
master in eight directions and posted in look C+ (creature_layers.post_character); a clip this tool already
rendered from the master as it is now (build/gait_review/<creature>/rendered.json) is skipped, so a stopped
batch resumes. The raw renders are removed once posted: some 11,000 frames of both creatures with their data
passes filled the disk (2026-10-26).
page: the feet and the body's way measured on the master (creature_motion.py through creature_export, which
also refuses a planted foot that drifts), the walks of gait_review.py (start, loop, stops, curves, gait
changes, turns on the spot, as GaitWalker plays them) and one page that plays them in every direction with
the body stepping on by each pose's way and a print where a foot stands:
build/gait_review/<creature>/index.html with its frames beside it (cropped, lossless WebP; open in Safari).
With <row>s the page shows only the section "Clips" (build/gait_review/<creature>/clips/index.html; the gaits
keep their own review): each row a keyed clip
or a chain of them played in place, clips joined by "+", a repeat as "*n" (graze_in+graze*2+graze_out);
render the keyed clips first (render <clip> ...). A clip with modelled effects shows its FX layer over the
figure (render also renders the FX ground variants of character.json fx_ground "preview_sets"); "@<set>"
after a clip shows that ground variant (stomp@stone), an only_fx clip shows its effect alone.
gait_review.py itself reads an exported runtime; the C+ creatures are not exported before their approval.
"""
from __future__ import annotations

import json
import shutil
import time
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
REPO = TOOLS.parents[1]
sys.path.insert(0, str(TOOLS))
import build  # noqa: E402
import creature_export  # noqa: E402
import creature_gait  # noqa: E402
import creature_layers  # noqa: E402
import gait_review  # noqa: E402
import mount_depth  # noqa: E402

OUT = REPO / "build" / "gait_review"
REST_CLIP = "stance"
PAD = 2                     # px kept round a frame's figure when it is cropped
POST_BATCH = 2              # clips posted together (creature_layers spreads their directions over the cores); the
                            # raw frames wait on the disk until then: 8 adult clips with their passes took 2.7 GB
DIR_NAMES = creature_export.DIR_NAMES
STAMPS = "rendered.json"    # per clip the master it was rendered from (its mtime and size)


def planned(char: dict) -> list[str]:
    return [name for name, spec in char["animations"].items() if spec.get("travel") or name == REST_CLIP]


def master_stamp(char: dict) -> str:
    master = REPO / char["blend"]
    return f"{master.stat().st_mtime_ns}:{master.stat().st_size}"


def load_stamps(creature: str) -> dict[str, str]:
    path = OUT / creature / STAMPS
    return json.loads(path.read_text()) if path.exists() else {}


def save_stamps(creature: str, stamps: dict[str, str]) -> None:
    path = OUT / creature / STAMPS
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(stamps, indent=1))


def forget(creature: str, clips: list[str]) -> None:
    """Drops the clips' stamps: another tool is about to render something else into their folders
    (style_sheet.py's comparison variants)."""
    stamps = load_stamps(creature)
    if any(clip in stamps for clip in clips):
        save_stamps(creature, {clip: stamp for clip, stamp in stamps.items() if clip not in clips})


def fresh(stamps: dict[str, str], clip: str, stamp: str, pixel: Path, poses: int, depth: Path | None = None,
          layers: tuple = ()) -> bool:
    """Whether this tool rendered the clip from the master as it is now and its frames are all still there (and,
    for a mount, the depth images in `depth`; its FX `layers` under pixel/fx)."""
    folders = [pixel / clip, *([depth / clip] if depth else []), *(pixel.parent / creature_layers.FX_DIR / layer
                                                                   for layer in layers)]
    return stamps.get(clip) == stamp and all(len(list((folder / d).glob("*.png"))) == poses
                                             for folder in folders for d in DIR_NAMES)


def fx_layers(char: dict, clip: str) -> tuple[str, ...]:
    """The clip's FX layers under pixel/fx: the default ground's and, for a clip with ground parts, one per
    further preview set ("<clip>_ground_<set>")."""
    spec = char["animations"][clip]
    if not spec.get("fx"):
        return ()
    ground = char.get("fx_ground", {})
    extra = [g for g in ground.get("preview_sets", []) if g != ground.get("default")] if spec.get("fx_ground") else []
    return (clip, *(f"{clip}{creature_layers.GROUND_INFIX}{g}" for g in extra))


def body_frames(char: dict, clip: str) -> bool:
    """Whether the clip has frames of the figure (an only_fx clip shows its effect alone)."""
    return not char["animations"][clip].get("only_fx")


def depth_dir(creature: str, char: dict) -> Path | None:
    """A mount's depth images (creature_layers posts them beside the frames), None for any other creature."""
    return creature_layers.SPRITES / creature / "pixel" / mount_depth.DEPTH_DIR if char.get("mount") else None


def render(creature: str, clips: list[str]) -> None:
    char, prof = build.load(creature)
    stamp = master_stamp(char)
    stamps = load_stamps(creature)
    raw_root = creature_layers.SPRITES / creature / "renders" / "raw"
    pixel = creature_layers.SPRITES / creature / "pixel" / "main"
    depth = depth_dir(creature, char)
    todo = [c for c in (clips or planned(char))
            if not fresh(stamps, c, stamp, pixel, len(char["animations"][c]["frame_durations_ms"]), depth,
                         fx_layers(char, c))]
    print("RENDER", creature, len(todo), "clips to render", flush=True)
    for k in range(0, len(todo), POST_BATCH):
        batch = todo[k:k + POST_BATCH]
        for clip in batch:
            build.render_raw(creature, clip, raw_root)
            for layer in fx_layers(char, clip)[1:]:
                build.render_raw(creature, clip, raw_root, fx_ground=layer.rsplit("_", 1)[1])
        creature_layers.post_character(creature, char, prof, batch)
        for clip in batch:      # the raw frames and data passes fill the disk (2x supersampled, 16-bit depth)
            for name in (clip, *fx_layers(char, clip)[1:]):
                for suffix in build.RAW_LAYERS:
                    shutil.rmtree(raw_root / f"{name}{suffix}", ignore_errors=True)
        stamps.update({clip: stamp for clip in batch})
        save_stamps(creature, stamps)
        print("RENDERED", k + len(batch), "of", len(todo), flush=True)


def _library(creature: str, char: dict, prof: dict, clips: list[str]) -> dict:
    """The parts of a library.json the walks and the page need, measured on the master."""
    runtime = {**char["runtime"], "rest_clip": REST_CLIP}
    library = {"timing_ms": {}, "runtime": runtime, "feet_m": {}, "travel_m": {},
               "pixel_size": char["source_model"]["game_pixel_size"], "ground_anchor": prof["frame_anchor"],
               "camera_elevation_deg": prof["camera_elevation_deg"],
               "frame_size": [prof["output_width"], prof["output_height"]]}
    motion = creature_export._motion(creature, char)
    scale = creature_gait.game_per_master(char, prof)
    for clip in clips:
        spec = char["animations"][clip]
        library["timing_ms"][clip] = spec["frame_durations_ms"]
        creature_export._motion_data(library, clip, spec, motion, len(spec["frame_durations_ms"]), scale)
    return library


def _composed(char: dict, prof: dict, pixel: Path, clip: str, ground: str, d: str):
    """(pose, picture, frame offset) per pose of a clip in one direction: the figure's frame, with the clip's FX
    layer over it on the enlarged FX canvas (the frame centred in it, creature_fx.fx_canvas_offset)."""
    poses = len(char["animations"][clip]["frame_durations_ms"])
    body = sorted((pixel / clip / d).glob("*.png")) if body_frames(char, clip) else [None] * poses
    layers = fx_layers(char, clip)
    layer = f"{clip}{creature_layers.GROUND_INFIX}{ground}" if ground and ground != char["fx_ground"]["default"] \
        else clip
    if ground and layer not in layers:
        raise SystemExit(f"{clip}@{ground}: no FX ground variant rendered for it")
    fx = sorted((pixel.parent / creature_layers.FX_DIR / layer / d).glob("*.png")) if layers else []
    if len(body) != poses or (layers and len(fx) != poses):
        raise SystemExit(f"{clip} {d}: {len(body)} frames, {len(fx)} FX frames rendered, {poses} planned: render first")
    k = char.get("fx_canvas_scale", 1) if layers else 1
    w, h = prof["output_width"], prof["output_height"]
    ox, oy = (k - 1) * w // 2, (k - 1) * h // 2
    for pose in range(poses):
        img = Image.new("RGBA", (w * k, h * k), (0, 0, 0, 0))
        if body[pose] is not None:
            img.alpha_composite(Image.open(body[pose]).convert("RGBA"), (ox, oy))
        if fx:
            img.alpha_composite(Image.open(fx[pose]).convert("RGBA"))
        yield pose, img, (ox, oy)


KEYED_TITLE = "Clips"
KEYED_DIR = "clips"   # build/gait_review/<creature>/clips/: the page of keyed clips


def keyed_rows(char: dict, rows: list[str]) -> list[dict]:
    """Review rows of keyed clips played in place ("a+b*2+c": clips in order, a repeat as *n), each pose as
    [clip, pose, turn 0, ms] like gait_review's walks."""
    out = []
    for row in rows:
        frames = []
        for part in row.split("+"):
            shown, _, times = part.partition("*")
            clip, _, ground = shown.partition("@")
            if clip not in char["animations"]:
                raise SystemExit(f"{row}: no clip {clip!r}")
            durations = char["animations"][clip]["frame_durations_ms"]
            frames += [[shown, pose, 0, ms] for _ in range(int(times or 1)) for pose, ms in enumerate(durations)]
        out.append({"kind": "new", "label": f"{row.replace('+', ' → ')} ({sum(f[3] for f in frames)} ms)",
                    "frames": frames})
    return out


def page(creature: str, rows: list[str] | None = None) -> Path:
    char, prof = build.load(creature)
    keyed = keyed_rows(char, rows or [])
    clips = sorted({f[0].partition("@")[0] for row in keyed for f in row["frames"]}) if keyed else planned(char)
    stamps, stamp = load_stamps(creature), master_stamp(char)
    pixel = creature_layers.SPRITES / creature / "pixel" / "main"
    depth = depth_dir(creature, char)
    stale = [c for c in clips
             if not fresh(stamps, c, stamp, pixel, len(char["animations"][c]["frame_durations_ms"]),
                          depth if body_frames(char, c) else None, fx_layers(char, c))]
    if stale:
        raise SystemExit(f"not rendered from the master as it is now: {stale[:6]}: run render first")
    library = _library(creature, char, prof, clips)
    sections = [{"id": "keyed", "title": KEYED_TITLE, "rows": keyed}] if keyed else gait_review._sections(library, {}, None)
    out = OUT / creature / KEYED_DIR if keyed else OUT / creature   # never over the gaits' approved page
    shutil.rmtree(out / "frames", ignore_errors=True)
    crops = {}
    shown = {frame[0] for section in sections for row in section["rows"] for frame in row["frames"]}
    for key in sorted(shown):
        clip, _, ground = key.partition("@")
        for d, name in DIR_NAMES.items():
            for pose, img, (ox, oy) in _composed(char, prof, pixel, clip, ground, d):
                box = img.getbbox() or (0, 0, 1, 1)
                box = (max(box[0] - PAD, 0), max(box[1] - PAD, 0), min(box[2] + PAD, img.width), min(box[3] + PAD, img.height))
                target = out / "frames" / key / name / f"{pose:02d}.webp"
                target.parent.mkdir(parents=True, exist_ok=True)
                img.crop(box).save(target, "WEBP", lossless=True, method=4)
                crops[f"{key}/{name}/{pose}"] = (box[0] - ox, box[1] - oy, box[2] - ox, box[3] - oy)
    for key in shown:   # a ground variant walks like its clip
        clip = key.partition("@")[0]
        for part in ("timing_ms", "travel_m", "feet_m"):
            if clip in library[part]:
                library[part][key] = library[part][clip]
    data = {"title": f"{char['character']} · Fortbewegung", "frame": library["frame_size"],
            "build": time.time_ns(),   # in every frame URL: Safari keeps the old pictures of a rebuilt page otherwise
            "pixel_size": library["pixel_size"], "elevation": library["camera_elevation_deg"],
            "directions": gait_review.DIRECTIONS, "angles": [gait_review.ANGLES[d] for d in gait_review.DIRECTIONS],
            "anchor": library["ground_anchor"], "planted": library["runtime"].get("foot_planted_m", gait_review.PLANTED_M),
            "travel": {c: m for c, m in gait_review._travel(library).items() if c in shown},
            "feet": {c: f for c, f in library["feet_m"].items() if c in shown}, "crops": crops,
            "sections": sections}
    index = out / "index.html"
    index.write_text(PAGE.replace("__DATA__", json.dumps(data)).replace("__TITLE__", data["title"]))
    return index


PAGE = r"""<!doctype html><html lang="de"><head><meta charset="utf-8"><title>__TITLE__</title>
<style>
body{margin:0;background:#1c1f26;color:#e6e8ec;font:13px/1.4 system-ui,sans-serif}
header{position:sticky;top:0;z-index:2;background:#262a33;padding:8px 12px;display:flex;flex-wrap:wrap;gap:8px 14px;align-items:center}
header h1{font-size:14px;margin:0 8px 0 0} select,button{background:#15181e;color:#e6e8ec;border:1px solid #444b57;border-radius:6px;padding:3px 7px;font:inherit}
section{margin:10px;background:#262a33;border-radius:10px;padding:8px 10px} section h2{font-size:14px;margin:0 0 6px}
h3{font-size:12px;margin:10px 0 4px;color:#a9afba;font-weight:600} .row{display:flex;flex-wrap:wrap;gap:6px}
figure{margin:0} figcaption{color:#a9afba;font-size:11px;text-align:center} canvas{display:block;image-rendering:pixelated;border-radius:6px;background:#808896}
</style></head><body>
<header><h1>__TITLE__</h1>
<label>Abschnitt <select id="section"></select></label>
<label>Richtung <select id="dir"><option value="">alle 8</option></select></label>
<label>Zoom <select id="zoom"><option>0.5</option><option selected>0.75</option><option>1</option></select></label>
<label><input type="checkbox" id="prints" checked> Fußabdrücke</label>
<button id="play">Pause</button><span id="status"></span></header>
<main id="main"></main>
<script>
const D=__DATA__;
const secSel=document.getElementById('section'),dirSel=document.getElementById('dir'),zoomSel=document.getElementById('zoom');
D.sections.forEach((s,i)=>secSel.add(new Option(s.title,i)));
D.directions.forEach((d,i)=>dirSel.add(new Option(d,i)));
const PX=1/D.pixel_size, SIN=Math.sin(D.elevation*Math.PI/180), MARGIN=12;
const imgs={};
function img(clip,dir,pose){const k=clip+'/'+dir+'/'+pose;if(!imgs[k]){const i=new Image();i.src='frames/'+clip+'/'+dir+'/'+String(pose).padStart(2,'0')+'.webp?v='+D.build;imgs[k]=i;}return imgs[k];}
// screen vector of a facing (degrees from east, clockwise on screen) for forward and right
function axes(oct){const a=(D.angles[((oct%8)+8)%8])*Math.PI/180;return {f:[Math.cos(a),Math.sin(a)*SIN],r:[-Math.sin(a),Math.cos(a)*SIN]};}
let players=[],running=true,ready=false,generation=0;
// every frame of the shown section is loaded before it plays: a frame drawn before its picture arrived would
// leave the canvas empty for a beat and read as flicker. Only the newest section's load may start it, and a
// frame that failed to load keeps it stopped and is named.
function loaded(i){return i.complete&&i.naturalWidth>0;}
function failed(i){return i.complete&&i.naturalWidth===0;}
function preload(list,mine){const status=document.getElementById('status');let done=0,bad=[];ready=false;
  const show=()=>{if(mine!==generation)return;status.textContent=bad.length?'fehlende Frames: '+bad.length+' ('+bad[0]+')':
    done<list.length?'lädt '+done+' / '+list.length:'';};
  show();
  return Promise.all(list.map(([c,d,p])=>new Promise(res=>{const i=img(c,d,p);
    const ok=()=>{done++;show();res();},err=()=>{done++;bad.push(c+'/'+d+'/'+p);show();res();};
    if(loaded(i))ok();else if(failed(i))err();
    else{i.addEventListener('load',ok,{once:true});i.addEventListener('error',err,{once:true});}})))
    .then(()=>mine===generation&&bad.length===0);}
function build(){
  document.getElementById('main').replaceChildren();players=[];
  const s=D.sections[+secSel.value||0];const sec=document.createElement('section');const h2=document.createElement('h2');h2.textContent=s.title;sec.appendChild(h2);
  const dirs=dirSel.value===''?D.directions.map((_,i)=>i):[+dirSel.value];
  s.rows.forEach(row=>{
    const h=document.createElement('h3');h.textContent=row.label;sec.appendChild(h);
    const box=document.createElement('div');box.className='row';sec.appendChild(box);
    dirs.forEach(d0=>{
      // the walk's footprint on the screen: the body's path per frame
      let x=0,y=0;const path=[];
      row.frames.forEach(fr=>{path.push([x,y]);const t=(D.travel[fr[0]]||[])[fr[1]]||[0,0];const ax=axes(d0+fr[2]);
        x+=(t[0]*ax.f[0]+t[1]*ax.r[0])*PX;y+=(t[0]*ax.f[1]+t[1]*ax.r[1])*PX;});
      // the canvas holds every frame's figure where the walk puts it
      let lx=1e9,hx=-1e9,ly=1e9,hy=-1e9;
      row.frames.forEach((fr,i)=>{const dir=D.directions[((d0+fr[2])%8+8)%8],b=D.crops[fr[0]+'/'+dir+'/'+fr[1]];if(!b)return;
        lx=Math.min(lx,path[i][0]+b[0]-D.anchor[0]);hx=Math.max(hx,path[i][0]+b[2]-D.anchor[0]);
        ly=Math.min(ly,path[i][1]+b[1]-D.anchor[1]);hy=Math.max(hy,path[i][1]+b[3]-D.anchor[1]);});
      lx-=MARGIN;hx+=MARGIN;ly-=MARGIN;hy+=MARGIN;
      const z=+zoomSel.value, W=Math.ceil((hx-lx)*z), H=Math.ceil((hy-ly)*z);
      const c=document.createElement('canvas');c.width=W;c.height=H;const fig=document.createElement('figure');
      const cap=document.createElement('figcaption');cap.textContent=D.directions[d0];fig.appendChild(c);fig.appendChild(cap);box.appendChild(fig);
      const ox=-lx*z, oy=-ly*z;
      players.push({c,ctx:c.getContext('2d'),row,d0,path,ox,oy,z,i:0,t:0,prints:[]});
    });
  });
  document.getElementById('main').appendChild(sec);
  const need=new Map();
  players.forEach(p=>p.row.frames.forEach(fr=>{const dir=D.directions[((p.d0+fr[2])%8+8)%8];need.set(fr[0]+'/'+dir+'/'+fr[1],[fr[0],dir,fr[1]]);}));
  const mine=++generation;
  preload([...need.values()],mine).then(go=>{if(!go)return;players.forEach(p=>{p.i=0;p.t=0;p.prints=[];});ready=true;});
}
function draw(p){
  const fr=p.row.frames[p.i],[clip,pose,oct]=fr,dir=D.directions[((p.d0+oct)%8+8)%8];
  const ctx=p.ctx;ctx.clearRect(0,0,p.c.width,p.c.height);ctx.imageSmoothingEnabled=false;
  const [bx,by]=p.path[p.i];
  if(document.getElementById('prints').checked){
    const feet=(D.feet[clip]||[])[pose]||[];const ax=axes(p.d0+oct);
    feet.forEach(f=>{if(f[2]<=D.planted){const sx=p.ox+(bx+(f[1]*ax.f[0]-f[0]*ax.r[0])*PX)*p.z,sy=p.oy+(by+(f[1]*ax.f[1]-f[0]*ax.r[1])*PX)*p.z;
      if(!p.prints.some(q=>Math.hypot(q[0]-sx,q[1]-sy)<1.5))p.prints.push([sx,sy]);}});
    ctx.fillStyle='rgba(30,34,44,.55)';p.prints.forEach(q=>{ctx.beginPath();ctx.ellipse(q[0],q[1],9*p.z,4*p.z,0,0,7);ctx.fill();});
  }
  const im=img(clip,dir,pose),crop=D.crops[clip+'/'+dir+'/'+pose]||[0,0,0,0];
  if(im.complete&&im.naturalWidth)ctx.drawImage(im,p.ox+(bx+crop[0]-D.anchor[0])*p.z,p.oy+(by+crop[1]-D.anchor[1])*p.z,im.naturalWidth*p.z,im.naturalHeight*p.z);
}
let last=performance.now();
function tick(now){const dt=now-last;last=now;players.forEach(p=>{if(running&&ready){p.t+=dt;while(p.t>=p.row.frames[p.i][3]){p.t-=p.row.frames[p.i][3];p.i++;if(p.i>=p.row.frames.length){p.i=0;p.prints=[];}}}draw(p);});requestAnimationFrame(tick);}
secSel.onchange=dirSel.onchange=zoomSel.onchange=build;
document.getElementById('play').onclick=e=>{running=!running;e.target.textContent=running?'Pause':'Weiter';};
build();requestAnimationFrame(tick);
</script></body></html>"""


if __name__ == "__main__":
    creature, mode, *rest = sys.argv[1:]
    if mode == "render":
        render(creature, rest)
    else:
        print("PAGE", page(creature, rest))
