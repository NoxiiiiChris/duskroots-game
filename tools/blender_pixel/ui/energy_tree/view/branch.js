// A branch spread, two codex cards: left the branch's sector unrolled (tiers growing up from
// the core, its two seams at the sides, the next ring still sealed), right the selected node
// (base effect, the imprint of the player's element, the button that spends a point).
'use strict';

const TIERS = {baseY: 198, pitch: 40, xPerDeg: 2, seamX: 57, seamDrop: 3, coreRing: 10, stub: 4};
const DETAIL = {zoom: 2, gap: 5, strip: 11, buttonH: 13, buttonPad: 5, headIndent: 10, textIndent: 3, blockGap: 4};
const GUIDE_INSET = 12;      // ring guides start right of the ring numerals

// Where a node sits on its branch page (a seam on the side of its other branch).
function tierXY(node, bi) {
  const cx = P.w >> 1, y = TIERS.baseY - Math.round(node.ring * TIERS.pitch);
  if (node.kind === 'seam') return [cx + (node.branches[0] === bi ? TIERS.seamX : -TIERS.seamX), y + TIERS.seamDrop];
  return [cx + Math.round(node.local * TIERS.xPerDeg), y];
}

function branchNodes(bi) {
  return Object.values(D.tree.nodes).filter(n => n.kind === 'seam' ? n.branches.includes(bi) : n.branch === bi);
}

// The node a branch page shows on its right page: the picked one, else the branch's first.
function selectedNode(bi, view) { return D.tree.nodes[view.selected[bi]] || branchNodes(bi)[0]; }

function drawBranch(s, bi, state, view) {
  const branch = D.tree.branches[bi], st = style(state.element), nodes = branchNodes(bi);
  const selected = selectedNode(bi, view);
  return drawTiers(s, bi, branch, nodes, selected, state, view, st).concat(drawDetail(s, P.w, bi, selected, state, view, st));
}

function drawTiers(s, bi, branch, nodes, selected, state, view, st) {
  const hits = [], cx = P.w >> 1, left = P.card[0] + P.inset, right = P.card[2] - P.inset - 1;
  cardFrame(s, 0);
  cardTitle(s, 0, T(branch.name, view), state.element);
  for (let ring = 1; ring <= D.tree.rings + 1; ring++) {
    const y = TIERS.baseY - ring * TIERS.pitch;
    if (ring <= D.tree.rings) s.dotted([left + GUIDE_INSET, y], [right - 2, y], lift(C.inner, GUIDE_LIFT), DOT_STEP);
    Font.draw(s, left + 1, y - 3, ROMAN[ring - 1], C.dim);
  }
  const sealed = TIERS.baseY - (D.tree.rings + 1) * TIERS.pitch;
  for (const node of nodes) if (node.ring === D.tree.rings) {   // the next ring, still sealed
    const [x, y] = tierXY(node, bi);
    s.dotted([x, y], [x, sealed], C.lead, DOT_STEP);
    s.rect(x - TIERS.stub, sealed - TIERS.stub, x + TIERS.stub, sealed + TIERS.stub, C.lead);
    s.rect(x - TIERS.stub + 1, sealed - TIERS.stub + 1, x + TIERS.stub - 1, sealed + TIERS.stub - 1, C.outline);
    Font.draw(s, x - 2, sealed - 3, '?', C.lead);
  }
  const core = [cx, TIERS.baseY], inBranch = new Set(nodes.map(n => n.id));
  const edges = nodes.flatMap(node => node.from.filter(p => p === Rules.CORE || inBranch.has(p)).map(parent => [node, parent]));
  drawEdges(s, edges, (_, parent) => parent === Rules.CORE ? core : tierXY(D.tree.nodes[parent], bi), node => tierXY(node, bi), state, st, view, true);
  drawRingAndCore(s, cx, TIERS.baseY, TIERS.coreRing, -bi * 360 / D.tree.branches.length, ringTurn(state, view), st);
  hits.push({kind: 'overview', x: cx, y: TIERS.baseY, r: TIERS.coreRing + 2});
  for (const node of nodes) {
    const [x, y] = tierXY(node, bi), half = tileHalf(node);
    drawTile(s, x, y, node, state, st, view);
    rankPips(s, x, y + half + 3, node, state, st);
    if (node === selected) brackets(s, x, y, half, C.text);
    else if (isHover(view, 'node', 'id', node.id)) brackets(s, x, y, half, C.dim);
    hits.push({kind: 'node', id: node.id, x, y, r: half});
  }
  return hits;
}

