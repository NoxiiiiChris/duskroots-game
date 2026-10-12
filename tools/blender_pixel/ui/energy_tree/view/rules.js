// Rules of the Riftweave, apart from all drawing: the state is plain data (serialisable,
// per player) and every change is an intent by id that is checked first, so a host could
// validate the same calls (multiplayer-ready, CLAUDE.md §4.6). The tree itself (D.tree) is
// static data. Ingredients of a spell level are named in the data but not modelled here.
'use strict';

const Rules = {
  CORE: 'core', TAKEN: 'taken', OPEN: 'open', SEALED: 'sealed', DORMANT: 'dormant',
  MASTERY_STEP: 3,             // spell levels of one casting form per mastery level
  MASTERY_MAX: 5,

  // The state from saved progress (tree.json "progress"); toProgress writes it back.
  start(progress, element) {
    return {element, free: progress.free_points, ringTurn: progress.ring_turn, bondsOpen: progress.bonds_open.slice(),
            taken: {...progress.taken}, deeds: {...progress.deeds}, equipped: progress.equipped.slice(),
            spells: Object.fromEntries(Object.entries(progress.spells).map(([id, s]) => [id, {...s}]))};
  },
  toProgress(state) {
    return {free_points: state.free, ring_turn: state.ringTurn, bonds_open: state.bondsOpen.slice(), taken: {...state.taken},
            deeds: {...state.deeds}, spells: Object.fromEntries(Object.entries(state.spells).map(([id, s]) => [id, {...s}])),
            equipped: state.equipped.slice()};
  },
  node(id) { return D.tree.nodes[id]; },
  branchesOf(node) { return node.kind === 'seam' ? node.branches : [node.branch]; },
  ringOf(node) { return Math.floor(node.ring); },   // a seam between two rings counts as the lower one

  // ---- nodes: stages, roots, rings ----------------------------------------------------------------
  rank(state, id) { return id === Rules.CORE ? 1 : state.taken[id] || 0; },   // roots start at the core
  stages(id) { return Rules.node(id).stages.length; },
  isNode(id) { return Object.hasOwn(D.tree.nodes, id); },
  spent(state) { return Object.values(state.taken).reduce((a, b) => a + b, 0); },
  // A root reaches a node from any taken parent; a seam needs both its branches.
  reached(state, id) {
    const node = Rules.node(id), hit = node.from.map(p => Rules.rank(state, p) > 0);
    return node.kind === 'seam' ? hit.every(Boolean) : hit.some(Boolean);
  },
  // A ring opens by its branch's deed; a seam between two rings needs the lower one open in both branches.
  ringOpen(state, id) { return Rules.closedRings(state, id).length === 0; },
  // The deeds a node still waits for: [{branch, ring}] for each of its branches whose ring is not open yet.
  closedRings(state, id) {
    const node = Rules.node(id), ring = Rules.ringOf(node);
    return Rules.branchesOf(node).filter(b => ring > state.deeds[D.tree.branches[b].id]).map(branch => ({branch, ring}));
  },
  // The deed that opens a ring of a branch (the first ring is open from the start).
  deed(branch, ring) { return D.tree.branches[branch].deeds[ring - 2]; },
  nodeState(state, id) {
    if (Rules.rank(state, id)) return Rules.TAKEN;
    if (!Rules.reached(state, id)) return Rules.DORMANT;
    return Rules.ringOpen(state, id) ? Rules.OPEN : Rules.SEALED;
  },
  // A node no root reaches yet stays in rune script.
  revealed(state, id) { return Rules.nodeState(state, id) !== Rules.DORMANT; },
  grown(state, id, parent) { return Rules.rank(state, parent) > 0 && Rules.rank(state, id) > 0; },
  canTake(state, id) {
    return Rules.isNode(id) && state.free > 0 && Rules.rank(state, id) < Rules.stages(id) && Rules.reached(state, id) && Rules.ringOpen(state, id);
  },
  take(state, id) {
    if (!Rules.canTake(state, id)) return false;
    state.taken[id] = Rules.rank(state, id) + 1; state.free--;
    return true;
  },
  // A stage can go back while every other taken node still has its roots.
  canRefund(state, id) {
    const rank = Rules.rank(state, id);
    if (!rank || !Rules.isNode(id)) return false;
    if (rank > 1) return true;
    const without = {...state, taken: {...state.taken}};
    delete without.taken[id];
    return Rules.rooted(without);
  },
  refund(state, id) {
    if (!Rules.canRefund(state, id)) return false;
    if (--state.taken[id] === 0) delete state.taken[id];
    state.free++;
    Rules.enforceSlots(state);   // a spell goes with its node, a slot with the core's rank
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
  // The knowledge lines the player holds: one per taken node.
  knowledge(state) { return Object.keys(state.taken).length; },

  // ---- core and turning ring ----------------------------------------------------------------------
  // The core rises by itself with the stages set (1-based rank).
  coreRank(state) { const spent = Rules.spent(state); return D.tree.core.filter(rank => spent >= rank.at).length; },
  core(state) { return D.tree.core[Rules.coreRank(state) - 1]; },
  turnRing(state, steps) {
    if (!Number.isInteger(steps)) return false;
    const n = D.tree.branches.length;
    state.ringTurn = ((state.ringTurn + steps) % n + n) % n;
    return true;
  },
  // The branch every active lens points at (the core's rank decides how many lenses are set).
  lensBranches(state) {
    const n = D.tree.branches.length;
    return D.tree.lenses.slice(0, Rules.core(state).lenses).map(seat => (seat + state.ringTurn) % n);
  },
  openRing(state, branchId) { return state.deeds[branchId]; },
  // A deed done: the branch's next ring opens (the game reports deeds; the prototype has a button).
  doDeed(state, branchId) {
    if (!Object.hasOwn(state.deeds, branchId) || state.deeds[branchId] >= D.tree.rings) return false;
    state.deeds[branchId]++;
    return true;
  },

  // ---- spells -------------------------------------------------------------------------------------
  spell(id) { return D.tree.spells[id]; },
  isSpell(id) { return Object.hasOwn(D.tree.spells, id); },
  // Known through its node, as the element's own spell, or found in the world.
  known(state, id) {
    if (!Rules.isSpell(id)) return false;
    const source = Rules.spell(id).source;
    if (source.node) return Rules.rank(state, source.node) > 0;
    if (source.element) return source.element === state.element;
    return id in state.spells;
  },
  spellLevel(state, id) { return Rules.known(state, id) ? (state.spells[id] || {level: 1}).level : 0; },
  spellUses(state, id) { return (state.spells[id] || {uses: 0}).uses; },
  maxLevel() { return D.tree.spellLevels.length + 1; },
  // Uses the next level needs, or null at the last level.
  usesNeeded(state, id) { const step = D.tree.spellLevels[Rules.spellLevel(state, id) - 1]; return step ? step.uses : null; },
  // An effective use fills the bar towards the next level.
  cast(state, id, times = 1) {
    if (!Rules.known(state, id) || !Number.isInteger(times) || times < 1) return false;
    const needed = Rules.usesNeeded(state, id);
    if (needed === null) return false;
    const entry = state.spells[id] || (state.spells[id] = {level: 1, uses: 0});
    entry.uses = Math.min(needed, entry.uses + times);
    return true;
  },
  canLevel(state, id) {
    if (!Rules.known(state, id)) return false;
    const needed = Rules.usesNeeded(state, id);
    return needed !== null && Rules.spellUses(state, id) >= needed;
  },
  levelUp(state, id) {
    if (!Rules.canLevel(state, id)) return false;
    state.spells[id].level++; state.spells[id].uses = 0;
    return true;
  },
  // The element's own spell lies in the tool's Element mode and takes no slot.
  inElementMode(state, id) { return Rules.isSpell(id) && Rules.spell(id).source.element === state.element; },
  slots(state) { return Rules.core(state).slots; },
  // Equipped spells: at most one per casting form, as many as the core gives slots.
  canEquip(state, id) {
    return Rules.known(state, id) && !Rules.inElementMode(state, id) && !state.equipped.includes(id)
      && state.equipped.length < Rules.slots(state) && !state.equipped.some(e => Rules.spell(e).form === Rules.spell(id).form);
  },
  toggleEquip(state, id) {
    if (state.equipped.includes(id)) { state.equipped = state.equipped.filter(e => e !== id); return true; }
    if (!Rules.canEquip(state, id)) return false;
    state.equipped.push(id);
    return true;
  },
  // Equipped spells stay within what is known and within the core's slots (the last equipped go first).
  enforceSlots(state) {
    state.equipped = state.equipped.filter(id => Rules.known(state, id) && !Rules.inElementMode(state, id)).slice(0, Rules.slots(state));
  },
  // Mastery of a casting form grows with the levels of its known spells.
  mastery(state, formId) {
    const levels = Object.values(D.tree.spells).filter(s => s.form === formId).reduce((a, s) => a + Rules.spellLevel(state, s.id), 0);
    return Math.min(Rules.MASTERY_MAX, Math.floor(levels / Rules.MASTERY_STEP));
  },
};

// What the prototype's side panel does and the game's rules do not offer: points for nothing,
// another element in the core, a spell found without a find.
const PrototypeTools = {
  grant(state, points) { if (Number.isInteger(points) && points > 0) state.free += points; },
  setElement(state, element) { if (Object.hasOwn(D.elements, element)) { state.element = element; Rules.enforceSlots(state); } },
  find(state, id) { if (Rules.isSpell(id) && Rules.spell(id).source.find && !(id in state.spells)) state.spells[id] = {level: 1, uses: 0}; },
};
