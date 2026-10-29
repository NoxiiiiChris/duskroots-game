"""The Firnhauer's mount proof: a stand-in rider at the seat anchor, covered by the depth image (user 2026-10-27).

    python3 tools/blender_pixel/characters/firnhauer/rider_proof.py render
    python3 tools/blender_pixel/characters/firnhauer/rider_proof.py page

render: the proof clips rendered and posted with their depth images (gait_preview.render, which skips a clip
already rendered from the master as it is now with its depth images), the seat anchors measured on the master
and checked against those frames (seat_anchor_data.py; a fault stops the proof), and the stand-in rider's pose
classes (rider_standin.py: the Rifthollow's chair sit as a straddle gripping the crest, leaned, swayed and sunk
in, at the riding profile's density) posted in its look with their own depth images.
page: every pose of the proof clips in eight directions composited as the game would: per pose the rider class
picked from the seat's data (user 2026-10-27: lean by the pitch, sway by the roll, both turned into the rider's
own facing, sunk in where the seat rose), laid at the seat (its seat contact on the anchor, whole pixels), each
pixel taken from whoever is nearer to the camera by the two depth images; the rider facing with the Firnhauer
or turned (acting in the saddle), or no rider; a mask of the Firnhauer's pixels that cover the rider. build/rider_proof/firnhauer/index.html with its frames beside it
(cropped, lossless WebP; open in Safari).
"""
from __future__ import annotations

import json
import math
import shutil
import time
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageChops

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
REPO = TOOLS.parents[1]
sys.path.insert(0, str(TOOLS))
sys.path.insert(0, str(HERE))
import build  # noqa: E402
import creature_cplus  # noqa: E402
import creature_layers  # noqa: E402
import gait_preview  # noqa: E402
import mount_depth  # noqa: E402
import pixelpost  # noqa: E402
import seat_anchor_data  # noqa: E402

CREATURE = "firnhauer"
RIDER = "rifthollow"
RIDER_PROFILE = "duskroot_pixel_rider_0079"
PROOF_CLIPS = ["stance", "walk", "amble", "charge", "turn_left", "turn_right", "mount_up", "dismount"]
SCOOP = "scoop"          # character.json mount points: the trunk's step
SEAT = "seat"
SETTLE_CLASS = "lean1_sway0_bob1"   # arriving in the seat from the climb: leaned forward and sunk in
# per rider phase of a mount clip (character.json spec game "rider"): the stand-in's picture (None: the seat's
# pose class), its anchor and its facing against the mount's (degrees of the profile's direction angles; None:
# the variant's, acting in the saddle). Facing the mount while it stands in front and is lifted, turned aside
# while it climbs over, facing ahead from the seat on (user 2026-10-29: the first stand-in stood stiffly)
PHASES = {"ground": ("stand", SCOOP, 180), "step": ("step", SCOOP, 180), "lift": ("lift", SCOOP, 180),
          "climb": ("climb", SCOOP, 90), "settle": (SETTLE_CLASS, SEAT, 0), SEAT: (None, SEAT, None)}
OUT = REPO / "build" / "rider_proof" / CREATURE
PAD = 2   # px kept round the figures when a direction's frames are cropped
# the rider's facing against the Firnhauer's, in degrees of the profile's direction angles (acting in the saddle)
VARIANTS = {"with": 0, "right": -90, "back": 180, "left": 90}
PLAIN = "none"
MASK = "mask"
COVER_RGBA = (255, 40, 90, 255)   # the mask's colour: the Firnhauer's pixels in front of the rider
# a rider step per this much of the seat's motion (user 2026-10-27: as fine as the mount moves), up to the
# outermost class of rider_standin.py
PITCH_UNIT_DEG = 2.5   # the seat's pitch in the rider's facing per lean step (of 2)
ROLL_UNIT_DEG = 0.75   # its roll per sway step (of 2)
RISE_UNIT_M = 0.003    # its rise since the pose before (game m) per bob step (of 1): sunk in, or stretched
LEAN_TOP, SWAY_TOP, BOB_TOP = 2, 2, 1


def _load_rider() -> tuple[dict, dict]:
    char = json.loads((TOOLS / "characters" / RIDER / "character.json").read_text())
    prof = json.loads((TOOLS / "profiles" / f"{RIDER_PROFILE}.json").read_text())
    return char, prof


