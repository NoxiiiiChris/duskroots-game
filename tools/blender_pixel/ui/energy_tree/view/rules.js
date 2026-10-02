// Rules of the energy tree, apart from all drawing: the state is plain data (serialisable,
// per player) and every change is an intent by node id that is checked first, so a host
// could validate the same calls (multiplayer-ready, CLAUDE.md §4.6). The tree itself
// (D.tree) is static data.
'use strict';

const Rules = {
  CORE: 'core', TAKEN: 'taken', OPEN: 'open', DORMANT: 'dormant',

  // The state from saved progress (tree.json "progress"); toProgress writes it back.
  start(progress, element) {
    return {element, coreRank: progress.core_rank, free: progress.free_points, ringTurn: progress.ring_turn,
            bondsOpen: progress.bonds_open.slice(), taken: {...progress.taken}};
  },
  toProgress(state) {
    return {core_rank: state.coreRank, free_points: state.free, ring_turn: state.ringTurn,
            bonds_open: state.bondsOpen.slice(), taken: {...state.taken}};
  },
  node(id) { return D.tree.nodes[id]; },
  rank(state, id) { return id === Rules.CORE ? 1 : state.taken[id] || 0; },   // roots start at the core
  spent(state) { return Object.values(state.taken).reduce((a, b) => a + b, 0); },
  // A root reaches a node from any taken parent; a seam needs both its branches.
  reached(state, id) {
    const node = Rules.node(id), hit = node.from.map(p => Rules.rank(state, p) > 0);
    return node.kind === 'seam' ? hit.every(Boolean) : hit.some(Boolean);
  },
  nodeState(state, id) {
    if (Rules.rank(state, id)) return Rules.TAKEN;
    return Rules.reached(state, id) ? Rules.OPEN : Rules.DORMANT;
  },
  grown(state, id, parent) { return Rules.rank(state, parent) > 0 && Rules.rank(state, id) > 0; },
  canTake(state, id) { return state.free > 0 && Rules.rank(state, id) < Rules.node(id).ranks && Rules.reached(state, id); },
  take(state, id) {
    if (!Rules.canTake(state, id)) return false;
    state.taken[id] = Rules.rank(state, id) + 1; state.free--;
    return true;
  },
  // A rank can go back while every other taken node still has its roots.
  canRefund(state, id) {
    const rank = Rules.rank(state, id);
    if (!rank || id === Rules.CORE) return false;
    if (rank > 1) return true;
    const without = {...state, taken: {...state.taken}};
    delete without.taken[id];
    return Rules.rooted(without);
  },
  refund(state, id) {
    if (!Rules.canRefund(state, id)) return false;
    if (--state.taken[id] === 0) delete state.taken[id];
    state.free++;
    return true;
  },
  // Every taken node is reached from the core through taken nodes only.
  rooted(state) {
    const alive = new Set(); let grew = true;
    while (grew) {
      grew = false;
      for (const id of Object.keys(state.taken)) {
        if (alive.has(id)) continue;
        const node = Rules.node(id), ok = p => p === Rules.CORE || alive.has(p);
        if (node.kind === 'seam' ? node.from.every(ok) : node.from.some(ok)) { alive.add(id); grew = true; }
      }
    }
    return alive.size === Object.keys(state.taken).length;
  },
  turnRing(state, steps) { const n = D.tree.branches.length; state.ringTurn = ((state.ringTurn + steps) % n + n) % n; },
  // The branch every lens points at; an empty socket (null) points at none.
  lensBranches(state) {
    const n = D.tree.branches.length;
    return D.tree.lenses.filter(l => l !== null).map(l => (l + state.ringTurn) % n);
  },
  // Prototype intents outside the game's rules: more points, another element in the core.
  grant(state, points) { if (points > 0) state.free += points; },
  setElement(state, element) { if (element in D.elements) state.element = element; },
};
