// House kit concept: draw houses from the real kit modules of game/art/3d
// (2 m grid, 2.5 m storeys). Footprint, walls, door/window swaps, automatic
// roofs and upgrades; rendered small and scaled up for a pixel preview.
import * as THREE from "three";
import { GLTFLoader } from "three/addons/loaders/GLTFLoader.js";

const KIT = "../../../game/art/3d/export/modules/DR_MOD_";
const GRID = 2, STOREY = 2.5, PLINTH = 0.3, OVERHANG = 0.35, GABLE_OVER = 0.25;
const PITCH = 40 * Math.PI / 180, SHED_PITCH = 22 * Math.PI / 180;
const PIXEL = 3, VIEW_M = 15, ELEVATION = 30 * Math.PI / 180;
// The roof module's slope as exported: eave at z = 0, climbing toward -z.
const ROOF_RUN = 1.885, ROOF_RISE = 1.648, GABLE_W = 4.0;

const WALL_TIERS = [
  { name: "Bretter", wall: "WallPlank_A", door: "WallPlank_Door_A", window: "WallPlank_Window_A" },
  { name: "Fachwerk", wall: "WallPlaster_A", door: "WallPlaster_Door_A", window: "WallPlaster_Window_A" },
  // The kit has no stone door yet: the plaster one stands in.
  { name: "Stein", wall: "WallStone_A", door: "WallPlaster_Door_A", window: "WallStone_Window_A" },
];
const ROOF_TIERS = [
  { name: "Stroh", mod: "RoofThatch_A", colour: 0xc4a05a, gable: "Gable_Boards_A" },
  { name: "Schindel", mod: "RoofShingle_A", colour: 0x6e5340, gable: "Gable_Boards_A" },
  { name: "Ziegel", mod: "RoofTile_A", colour: 0xb8674c, gable: "Gable_A" },
];
const MODULES = [...new Set([
  ...WALL_TIERS.flatMap(t => [t.wall, t.door, t.window]), ...ROOF_TIERS.flatMap(t => [t.mod, t.gable]),
  "CornerPost_A", "Foundation_A", "FoundationCorner_A", "RoofRidge_A", "Deck_A", "Chimney_A"])];
const ITEMS = [
  { id: "plan", label: "Grundriss", icon: "▭" }, { id: "wall", label: "Wand", icon: "▮" },
  { id: "door", label: "Tür", icon: "⌂" }, { id: "window", label: "Fenster", icon: "▦" },
  { id: "gable", label: "Satteldach", icon: "⌃" }, { id: "hip", label: "Walmdach", icon: "◭" },
  { id: "shed", label: "Pultdach", icon: "◸" }, { id: "chimney", label: "Kamin", icon: "▥" },
  { id: "hammer", label: "Hammer", icon: "⚒" },
];

const W = { floors: [], walls: [], roofs: [], chimneys: [] };
const S = { item: 0, pixel: true, yaw: Math.PI / 4, undo: [], drag: null, hover: null, kit: {} };

// ---------------------------------------------------------------- scene

const canvas = document.getElementById("house");
const renderer = new THREE.WebGLRenderer({ canvas, antialias: false });
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.BasicShadowMap;
const scene = new THREE.Scene();
scene.background = new THREE.Color(0x0a0d18);
const camera = new THREE.OrthographicCamera(-1, 1, 1, -1, 0.1, 300);
scene.add(new THREE.HemisphereLight(0xdfe6ff, 0x5a6a4a, 2.2));
scene.add(new THREE.AmbientLight(0xffffff, 0.8));
const sun = new THREE.DirectionalLight(0xfff1d6, 2.6);
sun.position.set(14, 24, 9);
sun.castShadow = true;
sun.shadow.mapSize.set(2048, 2048);
Object.assign(sun.shadow.camera, { left: -26, right: 26, top: 26, bottom: -26, near: 1, far: 80 });
scene.add(sun);
const ground = new THREE.Mesh(new THREE.PlaneGeometry(44, 44), new THREE.MeshLambertMaterial({ color: 0x6d8a45 }));
ground.rotation.x = -Math.PI / 2;
ground.receiveShadow = true;
scene.add(ground);
const grid = new THREE.GridHelper(44, 22, 0x9fb27a, 0x9fb27a);
grid.position.y = 0.01;
grid.material.transparent = true;
grid.material.opacity = 0.25;
scene.add(grid);
const built = new THREE.Group();
scene.add(built);
const ghost = new THREE.Group();
scene.add(ghost);
const highlight = new THREE.BoxHelper(undefined, 0xe1c682);
highlight.visible = false;
scene.add(highlight);

