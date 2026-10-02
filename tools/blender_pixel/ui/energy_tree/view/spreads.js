// Which spread shows what: 0 the overview, then one spread per branch, the spell index,
// one spread per spell. Shared by the page (app.js) and the headless snapshots.
'use strict';

const SPELL_INDEX = 1 + D.tree.branches.length, SPREADS = SPELL_INDEX + 1 + SPELL_IDS.length;

function branchSpread(bi) { return 1 + bi; }
function spellSpread(id) { return SPELL_INDEX + 1 + SPELL_IDS.indexOf(id); }

// The presentation state a page needs beyond the rules' state.
function newView(lang) {
  return {lang, tick: 0, spread: 0, turn: null, hover: null, selected: {}, growth: {}, ringAnim: null,
          detailTab: DETAIL_TABS[0], spellTab: SPELL_TABS[0][0], stage: {}, form: null};
}

// Draws a spread; returns its surface and hit areas.
function drawSpread(spread, state, view) {
  const s = new Surface(SPREAD_W, P.h);
  const hits = spread === 0 ? drawOverview(s, state, view) : spread < SPELL_INDEX ? drawBranch(s, spread - branchSpread(0), state, view)
    : spread === SPELL_INDEX ? drawSpellIndex(s, state, view) : drawSpell(s, SPELL_IDS[spread - SPELL_INDEX - 1], state, view);
  return {surface: s, hits};
}