def render_rider(step_px: float) -> Path:
    """The stand-in rider in eight directions: frames, depth images and seat contacts in OUT/rider."""
    char, prof = _load_rider()
    out, raw = OUT / "rider", OUT / "rider" / "raw"
    shutil.rmtree(out, ignore_errors=True)
    cmd = [build.BLENDER, "--background", str(REPO / char["blend"]), "--python", str(HERE / "rider_standin.py"),
           "--", "--out", str(raw), "--profile", RIDER_PROFILE]
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.returncode != 0 or "RIDER_STANDIN" not in proc.stdout:
        raise SystemExit(f"rider_standin.py failed:\n{(proc.stdout + proc.stderr)[-3000:]}")
    man = json.loads((raw / "manifest.json").read_text())
    order = prof["direction_order"]
    style = {**char["style"], "bands": char["bands"]}
    sources = {**man["classes"], **man["poses"]}
    shots = [(key, d) for key in sources for d in order]
    # one call: every class and the standing rider share one palette
    _, final, _ = pixelpost.process_frames([Path(sources[k]["frames"][d]) for k, d in shots], prof,
                                           char.get("palette"), style)
    # the rider's light steps are never read here: only the depth of its pixels
    frame = creature_cplus.Frame({**char, "light": {"steps": [[0.0, 1.0]]}}, prof, man["data"])
    result = {"profile": RIDER_PROFILE, "master": gait_preview.master_stamp(char), "pose": man["pose"],
              "seat": man["seat"], "contact": {name: entry["contact"] for name, entry in man["poses"].items()},
              "classes": {}}
    for (key, d), img in zip(shots, final):
        entry = sources[key]
        body = frame.reduce(entry["frames"][d], entry["data"][d], prof["frame_anchor"][1])
        depths = {p: mount_depth.depth_px(info["depth"], frame.cam, frame.m_px) for p, info in body.items()}
        tok = prof["direction_file_tokens"][d]
        (out / key).mkdir(parents=True, exist_ok=True)
        img.save(out / key / f"{tok}.png")
        mount_depth.encode(depths, img, step_px).save(out / key / f"{tok}_depth.png")
        files = result["classes"].setdefault(key, {"frames": {}, "depth": {}})
        files["frames"][d], files["depth"][d] = f"{key}/{tok}.png", f"{key}/{tok}_depth.png"
    shutil.rmtree(raw)
    (out / "manifest.json").write_text(json.dumps(result, indent=1))
    return out


def render() -> None:
    char, _ = build.load(CREATURE)
    gait_preview.render(CREATURE, PROOF_CLIPS)
    anchors = seat_anchor_data.measure(CREATURE)
    pixel = creature_layers.SPRITES / CREATURE / "pixel"
    faults = seat_anchor_data.check(CREATURE, anchors, pixel, PROOF_CLIPS)
    if faults:
        raise SystemExit("seat anchors:\n" + "\n".join(faults[:20]))
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "seat.json").write_text(json.dumps({**anchors, "master": gait_preview.master_stamp(char)}))
    render_rider(char["mount"]["depth_step_px"])
    print("PROOF RENDERED", OUT)


def _on(img: Image.Image) -> Image.Image:
    """A mask ("1") of the opaque pixels."""
    return img.getchannel("A").point(lambda a: 255 if a else 0).convert("1")


def composite(mount: Image.Image, mount_depth_img: Image.Image, rider: Image.Image, rider_depth: Image.Image,
              seat: list[float], contact: list[float], step_px: float) -> tuple[Image.Image, Image.Image]:
    """The Firnhauer with the rider laid at the seat, each pixel from whoever is nearer to the camera, and the
    mask of the Firnhauer's pixels that cover the rider. The rider's depth is moved by whole depth steps."""
    shift = (round(seat[0] - contact[0]), round(seat[1] - contact[1]))
    steps = round((seat[2] - contact[2]) / step_px)
    placed = Image.new("RGBA", mount.size)
    placed.paste(rider, shift)
    lifted = Image.new("L", mount.size, mount_depth.EMPTY)
    lifted.paste(rider_depth.point(lambda v: v if v == mount_depth.EMPTY else
                                   max(mount_depth.EMPTY + 1, min(mount_depth.TOP, v + steps))), shift)
    rider_on, mount_on = _on(placed), _on(mount)
    nearer = ImageChops.subtract(mount_depth_img, lifted).point(lambda v: 255 if v == 0 else 0).convert("1")
    wins = ImageChops.logical_and(rider_on, ImageChops.logical_or(ImageChops.invert(mount_on), nearer))
    covered = ImageChops.logical_and(ImageChops.logical_and(rider_on, mount_on), ImageChops.invert(wins))
    out = Image.composite(placed, mount, wins)
    mask = Image.new("RGBA", mount.size)
    mask.paste(Image.new("RGBA", mount.size, COVER_RGBA), mask=covered)
    return out, mask


