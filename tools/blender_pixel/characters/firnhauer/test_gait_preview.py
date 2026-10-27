"""Checks of the review renders' stamps (gait_preview.py) against the pose-style sheet's variant renders
(style_sheet.py), which pass through the same folders (no Blender, no render).

    python3 -m unittest discover -s tools/blender_pixel/characters/firnhauer -p "test_gait_preview.py"
"""
from __future__ import annotations

import json
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gait_preview  # noqa: E402
import style_sheet  # noqa: E402

CREATURE = "firnhauer"
STAMP = "123:456"
POSES = 3


class StampTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        root = Path(self.tmp.name)
        self.pixel = root / "pixel"
        self.out = mock.patch.object(gait_preview, "OUT", root / "review")
        self.out.start()

    def tearDown(self) -> None:
        self.out.stop()
        self.tmp.cleanup()

    def frames(self, clip: str, poses: int = POSES) -> None:
        for d in gait_preview.DIR_NAMES:
            folder = self.pixel / clip / d
            folder.mkdir(parents=True, exist_ok=True)
            for pose in range(poses):
                (folder / f"{pose:03d}.png").write_bytes(b"")

    def test_fresh_needs_the_stamp_and_every_frame(self):
        self.frames("walk")
        self.assertTrue(gait_preview.fresh({"walk": STAMP}, "walk", STAMP, self.pixel, POSES))
        self.assertFalse(gait_preview.fresh({"walk": "other"}, "walk", STAMP, self.pixel, POSES))
        self.assertFalse(gait_preview.fresh({}, "walk", STAMP, self.pixel, POSES))
        self.assertFalse(gait_preview.fresh({"walk": STAMP}, "walk", STAMP, self.pixel, POSES + 1))

    def test_frames_removed_by_another_tool_are_not_fresh(self):
        self.frames("walk")
        for f in (self.pixel / "walk" / "N").glob("*.png"):
            f.unlink()
        self.assertFalse(gait_preview.fresh({"walk": STAMP}, "walk", STAMP, self.pixel, POSES))

    def test_forget_drops_only_the_named_clips(self):
        gait_preview.save_stamps(CREATURE, {"walk": STAMP, "amble": STAMP})
        gait_preview.forget(CREATURE, ["walk", "style_idle"])
        self.assertEqual(gait_preview.load_stamps(CREATURE), {"amble": STAMP})

    def test_the_style_sheet_forgets_before_it_renders(self):
        """gait_preview render, then style_sheet render (even one that stops at once): the review's stamps
        of those clips are gone, so the next gait_preview render renders them again."""
        self.frames("walk")
        gait_preview.save_stamps(CREATURE, {"walk": STAMP, "amble": STAMP})
        with mock.patch.object(style_sheet.build, "load", side_effect=RuntimeError("stopped")):
            with self.assertRaises(RuntimeError):
                style_sheet.render(CREATURE, "stark", ["walk"])
        stamps = gait_preview.load_stamps(CREATURE)
        self.assertNotIn("walk", stamps)
        self.assertFalse(gait_preview.fresh(stamps, "walk", STAMP, self.pixel, POSES))
        self.assertEqual(stamps, {"amble": STAMP})


