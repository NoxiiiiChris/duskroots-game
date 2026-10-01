"""Self-contained clip review page (no server): new clips per pose style side by side,
played at their real frame timing, alone or inside a context sequence (e.g. walk
start -> walk -> walk stop), with a per-clip style choice the user copies back.

    python3 tools/blender_pixel/clip_review.py rifthollow review.json -> build/sprites/<char>_clip_review.html

review.json: {"styles": {"neutral": "build/sprites/rifthollow_style_neutral", ...},
              "context": "build/sprites/rifthollow_canon",
              "groups": [{"title": "...", "clips": [{"clip": "turn", "label": "...", "sequence": "turn_left"}]}]}
Sheets are embedded as data URIs; sequences are defined in the page script (SEQUENCES).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import sheets

REPO = Path(__file__).resolve().parents[2]
# Shown part of a frame (x0, y0, x1, y1) when the config names none: the
# character around the anchor of the 192-px profile, with room for raised
# arms and legs hanging below the ground line.
DEFAULT_CROP = [36, 24, 156, 180]


def _sheets(root: Path) -> dict:
    out = {}
    for entry in sheets.load_animation_metas(root / "exports"):
        meta = entry["meta"]
        semantics = meta.get("frame_semantics") or []
        out[meta["animation"]] = {"src": sheets.data_uri(entry["sheet_path"]),
                                  "dirs": meta["directions"], "n": meta["frames_per_direction"],
                                  "ms": meta["frame_durations_ms"], "loop": meta["loop"], "qa": entry["qa_ok"],
                                  "size": meta["frame_size"],
                                  "semantics": semantics if isinstance(semantics, list) else [semantics]}
    return out


def build(character: str, config: Path) -> Path:
    cfg = json.loads(config.read_text())
    data = {"character": character, "groups": cfg["groups"], "styles": list(cfg["styles"]),
            "crop": cfg.get("crop", DEFAULT_CROP),
            "sheets": {name: _sheets(REPO / path) for name, path in cfg["styles"].items()},
            "context": _sheets(REPO / cfg["context"])}
    out = REPO / "build" / "sprites" / f"{character}_clip_review.html"
    out.parent.mkdir(parents=True, exist_ok=True)
    title = cfg.get("title", "Clip review").replace("<", "&lt;")
    # "</" inside the JSON would end the script element early.
    out.write_text(PAGE.replace("__TITLE__", title).replace("__DATA__", json.dumps(data).replace("</", "<\\/")))
    return out


PAGE = r"""<!doctype html><html lang="de"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>__TITLE__</title>
<style>
:root{--bg:#15161a;--panel:#1f2127;--line:#33363f;--ink:#e8e6e1;--dim:#9a978f;--accent:#3fc9b8;--warn:#e0a040}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);font:14px/1.45 system-ui,sans-serif}
header{padding:14px 18px;border-bottom:1px solid var(--line);display:flex;gap:18px;align-items:center;flex-wrap:wrap}
h1{font-size:17px;margin:0;font-weight:600}.ctl{display:flex;gap:6px;align-items:center;flex-wrap:wrap}
button{background:var(--panel);color:var(--ink);border:1px solid var(--line);border-radius:6px;padding:4px 9px;cursor:pointer;font:inherit}
button.on{border-color:var(--accent);color:var(--accent)}
main{display:grid;grid-template-columns:260px 1fr;min-height:calc(100vh - 60px)}
nav{border-right:1px solid var(--line);padding:10px;overflow:auto}nav h2{font-size:12px;text-transform:uppercase;letter-spacing:.06em;color:var(--dim);margin:14px 6px 6px}
nav a{display:flex;justify-content:space-between;padding:5px 8px;border-radius:6px;color:var(--ink);text-decoration:none;cursor:pointer}
nav a.on{background:var(--panel);color:var(--accent)}nav a small{color:var(--dim)}
section{padding:16px 20px}.stage{display:flex;gap:14px;flex-wrap:wrap}
.col{background:var(--panel);border:1px solid var(--line);border-radius:10px;padding:10px;display:flex;flex-direction:column;align-items:center;gap:8px}
.col.pick{border-color:var(--accent)}.col h3{margin:0;font-size:13px;font-weight:600}
canvas{image-rendering:pixelated;border-radius:6px}.qa{color:var(--warn);font-size:12px}
.sem{color:var(--dim);max-width:900px;margin:10px 0 14px}.frames{display:flex;gap:4px;flex-wrap:wrap;margin-top:14px}
textarea{width:100%;max-width:520px;height:150px;background:var(--panel);color:var(--ink);border:1px solid var(--line);border-radius:8px;padding:8px;font:12px ui-monospace,monospace}
@media (max-width:760px){main{grid-template-columns:1fr}nav{border-right:0;border-bottom:1px solid var(--line);max-height:220px}}
</style></head><body>
<header><h1>__TITLE__</h1>
<div class="ctl" id="dirs"></div>
<div class="ctl"><span>Modus</span><button id="mClip">Clip</button><button id="mSeq" class="on">Im Kontext</button></div>
<div class="ctl"><span>Zoom</span><button data-z="2">2×</button><button data-z="3" class="on">3×</button><button data-z="4">4×</button></div>
<div class="ctl"><span>Hintergrund</span><button data-bg="#6f8a5c" class="on">Gras</button><button data-bg="#8a8578">Stein</button><button data-bg="#2a2d3a">Nacht</button><button data-bg="#4193a4">Wasser</button></div>
<div class="ctl"><button id="slow">Zeitlupe ×0.5</button></div>
</header>
<main><nav id="nav"></nav><section>
<div id="title" style="font-size:16px;font-weight:600"></div><div class="sem" id="sem"></div>
<div class="stage" id="stage"></div><div class="frames" id="frames"></div>
<h2 style="font-size:14px;margin-top:26px">Deine Stilwahl (zum Zurückkopieren)</h2>
<textarea id="choices" readonly></textarea><div><button id="copy">Kopieren</button></div>
</section></main>
<script>
const DATA=__DATA__;
const DIRS=["N","NE","E","SE","S","SW","W","NW"];
const CROP=DATA.crop;const STORE="clip_review_picks_"+DATA.character;
let clip=null,dir="SE",zoom=3,bg="#6f8a5c",mode="seq",slow=1,t0=performance.now();
const imgs={};function img(src){if(!imgs[src]){const i=new Image();i.src=src;imgs[src]=i}return imgs[src]}
let picks={};try{picks=JSON.parse(localStorage.getItem(STORE)||"{}")}catch(e){}
function savePicks(){try{localStorage.setItem(STORE,JSON.stringify(picks))}catch(e){}renderChoices()}
const rot=(d,k)=>DIRS[(DIRS.indexOf(d)+k+8)%8];
// A step: [source, clip, frame|null (all frames), direction offset or absolute, repeat]
function frames(src,name,d,style,only,rep=1){
  const s=src==="ctx"?DATA.context[name]:DATA.sheets[style][name];if(!s)return[];
  const out=[];for(let r=0;r<rep;r++)for(let f=0;f<s.n;f++){if(only&&!only.includes(f))continue;out.push({s,f,d:s.dirs.includes(d)?d:s.dirs[0],ms:s.ms[f]})}return out}
const SEQUENCES={
 turn_left:(d,st)=>[...frames("ctx","idle",d,st,[0]),...[1,2,3].flatMap((k,i)=>frames("new","turn",rot(d,-k),st,[i%2])),...frames("ctx","idle",rot(d,4),st,[0,1,2])],
 turn_right:(d,st)=>[...frames("ctx","idle",d,st,[0]),...[1,2,3].flatMap((k,i)=>frames("new","turn",rot(d,k),st,[2+i%2])),...frames("ctx","idle",rot(d,4),st,[0,1,2])],
 run_turn:(d,st)=>[...frames("ctx","run",d,st,null,2),...frames("new","run_turn",rot(d,4),st),...frames("ctx","run",rot(d,4),st,null,2)],
 walk:(d,st)=>[...frames("ctx","idle",d,st,[0,1]),...frames("new","walk_start",d,st),...frames("ctx","walk",d,st,null,2),...frames("new","walk_stop",d,st),...frames("ctx","idle",d,st,[0,1])],
 run:(d,st)=>[...frames("ctx","idle",d,st,[0,1]),...frames("new","run_start",d,st),...frames("ctx","run",d,st,null,3),...frames("new","run_stop",d,st),...frames("ctx","idle",d,st,[0,1])],
 run_to_walk:(d,st)=>[...frames("ctx","run",d,st,null,2),...frames("new","run_to_walk",d,st),...frames("ctx","walk",d,st,null,2)],
 combo:(d,st)=>[...frames("ctx","idle",d,st,[0]),...frames("new","strike_right",d,st),...frames("new","strike_left",d,st),...frames("new","strike_right",d,st,[0,1,2,3]),...frames("ctx","idle",d,st,[0,1,2])],
 idle_variant:(d,st,c)=>[...frames("ctx","idle",d,st),...frames("new",c,d,st,null,c==="idle_shiver"?3:1),...frames("ctx","idle",d,st)],
 once:(d,st,c)=>[...frames("ctx","idle",d,st,[0,1]),...frames("new",c,d,st),...frames("ctx","idle",d,st,[0,1])],
 wave:(d,st)=>[...frames("ctx","idle",d,st,[0,1]),...frames("new","wave",d,st),...frames("ctx","idle",d,st,[0,1])],
 channel:(d,st)=>[...frames("ctx","idle",d,st,[0]),...frames("new","channel",d,st,null,4),...frames("ctx","idle",d,st,[0,1])],
 pair:(d,st,c,partner)=>[...frames("new",partner,d,st,null,2),...frames("new",c,d,st,null,2),...frames("new",partner,d,st)],
 hold_end:(d,st,c)=>{const f=frames("new",c,d,st);const last=f[f.length-1];return [...frames("ctx","idle",d,st,[0,1]),...f,{...last,ms:1200}]},
 seat:(d,st,c,pre)=>[...frames("ctx","idle",d,st,[0]),...frames("new",pre+"_down",d,st),...frames("new",pre,d,st,null,3),...frames("new",pre==="rest"?"sit_up":pre+"_up",d,st),...frames("ctx","idle",d,st,[0,1])],
};
function entry(){for(const g of DATA.groups)for(const c of g.clips)if(c.clip===clip)return c}
function timeline(style){
  const e=entry(),s=DATA.sheets[style][clip];if(!s)return[];
  if(mode==="clip"||!e.sequence)return frames("new",clip,dir,style,null,s.loop?3:1);
  const seq=SEQUENCES[e.sequence];return seq?seq(dir,style,clip,e.seat||e.partner):frames("new",clip,dir,style,null,1);
}
function nav(){const n=document.getElementById("nav");n.innerHTML="";
 for(const g of DATA.groups){const h=document.createElement("h2");h.textContent=g.title;n.appendChild(h);
  for(const c of g.clips){const a=document.createElement("a");const l=document.createElement("span");l.textContent=c.label;
   const p=document.createElement("small");p.textContent=picks[c.clip]||"–";a.append(l,p);
   a.className=c.clip===clip?"on":"";a.onclick=()=>{clip=c.clip;show()};n.appendChild(a)}}}
function dirButtons(){const box=document.getElementById("dirs");box.innerHTML="<span>Richtung</span>";
 const s=firstSheet();for(const d of DIRS){const b=document.createElement("button");b.textContent=d;
  b.disabled=!s.dirs.includes(d);b.className=d===dir?"on":"";b.onclick=()=>{dir=d;show()};box.appendChild(b)}}
let tls={};
function firstSheet(){for(const st of DATA.styles)if(DATA.sheets[st][clip])return DATA.sheets[st][clip]}
function show(){const s=firstSheet();if(!s.dirs.includes(dir))dir=s.dirs.includes("SE")?"SE":s.dirs[0];
 nav();dirButtons();const e=entry();document.getElementById("title").textContent=e.label+"  ("+clip+")";
 document.getElementById("sem").textContent=s.semantics.map((t,i)=>`${i}: ${t}`).join(" · ")+(e.note?"  —  "+e.note:"");
 const st=document.getElementById("stage");st.innerHTML="";tls={};
 for(const style of DATA.styles){const sh=DATA.sheets[style][clip];if(!sh)continue;const col=document.createElement("div");
  col.className="col"+(picks[clip]===style?" pick":"");
  col.innerHTML=`<h3>${style}</h3><canvas width="${(CROP[2]-CROP[0])*zoom}" height="${(CROP[3]-CROP[1])*zoom}" data-style="${style}"></canvas>`+
   (sh&&!sh.qa?`<div class="qa">QA: ragt über den Bildrand</div>`:"");
  const b=document.createElement("button");b.textContent=picks[clip]===style?"gewählt":"diesen Stil wählen";
  b.className=picks[clip]===style?"on":"";b.onclick=()=>{picks[clip]=style;savePicks();show()};col.appendChild(b);st.appendChild(col);
  tls[style]=timeline(style)}
 const fr=document.getElementById("frames");fr.innerHTML="";
 for(const style of DATA.styles){const sh=DATA.sheets[style][clip];if(!sh)continue;const row=document.createElement("div");row.style.cssText="display:flex;gap:4px;align-items:center;width:100%";
  row.innerHTML=`<span style="width:70px;color:var(--dim);font-size:12px">${style}</span>`;
  for(let f=0;f<sh.n;f++){const c=document.createElement("canvas");const z=1.5;c.width=(CROP[2]-CROP[0])*z;c.height=(CROP[3]-CROP[1])*z;
   c.title=`Frame ${f} · ${sh.ms[f]} ms · ${sh.semantics[f]||""}`;row.appendChild(c);drawFrame(c,{s:sh,f,d:sh.dirs.includes(dir)?dir:sh.dirs[0]},z)}
  fr.appendChild(row)}
 t0=performance.now();renderChoices()}
function drawFrame(c,fr,z){const x=c.getContext("2d");x.imageSmoothingEnabled=false;x.fillStyle=bg;x.fillRect(0,0,c.width,c.height);
 const im=img(fr.s.src);if(!im.complete){im.onload=()=>show();return}
 const [w,h]=fr.s.size;const row=fr.s.dirs.indexOf(fr.d);
 x.drawImage(im,fr.f*w+CROP[0],row*h+CROP[1],CROP[2]-CROP[0],CROP[3]-CROP[1],0,0,c.width,c.height)}
function tick(now){for(const c of document.querySelectorAll("#stage canvas")){const tl=tls[c.dataset.style];if(!tl||!tl.length)continue;
  const total=tl.reduce((a,f)=>a+f.ms,0)/slow;let t=((now-t0)%total)*slow,i=0;while(i<tl.length-1&&t>=tl[i].ms){t-=tl[i].ms;i++}
  drawFrame(c,tl[i],zoom)}requestAnimationFrame(tick)}
function renderChoices(){const lines=[];for(const g of DATA.groups)for(const c of g.clips)lines.push(`${c.clip}: ${picks[c.clip]||"offen"}`);
 document.getElementById("choices").value=lines.join("\n")}
document.getElementById("copy").onclick=()=>{const t=document.getElementById("choices");t.select();navigator.clipboard&&navigator.clipboard.writeText(t.value)};
document.getElementById("mClip").onclick=()=>{mode="clip";document.getElementById("mClip").className="on";document.getElementById("mSeq").className="";show()};
document.getElementById("mSeq").onclick=()=>{mode="seq";document.getElementById("mSeq").className="on";document.getElementById("mClip").className="";show()};
document.getElementById("slow").onclick=e=>{slow=slow===1?0.5:1;e.target.className=slow<1?"on":"";t0=performance.now()};
for(const b of document.querySelectorAll("[data-z]"))b.onclick=()=>{zoom=+b.dataset.z;document.querySelectorAll("[data-z]").forEach(x=>x.className=x===b?"on":"");show()};
for(const b of document.querySelectorAll("[data-bg]"))b.onclick=()=>{bg=b.dataset.bg;document.querySelectorAll("[data-bg]").forEach(x=>x.className=x===b?"on":"");show()};
clip=DATA.groups[0].clips[0].clip;show();requestAnimationFrame(tick);
</script></body></html>"""


if __name__ == "__main__":
    print(build(sys.argv[1], Path(sys.argv[2])))