function resize() {
  const w = canvas.clientWidth, h = canvas.clientHeight, px = S.pixel ? PIXEL : 1;
  renderer.setPixelRatio(1);
  renderer.setSize(Math.max(1, Math.round(w / px)), Math.max(1, Math.round(h / px)), false);
  const aspect = w / h;
  Object.assign(camera, { left: -VIEW_M * aspect / 2, right: VIEW_M * aspect / 2, top: VIEW_M / 2, bottom: -VIEW_M / 2 });
  camera.updateProjectionMatrix();
  canvas.classList.toggle("pixel", S.pixel);
}

function placeCamera() {
  const d = 80;
  camera.position.set(d * Math.cos(ELEVATION) * Math.sin(S.yaw), d * Math.sin(ELEVATION), d * Math.cos(ELEVATION) * Math.cos(S.yaw));
  camera.lookAt(0, 1.5, 0);
}

const draw = () => renderer.render(scene, camera);

// ---------------------------------------------------------------- kit

async function loadKit() {
  const loader = new GLTFLoader();
  await Promise.all(MODULES.map(async id => {
    const g = await loader.loadAsync(KIT + id + ".glb");
    g.scene.traverse(o => {
      if (o.name.includes("colonly")) o.visible = false;
      if (o.isMesh) { o.castShadow = true; o.receiveShadow = true; }
    });
    S.kit[id] = g.scene;
  }));
}

function piece(id, x, y, z, rot, ref, scale) {
  const o = S.kit[id].clone();
  o.position.set(x, y, z);
  o.rotation.y = rot || 0;
  if (scale) o.scale.set(...scale);
  o.userData.ref = ref || null;
  return o;
}

// ---------------------------------------------------------------- model

const hasFloor = (gx, gz, level) => W.floors.some(f => f.gx === gx && f.gz === gz && f.level === level);
const wallAt = (along, ex, ez, level) => W.walls.find(w => w.along === along && w.ex === ex && w.ez === ez && w.level === level);
const floorY = level => PLINTH + level * STOREY;
const snapshot = () => { S.undo.push(JSON.stringify(W)); if (S.undo.length > 60) S.undo.shift(); };

function wallFrame(w) {
  const y = floorY(w.level);
  if (w.along === "x") {
    // The exterior faces away from the floor it closes off.
    const inside = hasFloor(w.ex, w.ez, w.level) && !hasFloor(w.ex, w.ez - GRID, w.level);
    return { x: w.ex + GRID / 2, y, z: w.ez, rot: inside ? Math.PI : 0 };
  }
  const inside = hasFloor(w.ex, w.ez, w.level) && !hasFloor(w.ex - GRID, w.ez, w.level);
  return { x: w.ex, y, z: w.ez + GRID / 2, rot: inside ? -Math.PI / 2 : Math.PI / 2 };
}

// Connected floor cells of one storey: a house as the roof sees it.
function storeyCells(gx, gz, level) {
  const out = [], seen = new Set(), todo = [[gx, gz]];
  while (todo.length) {
    const [x, z] = todo.pop(), k = x + "," + z;
    if (seen.has(k) || !hasFloor(x, z, level)) continue;
    seen.add(k); out.push([x, z]);
    todo.push([x + GRID, z], [x - GRID, z], [x, z + GRID], [x, z - GRID]);
  }
  return out;
}

// ---------------------------------------------------------------- building the scene

