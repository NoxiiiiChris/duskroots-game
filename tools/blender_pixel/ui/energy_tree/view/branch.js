// A branch spread, two codex cards: left the branch's sector unrolled (tiers growing up from
// the core, its two seams at the sides, the next ring still sealed), right the selected node
// on two tabs: its named stages (the one in reach readable, later ones in runes, the button
// that spends a point) and its knowledge (the element's imprint, the node's knowledge line).
'use strict';

const TIERS = {baseY: 198, pitch: 40, xPerDeg: 2, seamX: 57, seamDrop: 3, coreRing: 10, stub: 4};
const DETAIL = {zoom: 2, gap: 5, strip: 11, marker: 2};
const GUIDE_INSET = 12;      // ring guides start right of the ring numerals
const DETAIL_TABS = ['stages', 'lore'];

// Where a node sits on its branch page (a seam on the side of its other branch).
function tierXY(node, bi) {
  const cx = P.w >> 1, y = TIERS.baseY - Math.round(node.ring * TIERS.pitch);
  if (node.kind === 'seam') return [cx + (node.branches[0] === bi ? TIERS.seamX : -TIERS.seamX), y + TIERS.seamDrop];
  return [cx + Math.round(node.local * TIERS.xPerDeg), y];
}

function branchNodes(bi) { return Object.values(D.tree.nodes).filter(n => Rules.branchesOf(n).includes(bi)); }

// The node a branch page shows on its right page: the picked one, else the branch's first.
function selectedNode(bi, view) { return D.tree.nodes[view.selected[bi]] || branchNodes(bi)[0]; }

function drawBranch(s, bi, state, view) {
  const st = style(state.element), nodes = branchNodes(bi), selected = selectedNode(bi, view);
  return drawTiers(s, bi, nodes, selected, state, view, st).concat(drawDetail(s, P.w, bi, selected, state, view, st));
}

function drawTiers(s, bi, nodes, selected, state, view, st) {
  const branch = D.tree.branches[bi], hits = [], cx = P.w >> 1, [left, right] = cardBox(0);
  cardFrame(s, 0);
  cardTitle(s, 0, T(branch.name, view), state.element);
  for (let ring = 1; ring <= D.tree.rings + 1; ring++) {   // a ring its deed has not opened yet is marked in bronze
    const y = TIERS.baseY - ring * TIERS.pitch, open = ring <= Rules.openRing(state, branch.id);
    if (ring <= D.tree.rings) s.dotted([left + GUIDE_INSET, y], [right - 2, y], lift(C.inner, GUIDE_LIFT), DOT_STEP);
    Font.draw(s, left + 1, y - 3, ROMAN[ring - 1], open ? C.dim : C.bronzeDark);
  }
  const sealed = TIERS.baseY - (D.tree.rings + 1) * TIERS.pitch;
  for (const node of nodes) if (node.ring === D.tree.rings) {   // the next ring, still sealed: room for later content
    const [x, y] = tierXY(node, bi);
    s.dotted([x, y], [x, sealed], C.lead, DOT_STEP);
    s.rect(x - TIERS.stub, sealed - TIERS.stub, x + TIERS.stub, sealed + TIERS.stub, C.lead);
    s.rect(x - TIERS.stub + 1, sealed - TIERS.stub + 1, x + TIERS.stub - 1, sealed + TIERS.stub - 1, C.outline);
    Font.draw(s, x - 2, sealed - 3, '?', C.lead);
  }
  const core = [cx, TIERS.baseY], inBranch = new Set(nodes.map(n => n.id));
  const edges = nodes.flatMap(node => node.from.filter(p => p === Rules.CORE || inBranch.has(p)).map(parent => [node, parent]));
  drawEdges(s, edges, (_, parent) => parent === Rules.CORE ? core : tierXY(D.tree.nodes[parent], bi), node => tierXY(node, bi), state, st, view, true);
  drawRingAndCore(s, cx, TIERS.baseY, TIERS.coreRing, -bi * 360 / D.tree.branches.length, ringTurn(state, view), Rules.core(state).lenses, st);
  hits.push({kind: 'overview', x: cx, y: TIERS.baseY, r: TIERS.coreRing + 2});
  for (const node of nodes) {
    const [x, y] = tierXY(node, bi), half = tileHalf(node.kind), count = node.stages.length;
    drawNodeTile(s, x, y, node, state, st, view);
    if (Rules.revealed(state, node.id)) drawPips(s, x - (pipsWidth(count) >> 1), y + half + 3, count, Rules.rank(state, node.id), st);
    if (node === selected) brackets(s, x, y, half, C.text);
    else if (isHover(view, 'node', 'id', node.id)) brackets(s, x, y, half, C.dim);
    hits.push({kind: 'node', id: node.id, x, y, r: half});
  }
  return hits;
}

function drawDetail(s, ox, bi, node, state, view, st) {
  const ns = Rules.nodeState(state, node.id), revealed = ns !== Rules.DORMANT, [boxL, boxR] = cardBox(ox);
  cardFrame(s, ox);
  let y = cardTitle(s, ox, T(node.name, view), state.element, !revealed);
  const tabs = DETAIL_TABS.map(id => ({id, text: ui(id === 'stages' ? 'TAB_STAGES' : 'TAB_LORE', view)}));
  const hits = drawTabs(s, boxL, y, tabs, view.detailTab, 'detail');
  y += TAB.h + 3;
  return hits.concat(view.detailTab === 'lore' ? drawNodeLore(s, ox, y, node, state, view, st)
                                               : drawNodeStages(s, ox, y, bi, node, ns, state, view, st));
}

