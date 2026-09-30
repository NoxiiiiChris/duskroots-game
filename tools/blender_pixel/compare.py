"""Comparison page: resolution variants x face offsets, the reference, and the in-game glow.

    python3 tools/blender_pixel/compare.py
    -> build/sprites/compare.html (serve build/sprites/ over http, e.g. launch config "sprite-compare")
    python3 tools/blender_pixel/compare.py --creature slime
    -> build/sprites/compare_slime.html (mobs/animals, see creature_compare.py)

Variants are the build directories build/sprites/rifthollow_<res>_f<offset>/.
The glow is the game's own shader (dr_character_white_glow.gdshader), translated
to WebGL2 at page-build time, with the defaults of player.gd and the element
palettes of element_matrix.gd, so the preview follows the game when those change.
"""
from __future__ import annotations

import json
import os
import re
import shutil
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]
SPRITES = REPO / "build" / "sprites"
REF_DIR = "game/assets/references/style/rifthollow_default_8view_v1"
REF_NAMES = {"N": "north", "NE": "north-east", "E": "east", "SE": "south-east",
             "S": "south", "SW": "south-west", "W": "west", "NW": "north-west"}
VARIANT_RE = re.compile(r"^rifthollow_(\d+)_f(\d+)$")


def game_root() -> Path:
    """Game sources: DUSKROOT_GAME, else this checkout (the branch that will ship), else the main checkout."""
    env = os.environ.get("DUSKROOT_GAME")
    for cand in ([Path(env)] if env else []) + [REPO / "game", REPO.parent / "Farming" / "game"]:
        if (cand / "art/shaders/character/dr_character_white_glow.gdshader").exists():
            return cand
    raise FileNotFoundError("game shader not found")


def _match_brace(src: str, open_idx: int) -> int:
    depth = 0
    for i in range(open_idx, len(src)):
        if src[i] == "{":
            depth += 1
        elif src[i] == "}":
            depth -= 1
            if depth == 0:
                return i
    raise ValueError("unbalanced braces")


def godot_to_webgl(src: str) -> tuple[str, dict]:
    """Translate the spatial glow shader into a GLSL ES 3.00 fragment shader + uniform defaults."""
    src = re.sub(r"/\*.*?\*/", "", src, flags=re.S)
    src = "\n".join(l.split("//", 1)[0] for l in src.splitlines())
    src = re.sub(r"^\s*(shader_type|render_mode)[^;]*;", "", src, flags=re.M)
    defaults: dict = {}

    def uni(m):
        typ, name, default = m.group(1), m.group(2), m.group(4)
        if default:
            defaults[name] = {"type": typ, "value": default.strip()}
        return f"uniform {typ} {name};"
    src = re.sub(r"uniform\s+(\w+)\s+(\w+)\s*(:[^=;]*)?(?:=\s*([^;]+))?;", uni, src)
    v = src.index("void vertex()")
    src = src[:v] + src[_match_brace(src, src.index("{", v)) + 1:]
    f = src.index("void fragment()")
    body_open = src.index("{", f)
    body_close = _match_brace(src, body_open)
    body = src[body_open + 1:body_close]
    body = re.sub(r"\bUV\b", "vUV", body)
    main = ("void main() {\n vec3 ALBEDO = vec3(0.0); vec3 EMISSION = vec3(0.0); float ALPHA = 0.0;\n" + body +
            "\n fragColor = vec4(linear_to_srgb(ALBEDO), ALPHA);\n}\n")
    head = src[:f]
    head = re.sub(r"\bUV\b", "vUV", head)
    glsl = ("#version 300 es\nprecision highp float;\nin vec2 vUV;\nout vec4 fragColor;\n"
            "vec3 linear_to_srgb(vec3 c){c=clamp(c,0.0,1.0);return mix(c*12.92,1.055*pow(c,vec3(1.0/2.4))-0.055,"
            "step(vec3(0.0031308),c));}\n" + head + main)
    return glsl, defaults