function rebuild() {
  built.clear();
  for (const f of W.floors) {
    if (f.level === 0) built.add(piece("Deck_A", f.gx + 1, 0, f.gz + 1, 0, f, [1, 1, GRID / 1.64]));
    else {
      const m = new THREE.Mesh(new THREE.BoxGeometry(GRID, 0.12, GRID), new THREE.MeshLambertMaterial({ color: 0x8a6446 }));
      m.position.set(f.gx + 1, floorY(f.level) - 0.06, f.gz + 1);
      m.receiveShadow = m.castShadow = true;
      m.userData.ref = f;
      built.add(m);
    }
  }
  const ends = new Map();
  for (const w of W.walls) {
    const t = WALL_TIERS[w.tier], f = wallFrame(w);
    built.add(piece(t[w.kind], f.x, f.y, f.z, f.rot, w));
    if (w.level === 0) built.add(piece("Foundation_A", f.x, 0, f.z, w.along === "x" ? 0 : Math.PI / 2, w));
    const pts = w.along === "x" ? [[w.ex, w.ez], [w.ex + GRID, w.ez]] : [[w.ex, w.ez], [w.ex, w.ez + GRID]];
    for (const [x, z] of pts) {
      const k = `${x},${z},${w.level}`, e = ends.get(k) || { x, z, level: w.level, xs: 0, zs: 0 };
      e[w.along === "x" ? "xs" : "zs"]++;
      ends.set(k, e);
    }
  }
  // Corner posts where walls turn or end (the kit's seam rule).
  for (const e of ends.values()) {
    if ((e.xs && e.zs) || e.xs + e.zs === 1) {
      built.add(piece("CornerPost_A", e.x, floorY(e.level), e.z, 0, null));
      if (e.level === 0) built.add(piece("FoundationCorner_A", e.x, 0, e.z, 0, null));
    }
  }
  for (const r of W.roofs) built.add(roofObject(r));
  for (const c of W.chimneys) built.add(piece("Chimney_A", c.x, c.y, c.z, 0, c));
}

function roofObject(r) {
  const g = new THREE.Group();
  const lx = r.x1 - r.x0, lz = r.z1 - r.z0, alongX = lx >= lz;
  const L = alongX ? lx : lz, D = alongX ? lz : lx, H = D / 2;
  const top = floorY(r.level + 1), eave = -OVERHANG * Math.tan(PITCH);
  g.position.set((r.x0 + r.x1) / 2, top, (r.z0 + r.z1) / 2);
  g.rotation.y = alongX ? 0 : Math.PI / 2;
  g.userData.ref = r;
  const tier = ROOF_TIERS[r.tier];
  if (r.shape === "gable") {
    const s = (H + OVERHANG) / ROOF_RUN, sx = (L + 2 * GABLE_OVER) / L;
    for (let i = 0; i < L / GRID; i++) {
      const u = (-L / 2 + GRID * (i + 0.5)) * sx;
      g.add(piece(tier.mod, u, eave, H + OVERHANG, 0, r, [sx, s, s]));
      g.add(piece(tier.mod, u, eave, -(H + OVERHANG), Math.PI, r, [sx, s, s]));
      g.add(piece("RoofRidge_A", u, eave + ROOF_RISE * s - 0.05, 0, 0, r, [sx, 1, 1]));
    }
    const k = D / GABLE_W;
    g.add(piece(tier.gable, L / 2, 0, 0, Math.PI / 2, r, [k, k, 1]));
    g.add(piece(tier.gable, -L / 2, 0, 0, -Math.PI / 2, r, [k, k, 1]));
    r.ridge = eave + ROOF_RISE * s;
  } else {
    const mat = new THREE.MeshLambertMaterial({ color: tier.colour, flatShading: true, side: THREE.DoubleSide });
    const a = L / 2 + GABLE_OVER, b = H + OVERHANG, geo = new THREE.BufferGeometry();
    let v;
    if (r.shape === "hip") {
      const h = b * Math.tan(PITCH), rx = Math.max(0, a - b);
      const P = [[-a, eave, b], [a, eave, b], [a, eave, -b], [-a, eave, -b], [-rx, eave + h, 0], [rx, eave + h, 0]];
      v = [[0, 1, 5], [0, 5, 4], [2, 3, 4], [2, 4, 5], [1, 2, 5], [3, 0, 4]].flatMap(t => t.flatMap(i => P[i]));
      r.ridge = eave + h;
    } else {
      const h = 2 * b * Math.tan(SHED_PITCH);
      const P = [[-a, eave, b], [a, eave, b], [a, eave + h, -b], [-a, eave + h, -b]];
      v = [[0, 1, 2], [0, 2, 3]].flatMap(t => t.flatMap(i => P[i]));
      const side = new THREE.BufferGeometry(), y0 = 0, y1 = h - OVERHANG * Math.tan(SHED_PITCH) * 2;
      side.setAttribute("position", new THREE.Float32BufferAttribute([
        L / 2, y0, H, L / 2, y0, -H, L / 2, y1 + eave, -H, -L / 2, y0, H, -L / 2, y0, -H, -L / 2, y1 + eave, -H], 3));
      side.computeVertexNormals();
      const sm = new THREE.Mesh(side, new THREE.MeshLambertMaterial({ color: 0xd8c08f, side: THREE.DoubleSide }));
      sm.castShadow = true; sm.userData.ref = r; g.add(sm);
      r.ridge = eave + h;
    }
    geo.setAttribute("position", new THREE.Float32BufferAttribute(v, 3));
    geo.computeVertexNormals();
    const m = new THREE.Mesh(geo, mat);
    m.castShadow = m.receiveShadow = true;
    m.userData.ref = r;
    g.add(m);
  }
  return g;
}