// The stages tab: the big icon, kind and place, every stage as a row, the text of one stage
// (or the hint while the node is in runes, or the deed its ring still waits for), the button.
function drawNodeStages(s, ox, y, bi, node, ns, state, view, st) {
  const hits = [], [boxL, boxR] = cardBox(ox), x0 = boxL + 2, revealed = ns !== Rules.DORMANT;
  const rank = Rules.rank(state, node.id), count = node.stages.length;
  const size = drawBigTile(s, x0, y, DETAIL.zoom, (big, cx, cy) => drawNodeTile(big, cx, cy, node, state, st, view), node.kind);
  const tx = x0 + size + DETAIL.gap;
  label(s, tx, y + 2, ui(`KIND_${node.kind}`, view), revealed ? st.base : C.dim);
  if (node.kind === 'seam') node.branches.forEach((b, k) => {   // the two branches it joins; the other one is a way there
    const name = T(D.tree.branches[b].name, view), ly = y + 2 + (k + 1) * P.line;
    label(s, tx, ly, name, b === bi ? C.dim : C.text);
    if (b !== bi) hits.push({kind: 'branch', branch: b, x0: tx - 1, y0: ly, x1: tx + Font.width(name) + 1, y1: ly + P.line});
  });
  else label(s, tx, y + 2 + P.line, ui('RING_N', view, {ring: ROMAN[node.ring - 1]}), C.dim);
  const countY = y + 2 + (node.kind === 'seam' ? 3 : 2) * P.line;
  label(s, tx, countY, ui('STAGE', view, {rank, stages: count}), C.text);
  drawPips(s, tx, countY + P.line + 2, count, rank, st);
  y += size + 4;

  // one row per stage: taken ones lit, the next one readable, later ones in runes
  node.stages.forEach((stage, k) => {
    const taken = k < rank, readable = revealed && k <= rank, m = DETAIL.marker, my = y + 5;
    s.rect(x0 + 1, my - m, x0 + 1 + 2 * m, my + m, taken ? st.base : readable ? st.shadow : C.border);
    if (!taken) s.rect(x0 + 2, my - m + 1, x0 + 2 * m, my + m - 1, C.outline);
    label(s, x0 + 2 * m + 6, y, T(stage.name, view), taken ? C.text : readable ? st.base : C.dim, !readable);
    if (readable && ns !== Rules.SEALED) hits.push({kind: 'stage', id: node.id, stage: k, x0: boxL, y0: y + 1, x1: boxR, y1: y + P.line});
    y += P.line;
  });
  y += 2;
  if (!revealed) textBlock(s, ox, y, ui('HINT', view), T(node.hint, view), st);
  else if (ns === Rules.SEALED) {   // reached, but a ring's deed is still open: name it (a seam's first, if both are)
    const {branch, ring} = Rules.closedRings(state, node.id)[0];
    textBlock(s, ox, y, ui('DEED', view, {ring: ROMAN[ring - 1]}), T(Rules.deed(branch, ring), view), st, {accent: C.bronze, headColour: C.bronze});
  } else {
    const shown = Math.min(view.stage[node.id] ?? rank, rank, count - 1), stage = node.stages[shown];
    textBlock(s, ox, y, T(stage.name, view), T(stage.text, view), st, {accent: shown < rank ? st.base : st.shadow, headColour: shown < rank ? st.base : C.dim});
  }
  const rowY = buttonRowY();
  const take = drawButton(s, boxR - 1, rowY, ui('TAKE', view), Rules.canTake(state, node.id), isHover(view, 'take', 'id', node.id), st, {kind: 'take', id: node.id});
  hits.push(take);
  if (node.spell && rank) hits.push(drawButton(s, take.x0 - 3, rowY, ui('TO_SPELL', view), true, isHover(view, 'spell', 'spell', node.spell), st, {kind: 'spell', spell: node.spell}));
  return hits;
}

// The knowledge tab: what kind of node it is, the imprint of the element in the core (the
// lens amplifies it), and the node's knowledge line, readable once a stage is set.
function drawNodeLore(s, ox, y, node, state, view, st) {
  const [boxL] = cardBox(ox), x0 = boxL + 2, known = Rules.rank(state, node.id) > 0;
  if (node.tag && Rules.revealed(state, node.id)) { label(s, x0, y, T(node.tag, view), C.dim); y += P.line + 2; }
  const branch = D.tree.branches[Rules.branchesOf(node)[0]], sealed = D.celestial.includes(state.element);
  const lens = Rules.branchesOf(node).some(b => Rules.lensBranches(state).includes(b));   // a lens of the turning ring points here
  y = textBlock(s, ox, y, ui('IMPRINT', view, {element: T(D.elementNames[state.element], view)}),
                sealed ? ui('IMPRINT_SEALED', view) : T(branch.imprint[state.element], view), st,
                {icon: state.element, accent: lens ? st.light : st.base, headColour: lens ? st.light : st.base, lens});
  textBlock(s, ox, y, ui('LORE', view), T(node.lore, view), st, {runes: !known, accent: known ? C.bronze : null});
  const rowY = buttonRowY();
  Object.keys(D.elements).forEach((element, k) => {   // one imprint per element, the player's framed
    const ex = x0 + 1 + k * DETAIL.strip, own = element === state.element, ramp = Colour.ramp(D.elements[element]);
    if (own) s.frame(ex - 2, rowY + 1, ex + P.icon + 1, rowY + P.icon + 4, st.base);
    if (D.celestial.includes(element) && !own) Font.draw(s, ex + 1, rowY + 3, '?', C.dim);
    else elementIcon(s, ex, rowY + 3, element, ramp[own ? 3 : 2], ramp[own ? 4 : 3]);
  });
  return [];
}
