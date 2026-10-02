// Headless page drawing for snapshot.py (node): runs the view's drawing scripts without a
// browser and writes every spread as raw RGBA. Also checks the view's colour ramp against
// the build's (D.rampCheck, from world_props.ramp).
//   node snapshot.js <review.html> <out dir> <element> <language> <detail tab> <spell tab> <script> [<script> …]
'use strict';
const fs = require('fs'), path = require('path'), vm = require('vm');
const [html, out, element, lang, detailTab, spellTab, ...scripts] = process.argv.slice(2);
const data = fs.readFileSync(html, 'utf8').match(/const D = (\{.*\});\n/)[1];
const code = scripts.map(n => fs.readFileSync(path.join(__dirname, n), 'utf8')).join('\n');
const spreads = vm.runInNewContext(`const D = ${data};\n${code}
  for (const [e, ramp] of Object.entries(D.rampCheck)) {
    if (JSON.stringify(Colour.ramp(D.elements[e])) !== JSON.stringify(ramp)) throw new Error('Colour.ramp differs from world_props.ramp for ' + e);
  }
  const state = Rules.start(D.tree.progress, ELEMENT);
  if (JSON.stringify(Rules.toProgress(state)) !== JSON.stringify(D.tree.progress)) throw new Error('Rules.toProgress does not write the progress back as it was read');
  const view = Object.assign(newView(LANG), {detailTab: DETAIL_TAB, spellTab: SPELL_TAB});
  Array.from({length: SPREADS}, (_, k) => drawSpread(k, state, view).surface);`, {ELEMENT: element, LANG: lang, DETAIL_TAB: detailTab, SPELL_TAB: spellTab});
spreads.forEach((s, k) => fs.writeFileSync(path.join(out, `spread_${k}.rgba`), Buffer.from(s.rgba)));
console.log(`${spreads.length} ${spreads[0].w} ${spreads[0].h}`);