def _box(boxes: list[tuple[int, int, int, int]], size: tuple[int, int]) -> tuple[int, int, int, int]:
    return (max(min(b[0] for b in boxes) - PAD, 0), max(min(b[1] for b in boxes) - PAD, 0),
            min(max(b[2] for b in boxes) + PAD, size[0]), min(max(b[3] for b in boxes) + PAD, size[1]))


def rider_tilt(pitch: float, roll: float, turn_deg: float) -> tuple[float, float]:
    """The seat's pitch and roll as the rider feels them when turned by `turn_deg` against the mount (the
    profile's direction angles: positive turns to the mount's left)."""
    t = math.radians(turn_deg)
    return pitch * math.cos(t) - roll * math.sin(t), pitch * math.sin(t) + roll * math.cos(t)


def _steps(value: float, unit: float, top: int) -> int:
    """`value` in whole units, halves rounded away from zero, at most `top` either way."""
    n = math.floor(abs(value) / unit + 0.5)
    return int(math.copysign(min(n, top), value)) if n else 0


def rider_class(pitch: float, roll: float, rise_m: float, turn_deg: float) -> str:
    """The rider's pose class for one mount pose (rider_standin.py's classes): leaned forward as far as the
    seat's front dips, swayed with its roll, sunk in when the seat rose and stretched when it fell away."""
    rp, rr = rider_tilt(pitch, roll, turn_deg)
    return (f"lean{-_steps(rp, PITCH_UNIT_DEG, LEAN_TOP)}_sway{_steps(rr, ROLL_UNIT_DEG, SWAY_TOP)}"
            f"_bob{_steps(rise_m, RISE_UNIT_M, BOB_TOP)}")


def seat_heights(seats: list[list[float]], prof: dict, pixel_size: float) -> list[float]:
    """The seat's height above the ground (game m) per pose, from its screen row and depth."""
    m_px = prof["ortho_scale"] / prof["output_width"]
    el = math.radians(prof["camera_elevation_deg"])
    ay = prof["frame_anchor"][1]
    return [((ay - y) * math.cos(el) + depth * math.sin(el)) * pixel_size for _x, y, depth in seats]


def stale_inputs(char: dict, anchors: dict, rider_man: dict) -> list[str]:
    """Why the proof's inputs do not belong together (empty when they do): the seat anchors measured on the
    master as it is now, the proof clips' frames and depth images rendered from it (gait_preview's stamps),
    the stand-in rider rendered from the Rifthollow's master as it is now at the riding profile."""
    stamp = gait_preview.master_stamp(char)
    faults = [] if anchors.get("master") == stamp else ["the seat anchors were measured on another master"]
    stamps = gait_preview.load_stamps(CREATURE)
    pixel = creature_layers.SPRITES / CREATURE / "pixel" / "main"
    depth = gait_preview.depth_dir(CREATURE, char)
    stale = [c for c in PROOF_CLIPS if not gait_preview.fresh(
        stamps, c, stamp, pixel, len(char["animations"][c]["frame_durations_ms"]), depth)]
    if stale:
        faults.append(f"not rendered from the master as it is now: {stale}")
    rider_char, _ = _load_rider()
    if rider_man.get("master") != gait_preview.master_stamp(rider_char) or rider_man.get("profile") != RIDER_PROFILE:
        faults.append("the stand-in rider was rendered from another master or profile")
    return faults


