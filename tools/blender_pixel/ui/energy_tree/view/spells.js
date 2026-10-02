// The spells' pages: an index spread (the slots, the casting forms with their mastery, the
// spell book) and one spread per spell (left what it does, right its level, its sockets, its
// bonds and its combos on tabs). A spell the player does not know stays in rune script.
'use strict';

const INDEX = {slotPitch: 33, formPitch: 15, bookPitch: 10, pipsGap: 6, dotX: 20, rowLift: 4};   // dotX: the equipped dot from the right edge
const SPELL = {zoom: 2, gap: 5, bar: 100, barH: 4};
const SPELL_TABS = [['level', 'TAB_LEVEL', () => true], ['socket', 'TAB_SOCKET', s => s.imprint || s.socket],
                    ['bond', 'TAB_BOND', s => s.fusion || s.companion], ['combo', 'TAB_COMBO', s => s.combo || s.chain]];
const SPELL_IDS = Object.keys(D.tree.spells);

function sourceKind(spell) { return Object.keys(spell.source)[0]; }
function formOf(spell) { return D.tree.forms.find(f => f.id === spell.form); }
function spellState(state, id) { return Rules.known(state, id) ? Rules.TAKEN : Rules.DORMANT; }

function drawSpellIndex(s, state, view) {
  const st = style(state.element), hits = [], [boxL, boxR] = cardBox(0), x0 = boxL + 2;
  cardFrame(s, 0);
  let y = cardTitle(s, 0, ui('SPELLS', view), state.element);
  label(s, x0, y, ui('SLOTS', view), C.dim);
  y += P.line + 2 + TILE;
  for (let k = 0; k < D.tree.core[D.tree.core.length - 1].slots; k++) {   // equipped, free, or still locked by the core's rank
    const x = x0 + TILE + 1 + k * INDEX.slotPitch, id = state.equipped[k], free = k < Rules.slots(state);
    drawTile(s, x, y, id ? Rules.spell(id).icon : null, 'node', id ? Rules.TAKEN : free ? Rules.OPEN : Rules.DORMANT, st);
    if (id) hits.push({kind: 'spell', spell: id, x, y, r: TILE});
  }
  y += TILE + 6;
  label(s, x0, y, ui('MASTERY', view), C.dim);
  y += P.line + 2;
  const shown = D.tree.forms.find(f => f.id === view.form) || D.tree.forms[0];
  for (const form of D.tree.forms) {   // one row per casting form: mark, name, mastery, known spells
    const mine = SPELL_IDS.filter(id => Rules.spell(id).form === form.id), known = mine.filter(id => Rules.known(state, id)).length;
    s.rect(boxL, y, boxR, y + INDEX.formPitch - 2, form === shown ? C.panel : lift(C.inner, INDEX.rowLift));
    s.stamp(x0 + 1, y + 3, form.glyph, {X: known ? st.base : C.dim});
    label(s, x0 + 12, y + 1, T(form.name, view), C.text);
    const count = `${known} / ${mine.length}`, countX = boxR - 3 - Font.width(count);
    label(s, countX, y + 1, count, C.dim);
    drawPips(s, countX - INDEX.pipsGap - pipsWidth(Rules.MASTERY_MAX), y + 6, Rules.MASTERY_MAX, Rules.mastery(state, form.id), st);
    hits.push({kind: 'form', form: form.id, x0: boxL, y0: y, x1: boxR, y1: y + INDEX.formPitch - 2});
    y += INDEX.formPitch;
  }
  textBlock(s, 0, y + 2, T(shown.how, view), T(shown.mastery, view), st, {accent: st.shadow});
  return hits.concat(drawSpellBook(s, P.w, state, view, st));
}

// Every spell as a row: its form's mark, its name (runes while unknown), its level, a dot when equipped.
function drawSpellBook(s, ox, state, view, st) {
  const hits = [], [boxL, boxR] = cardBox(ox);
  cardFrame(s, ox);
  let y = cardTitle(s, ox, ui('SPELL_BOOK', view), state.element);
  for (const id of SPELL_IDS) {
    const spell = Rules.spell(id), known = Rules.known(state, id), hover = isHover(view, 'spell', 'spell', id);
    if (hover) s.rect(boxL, y, boxR, y + INDEX.bookPitch - 1, C.panel);
    s.stamp(boxL + 2, y + 2, formOf(spell).glyph, {X: known ? st.base : C.border});
    label(s, boxL + 13, y, T(spell.name, view), known ? C.text : C.dim, !known);
    if (known) { const level = ROMAN[Rules.spellLevel(state, id) - 1]; label(s, boxR - 3 - Font.width(level), y, level, st.base); }
    if (state.equipped.includes(id) || Rules.inElementMode(state, id)) s.lit(() => s.rect(boxR - INDEX.dotX, y + 4, boxR - INDEX.dotX + 2, y + 6, st.hot));
    hits.push({kind: 'spell', spell: id, x0: boxL, y0: y, x1: boxR, y1: y + INDEX.bookPitch - 1});
    y += INDEX.bookPitch;
  }
  return hits;
}

