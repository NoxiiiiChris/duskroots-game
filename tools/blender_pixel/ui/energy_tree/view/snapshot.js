// Headless page drawing for snapshot.py (node): runs the view's drawing scripts without a
// browser and writes every spread as raw RGBA.
//   node snapshot.js <review.html> <out dir> <element> <language> <script> [<script> …]
// Also checks the view's colour ramp against the build's (D.rampCheck, from world_props.ramp).
'use strict';
const fs = require('fs'), path = require('path'), vm = require('vm');
const [html, out, element, lang, ...scripts] = process.argv.slice(2);
const data = fs.readFileSync(html, 'utf8').match(/const D = (\{.*\});\n/)[1];
const code = scripts.map(n => fs.readFileSync(path.join(__dirname, n), 'utf8')).join('\n');
const spreads = vm.runInNewContext(`const D = ${data};\n${code}
  for (const [e, ramp] of Object.entries(D.rampCheck)) {
    if (JSON.stringify(Colour.ramp(D.elements[e])) !== JSON.stringify(ramp)) throw new Error('Colour.ramp differs from world_props.ramp for ' + e);
  }
  const state = Rules.start(D.tree.progress, ELEMENT);
  const view = {lang: LANG, tick: 0, hover: null, selected: {}, growth: {}, ringAnim: null};
  Array.from({length: 1 + D.tree.branches.length}, (_, k) => {
    const s = new Surface(SPREAD_W, P.h);
    if (k === 0) drawOverview(s, state, view); else drawBranch(s, k - 1, state, view);
    return s;
  });`, {ELEMENT: element, LANG: lang});
spreads.forEach((s, k) => fs.writeFileSync(path.join(out, `spread_${k}.rgba`), Buffer.from(s.rgba)));
console.log(`${spreads.length} ${spreads[0].w} ${spreads[0].h}`);
