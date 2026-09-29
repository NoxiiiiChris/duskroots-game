// Dämmerkodex frame export: paste into the browser console of build/codex/review.html
// served by tools/codex_capture_server.py (see README). It composites every frame the
// Codex clip uses exactly like the review player (cards through the UV maps, tabs) and
// PUTs them as <clip>_sNN_fN_tN.png to the server, which writes them to its out folder.
(async () => {
  const exportFrame = async (c, i, s, t) => {
    const img = composite(c, i, s, t);
    const cv = document.createElement("canvas");
    cv.width = img.width;
    cv.height = img.height;
    cv.getContext("2d").putImageData(img, 0, 0);
    const blob = await new Promise((r) => cv.toBlob(r, "image/png"));
    const name = `${c}_s${String(s).padStart(2, "0")}_f${i}_t${t}.png`;
    return (await fetch("/capture/" + name, { method: "PUT", body: blob })).status;
  };
  const spreads = D.pages.length / 2;
  const animated = D.pages.findIndex((p) => p.frames.length > 1) >> 1;
  const ticks = D.pages.find((p) => p.frames.length > 1)?.frames.length ?? 1;
  const jobs = [];
  for (let s = 0; s < spreads; s++) {
    for (let t = 0; t < (s === animated ? ticks : 1); t++) {
      jobs.push(["static_open", 0, s, t]);
      for (let i = 0; i < D.clips.idle.frames; i++) jobs.push(["idle", i, s, t]);
    }
    if (s < spreads - 1) for (let i = 0; i < D.clips.turn_fwd.frames; i++) jobs.push(["turn_fwd", i, s, 0]);
    if (s + D.spreadStep.flip_fwd < spreads) for (let i = 0; i < D.clips.flip_fwd.frames; i++) jobs.push(["flip_fwd", i, s, 0]);
    for (let i = 0; i < D.clips.close.frames; i++) jobs.push(["close", i, s, 0]);
  }
  for (let i = 0; i < D.clips.open.frames; i++) jobs.push(["open", i, 0, 0]);
  jobs.push(["static_closed", 0, 0, 0]);
  const failed = [];
  for (const j of jobs) if ((await exportFrame(...j)) !== 204) failed.push(j);
  console.log(`codex export: ${jobs.length - failed.length}/${jobs.length} frames`, failed);
})();