function drawSpell(s, id, state, view) {
  const spell = Rules.spell(id), st = style(state.element), known = Rules.known(state, id), form = formOf(spell);
  const hits = [], [boxL] = cardBox(0), x0 = boxL + 2, kind = sourceKind(spell);
  cardFrame(s, 0);
  let y = cardTitle(s, 0, T(spell.name, view), state.element, !known);
  const size = drawBigTile(s, x0, y + 2, SPELL.zoom, (big, cx, cy) => drawTile(big, cx, cy, spell.icon, 'keystone', spellState(state, id), st), 'keystone');
  if (spell.source.node) hits.push({kind: 'source', id: spell.source.node, x0, y0: y + 2, x1: x0 + size, y1: y + 2 + size});
  const tx = x0 + size + SPELL.gap;
  s.stamp(tx, y + 6, form.glyph, {X: known ? st.base : C.dim});
  label(s, tx + P.icon + 3, y + 4, T(form.name, view), known ? st.base : C.dim);
  label(s, tx, y + 4 + P.line, T(D.tree.roles[spell.role], view), C.dim);
  if (known) {
    label(s, tx, y + 4 + 2 * P.line, ui('LEVEL', view, {level: Rules.spellLevel(state, id), max: Rules.maxLevel()}), C.text);
    if (!Rules.inElementMode(state, id)) {
      const on = state.equipped.includes(id), text = ui(on ? 'UNEQUIP' : 'EQUIP', view);
      hits.push(drawButton(s, tx + Font.width(text) + 2 * BUTTON.pad, y + 6 + 3 * P.line, text,
                           on || Rules.canEquip(state, id), isHover(view, 'equip', 'spell', id), st, {kind: 'equip', spell: id}));
    }
  }
  y += size + 6;
  if (!known) textBlock(s, 0, y, ui('HINT', view), ui(`UNKNOWN_${kind}`, view), st);
  else {
    y = textBlock(s, 0, y, ui(`SOURCE_${kind}`, view), T(spell.text, view), st, {accent: st.base});
    if (Rules.inElementMode(state, id)) textBlock(s, 0, y, ui('SLOTS', view), ui('IN_ELEMENT_MODE', view), st);
  }
  return hits.concat(drawSpellTabs(s, P.w, spell, known, state, view, st));
}

function drawSpellTabs(s, ox, spell, known, state, view, st) {
  const form = formOf(spell), [boxL, boxR] = cardBox(ox), x0 = boxL + 2, id = spell.id;
  cardFrame(s, ox);
  let y = cardTitle(s, ox, T(form.name, view), state.element);
  if (!known) { textBlock(s, ox, y, T(form.name, view), T(form.how, view), st); return []; }   // only what the form is
  const tabs = SPELL_TABS.filter(([, , has]) => has(spell)).map(([tab, key]) => ({id: tab, text: ui(key, view)}));
  const active = tabs.some(t => t.id === view.spellTab) ? view.spellTab : tabs[0].id;
  const hits = drawTabs(s, boxL, y, tabs, active, 'spell');
  y += TAB.h + 3;
  const block = (key, text, opts) => { if (text) y = textBlock(s, ox, y, ui(key, view), T(text, view), st, opts); };
  if (active === 'socket') {
    const sealed = D.celestial.includes(state.element);
    y = textBlock(s, ox, y, ui('IMPRINT', view, {element: T(D.elementNames[state.element], view)}),
                  sealed || !spell.imprint ? ui('IMPRINT_SEALED', view) : T(spell.imprint[state.element], view), st,
                  {icon: state.element, accent: st.base, headColour: st.base});
    block('SOCKET', spell.socket);
  } else if (active === 'bond') { block('FUSION', spell.fusion, {accent: st.shadow}); block('COMPANION', spell.companion); }
  else if (active === 'combo') { block('COMBO', spell.combo, {accent: st.shadow}); block('CHAIN', spell.chain); }
  else {
    const level = Rules.spellLevel(state, id), needed = Rules.usesNeeded(state, id), uses = Rules.spellUses(state, id);
    label(s, x0, y, ui('LEVEL', view, {level, max: Rules.maxLevel()}), C.text);
    drawPips(s, boxR - 3 - pipsWidth(Rules.maxLevel()), y + 5, Rules.maxLevel(), level, st);
    y += P.line + 2;
    if (needed === null) y = textBlock(s, ox, y, ui('NEXT_LEVEL', view), ui('MAX_LEVEL', view), st);
    else {   // use fills the bar, the step up needs an ingredient
      label(s, x0, y, ui('USES', view, {uses, needed}), C.dim);
      y += P.line + 1;
      s.rect(x0, y, x0 + SPELL.bar, y + SPELL.barH, C.outline);
      if (uses) s.lit(() => s.rect(x0 + 1, y + 1, x0 + Math.max(1, Math.round((SPELL.bar - 1) * uses / needed)), y + SPELL.barH - 1, st.base));
      y += SPELL.barH + 4;
      if (spell.levels) block('NEXT_LEVEL', spell.levels[Math.min(level - 1, spell.levels.length - 1)], {accent: st.shadow});
      block('COST', D.tree.spellLevels[level - 1].cost);
    }
    const rowY = buttonRowY();
    const up = drawButton(s, boxR - 1, rowY, ui('LEVEL_UP', view), Rules.canLevel(state, id), isHover(view, 'level', 'spell', id), st, {kind: 'level', spell: id});
    hits.push(up, drawButton(s, up.x0 - 3, rowY, ui('CAST', view), needed !== null && uses < needed, isHover(view, 'cast', 'spell', id), st, {kind: 'cast', spell: id}));
  }
  return hits;
}