// ---------------------------------------------------------------- picking

const ray = new THREE.Raycaster(), ndc = new THREE.Vector2();

function pointer(ev) {
  const r = canvas.getBoundingClientRect();
  ndc.set(((ev.clientX - r.left) / r.width) * 2 - 1, -((ev.clientY - r.top) / r.height) * 2 + 1);
  ray.setFromCamera(ndc, camera);
}

// Door, window and hammer look through floors (a ray through a doorway must
// still find the wall), everything else takes the first piece it meets.
function hitBuilt() {
  const skipFloors = ["door", "window", "hammer"].includes(ITEMS[S.item].id);
  const hits = ray.intersectObjects(built.children, true).filter(h => h.object.visible);
  for (const h of hits) {
    let o = h.object;
    while (o && !o.userData.ref) o = o.parent;
    if (o && !(skipFloors && o.userData.ref.gx !== undefined)) return { ref: o.userData.ref, obj: o, point: h.point };
  }
  return null;
}

function onPlane(y) {
  const p = new THREE.Vector3();
  return ray.ray.intersectPlane(new THREE.Plane(new THREE.Vector3(0, 1, 0), -y), p) ? p : null;
}

function nearestEdge(p) {
  const gx = Math.floor(p.x / GRID) * GRID, gz = Math.floor(p.z / GRID) * GRID, u = p.x - gx, v = p.z - gz;
  return [[v, "x", gx, gz], [GRID - v, "x", gx, gz + GRID], [u, "z", gx, gz], [GRID - u, "z", gx + GRID, gz]]
    .sort((a, b) => a[0] - b[0])[0].slice(1);
}

// ---------------------------------------------------------------- actions

function addStorey(x0, z0, x1, z1) {
  let level = 0;
  for (let x = x0; x < x1; x += GRID) for (let z = z0; z < z1; z += GRID)
    for (const f of W.floors) if (f.gx === x && f.gz === z) level = Math.max(level, f.level + 1);
  W.roofs = W.roofs.filter(r => r.level >= level || r.x1 <= x0 || r.x0 >= x1 || r.z1 <= z0 || r.z0 >= z1);
  for (let x = x0; x < x1; x += GRID) for (let z = z0; z < z1; z += GRID)
    if (!hasFloor(x, z, level)) W.floors.push({ gx: x, gz: z, level });
  const edge = (along, ex, ez) => { if (!wallAt(along, ex, ez, level)) W.walls.push({ along, ex, ez, level, kind: "wall", tier: 0 }); };
  for (let x = x0; x < x1; x += GRID) { edge("x", x, z0); edge("x", x, z1); }
  for (let z = z0; z < z1; z += GRID) { edge("z", x0, z); edge("z", x1, z); }
  // Walls left inside the new footprint at this storey go.
  W.walls = W.walls.filter(w => w.level !== level || !(w.along === "x" ? w.ez > z0 && w.ez < z1 && w.ex >= x0 && w.ex < x1 : w.ex > x0 && w.ex < x1 && w.ez >= z0 && w.ez < z1));
}

function addRoof(ref, shape) {
  let cells, level;
  if (ref.gx !== undefined) { cells = storeyCells(ref.gx, ref.gz, ref.level); level = ref.level; }
  else if (ref.along) {
    const w = ref, side = w.along === "x" ? [[w.ex, w.ez], [w.ex, w.ez - GRID]] : [[w.ex, w.ez], [w.ex - GRID, w.ez]];
    const s = side.find(([x, z]) => hasFloor(x, z, w.level));
    if (!s) return "keine Räume an dieser Wand";
    cells = storeyCells(s[0], s[1], w.level); level = w.level;
  } else return "auf ein Haus zielen";
  if (W.floors.some(f => f.level > level && cells.some(([x, z]) => f.gx === x && f.gz === z))) return "erst das oberste Stockwerk";
  const xs = cells.map(c => c[0]), zs = cells.map(c => c[1]);
  const r = { x0: Math.min(...xs), z0: Math.min(...zs), x1: Math.max(...xs) + GRID, z1: Math.max(...zs) + GRID, level, shape, tier: 0 };
  W.roofs = W.roofs.filter(q => q.level !== level || q.x1 <= r.x0 || q.x0 >= r.x1 || q.z1 <= r.z0 || q.z0 >= r.z1);
  W.roofs.push(r);
  return null;
}