function drawDetail(s, ox, bi, node, state, view, st) {
  const boxL = P.card[0] + ox + P.inset, boxR = P.card[2] + ox - P.inset - 1;   // the card's content box
  const hits = [], x0 = boxL + 2, x1 = boxR - 2;
  cardFrame(s, ox);
  let y = cardTitle(s, ox, T(node.name, view), state.element);
  const big = new Surface(2 * tileHalf(node) + 1, 2 * tileHalf(node) + 1);
  drawTile(big, big.w >> 1, big.h >> 1, node, state, st, view);
  s.blit(big, x0, y + 2, DETAIL.zoom);
  const tx = x0 + big.w * DETAIL.zoom + DETAIL.gap, ns = Rules.nodeState(state, node.id);
  label(s, tx, y + 4, ui(`KIND_${node.kind}`, view), ns === Rules.DORMANT ? C.dim : st.base);
  if (node.kind === 'seam') node.branches.forEach((b, k) => {   // the two branches it joins; the other one is a way there
    const name = T(D.tree.branches[b].name, view), ly = y + 4 + (k + 1) * P.line;
    label(s, tx, ly, name, b === bi ? C.dim : C.text);
    if (b !== bi) hits.push({kind: 'branch', branch: b, x0: tx - 1, y0: ly, x1: tx + Font.width(name) + 1, y1: ly + P.line});
  });
  else label(s, tx, y + 4 + P.line, ui('RING_N', view, {ring: ROMAN[node.ring - 1]}), C.dim);
  const rankY = y + 4 + (node.kind === 'seam' ? 3 : 2) * P.line, rank = ui('RANK', view, {rank: Rules.rank(state, node.id), ranks: node.ranks});
  label(s, tx, rankY, rank, C.text);
  rankPips(s, tx + (pipsWidth(node) >> 1), rankY + P.line + 2, node, state, st);
  y += big.h * DETAIL.zoom + 6;

  const branch = D.tree.branches[firstBranch(node)], width = x1 - x0 - 2 * DETAIL.textIndent;
  const sealed = D.celestial.includes(state.element);
  const lens = (node.kind === 'seam' ? node.branches : [node.branch]).some(b => Rules.lensBranches(state).includes(b));
  const blocks = [[ui('BASE', view), T(node.base, view), false],
                  [ui('IMPRINT', view, {element: T(D.elementNames[state.element], view)}),
                   sealed ? ui('IMPRINT_SEALED', view) : T(branch.imprint[state.element], view), true]];
  for (const [head, body, imprint] of blocks) {
    const lines = Font.wrap(body, width);
    if (imprint) elementIcon(s, x0, y + 2, state.element, st.base, st.hot);
    label(s, x0 + (imprint ? DETAIL.headIndent : 0), y, head, imprint ? (lens ? st.light : st.base) : C.dim);
    if (imprint && lens) {   // a lens of the turning ring points at this branch: the imprint is amplified
      s.disc(x1 - 2, y + 5, 2, C.bronzeLight); s.lit(() => s.disc(x1 - 2, y + 5, 1, st.hot));
    }
    y += P.line + 1;
    const bottom = y + DETAIL.blockGap + P.line * lines.length;
    s.rect(boxL, y, boxR, bottom, C.panel);
    if (imprint) s.rect(boxL, y, boxL + (lens ? 2 : 1), bottom, lens ? st.light : st.base);
    lines.forEach((line, k) => label(s, x0 + DETAIL.textIndent, y + 2 + P.line * k, line, C.text));
    y = bottom + DETAIL.blockGap;
  }

  // bottom row: one imprint per element (the player's framed), the button that spends a point
  const rowY = P.card[3] - P.inset - DETAIL.buttonH - 1;
  Object.keys(D.elements).forEach((element, k) => {
    const ex = x0 + 1 + k * DETAIL.strip, own = element === state.element, ramp = Colour.ramp(D.elements[element]);
    if (own) s.frame(ex - 2, rowY + 1, ex + P.icon + 1, rowY + P.icon + 4, st.base);
    if (D.celestial.includes(element) && !own) Font.draw(s, ex + 1, rowY + 3, '?', C.dim);
    else elementIcon(s, ex, rowY + 3, element, ramp[own ? 3 : 2], ramp[own ? 4 : 3]);
  });
  const can = Rules.canTake(state, node.id), text = ui('TAKE', view), bw = Font.width(text) + 2 * DETAIL.buttonPad;
  const bx = x1 + 1 - bw, pressed = isHover(view, 'take', 'id', node.id);
  s.rect(bx, rowY, bx + bw, rowY + DETAIL.buttonH, C.outline);
  s.rect(bx + 1, rowY + 1, bx + bw - 1, rowY + DETAIL.buttonH - 1, can ? (pressed ? st.base : st.shadow) : C.border);
  s.line([bx + 1, rowY + 1], [bx + bw - 2, rowY + 1], can ? st.light : C.bevel);
  label(s, bx + DETAIL.buttonPad + 1, rowY + 1, text, can ? C.text : C.dim);
  hits.push({kind: 'take', id: node.id, x0: bx, y0: rowY, x1: bx + bw, y1: rowY + DETAIL.buttonH});
  return hits;
}
