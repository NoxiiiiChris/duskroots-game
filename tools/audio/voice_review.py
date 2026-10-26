#!/usr/bin/env python3
"""Listening page of the voice palette pilot: build/voices/index.html (Documentation/plan/voice-palette.md).

    python3 tools/audio/voice_review.py [<style> ...]

Per style (sliced by voice_slice.py): its whole sheet, every syllable to click, and sample lines of the game in
German and English read the way the game will read them: letter by letter, one syllable per letter at a pace,
with the speaker's pitch, a small jitter per syllable from a seed of the line, and the sentence melody (a
question rises at its end, an exclamation is a little louder and higher), while the text types into a bubble
that grows with it. Pace and pitch are sliders, so the defaults can be picked by ear. The emote calls (one to
three syllables with their mood's contour) play beside. The syllables are embedded, so the page plays from a
file without a server.
"""
from __future__ import annotations

import base64
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
VOICES = ROOT / "build" / "voices"
SHEETS = ROOT / "audio_review" / "voice_v1"
LOCALE = ROOT / "game" / "data" / "localization" / "ui.json"
STYLES = {"cute": "Hell (Grundstimme)", "soft": "Weich (Grundstimme)", "low": "Tief (Grundstimme)",
          "raspy": "Rau (Grundstimme)", "narrator": "Erzähler (warm-mystisch, mit Summen)",
          "warm": "Pilot: warm", "mystic": "Pilot: mystisch"}
# a voice's soft bed under its speech: the narrator speaks over the mystic pilot's hum
BEDS = {"narrator": "mystic"}
BED_GAIN = 0.22
SAMPLE_KEYS = ["TOOL_PICK_NONE", "TOOL_NO_MATERIAL", "TOOL_DIG_NOTHING", "TOOL_UNDO_CHANGED", "TOOL_GRID_ON"]
# emote calls: syllable count and contour (pitch factors per syllable)
CALLS = {
    "alert": [1.18], "question": [1.0, 1.25], "heart": [1.1, 1.22, 1.05], "thumb_up": [1.05, 1.2],
    "thumb_down": [1.0, 0.82], "greet": [1.0, 1.15, 1.25], "note": [1.15, 1.0, 1.2], "sleep": [0.9, 0.78],
}


def data_uri(path: Path, mime: str) -> str:
    return f"data:{mime};base64," + base64.b64encode(path.read_bytes()).decode()


def main() -> None:
    styles = [s for s in (sys.argv[1:] or STYLES) if (VOICES / s / "slices.json").exists()]
    locale = json.loads(LOCALE.read_text())
    lines = {lang: [locale[k][lang] for k in SAMPLE_KEYS] for lang in ("de", "en")}
    voices = {}
    for style in styles:
        record = json.loads((VOICES / style / "slices.json").read_text())
        sheet = SHEETS / f"sfx_vox_sheet_{style}" / record["sheet"]
        voices[style] = {
            "label": STYLES.get(style, style),
            "sheet": data_uri(sheet, "audio/mpeg"),
            "syllables": [data_uri(VOICES / style / p["file"], "audio/wav") for p in record["syllables"]],
        }
        bed = SHEETS / f"sfx_vox_sheet_{BEDS[style]}" / f"sfx_vox_sheet_{BEDS[style]}_01.mp3" if style in BEDS else None
        if bed is not None and bed.exists():
            voices[style]["bed"] = data_uri(bed, "audio/mpeg")
    page = PAGE.replace("__VOICES__", json.dumps(voices)).replace("__BED_GAIN__", str(BED_GAIN)).replace("__LINES__", json.dumps(lines, ensure_ascii=False)) \
        .replace("__CALLS__", json.dumps(CALLS))
    out = VOICES / "index.html"
    out.write_text(page)
    print(f"voice review: {out} ({', '.join(styles)})")