def parse_glow_defaults(player_src: str) -> dict:
    block = player_src[player_src.index("const GLOW_DEFAULTS"):]
    block = block[:block.index("}") + 1]
    out = {}
    for key, val in re.findall(r'"(\w+)":\s*(Color\([^)]*\)|-?[\d.]+)', block):
        m = re.match(r"Color\(([^)]*)\)", val.strip())
        out[key] = [float(x) for x in m.group(1).split(",")] if m else float(val)
    for const in ("PULSE_PRIMARY_HZ", "PULSE_SECONDARY_HZ", "PULSE_DEPTH", "ELEMENT_DAYLIGHT_TINT",
                  "JUMP_VELOCITY", "GRAVITY", "VISUAL_LOGICAL_HEIGHT"):
        m = re.search(rf"const {const}\s*:?=\s*([\d.]+)", player_src)
        out[const] = float(m.group(1))
    return out


def parse_palettes(matrix_src: str) -> dict:
    block = matrix_src[matrix_src.index("const PALETTES"):]
    return {name: glow for name, glow in re.findall(r'"(\w+)":\{"glow":Color\("([0-9a-fA-F]{6})"\)', block)}


PAGE = r"""<!doctype html><html lang="de"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Rifthollow Vergleich</title>
<style>
:root{--bg:#1d241d;--panel:#273027;--text:#e4e8df;--muted:#9aa596;--accent:#c9f06b}
body{margin:0;background:var(--bg);color:var(--text);font:13px/1.4 system-ui,sans-serif}
header{position:sticky;top:0;z-index:2;background:var(--panel);padding:8px 12px;display:flex;flex-wrap:wrap;gap:6px 14px;align-items:center;border-bottom:1px solid #394439}
header h1{font-size:14px;margin:0 6px 0 0}
.grp{display:flex;gap:4px;align-items:center;flex-wrap:wrap}
label{color:var(--muted)} select,button,input{background:#1a201a;color:var(--text);border:1px solid #465246;border-radius:6px;padding:3px 7px;font:inherit}
button{cursor:pointer} button.on{border-color:var(--accent);color:var(--accent)}
input[type=range]{padding:0;width:90px;accent-color:var(--accent)}
main{display:grid;grid-template-columns:repeat(auto-fit,minmax(140px,1fr));gap:10px;padding:10px}
figure{margin:0;background:var(--panel);border-radius:10px;padding:8px}
figcaption{font-weight:600;margin-bottom:5px} figcaption small{color:var(--muted);font-weight:400;margin-left:5px}
canvas{display:block;width:100%;height:auto;image-rendering:pixelated;border-radius:6px}
#info,.note{color:var(--muted)} .note{padding:0 12px 12px;max-width:900px}
</style></head><body>
<header>
 <h1>Rifthollow Vergleich</h1>
 <span class="grp"><label>Animation</label><select id="anim"></select></span>
 <span class="grp" id="dirs"></span>
 <span class="grp"><button id="play" class="on">Pause</button><button id="step">Frame +1</button><button id="cyc">Richtungen durchlaufen</button></span>
 <span class="grp"><label>Auflösung</label><span id="resbtns" class="grp"></span></span>
 <span class="grp"><label>Gesicht tiefer (Varianten)</label><select id="face"></select></span>
 <span class="grp"><label>Zoom</label><select id="zoom"><option>1</option><option selected>2</option><option>3</option><option>4</option></select>
  <label>Hintergrund</label><select id="bg"><option value="#586c58">Gras</option><option value="#1c2330">Nacht</option><option value="#c8c2b0">Hell</option><option value="checker">Karo</option></select>
  <button id="crop" class="on">Ausschnitt</button></span>
 <span class="grp"><button id="glow" class="on">Spiel-Glow</button><label>Nacht</label><input id="night" type="range" min="0" max="1" step="0.01" value="1"><span id="nightv">1.00</span>
  <label>Element</label><select id="element"></select><button id="pulse" class="on">Puls</button>
  <label>Fallhöhe</label><select id="dropH"><option value="0.5">0,5 m (Stufe)</option><option value="1.5" selected>1,5 m (Terrasse)</option><option value="3">3 m</option></select>
  <button id="groundmode" class="on" title="Hocke am Boden, dann Impuls (Vorschlag). Aus = aktuelles Spielverhalten: Impuls sofort">Hocke am Boden</button>
  <label>Riss-Radius</label><input id="rift" type="range" min="0.5" max="8" step="0.5"><span id="riftv"></span>
  <label>Outline-Radius</label><input id="orad" type="range" min="1" max="10" step="0.5"><span id="oradv"></span></span>
 <span id="info"></span>
</header>
<main id="cols"></main>
<p class="note">Glow: der Spiel-Shader <code>dr_character_white_glow.gdshader</code>, automatisch nach WebGL übersetzt, mit den Standardwerten aus <code>player.gd</code> und den Elementfarben aus <code>element_matrix.gd</code>. Nicht enthalten ist das Boden-Licht (<code>rift_light</code>) der 3D-Welt. Der Halo-Radius wird wie im Spiel in Texeln des jeweiligen Frames gemessen und wirkt deshalb bei kleineren Frames relativ größer.</p>
<script>
const DATA=__DATA__;
const ORDER=["N","NE","E","SE","S","SW","W","NW"];
const CROP=[48,44,160,168]; // in 256-frame units, scaled per variant
let anim="walk",dir="S",frame=0,playing=true,zoom=2,bg="#586c58",crop=true,cycle=false,last=0;
let glowOn=true,night=1,element="",pulseOn=true,face=DATA.faces[0];
const styleKeys=DATA.resolutions.filter(r=>String(r).startsWith("stil_"));
const shown=new Set(styleKeys.length?styleKeys:(DATA.resolutions.includes("aktiv")?["aktiv"]:DATA.resolutions));
const imgs={};function img(src){if(!imgs[src]){const i=new Image();i.src=src;imgs[src]=i}return imgs[src]}
// ---- controls
const $=id=>document.getElementById(id);
for(const a of DATA.animations)$("anim").add(new Option(a,a));$("anim").value=anim;$("anim").onchange=e=>{anim=e.target.value;frame=0};
for(const f of DATA.faces)$("face").add(new Option(f+" px",f));$("face").onchange=e=>{face=+e.target.value};
$("element").add(new Option("keins (Nacht-Standard)",""));for(const e in DATA.palettes)$("element").add(new Option(e,e));
$("element").onchange=e=>{element=e.target.value};
for(const d of ORDER){const b=document.createElement("button");b.textContent=d;b.onclick=()=>{dir=d;mark()};$("dirs").append(b)}
function mark(){for(const b of $("dirs").children)b.classList.toggle("on",b.textContent===dir)}mark();
for(const r of DATA.resolutions){const b=document.createElement("button");b.textContent=String(r).startsWith("stil_")?String(r).slice(5):r;b.className=shown.has(r)?"on":"";
 b.onclick=()=>{shown.has(r)?shown.delete(r):shown.add(r);b.classList.toggle("on",shown.has(r));layout()};$("resbtns").append(b)}
const tog=(id,fn)=>{$(id).onclick=()=>fn($(id))};
tog("play",b=>{playing=!playing;b.textContent=playing?"Pause":"Abspielen";b.classList.toggle("on",playing)});
tog("step",()=>{frame++});tog("crop",b=>{crop=!crop;b.classList.toggle("on",crop)});
tog("cyc",b=>{cycle=!cycle;b.classList.toggle("on",cycle)});tog("glow",b=>{glowOn=!glowOn;b.classList.toggle("on",glowOn)});
$("dropH").onchange=()=>{F=null};
tog("groundmode",b=>{groundMode=!groundMode;b.classList.toggle("on",groundMode);J=null});
tog("pulse",b=>{pulseOn=!pulseOn;b.classList.toggle("on",pulseOn)});
$("zoom").onchange=e=>{zoom=+e.target.value};$("bg").onchange=e=>{bg=e.target.value};
$("night").oninput=e=>{night=+e.target.value;$("nightv").textContent=night.toFixed(2)};
let riftR=DATA.tuning.rift_radius??DATA.tuning.radius, outR=DATA.tuning.radius;
$("rift").value=riftR;$("riftv").textContent=riftR;$("orad").value=outR;$("oradv").textContent=outR;
$("rift").oninput=e=>{riftR=+e.target.value;$("riftv").textContent=riftR};
$("orad").oninput=e=>{outR=+e.target.value;$("oradv").textContent=outR};
// ---- columns
let cols=[];
function layout(){const m=$("cols");m.replaceChildren();cols=[];
 for(const r of [...DATA.resolutions.filter(r=>shown.has(r)),"ref"]){
  const f=document.createElement("figure"),cap=document.createElement("figcaption"),c=document.createElement("canvas");
  const sl=DATA.style_labels[r];
  cap.textContent=r==="ref"?"Referenz":(sl?sl[0]:(r==="aktiv"?DATA.active_label:`${r}×${r}`));const s=document.createElement("small");
  s.textContent=r==="ref"?"PixelLab, 256 nativ":(sl?sl[1]:(r==="aktiv"?"Gesicht +4 px, Outline 2 px":(r===128?"×2 → 256":(r===256?"×1":"×1 nativ"))));cap.append(s);
  f.append(cap,c);m.append(f);cols.push({r,c,ctx:c.getContext("2d")})}}
layout();
// ---- WebGL glow (game shader)
const gcan=document.createElement("canvas");
const gl=gcan.getContext("webgl2",{premultipliedAlpha:false,preserveDrawingBuffer:true,alpha:true});
let prog=null,tex=null,U={};
if(gl){
 const vs=`#version 300 es
in vec2 p;out vec2 vUV;void main(){vUV=vec2(p.x*.5+.5,.5-p.y*.5);gl_Position=vec4(p,0.,1.);}`;
 const sh=(t,s)=>{const o=gl.createShader(t);gl.shaderSource(o,s);gl.compileShader(o);
  if(!gl.getShaderParameter(o,gl.COMPILE_STATUS))console.error(gl.getShaderInfoLog(o));return o};
 prog=gl.createProgram();gl.attachShader(prog,sh(gl.VERTEX_SHADER,vs));gl.attachShader(prog,sh(gl.FRAGMENT_SHADER,DATA.glsl));
 gl.linkProgram(prog);if(!gl.getProgramParameter(prog,gl.LINK_STATUS))console.error(gl.getProgramInfoLog(prog));
 gl.useProgram(prog);const b=gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER,b);
 gl.bufferData(gl.ARRAY_BUFFER,new Float32Array([-1,-1,1,-1,-1,1,1,1]),gl.STATIC_DRAW);
 const loc=gl.getAttribLocation(prog,"p");gl.enableVertexAttribArray(loc);gl.vertexAttribPointer(loc,2,gl.FLOAT,false,0,0);
 tex=gl.createTexture();gl.bindTexture(gl.TEXTURE_2D,tex);
 for(const [k,v] of [[gl.TEXTURE_MIN_FILTER,gl.NEAREST],[gl.TEXTURE_MAG_FILTER,gl.NEAREST],[gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE],[gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE]])gl.texParameteri(gl.TEXTURE_2D,k,v);
 const n=gl.getProgramParameter(prog,gl.ACTIVE_UNIFORMS);for(let i=0;i<n;i++){const u=gl.getActiveUniform(prog,i);U[u.name]=gl.getUniformLocation(prog,u.name)}
}
const fcan=document.createElement("canvas"),fctx=fcan.getContext("2d");
const srgb2lin=c=>c<=0.04045?c/12.92:Math.pow((c+0.055)/1.055,2.4);
function hexLin(h){return [0,2,4].map(i=>srgb2lin(parseInt(h.slice(i,i+2),16)/255))}
function pulseValue(t){const d=DATA.tuning;let w=Math.sin(t*2*Math.PI*d.PULSE_PRIMARY_HZ)*0.68+Math.sin(t*2*Math.PI*d.PULSE_SECONDARY_HZ+1.7)*0.32;
 w=w*(0.75+0.25*Math.abs(w));return 1+w*d.PULSE_DEPTH}
function glowFor(sheet,fx,fy,fs,t){
 fcan.width=fs;fcan.height=fs;fctx.clearRect(0,0,fs,fs);fctx.drawImage(sheet,fx,fy,fs,fs,0,0,fs,fs);
 gcan.width=fs;gcan.height=fs;gl.viewport(0,0,fs,fs);gl.clearColor(0,0,0,0);gl.clear(gl.COLOR_BUFFER_BIT);
 gl.bindTexture(gl.TEXTURE_2D,tex);gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL,false);
 gl.texImage2D(gl.TEXTURE_2D,0,gl.SRGB8_ALPHA8,gl.RGBA,gl.UNSIGNED_BYTE,fcan); // source_color: sampled linear, as in Godot
 const d=DATA.tuning,set1=(n,v)=>U[n]&&gl.uniform1f(U[n],v),set3=(n,v)=>U[n]&&gl.uniform3fv(U[n],v);
 gl.uniform1i(U.sprite_texture,0);U.texel_size&&gl.uniform2f(U.texel_size,1/fs,1/fs);
 for(const [k,v] of Object.entries(DATA.uniform_defaults))if(v.type==="float")set1(k,parseFloat(v.value));
 set1("glow_radius",outR);set1("rift_radius",riftR);set1("glow_strength",d.strength);set1("bloom_strength",d.bloom);set1("glow_softness",d.softness);
 set1("light_power",d.light_power);set1("core_tint",d.core_tint);set1("body_tint",d.body_tint);set1("body_depth",d.body_depth);
 set1("daylight_tint",element?d.ELEMENT_DAYLIGHT_TINT:d.daylight_tint);set1("night_factor",night);
 set1("glow_pulse",pulseOn?pulseValue(t):1);set1("camera_depth_bias",0);
 set3("glow_colour",element?hexLin(DATA.palettes[element]):d.colour.slice(0,3).map(srgb2lin));
 set3("body_colour",d.body_colour.slice(0,3).map(srgb2lin));
 gl.drawArrays(gl.TRIANGLE_STRIP,0,4);return gcan}
// Game-faithful jump: take-off frames timed, then rise/apex/fall frames held by
// the same ballistic physics as player.gd (JUMP_VELOCITY, GRAVITY), landing timed.
let J=null,groundMode=true;
function jumpSim(m,ts){
 const P=m.phases,D=m.frame_durations_ms,g=DATA.tuning.GRAVITY,v0=DATA.tuning.JUMP_VELOCITY;
 if(!J||J.m!==m)J={m,start:ts,land:null,pause:null};
 let t=(ts-J.start)/1000;
 const G=P.ground&&groundMode?P.ground:null;
 if(G){let e=t*1000,i=G[0];while(i<=G[1]&&e>=D[i]){e-=D[i];i++}
  if(i<=G[1])return [i,0];
  t=(t*1000-D.slice(G[0],G[1]+1).reduce((a,b)=>a+b,0))/1000} // flight clock starts after the crouch
 if(J.pause!==null){if(ts-J.pause>700){J.start=ts;J.land=null;J.pause=null;
   if(cycle){dir=ORDER[(ORDER.indexOf(dir)+1)%8];mark()}}return [P.landing[1],0]}
 const vy=v0-g*t,h=Math.max(0,v0*t-0.5*g*t*t);
 if(J.land===null&&t>0.05&&h<=0)J.land=ts;
 if(J.land!==null){let e=ts-J.land,i=P.landing[0];
  while(i<P.landing[1]&&e>=D[i]){e-=D[i];i++}
  if(i===P.landing[1]&&e>=D[i])J.pause=ts;return [i,0]}
 let e=t*1000,i=(P.ground&&!groundMode)?P.ground[0]:P.takeoff[0];
 while(i<=P.takeoff[1]&&e>=D[i]){e-=D[i];i++}
 if(i<=P.takeoff[1])return [i,h];
 if(vy>P.apex_speed)return [P.rise_hold,h];
 if(vy>=-P.apex_speed)return [P.apex,h];
 const tf=(v0+P.apex_speed)/g; // moment the fall starts
 return [(t-tf)*1000<D[P.fall_entry]?P.fall_entry:P.fall_hold,h]}
// Ledge fall like player.gd update_fall_state: clip after start_delay, held
// while falling, landing chosen by drop height (none / light / heavy).
let F=null;
function fallSim(m,ts){
 const P=m.phases,D=m.frame_durations_ms,g=DATA.tuning.GRAVITY,H=+$("dropH").value;
 if(!F||F.m!==m||F.H!==H)F={m,H,start:ts,land:null,pause:null};
 if(F.pause!==null){if(ts-F.pause>700){F.start=ts;F.land=null;F.pause=null;if(cycle){dir=ORDER[(ORDER.indexOf(dir)+1)%8];mark()}}
  return [P.land_light[1],0,"steht"]}
 const t=(ts-F.start)/1000,tfall=Math.sqrt(2*H/g),h=Math.max(0,H-0.5*g*t*t);
 if(t<tfall){if(t<P.start_delay)return [P.enter,h,"geht über Kante (Laufclip)"];
  return [(t-P.start_delay)*1000<D[P.enter]?P.enter:P.hold,h,"fällt"]}
 if(F.land===null)F.land=ts;
 if(tfall<P.start_delay||H<P.min_height){F.pause=ts;return [P.land_light[1],0,"keine Landung (zu niedrig)"]}
 const span=H>=P.heavy_height?P.land_heavy:P.land_light;let e=ts-F.land,i=span[0];
 while(i<span[1]&&e>=D[i]){e-=D[i];i++}
 if(i===span[1]&&e>=D[i])F.pause=ts;
 return [i,0,H>=P.heavy_height?"harte Landung":"leichte Landung"]}
function paintBg(ctx,w,h){if(bg!=="checker"){ctx.fillStyle=bg;ctx.fillRect(0,0,w,h);return}
 for(let y=0;y<h;y+=16)for(let x=0;x<w;x+=16){ctx.fillStyle=((x+y)/16)%2?"#9a9a9a":"#bdbdbd";ctx.fillRect(x,y,16,16)}}
function tick(ts){
 const base=DATA.variants[`${DATA.resolutions[0]}_${face}`];
 if(!base.anims[anim]){requestAnimationFrame(tick);return}
 const any=base.anims[anim].meta;
 let fi, height=0, note="";
 if(anim==="jump"&&any.phases&&playing){[fi,height]=jumpSim(any,ts)}
 else if(anim==="fall"&&any.phases&&playing){[fi,height,note]=fallSim(any,ts)}
 else{
  const dur=(any.frame_durations_ms&&any.frame_durations_ms[frame%any.frames_per_direction])||1000/any.fps;
  if(playing&&ts-last>dur){last=ts;frame++;if(cycle&&frame%any.frames_per_direction===0){dir=ORDER[(ORDER.indexOf(dir)+1)%8];mark()}}
  fi=frame%any.frames_per_direction}
 const t=ts/1000;
 for(const col of cols){const {r,c,ctx}=col;
  const [cx,cy,cw,ch]=crop?CROP:[0,0,256,256],extra=(anim==="jump"?80:(anim==="fall"?Math.min(190,Math.round(+$("dropH").value*256/DATA.tuning.VISUAL_LOGICAL_HEIGHT)+10):0)),W=cw*zoom,H=(ch+extra)*zoom;
  if(c.width!==W||c.height!==H){c.width=W;c.height=H}
  ctx.imageSmoothingEnabled=false;paintBg(ctx,W,H);
  const oy=extra*zoom,ppm=256/DATA.tuning.VISUAL_LOGICAL_HEIGHT,lift=height*ppm*zoom;
  if(r==="ref"){const im=img(DATA.refs[dir]);if(im.complete)ctx.drawImage(im,cx,cy,cw,ch,0,oy,W,ch*zoom);continue}
  if(anim==="jump"||anim==="fall"){const gx=(128-cx)*zoom,gy=oy+(192-cy)*zoom,s=Math.max(0.35,1-height*0.6);
   ctx.fillStyle="rgba(0,0,0,.28)";ctx.beginPath();ctx.ellipse(gx,gy,22*zoom*s,6*zoom*s,0,0,7);ctx.fill()}
  const v=DATA.variants[`${r}_${face}`];if(!v||!v.anims[anim])continue;
  const m=v.anims[anim].meta,fs=m.frame_size[0],k=fs/256,row=m.directions.indexOf(dir);
  const sheet=img(v.anims[anim].sheet);if(!sheet.complete)continue;
  const sx=fi*fs+cx*k,sy=row*fs+cy*k;
  ctx.drawImage(sheet,sx,sy,cw*k,ch*k,0,oy-lift,W,ch*zoom);
  if(glowOn&&gl&&(night>0.005||element)){const g=glowFor(sheet,fi*fs,row*fs,fs,t);ctx.drawImage(g,cx*k,cy*k,cw*k,ch*k,0,oy-lift,W,ch*zoom)}
  if(!crop){ctx.fillStyle="#f44";ctx.fillRect((128-3)*zoom,192*zoom,7*zoom,zoom)}}
 const sem=any.frame_semantics?` (${any.frame_semantics[fi]})`:"";
 $("info").textContent=`${anim} · ${dir} · Frame ${fi+1}/${any.frames_per_direction}${sem}`+((anim==="jump"||anim==="fall")&&playing?` · Höhe ${height.toFixed(2)} m (Spielphysik)`:"")+(note?` · ${note}`:"");
 requestAnimationFrame(tick)}
requestAnimationFrame(tick);
</script></body></html>"""


