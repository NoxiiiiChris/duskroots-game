// Concept icons for spells and focus forms, drawn in code as 20x20 pixel art
// (no art exists yet). Look after the user's references: a round core with a
// highlight and a trail of pixel clumps, one tonal ramp per element, a dark
// outline. Spells are recoloured by the element chosen in the wheel; focus
// forms keep the rift ramp.

const RAMPS = { // dark, mid, light, highlight
  rift: ["#0f4a4a", "#1f8c8c", "#3fc9b8", "#c8fff4"],
  nature: ["#1f5a34", "#3fa650", "#8fe07a", "#e6ffd0"],
  earth: ["#4a3220", "#8a5c34", "#c89a5a", "#f2dcae"],
  water: ["#1c3f7a", "#2f7fd0", "#6fc0f0", "#dff6ff"],
  flame: ["#7a2a14", "#d9602a", "#f6a53c", "#ffe9a8"],
  frost: ["#2a4a78", "#6fa8d8", "#b4e0f6", "#ffffff"],
};
const ICON_PX = 20, ICON_OUTLINE = "#0a0e1a", EMPTY = -1;

class PixelIcon {
  constructor() { this.cells = Array.from({ length: ICON_PX }, () => new Array(ICON_PX).fill(EMPTY)); }
  set(x, y, tone) {
    x = Math.round(x); y = Math.round(y);
    if (x >= 0 && y >= 0 && x < ICON_PX && y < ICON_PX) this.cells[y][x] = tone;
  }
  each(fn) { for (let y = 0; y < ICON_PX; y++) for (let x = 0; x < ICON_PX; x++) fn(x, y); }
  // Shaded sphere: dark rim, highlight towards the upper left.
  orb(cx, cy, r) {
    this.each((x, y) => {
      const d = Math.hypot(x - cx, y - cy);
      if (d > r) return;
      const h = Math.hypot(x - (cx - r * 0.4), y - (cy - r * 0.4));
      this.set(x, y, d > r - 1 ? 0 : h < r * 0.3 ? 3 : h < r * 0.8 ? 2 : 1);
    });
  }
  blob(cx, cy, r, tone) { this.each((x, y) => { if (Math.hypot(x - cx, y - cy) <= r) this.set(x, y, tone); }); }
  line(x0, y0, x1, y1, tone) {
    const n = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0), 1);
    for (let i = 0; i <= n; i++) this.set(x0 + ((x1 - x0) * i) / n, y0 + ((y1 - y0) * i) / n, tone);
  }
  arc(cx, cy, r, tone, from = 0, to = 360, step = 4) {
    for (let a = from; a <= to; a += step) this.set(cx + Math.cos(a * DEG) * r, cy + Math.sin(a * DEG) * r, tone);
  }
  shardAt(cx, cy, r) {
    this.each((x, y) => {
      const dx = x - cx, dy = y - cy;
      if (Math.abs(dx) / (r * 0.6) + Math.abs(dy) / r <= 1) this.set(x, y, dx < 0 ? 3 : dx === 0 ? 2 : 1);
    });
  }
}