def placements(spec: dict, seats: list, scoop: list | None, rider_man: dict, turned):
    """Per pose of a clip: which rider picture, at which anchor, with which contact of the rider, facing which
    direction. A mount clip names its rider phase per pose (game "rider", PHASES): on the ground in front (standing
    at the step's spot of the nearest pose on the step), on the trunk's step (its feet at the scoop anchor), or in
    the seat; any other clip keeps the rider in the seat. `turned(deg)` is the rider's direction turned by deg
    against the mount's."""
    phases = spec.get("game", {}).get("rider") or [SEAT] * len(seats)
    on_step = [i for i, phase in enumerate(phases) if PHASES[phase][1] == SCOOP and phase != "ground"]

    def place(i: int, key: str, variant_turn: float) -> tuple[str, list, list, str]:
        picture, anchor, turn = PHASES[phases[i]]
        direction = turned(variant_turn if turn is None else turn)
        if anchor == SEAT:
            return picture or key, seats[i], rider_man["seat"][direction], direction
        k = i if phases[i] != "ground" else min(on_step, key=lambda j: abs(j - i))
        return picture, scoop[k], rider_man["contact"][picture][direction], direction
    return place


def page() -> Path:
    char, prof = build.load(CREATURE)
    step = char["mount"]["depth_step_px"]
    anchors = json.loads((OUT / "seat.json").read_text())
    rider_dir = OUT / "rider"
    rider_man = json.loads((rider_dir / "manifest.json").read_text())
    faults = stale_inputs(char, anchors, rider_man)
    if faults:
        raise SystemExit("; ".join(faults) + ": run render first")
    riders = {(key, d): (Image.open(rider_dir / files["frames"][d]).convert("RGBA"),
                         Image.open(rider_dir / files["depth"][d]).convert("L"))
              for key, files in rider_man["classes"].items() for d in files["frames"]}
    angles = prof["direction_angles_deg"]
    by_angle = {a % 360: d for d, a in angles.items()}
    pixel = creature_layers.SPRITES / CREATURE / "pixel"
    frames = OUT / "frames"
    shutil.rmtree(frames, ignore_errors=True)
    data = {"title": "Firnhauer · Reit-Probe", "directions": prof["direction_order"], "clips": {},
            "build": time.time_ns(),   # in every frame URL: Safari keeps the old pictures of a rebuilt page otherwise
            "variants": list(VARIANTS) + [PLAIN]}
    for clip in PROOF_CLIPS:
        spec = char["animations"][clip]
        tilts = anchors["tilt"][clip]
        heights = seat_heights(anchors["clips"][clip]["S"], prof, char["source_model"]["game_pixel_size"])
        rises = [heights[i] - heights[i - 1] if spec.get("loop") or i else 0.0 for i in range(len(heights))]
        classes = {v: [rider_class(p, r, rise, turn) for (p, r), rise in zip(tilts, rises)]
                   for v, turn in VARIANTS.items()}
        entry = {"durations": spec["frame_durations_ms"], "tilt": tilts, "classes": classes, "dirs": {}}
        for d in prof["direction_order"]:
            tok = prof["direction_file_tokens"][d]
            files = sorted((pixel / "main" / clip / tok).glob("*.png"))
            seats = anchors["clips"][clip][d]
            mounts = [Image.open(f).convert("RGBA") for f in files]
            depths = [Image.open(pixel / mount_depth.DEPTH_DIR / clip / tok / f.name).convert("L") for f in files]
            place = placements(spec, seats, anchors.get("points", {}).get(SCOOP, {}).get(clip, {}).get(d), rider_man,
                               lambda turn, d=d: by_angle[(angles[d] + turn) % 360])
            boxes = [m.getbbox() for m in mounts]
            for i in range(len(seats)):
                for v, turn in VARIANTS.items():
                    key, at, contact, rd = place(i, classes[v][i], turn)
                    r = riders[key, rd][0].getbbox()
                    dx, dy = round(at[0] - contact[0]), round(at[1] - contact[1])
                    boxes.append((r[0] + dx, r[1] + dy, r[2] + dx, r[3] + dy))
            box = _box(boxes, mounts[0].size)
            folder = frames / clip / d
            folder.mkdir(parents=True, exist_ok=True)
            for i, (m, md) in enumerate(zip(mounts, depths)):
                m.crop(box).save(folder / f"{PLAIN}_{i:02d}.webp", "WEBP", lossless=True, method=4)
                for v, turn in VARIANTS.items():
                    key, at, contact, rd = place(i, classes[v][i], turn)
                    img, mask = composite(m, md, *riders[key, rd], at, contact, step)
                    img.crop(box).save(folder / f"{v}_{i:02d}.webp", "WEBP", lossless=True, method=4)
                    if v == "with":
                        mask.crop(box).save(folder / f"{MASK}_{i:02d}.webp", "WEBP", lossless=True, method=4)
            entry["dirs"][d] = {"box": list(box), "seat": seats}
        data["clips"][clip] = entry
    index = OUT / "index.html"
    index.write_text(PAGE.replace("__DATA__", json.dumps(data)).replace("__TITLE__", data["title"]))
    return index


