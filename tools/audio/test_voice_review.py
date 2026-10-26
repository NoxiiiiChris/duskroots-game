#!/usr/bin/env python3
"""Checks of the listening page's playback (voice_review.py) in Node with stubbed Web Audio, no browser.

    python3 -m unittest discover -s tools/audio -p "test_voice_review.py"

A line read by a voice with a soft bed (the narrator) whose bed is still loading when another line starts must
not start its bed or syllables afterwards, and neither must a single syllable still loading; the newer line
plays alone.
"""
from __future__ import annotations

import json
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import voice_review as vr  # noqa: E402

HARNESS = r"""
const started=[]; let releaseBed=null, releaseSlow=null;
globalThis.window={VOICE_TEST:true};
class Ctx{constructor(){this.currentTime=0;this.destination={}}
 async resume(){} async decodeAudioData(b){return b}
 createBufferSource(){const s={buffer:null,playbackRate:{value:1},connect:()=>gain(),start:(at,off)=>started.push({buf:s.buffer,off}),stop(){}};return s}
 createGain(){return gain()}}
function gain(){const g={gain:{setValueAtTime(){},setTargetAtTime(){},linearRampToValueAtTime(){}},connect:()=>g};return g}
window.AudioContext=Ctx;
globalThis.document={getElementById:()=>({value:"16",textContent:""}),addEventListener(){},querySelectorAll:()=>[]};
// syllables load at once, the bed (a data URI marked "bed") waits for releaseBed()
// the syllables of the voice "slow" wait for releaseSlow()
globalThis.fetch=u=>Promise.resolve({arrayBuffer:()=>u.includes("bed")?new Promise(r=>{releaseBed=()=>r("BED")})
 :u.includes("slow")?new Promise(r=>{const was=releaseSlow;releaseSlow=()=>{if(was)was();r("SYL:"+u)}}):Promise.resolve("SYL:"+u)});
__SCRIPT__
(async()=>{
 const box={textContent:""};
 const stale=speak("narrator","Hallo Welt",box);
 await new Promise(r=>setTimeout(r,5));
 await speak("cute","Hi",box);
 releaseBed(); await stale; await new Promise(r=>setTimeout(r,5));
 const late=syllable("slow",0);
 await new Promise(r=>setTimeout(r,5));
 await speak("cute","Ho",box);
 releaseSlow(); await late; await new Promise(r=>setTimeout(r,5));
 const bed=started.filter(s=>s.buf==="BED").length, narrator=started.filter(s=>String(s.buf).includes("narr")).length;
 const slow=started.filter(s=>String(s.buf).includes("slow")).length;
 console.log(JSON.stringify({bed,narrator,slow,total:started.length}));
 process.exit(0);
})();
"""


@unittest.skipUnless(shutil.which("node"), "needs node")
class StalePlayback(unittest.TestCase):
    def test_a_line_still_loading_starts_nothing_after_a_newer_one(self):
        voices = {"narrator": {"label": "n", "sheet": "", "syllables": ["data:narr0", "data:narr1"], "bed": "data:bed"},
                  "cute": {"label": "c", "sheet": "", "syllables": ["data:cute0", "data:cute1"]},
                  "slow": {"label": "s", "sheet": "", "syllables": ["data:slow0"]}}
        page = vr.PAGE.replace("__VOICES__", json.dumps(voices)).replace("__BED_GAIN__", "0.2") \
            .replace("__LINES__", json.dumps({"de": [], "en": []})).replace("__CALLS__", json.dumps(vr.CALLS))
        script = page[page.index("<script>") + len("<script>"):page.index("</script>")]
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "run.js"
            path.write_text(HARNESS.replace("__SCRIPT__", script))
            out = subprocess.run(["node", str(path)], capture_output=True, text=True, timeout=30)
        self.assertEqual(out.returncode, 0, out.stderr)
        result = json.loads(out.stdout.strip().splitlines()[-1])
        self.assertEqual(result["bed"], 0, "the stale narrator line started its bed")
        self.assertEqual(result["narrator"], 0, "the stale narrator line started syllables")
        self.assertEqual(result["slow"], 0, "the stale syllable button started its syllable")
        self.assertGreater(result["total"], 0, "the newer line played")


if __name__ == "__main__":
    unittest.main()
