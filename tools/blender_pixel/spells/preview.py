"""A self-contained review page of spell effects for the user's art gate (pure), Documentation/plan/spells.md §5.

    python3 tools/blender_pixel/spells/preview.py <out.html> <title> <group>/<label>=<build dir> [...]

Every build's frames (post.py) are embedded; the page plays each loop at the world's 100 ms beat in the chosen
direction, on a chosen ground and scale, groups side by side (for example a density or a size), with a pause
and single steps. Open it in the browser (`open <out.html>`).
"""
from __future__ import annotations

import argparse
import base64
import json
from pathlib import Path

from PIL import Image

GROUNDS = {"Gras": "#4e7038", "Höhle": "#1e1c26", "Schnee": "#d6dee6", "Sand": "#c8a870"}
DIRS = [("s", "Süd"), ("sw", "Südwest"), ("w", "West"), ("nw", "Nordwest"), ("n", "Nord"), ("ne", "Nordost"),
        ("e", "Ost"), ("se", "Südost")]

PAGE = """<!doctype html><html lang="de"><head><meta charset="utf-8"><title>%(title)s</title>
<style>
:root{--bg:#121216;--fg:#e8e8ea;--muted:#9a9aa4;--line:#2c2c34}
body{margin:0;background:var(--bg);color:var(--fg);font:14px/1.4 -apple-system,system-ui,sans-serif}
header{padding:12px 16px;border-bottom:1px solid var(--line);display:flex;flex-wrap:wrap;gap:12px;align-items:center}
h1{font-size:16px;margin:0 16px 0 0}
button,select{background:#1d1d24;color:var(--fg);border:1px solid var(--line);border-radius:6px;padding:4px 10px;font:inherit}
button.on{border-color:#c9a45c;color:#f3d79a}
main{padding:16px;overflow-x:auto}
table{border-collapse:collapse}
td,th{padding:6px 10px;text-align:center;vertical-align:middle}
th{color:var(--muted);font-weight:500}
td.cell{border-radius:6px}
canvas{image-rendering:pixelated;display:block}
.all{display:grid;grid-template-columns:repeat(8,auto);gap:6px;margin-top:18px}
.all div{color:var(--muted);font-size:12px;text-align:center}
</style></head><body>
<header><h1>%(title)s</h1>
<span>Richtung <span id="dirs"></span></span>
<span>Boden <span id="grounds"></span></span>
<span>Größe <select id="scale"><option>2</option><option selected>3</option><option>4</option><option>6</option></select></span>
<button id="play">Pause</button><button id="step">Schritt</button><span id="pose" style="color:var(--muted)"></span>
</header><main><table id="grid"></table>
<h2 style="font-size:14px;color:var(--muted);margin-top:24px">Alle acht Richtungen: <select id="pick"></select></h2>
<div class="all" id="all"></div></main>
<script>
const DATA=%(data)s, DIRS=%(dirs)s, GROUNDS=%(grounds)s;
let dir="e", ground=Object.keys(GROUNDS)[1], tick=0, playing=true;
const imgs={};
for(const [g,labels] of Object.entries(DATA.groups)) for(const [l,b] of Object.entries(labels))
  for(const [d,fr] of Object.entries(b)) imgs[g+"|"+l+"|"+d]=fr.map(s=>{const i=new Image();i.src="data:image/png;base64,"+s;return i;});
function buttons(id,items,cur,set){const el=document.getElementById(id);el.innerHTML="";
  for(const [k,t] of items){const b=document.createElement("button");b.textContent=t;if(k===cur)b.className="on";
  b.onclick=()=>{set(k);buttons(id,items,k,set);draw();};el.appendChild(b);}}
buttons("dirs",DIRS,dir,k=>dir=k);
buttons("grounds",Object.keys(GROUNDS).map(k=>[k,k]),ground,k=>ground=k);
const scaleEl=document.getElementById("scale");scaleEl.onchange=()=>build();
const groups=Object.keys(DATA.groups), labels=DATA.labels;
const pick=document.getElementById("pick");
for(const g of groups) for(const l of labels){const o=document.createElement("option");o.value=g+"|"+l;o.textContent=g+" · "+l;pick.appendChild(o);}
pick.onchange=()=>build();
let cells=[], alls=[];
function canvas(key){const c=document.createElement("canvas");const s=+scaleEl.value;const z=DATA.sizes[key]||[96,96];c.width=z[0]*s;c.height=z[1]*s;return c;}
function build(){const t=document.getElementById("grid");t.innerHTML="";cells=[];
  const h=t.insertRow();h.insertCell().outerHTML="<th></th>";for(const g of groups)h.insertCell().outerHTML="<th>"+g+"</th>";
  for(const l of labels){const r=t.insertRow();r.insertCell().outerHTML="<th>"+l+"</th>";
    for(const g of groups){const td=r.insertCell();td.className="cell";const c=canvas(g+"|"+l);td.appendChild(c);cells.push([c,g,l]);}}
  const a=document.getElementById("all");a.innerHTML="";alls=[];
  const [g,l]=pick.value.split("|");
  for(const [d,t2] of DIRS){const w=document.createElement("div");const c=canvas(g+"|"+l);w.appendChild(c);w.append(t2);a.appendChild(w);alls.push([c,g,l,d]);}
  draw();}
function paint(c,key){const ctx=c.getContext("2d");ctx.imageSmoothingEnabled=false;ctx.fillStyle=GROUNDS[ground];ctx.fillRect(0,0,c.width,c.height);
  const fr=imgs[key];if(!fr)return;const i=fr[tick%%fr.length];if(i.complete)ctx.drawImage(i,0,0,c.width,c.height);}
function draw(){for(const [c,g,l] of cells)paint(c,g+"|"+l+"|"+dir);for(const [c,g,l,d] of alls)paint(c,g+"|"+l+"|"+d);
  document.getElementById("pose").textContent="Pose "+tick;}
document.getElementById("play").onclick=e=>{playing=!playing;e.target.textContent=playing?"Pause":"Abspielen";};
document.getElementById("step").onclick=()=>{tick++;draw();};
setInterval(()=>{if(playing){tick++;draw();}},100);
window.onload=build;
</script></body></html>"""


def _frames(folder: Path) -> tuple[dict[str, list[str]], list[int]]:
    """The build's frames per direction (base64 PNG) and their size."""
    table = json.loads((folder / "pixel" / "frames.json").read_text())
    size = list(Image.open(next(iter(table.values()))[0]).size)
    return {d: [base64.b64encode(Path(p).read_bytes()).decode() for p in paths] for d, paths in table.items()}, size


def page(title: str, builds: list[tuple[str, str, Path]]) -> str:
    groups: dict[str, dict] = {}
    sizes: dict[str, list[int]] = {}
    labels: list[str] = []
    for group, label, folder in builds:
        groups.setdefault(group, {})[label], sizes[group + "|" + label] = _frames(folder)
        if label not in labels:
            labels.append(label)
    return PAGE % {"title": title, "data": json.dumps({"groups": groups, "labels": labels, "sizes": sizes}),
                   "dirs": json.dumps(DIRS), "grounds": json.dumps(GROUNDS)}


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("out", type=Path)
    ap.add_argument("title")
    ap.add_argument("builds", nargs="+")
    a = ap.parse_args()
    parsed = []
    for spec in a.builds:
        key, folder = spec.split("=", 1)
        group, label = key.split("/", 1)
        parsed.append((group, label, Path(folder)))
    a.out.parent.mkdir(parents=True, exist_ok=True)
    a.out.write_text(page(a.title, parsed))
    print(a.out)