const MOTIFS = {
  // Burst: a projectile, core in front, clumps trailing behind.
  bolt(p) {
    p.blob(7, 11, 2.5, 1); p.blob(4, 9, 1.5, 0);
    [[2, 12, 1], [1, 8, 0], [5, 14, 0], [8, 7, 2]].forEach((s) => p.set(...s));
    p.orb(13, 9, 5);
  },
  // Force: an impact, rays out of a core inside a broken shock ring.
  force(p) {
    for (let k = 0; k < 4; k++) p.arc(10, 10, 8.5, 1, k * 90 + 20, k * 90 + 70);
    for (let k = 0; k < 8; k++) {
      const c = Math.cos(k * 45 * DEG), s = Math.sin(k * 45 * DEG), len = k % 2 ? 5.5 : 7;
      p.line(10 + c * 3, 10 + s * 3, 10 + c * len, 10 + s * len, k % 2 ? 2 : 3);
    }
    p.orb(10, 10, 3);
  },
  // Drawing: a drawn span of rift energy between two anchors.
  bridge(p) {
    for (let x = 2; x <= 17; x++) {
      const y = 14 - Math.round(6 * Math.sin(((x - 2) / 15) * Math.PI));
      p.set(x, y, 2); p.set(x, y + 1, 1);
      if (x % 4 === 1) { p.set(x, y + 2, 0); p.set(x, y + 3, 0); }
    }
    p.orb(2, 14, 2); p.orb(17, 14, 2);
  },
  // Aura: a ring round the player with two wing strokes.
  aura(p) {
    p.arc(10, 10, 8, 1); p.arc(10, 10, 6, 2, 190, 350);
    p.line(5, 12, 10, 8, 3); p.line(10, 8, 15, 12, 3);
    p.line(7, 15, 10, 12, 2); p.line(10, 12, 13, 15, 2);
  },
  shield(p) {
    for (let y = 3; y <= 16; y++) {
      const half = y < 10 ? 6 : 6 - (y - 10);
      for (let x = 10 - half; x <= 10 + half; x++) {
        const edge = x === 10 - half || x === 10 + half || y === 3;
        p.set(x, y, edge ? 0 : x < 10 ? 2 : 1);
      }
    }
    p.line(10, 4, 8, 8, 3); p.line(8, 8, 11, 11, 3); p.line(11, 11, 9, 15, 3);
  },
  // Blade: one crescent slash, bright on its inner edge.
  blade(p) {
    p.each((x, y) => {
      const d = Math.hypot(x - 7, y - 13), a = Math.atan2(y - 13, x - 7) / DEG;
      if (a < -100 || a > 10) return;
      const width = 3.2 * Math.sin((Math.PI * (a + 100)) / 110);
      if (d >= 8 && d < 8 + width) p.set(x, y, d < 9 ? 3 : d < 10 ? 2 : 1);
    });
    [[3, 16, 0], [5, 17, 1], [1, 14, 0]].forEach((s) => p.set(...s));
  },
  thread(p) {
    for (let x = 3; x <= 16; x++) {
      const y = 10 + 4 * Math.sin(((x - 3) / 13) * 2 * Math.PI);
      p.set(x, y, 2); p.set(x, y + 1, 1);
    }
    p.orb(3, 10, 2); p.orb(16, 10, 2);
  },
  shard(p) {
    [[3, 16, 0], [5, 14, 1], [2, 12, 0], [9, 16, 0], [6, 17, 1]].forEach((s) => p.set(...s));
    p.shardAt(13, 6, 4); p.shardAt(7, 10, 3); p.shardAt(14, 14, 3);
  },
  // An empty spell slot.
  slot(p) { p.arc(10, 10, 6, 0, 0, 360, 24); },
};

const spellIconCache = new Map();
function spellIcon(motif, ramp) {
  const key = `${motif}:${ramp}`;
  let canvas = spellIconCache.get(key);
  if (canvas) return canvas;
  const icon = new PixelIcon();
  MOTIFS[motif](icon);
  canvas = document.createElement("canvas");
  canvas.width = canvas.height = ICON_PX;
  const ctx = canvas.getContext("2d");
  const filled = (x, y) => x >= 0 && y >= 0 && x < ICON_PX && y < ICON_PX && icon.cells[y][x] !== EMPTY;
  icon.each((x, y) => {
    const tone = icon.cells[y][x];
    if (tone !== EMPTY) ctx.fillStyle = RAMPS[ramp][tone];
    else if (filled(x - 1, y) || filled(x + 1, y) || filled(x, y - 1) || filled(x, y + 1)) ctx.fillStyle = ICON_OUTLINE;
    else return;
    ctx.fillRect(x, y, 1, 1);
  });
  spellIconCache.set(key, canvas);
  return canvas;
}