PAGE = r"""<!doctype html><html lang="de"><head><meta charset="utf-8"><title>__TITLE__</title>
<style>
body{margin:0;background:#1c1f26;color:#e6e8ec;font:13px/1.4 system-ui,sans-serif}
header{position:sticky;top:0;z-index:2;background:#262a33;padding:8px 12px;display:flex;flex-wrap:wrap;gap:8px 14px;align-items:center}
header h1{font-size:14px;margin:0 8px 0 0} select,button{background:#15181e;color:#e6e8ec;border:1px solid #444b57;border-radius:6px;padding:3px 7px;font:inherit}
p.note{margin:8px 12px;color:#a9afba;max-width:70em}
.row{display:flex;flex-wrap:wrap;gap:8px;margin:10px} figure{margin:0;background:#262a33;border-radius:8px;padding:6px}
figcaption{color:#a9afba;font-size:11px;text-align:center} canvas{display:block;image-rendering:pixelated;border-radius:6px;background:#808896}
</style></head><body>
<header><h1>__TITLE__</h1>
<label>Clip <select id="clip"></select></label>
<label>Reiter <select id="variant">
<option value="with">schaut mit dem Tier</option><option value="right">nach rechts gedreht</option>
<option value="back">nach hinten gedreht</option><option value="left">nach links gedreht</option>
<option value="none">ohne Reiter</option></select></label>
<label>Zoom <select id="zoom"><option>0.5</option><option selected>0.75</option><option>1</option><option>2</option></select></label>
<label><input type="checkbox" id="mask"> Verdeckung zeigen</label>
<label><input type="checkbox" id="seat"> Sitzpunkt</label>
<button id="play">Pause</button><span id="status"></span></header>
<p class="note">Platzhalter-Reiter: die Stuhl-Sitzpose des Rifthollow, gespreizt, die Hände vorn im Kamm, in Firnhauer-Dichte
gerendert, in 75 Posenklassen (5 Lehnstufen × 5 Neigungsstufen × gestreckt/mittig/eingesunken). Pro Firnhauer-Pose wählt die
Probe die Stufen aus den Sitzdaten: eine Lehnstufe je 2,5° Nicken, eine Neigungsstufe je 0,75° Rollen, eingesunken oder gestreckt
je 0,3 cm, um die der Sitz gestiegen oder gefallen ist; gedreht im Sattel gilt die Neigung in Blickrichtung des Reiters. Die echten Reitposen kommen mit dem Reit-Paket. Jedes Pixel kommt von dem,
der laut Tiefenbild näher an der Kamera ist; „Verdeckung zeigen“ färbt die Firnhauer-Pixel, die vor dem Reiter liegen.</p>
<main id="main" class="row"></main>
<script>
const D=__DATA__;
const clipSel=document.getElementById('clip'),varSel=document.getElementById('variant'),zoomSel=document.getElementById('zoom');
Object.keys(D.clips).forEach(c=>clipSel.add(new Option(c,c)));
const imgs={};
function img(clip,dir,v,pose){const k=clip+'/'+dir+'/'+v+'_'+String(pose).padStart(2,'0');if(!imgs[k]){const i=new Image();i.src='frames/'+k+'.webp?v='+D.build;imgs[k]=i;}return imgs[k];}
let players=[],running=true,ready=false,generation=0;
function NAMES(key){const m=key.match(/lean(-?\d)_sway(-?\d)_bob(-?\d)/);if(!m)return key;
  return ({'-2':'weit zurück','-1':'zurück','0':'gerade','1':'vor','2':'weit vor'})[m[1]]+', '+
    ({'-2':'rechts tief','-1':'rechts etwas tief','0':'mittig','1':'rechts etwas hoch','2':'rechts hoch'})[m[2]]+
    ({'-1':', gestreckt','0':'','1':', eingesunken'})[m[3]];}
function loaded(i){return i.complete&&i.naturalWidth>0;}
function preload(list,mine){const st=document.getElementById('status');let done=0,bad=0;ready=false;
  const show=()=>{if(mine===generation)st.textContent=bad?'fehlende Frames: '+bad:(done<list.length?'lädt '+done+' / '+list.length:'');};show();
  return Promise.all(list.map(i=>new Promise(res=>{const ok=()=>{done++;show();res();},err=()=>{done++;bad++;show();res();};
    if(loaded(i))ok();else if(i.complete)err();else{i.addEventListener('load',ok,{once:true});i.addEventListener('error',err,{once:true});}})))
    .then(()=>mine===generation&&bad===0);}
function build(){
  const main=document.getElementById('main');main.replaceChildren();players=[];
  const clip=clipSel.value,c=D.clips[clip],v=varSel.value,z=+zoomSel.value,need=[];
  D.directions.forEach(dir=>{const e=c.dirs[dir],b=e.box;
    const cv=document.createElement('canvas');cv.width=Math.ceil((b[2]-b[0])*z);cv.height=Math.ceil((b[3]-b[1])*z);
    const fig=document.createElement('figure'),cap=document.createElement('figcaption');fig.appendChild(cv);fig.appendChild(cap);main.appendChild(fig);
    players.push({cv,ctx:cv.getContext('2d'),clip,dir,v,z,cap,i:0,t:0});
    c.durations.forEach((_,p)=>{need.push(img(clip,dir,v,p));if(v==='with')need.push(img(clip,dir,'mask',p));});});
  const mine=++generation;preload(need,mine).then(go=>{if(go){players.forEach(p=>{p.i=0;p.t=0;});ready=true;}});
}
function draw(p){const c=D.clips[p.clip],e=c.dirs[p.dir],b=e.box,ctx=p.ctx;ctx.imageSmoothingEnabled=false;ctx.clearRect(0,0,p.cv.width,p.cv.height);
  const im=img(p.clip,p.dir,p.v,p.i);if(loaded(im))ctx.drawImage(im,0,0,im.naturalWidth*p.z,im.naturalHeight*p.z);
  if(p.v==='with'&&document.getElementById('mask').checked){const mk=img(p.clip,p.dir,'mask',p.i);if(loaded(mk)){ctx.globalAlpha=.55;ctx.drawImage(mk,0,0,mk.naturalWidth*p.z,mk.naturalHeight*p.z);ctx.globalAlpha=1;}}
  const s=e.seat[p.i];
  if(document.getElementById('seat').checked){const x=(s[0]-b[0])*p.z,y=(s[1]-b[1])*p.z;ctx.strokeStyle='#5ff';ctx.lineWidth=1;ctx.beginPath();ctx.moveTo(x-6,y);ctx.lineTo(x+6,y);ctx.moveTo(x,y-6);ctx.lineTo(x,y+6);ctx.stroke();}
  const t=c.tilt[p.i],k=p.v==='none'?'':' · '+NAMES(c.classes[p.v][p.i]);
  p.cap.textContent=p.dir+' · Pose '+p.i+' · Nicken '+t[0].toFixed(1)+'° · Rollen '+t[1].toFixed(1)+'°'+k;
}
let last=performance.now();
function tick(now){const dt=now-last;last=now;players.forEach(p=>{const c=D.clips[p.clip];if(running&&ready){p.t+=dt;while(p.t>=c.durations[p.i]){p.t-=c.durations[p.i];p.i=(p.i+1)%c.durations.length;}}draw(p);});requestAnimationFrame(tick);}
clipSel.onchange=varSel.onchange=zoomSel.onchange=build;
document.getElementById('play').onclick=e=>{running=!running;e.target.textContent=running?'Pause':'Weiter';};
build();requestAnimationFrame(tick);
</script></body></html>"""


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) > 1 else ""
    if mode == "render":
        render()
    elif mode == "page":
        print("PAGE", page())
    else:
        raise SystemExit(__doc__)