function act(ev) {
  const it = ITEMS[S.item].id, hit = hitBuilt();
  if (ev.button === 2) {
    if (!hit) return "";
    snapshot();
    const r = hit.ref;
    for (const k of ["walls", "roofs", "chimneys", "floors"]) { const i = W[k].indexOf(r); if (i >= 0) W[k].splice(i, 1); }
    return "abgebaut";
  }
  if (it === "door" || it === "window") {
    if (!hit || !hit.ref.along) return "auf eine Wand zielen";
    snapshot();
    hit.ref.kind = hit.ref.kind === it ? "wall" : it;
    return "";
  }
  if (it === "hammer") {
    if (!hit || (!hit.ref.along && !hit.ref.shape)) return "auf eine Wand oder ein Dach zielen";
    const tiers = hit.ref.along ? WALL_TIERS : ROOF_TIERS;
    if (hit.ref.tier >= tiers.length - 1) return "schon " + tiers[hit.ref.tier].name;
    snapshot();
    hit.ref.tier++;
    return tiers[hit.ref.tier - 1].name + " → " + tiers[hit.ref.tier].name;
  }
  if (it === "gable" || it === "hip" || it === "shed") {
    if (!hit) return "auf ein Haus zielen";
    snapshot();
    const why = addRoof(hit.ref, it);
    if (why) S.undo.pop();
    return why || "";
  }
  if (it === "chimney") {
    if (!hit || !hit.ref.shape) return "auf ein Dach zielen";
    snapshot();
    W.chimneys.push({ x: hit.point.x, y: hit.point.y - 0.6, z: hit.point.z });
    return "";
  }
  return null;
}

// ---------------------------------------------------------------- input

function show(text) {
  document.getElementById("status").innerHTML = `<b>${ITEMS[S.item].label}</b>${text ? " · " + text : ""}`;
}