def build_compare() -> Path:
    game = game_root()
    glsl, uniform_defaults = godot_to_webgl((game / "art/shaders/character/dr_character_white_glow.gdshader").read_text())
    tuning = parse_glow_defaults((game / "scripts/gameplay/player.gd").read_text())
    palettes = parse_palettes((game / "scripts/entities/element_matrix.gd").read_text())
    refs_out = SPRITES / "_reference"
    refs_out.mkdir(parents=True, exist_ok=True)
    refs = {}
    for d, name in REF_NAMES.items():
        shutil.copyfile(REPO / REF_DIR / f"{name}.png", refs_out / f"{name}.png")
        refs[d] = f"_reference/{name}.png"
    variants, resolutions, faces, animations = {}, set(), set(), []

    def read_anims(vdir):
        anims = {}
        for mp in sorted((vdir / "exports" / "metadata").glob("*.json")):
            if mp.stem.endswith("_qa"):
                continue
            meta = json.loads(mp.read_text())
            anims[meta["animation"]] = {"meta": meta, "sheet": f"{vdir.name}/exports/sheets/{meta['sheet']}"}
            if meta["animation"] not in animations:
                animations.append(meta["animation"])
        return anims
    active = SPRITES / "rifthollow"
    active_anims = read_anims(active) if (active / "exports" / "metadata").exists() else {}
    for vdir in sorted(SPRITES.iterdir()):
        m = VARIANT_RE.match(vdir.name)
        if not m or not (vdir / "exports" / "metadata").exists():
            continue
        res, face = int(m.group(1)), int(m.group(2))
        anims = read_anims(vdir)
        if anims:
            variants[f"{res}_{face}"] = {"anims": anims}
            resolutions.add(res)
            faces.add(face)
    order = sorted(resolutions)
    # pose-style variants (build/sprites/rifthollow_style_<name>) with in-game glide estimate
    style_file = REPO / "build" / "variants" / "styles.json"
    styles = json.loads(style_file.read_text()) if style_file.exists() else {}
    char = json.loads((TOOLS / "characters" / "rifthollow" / "character.json").read_text())
    style_labels, style_order = {}, []
    for name in styles:
        vdir = SPRITES / f"rifthollow_style_{name}"
        if not (vdir / "exports" / "metadata").exists():
            continue
        anims = read_anims(vdir)
        for face in faces or {0}:
            variants[f"stil_{name}_{face}"] = {"anims": anims}
        info = []
        for clip, speed in (("walk", 1.9), ("run", 3.9)):
            spec = char["animations"][clip]
            dur = sum(spec["frame_durations_ms"]) / 1000.0
            cycle = spec["ground_cycle_m"] * styles[name]["stride"] * 4.2 / 2.56
            rate = min(speed / (cycle / dur), 12.0 * dur / len(spec["frame_durations_ms"]))
            info.append(f"{'Walk' if clip == 'walk' else 'Run'} gleitet {max(0.0, 1 - rate * cycle / dur / speed) * 100:.0f} %")
        style_labels[f"stil_{name}"] = [f"Stil: {name}", " · ".join(info)]
        style_order.append(f"stil_{name}")
    order = style_order + order
    if active_anims:
        # the active build does not depend on the face selector: register it for every offset
        for face in faces or {0}:
            variants[f"aktiv_{face}"] = {"anims": active_anims}
        faces = faces or {0}
        order = ["aktiv"] + order
        am = next(iter(active_anims.values()))["meta"]
        active_label = f"{am['frame_size'][0]}×{am['frame_size'][1]} aktiv"
    else:
        active_label = ""
    data = {"variants": variants, "resolutions": order, "faces": sorted(faces), "active_label": active_label,
            "style_labels": style_labels,
            "animations": sorted(animations, key=lambda a: (a != "walk", a)), "refs": refs,
            "glsl": glsl, "uniform_defaults": uniform_defaults, "tuning": tuning, "palettes": palettes,
            "game_source": str(game)}
    out = SPRITES / "compare.html"
    out.write_text(PAGE.replace("__DATA__", json.dumps(data)))
    return out


if __name__ == "__main__":
    if "--creatures" in sys.argv:
        import creature_compare
        names = sys.argv[sys.argv.index("--creatures") + 1].split(",")
        group = sys.argv[sys.argv.index("--name") + 1] if "--name" in sys.argv else "_".join(names)
        print(creature_compare.build_group_compare(group, names))
    elif "--creature" in sys.argv:
        import creature_compare
        print(creature_compare.build_creature_compare(sys.argv[sys.argv.index("--creature") + 1]))
    else:
        print(build_compare())
    sys.exit(0)