PAGE = r"""<!doctype html>
<html lang="de"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Stimmen-Pilot</title>
<style>
:root{--bg:#0e1523;--panel:#151e30;--ink:#f3ead2;--dim:#a09a86;--teal:#08979e;--line:#2a3550}
body{margin:0;background:var(--bg);color:var(--ink);font:15px/1.45 system-ui,sans-serif;padding:16px}
h1{font-size:20px;margin:0 0 4px}p.note{color:var(--dim);margin:0 0 16px}
.ctl{display:flex;flex-wrap:wrap;gap:16px;align-items:center;background:var(--panel);border:1px solid var(--line);
 border-radius:8px;padding:12px;margin-bottom:16px}
.ctl label{display:flex;gap:8px;align-items:center}
section{background:var(--panel);border:1px solid var(--line);border-radius:8px;padding:12px;margin-bottom:16px}
h2{font-size:17px;margin:0 0 8px}
button{background:#1d2a42;color:var(--ink);border:1px solid var(--line);border-radius:6px;padding:6px 10px;margin:3px;cursor:pointer}
button:hover{border-color:var(--teal)}
.syl button{min-width:44px}
.bubble{display:inline-block;min-height:22px;background:#0b111c;border:2px solid var(--ink);box-shadow:inset 0 2px 0 var(--teal);
 border-radius:8px;padding:6px 10px;margin:8px 0;max-width:360px;white-space:pre-wrap;font-family:"Pixelify Sans",monospace;
 transition:none}
.row{display:flex;flex-wrap:wrap;align-items:center;gap:6px}
.lang{color:var(--dim);font-size:13px;margin-top:8px}
</style></head><body>
<h1>Stimmen-Pilot: Tonpalette</h1>
<p class="note">Je Stil: das ganze Silbenblatt, jede geschnittene Silbe, Beispielzeilen aus dem Spiel (Deutsch und Englisch) Buchstabe für Buchstabe gesprochen, die Blase wächst mit dem Text, und die Emote-Rufe. Tempo und Tonhöhe sind einstellbar.</p>
<div class="ctl">
 <label>Tempo <input id="pace" type="range" min="8" max="26" value="16"><span id="paceOut"></span> Buchstaben/s</label>
 <label>Tonhöhe <input id="pitch" type="range" min="70" max="190" value="120"><span id="pitchOut"></span></label>
 <label>Lautstärke <input id="vol" type="range" min="0" max="100" value="80"></label>
</div>
<div id="voices"></div>
<script>
const VOICES=__VOICES__, LINES=__LINES__, CALLS=__CALLS__, BED_GAIN=__BED_GAIN__;
const beds={};
async function bed(style){if(!VOICES[style].bed)return null;if(!beds[style])beds[style]=await ctx.decodeAudioData(await (await fetch(VOICES[style].bed)).arrayBuffer());return beds[style]}
function underlay(buf,at,len,vol){const s=ctx.createBufferSource();s.buffer=buf;const g=ctx.createGain();g.gain.setValueAtTime(0,at);
 g.gain.linearRampToValueAtTime(BED_GAIN*vol,at+0.3);g.gain.setValueAtTime(BED_GAIN*vol,at+len);g.gain.linearRampToValueAtTime(0,at+len+0.6);
 s.connect(g).connect(ctx.destination);s.start(at,0.3);s.stop(at+len+0.7);playing.sources.push(s)}
const ctx=new (window.AudioContext||window.webkitAudioContext)();
const buffers={};
async function load(style){
 if(buffers[style]) return buffers[style];
 buffers[style]=await Promise.all(VOICES[style].syllables.map(async u=>ctx.decodeAudioData(await (await fetch(u)).arrayBuffer())));
 return buffers[style];
}
const $=id=>document.getElementById(id);
for(const [k,u] of [["pace","paceOut"],["pitch","pitchOut"]]){const f=()=>$(u).textContent=k=="pitch"?($(k).value/100).toFixed(2):$(k).value;$(k).oninput=f;f();}
function rng(seed){let s=seed>>>0;return()=>((s=Math.imul(s^s>>>15,1|s)+0x6D2B79F5|0,(s>>>0)/4294967296))}
function hash(t){let h=2166136261;for(const c of t){h^=c.charCodeAt(0);h=Math.imul(h,16777619)}return h>>>0}
function slot(ch,n){const base="äöüß".includes(ch)?{"ä":"a","ö":"o","ü":"u","ß":"s"}[ch]:ch;const i=base.charCodeAt(0)-97;return i>=0&&i<26?(i*7+3)%n:-1}
// One playback at a time: a new one stops the sources and text timers of the one before, and a playback
// still loading when a newer one starts never starts its sources (its mark is no longer the newest).
let playing={sources:[],timers:[]}, newest=0;
function stopAll(except){playing.sources.forEach(s=>{try{s.stop()}catch(e){}});playing.timers.forEach(clearTimeout);playing={sources:[],timers:[]};
 document.querySelectorAll("audio").forEach(a=>{if(a!==except)a.pause()})}
// A sheet's own player stops everything else when it starts.
document.addEventListener("play",e=>{if(e.target.tagName==="AUDIO"){newest++;stopAll(e.target)}},true);
function play(buf,at,rate,gain,len){const s=ctx.createBufferSource();s.buffer=buf;s.playbackRate.value=rate;const g=ctx.createGain();
 g.gain.setValueAtTime(gain,at);g.gain.setTargetAtTime(0,at+len*0.8,0.02);s.connect(g).connect(ctx.destination);s.start(at);s.stop(at+len*1.6);
 playing.sources.push(s)}
async function speak(style,text,box){
 const mark=++newest, bufs=await load(style), b=await bed(style); await ctx.resume();
 if(mark!==newest||!bufs.length) return; stopAll();
 const step=1/$("pace").value, base=$("pitch").value/100, vol=$("vol").value/100, r=rng(hash(style+text));
 const letters=[...text], lower=text.toLowerCase(), end=lower.trimEnd(), q=end.endsWith("?"), ex=end.endsWith("!");
 const voiced=[...lower].filter(c=>slot(c,bufs.length)>=0).length; let n=0, t=ctx.currentTime+0.05;
 box.textContent=""; const t0=performance.now();
 letters.forEach((c,i)=>{
  const k=slot(c.toLowerCase(),bufs.length), at=t;
  playing.timers.push(setTimeout(()=>{box.textContent=text.slice(0,i+1)},(at-ctx.currentTime)*1000));
  if(k>=0){n++;let rate=base*(1+(r()-0.5)*0.08);if(q&&n>voiced-3)rate*=1+0.08*(n-(voiced-3));if(ex)rate*=1.05;
   play(bufs[k],at,rate,vol*(ex?1:0.85),step);t+=step}
  else t+=c===" "?step*0.8:(",.;:!?…–-".includes(c)?step*2:0);
 });
 if(b) underlay(b,ctx.currentTime+0.05,t-ctx.currentTime,vol);
}
async function syllable(style,i){const mark=++newest,bufs=await load(style);await ctx.resume();if(mark!==newest)return;stopAll();
 play(bufs[i],ctx.currentTime+0.02,$("pitch").value/100,$("vol").value/100,0.5)}
async function call(style,id){const mark=++newest,bufs=await load(style);await ctx.resume();if(mark!==newest)return;stopAll();const base=$("pitch").value/100,vol=$("vol").value/100;
 let t=ctx.currentTime+0.05;const step=1/$("pace").value*1.4,r=rng(hash(style+id));
 CALLS[id].forEach(f=>{play(bufs[Math.floor(r()*bufs.length)],t,base*f,vol,step*1.2);t+=step})}
// test_voice_review.py runs this script in Node with stubs and no page to build.
const host=window.VOICE_TEST?null:$("voices");
for(const style of host?Object.keys(VOICES):[]){
 const v=VOICES[style], sec=document.createElement("section");
 sec.innerHTML=`<h2>${v.label} <small style="color:var(--dim)">(${v.syllables.length} Silben)</small></h2>
  <div class="row">Ganzes Blatt: <audio controls src="${v.sheet}"></audio></div>
  <div class="syl">${v.syllables.map((_,i)=>`<button data-i="${i}">${i}</button>`).join("")}</div>`;
 sec.querySelectorAll(".syl button").forEach(b=>b.onclick=()=>syllable(style,+b.dataset.i));
 for(const lang of ["de","en"]){
  const head=document.createElement("div");head.className="lang";head.textContent=lang=="de"?"Deutsch":"English";sec.appendChild(head);
  for(const line of LINES[lang]){const row=document.createElement("div");row.className="row";
   const b=document.createElement("button");b.textContent="▶";const box=document.createElement("div");box.className="bubble";box.textContent=line;
   b.onclick=()=>speak(style,line,box);row.append(b,box);sec.appendChild(row)}
 }
 const calls=document.createElement("div");calls.className="row";calls.innerHTML="Emote-Rufe: ";
 for(const id of Object.keys(CALLS)){const b=document.createElement("button");b.textContent=id;b.onclick=()=>call(style,id);calls.appendChild(b)}
 sec.appendChild(calls);host.appendChild(sec);
}
</script></body></html>
"""

if __name__ == "__main__":
    main()