# The page's own script in Node with a stub DOM and pictures whose loading the test settles by hand.
NODE_HARNESS = r"""
const vm = require('vm');
const script = process.argv[1];
const pending = [];
class Img { constructor(){ this.complete=false; this.naturalWidth=0; this.l={}; }
  set src(v){ this._src=v; pending.push(this); } get src(){ return this._src; }
  addEventListener(t,f){ (this.l[t]=this.l[t]||[]).push(f); }
  settle(ok){ this.complete=true; this.naturalWidth=ok?10:0; (this.l[ok?'load':'error']||[]).forEach(f=>f()); } }
const el = () => ({ value:'', checked:true, textContent:'', style:{}, children:[], add(){}, appendChild(c){ this.children.push(c); },
  replaceChildren(){ this.children=[]; }, getContext(){ return { clearRect(){}, drawImage(){}, beginPath(){}, ellipse(){}, fill(){} }; } });
const ids = {}; ['section','dir','zoom','prints','play','main','status'].forEach(k => ids[k] = el());
ids.zoom.value = '1';
const ctx = { document:{ getElementById:k=>ids[k], createElement:()=>el() }, Image:Img, Option:function(t,v){ this.text=t; this.value=v; },
  performance:{ now:()=>0 }, requestAnimationFrame(){}, Promise, Math, String, Map, JSON };
vm.createContext(ctx);
vm.runInContext(script + '\nglobalThis.probe={isReady:()=>ready,build};', ctx);
const flush = () => new Promise(r => setImmediate(r));
(async () => {
  const out = {};
  // overlapping loads: section 0 still loading when section 1 is chosen; section 0's pictures arrive first
  const first = pending.splice(0);
  ids.section.value = '1'; ctx.probe.build();
  const second = pending.splice(0);
  first.forEach(i => i.settle(true)); await flush(); await flush();
  out.ready_after_old_load = ctx.probe.isReady();
  second.forEach(i => i.settle(true)); await flush(); await flush();
  out.ready_after_new_load = ctx.probe.isReady();
  // a picture that fails keeps the section stopped and is named
  ids.section.value = '2'; ctx.probe.build();
  const third = pending.splice(0);
  if (third.length === 0) throw new Error('section 2 loaded nothing new');
  third.forEach((i, k) => i.settle(k !== 0)); await flush(); await flush();
  out.ready_after_failure = ctx.probe.isReady();
  out.status_after_failure = ids.status.textContent;
  // the failed picture is cached: building again names it at once instead of waiting for an event
  ctx.probe.build(); await flush(); await flush();
  out.ready_after_cached_failure = ctx.probe.isReady();
  out.status_after_cached_failure = ids.status.textContent;
  console.log(JSON.stringify(out));
})();
"""


def _page_script() -> str:
    data = {"title": "t", "frame": [8, 8], "pixel_size": 0.01, "elevation": 25.0,
            "directions": gait_review_dirs(), "angles": [0] * 8, "anchor": [4, 6], "planted": 0.001,
            "travel": {}, "feet": {}, "crops": {},
            "sections": [{"title": f"s{k}", "rows": [{"label": "r", "frames": [[f"c{k}", 0, 0, 100], [f"c{k}", 1, 0, 100]]}]}
                         for k in range(3)]}
    page = gait_preview.PAGE.replace("__DATA__", json.dumps(data))
    return page.split("<script>", 1)[1].split("</script>", 1)[0]


def gait_review_dirs() -> list[str]:
    return list(gait_preview.gait_review.DIRECTIONS)


@unittest.skipUnless(shutil.which("node"), "node is needed to run the page's script")
class PreloadTests(unittest.TestCase):
    def test_only_the_newest_section_starts_and_a_missing_frame_stops_it(self):
        proc = subprocess.run(["node", "-e", NODE_HARNESS, _page_script()], capture_output=True, text=True, timeout=60)
        self.assertEqual(proc.returncode, 0, proc.stderr)
        out = json.loads(proc.stdout.strip().splitlines()[-1])
        self.assertFalse(out["ready_after_old_load"])
        self.assertTrue(out["ready_after_new_load"])
        self.assertFalse(out["ready_after_failure"])
        self.assertIn("fehlende Frames", out["status_after_failure"])
        self.assertFalse(out["ready_after_cached_failure"])
        self.assertIn("fehlende Frames", out["status_after_cached_failure"])


class KeyedRowTests(unittest.TestCase):
    CHAR = {"animations": {"graze_in": {"frame_durations_ms": [200, 200]}, "graze": {"frame_durations_ms": [300]},
                           "twitch": {"frame_durations_ms": [100]}}}

    def test_a_chain_plays_its_clips_in_order_with_repeats(self):
        row, = gait_preview.keyed_rows(self.CHAR, ["graze_in+graze*2"])
        self.assertEqual(row["frames"], [["graze_in", 0, 0, 200], ["graze_in", 1, 0, 200],
                                         ["graze", 0, 0, 300], ["graze", 0, 0, 300]])
        self.assertIn("1000 ms", row["label"])

    def test_one_row_per_argument_and_an_unknown_clip_stops(self):
        self.assertEqual(len(gait_preview.keyed_rows(self.CHAR, ["twitch", "graze"])), 2)
        with self.assertRaises(SystemExit):
            gait_preview.keyed_rows(self.CHAR, ["graze_in+grazing"])


if __name__ == "__main__":
    unittest.main()