function ghostBox(x0, z0, x1, z1, y0, y1) {
  const m = new THREE.Mesh(new THREE.BoxGeometry(x1 - x0, y1 - y0, z1 - z0),
    new THREE.MeshBasicMaterial({ color: 0x3fc9b8, transparent: true, opacity: 0.35, depthWrite: false }));
  m.position.set((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2);
  ghost.add(m);
  const e = new THREE.LineSegments(new THREE.EdgesGeometry(m.geometry), new THREE.LineBasicMaterial({ color: 0xe1c682 }));
  e.position.copy(m.position);
  ghost.add(e);
}

function startLevel() {
  const hit = hitBuilt();
  if (!hit || hit.ref.level === undefined) return 0;
  return hit.ref.gx !== undefined ? hit.ref.level : hit.ref.level + 1;
}

function rect(a, b) {
  const x0 = Math.floor(Math.min(a.x, b.x) / GRID) * GRID, z0 = Math.floor(Math.min(a.z, b.z) / GRID) * GRID;
  const x1 = Math.floor(Math.max(a.x, b.x) / GRID) * GRID + GRID, z1 = Math.floor(Math.max(a.z, b.z) / GRID) * GRID + GRID;
  return [x0, z0, x1, z1];
}

function hover(ev) {
  pointer(ev);
  ghost.clear();
  highlight.visible = false;
  const it = ITEMS[S.item].id, d = S.drag;
  if (d && d.plan) {
    const p = onPlane(d.y);
    if (p) { const [x0, z0, x1, z1] = rect(d.from, p); ghostBox(x0, z0, x1, z1, d.y, d.y + STOREY); d.to = p; }
  } else if (d && d.paint) {
    const p = onPlane(d.y);
    if (p) {
      const [along, ex, ez] = nearestEdge(p), k = along + ex + "," + ez;
      if (!d.keys.has(k) && !wallAt(along, ex, ez, d.level)) { d.keys.add(k); W.walls.push({ along, ex, ez, level: d.level, kind: "wall", tier: 0 }); rebuild(); }
    }
  } else if (it === "plan" || it === "wall") {
    const lvl = startLevel(), p = onPlane(floorY(lvl) - (lvl ? 0 : PLINTH));
    if (p) {
      if (it === "plan") { const [x0, z0, x1, z1] = rect(p, p); ghostBox(x0, z0, x1, z1, floorY(lvl), floorY(lvl) + 0.1); }
      else { const [along, ex, ez] = nearestEdge(p); along === "x" ? ghostBox(ex, ez - 0.1, ex + GRID, ez + 0.1, floorY(lvl), floorY(lvl) + STOREY) : ghostBox(ex - 0.1, ez, ex + 0.1, ez + GRID, floorY(lvl), floorY(lvl) + STOREY); }
    }
  } else {
    const hit = hitBuilt();
    if (hit) { highlight.setFromObject(hit.obj); highlight.visible = true; }
  }
  draw();
}

function bind() {
  canvas.addEventListener("contextmenu", ev => ev.preventDefault());
  canvas.addEventListener("pointermove", hover);
  canvas.addEventListener("pointerdown", ev => {
    pointer(ev);
    const it = ITEMS[S.item].id;
    if (ev.button === 0 && (it === "plan" || it === "wall")) {
      const level = startLevel(), y = it === "plan" ? floorY(level) : floorY(level);
      const p = onPlane(level ? y : 0);
      if (!p) return;
      snapshot();
      S.drag = it === "plan" ? { plan: true, from: p, to: p, y: level ? y : 0 } : { paint: true, level, y: level ? y : 0, keys: new Set() };
      hover(ev);
      return;
    }
    const msg = act(ev);
    rebuild(); hover(ev); show(msg || "");
  });
  window.addEventListener("pointerup", ev => {
    const d = S.drag;
    S.drag = null;
    if (d && d.plan) { const [x0, z0, x1, z1] = rect(d.from, d.to); addStorey(x0, z0, x1, z1); }
    rebuild(); hover(ev);
  });
  canvas.addEventListener("wheel", ev => {
    ev.preventDefault();
    choose((S.item + (ev.deltaY > 0 ? 1 : -1) + ITEMS.length) % ITEMS.length);
    hover(ev);
  }, { passive: false });
  window.addEventListener("keydown", ev => {
    if (ev.key === "q" || ev.key === "Q") { S.yaw -= Math.PI / 2; placeCamera(); draw(); }
    if (ev.key === "e" || ev.key === "E") { S.yaw += Math.PI / 2; placeCamera(); draw(); }
    if ((ev.key === "z" || ev.key === "Z") && S.undo.length) { Object.assign(W, JSON.parse(S.undo.pop())); rebuild(); draw(); }
  });
  document.getElementById("pixel").addEventListener("click", ev => { S.pixel = !S.pixel; ev.target.classList.toggle("on", S.pixel); resize(); draw(); });
  document.getElementById("reset").addEventListener("click", () => { Object.assign(W, { floors: [], walls: [], roofs: [], chimneys: [] }); S.undo = []; seed(); rebuild(); draw(); });
  window.addEventListener("resize", () => { resize(); draw(); });
}

function choose(i) {
  S.item = i;
  document.querySelectorAll("#bar button").forEach((b, k) => b.classList.toggle("on", k === i));
  show("");
}

function buildBar() {
  const bar = document.getElementById("bar");
  bar.innerHTML = ITEMS.map((it, i) => `<button data-i="${i}"><span class="ic">${it.icon}</span><small>${it.label}</small></button>`).join("");
  bar.addEventListener("click", ev => { const b = ev.target.closest("button"); if (b) choose(+b.dataset.i); });
}

// A small farmhouse to start from: 3 x 2 cells, door, windows, a gable roof.
function seed() {
  addStorey(-4, -2, 2, 2);
  wallAt("x", -2, 2, 0).kind = "door";
  wallAt("x", -4, 2, 0).kind = "window";
  wallAt("x", 0, 2, 0).kind = "window";
  addRoof(W.floors[0], "gable");
}

window.__house = { W, S, rebuild, draw, act, addStorey, addRoof, camera, canvas, choose, THREE };

buildBar();
choose(0);
resize();
placeCamera();
bind();
loadKit().then(() => {
  document.getElementById("loading").remove();
  seed();
  rebuild();
  draw();
}).catch(err => { document.getElementById("loading").textContent = "Module konnten nicht geladen werden: " + err; });
