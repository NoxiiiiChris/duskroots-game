// Pixel surface of the energy tree prototype: hard-edged drawing (no anti-aliasing), the
// Dämmerkodex 5x7 pixel font and the C+ colour ramp (a port of world_props.ramp; its numbers
// come from the build, D.ramp). One surface pixel is one page texel.
'use strict';

class Surface {
  constructor(w, h) {
    this.w = w; this.h = h;
    this.rgba = new Uint8ClampedArray(w * h * 4);
    this.glow = new Uint8Array(w * h);   // 1 where the pixel is rift energy (the bloom layer)
    this.glowing = false;
  }
  px(x, y, c) {
    if (x < 0 || y < 0 || x >= this.w || y >= this.h) return;
    const i = (y * this.w + x) * 4;
    this.rgba[i] = c[0]; this.rgba[i + 1] = c[1]; this.rgba[i + 2] = c[2]; this.rgba[i + 3] = 255;
    this.glow[y * this.w + x] = this.glowing ? 1 : 0;
  }
  // Draws with fn while marking the pixels as glowing.
  lit(fn) { this.glowing = true; fn(); this.glowing = false; }
  rect(x0, y0, x1, y1, c) { for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) this.px(x, y, c); }
  frame(x0, y0, x1, y1, c) {
    for (let x = x0; x <= x1; x++) { this.px(x, y0, c); this.px(x, y1, c); }
    for (let y = y0; y <= y1; y++) { this.px(x0, y, c); this.px(x1, y, c); }
  }
  // Pixels of the line a -> b (Bresenham), in order.
  static path(a, b) {
    let [x, y] = a; const [x1, y1] = b, dx = Math.abs(x1 - x), dy = -Math.abs(y1 - y);
    const sx = x < x1 ? 1 : -1, sy = y < y1 ? 1 : -1, out = [];
    for (let err = dx + dy; ; ) {
      out.push([x, y]);
      if (x === x1 && y === y1) return out;
      const e2 = 2 * err;
      if (e2 >= dy) { err += dy; x += sx; }
      if (e2 <= dx) { err += dx; y += sy; }
    }
  }
  line(a, b, c) { for (const [x, y] of Surface.path(a, b)) this.px(x, y, c); }
  dotted(a, b, c, step) { Surface.path(a, b).forEach(([x, y], k) => { if (k % step === 0) this.px(x, y, c); }); }
  // Filled convex or concave polygon (even-odd scanline) with integer corners.
  polygon(pts, c) {
    const ys = pts.map(p => p[1]);
    for (let y = Math.min(...ys); y <= Math.max(...ys); y++) {
      const xs = [];
      for (let k = 0; k < pts.length; k++) {
        const [ax, ay] = pts[k], [bx, by] = pts[(k + 1) % pts.length];
        if ((ay <= y && by > y) || (by <= y && ay > y)) xs.push(ax + (y - ay) * (bx - ax) / (by - ay));
      }
      xs.sort((p, q) => p - q);
      for (let k = 0; k + 1 < xs.length; k += 2) for (let x = Math.ceil(xs[k]); x <= Math.floor(xs[k + 1]); x++) this.px(x, y, c);
    }
    for (let k = 0; k < pts.length; k++) this.line(pts[k], pts[(k + 1) % pts.length], c);
  }
  diamond(cx, cy, h, c) { for (let dy = -h; dy <= h; dy++) for (let dx = -(h - Math.abs(dy)); dx <= h - Math.abs(dy); dx++) this.px(cx + dx, cy + dy, c); }
  disc(cx, cy, r, c) {
    for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) if (dx * dx + dy * dy <= r * r + r * 0.5) this.px(cx + dx, cy + dy, c);
  }
  circle(cx, cy, r, c) {
    for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) {
      const d = dx * dx + dy * dy;
      if (d <= r * r + r * 0.5 && d > (r - 1) * (r - 1) + (r - 1) * 0.5) this.px(cx + dx, cy + dy, c);
    }
  }
  // A pattern of rows: every character with a colour in `colours` is drawn.
  stamp(x, y, rows, colours) {
    rows.forEach((row, j) => { for (let i = 0; i < row.length; i++) { const c = colours[row[i]]; if (c) this.px(x + i, y + j, c); } });
  }
  blit(src, x, y, scale = 1) {
    for (let j = 0; j < src.h * scale; j++) for (let i = 0; i < src.w * scale; i++) {
      const k = ((j / scale | 0) * src.w + (i / scale | 0)) * 4;
      if (!src.rgba[k + 3]) continue;
      this.glowing = src.glow[k / 4] === 1;   // the copy keeps the source's energy pixels
      this.px(x + i, y + j, [src.rgba[k], src.rgba[k + 1], src.rgba[k + 2]]);
    }
    this.glowing = false;
  }
}

const Font = {
  expand(text) { return String(text).toUpperCase().replace(/ß/g, 'SS'); },
  // runes: letters and digits in the codex's rune script (things not yet discovered)
  glyph(ch, runes) {
    if (ch === ' ') return null;
    if (runes && /[A-Z0-9ÄÖÜ]/.test(ch)) return D.font.runes[ch.codePointAt(0) % D.font.runes.length];
    return D.font.glyphs[ch] || D.font.glyphs['?'];
  },
  width(text, runes = false) {
    let w = 0;
    for (const ch of Font.expand(text)) { const g = Font.glyph(ch, runes); w += (g ? g[0].length : D.font.spaceW) + D.font.spacing; }
    return Math.max(0, w - D.font.spacing);
  },
  draw(s, x, y, text, c, runes = false) {
    for (const ch of Font.expand(text)) {
      const g = Font.glyph(ch, runes);
      if (!g) { x += D.font.spaceW + D.font.spacing; continue; }
      s.stamp(x, y, g, {X: c});
      x += g[0].length + D.font.spacing;
    }
  },
  wrap(text, width, runes = false) {
    const lines = []; let line = '';
    for (const word of text.split(' ')) {
      const test = (line + ' ' + word).trim();
      if (Font.width(test, runes) <= width) line = test; else { if (line) lines.push(line); line = word; }
    }
    return lines.concat([line]);
  },
};

const Colour = {
  hsv([r, g, b]) {
    r /= 255; g /= 255; b /= 255;
    const max = Math.max(r, g, b), d = max - Math.min(r, g, b);
    let h = 0;
    if (d) h = max === r ? ((g - b) / d + 6) % 6 : max === g ? (b - r) / d + 2 : (r - g) / d + 4;
    return [h / 6, max ? d / max : 0, max];
  },
  rgb([h, s, v]) {
    const i = Math.floor(h * 6), f = h * 6 - i, p = v * (1 - s), q = v * (1 - f * s), t = v * (1 - (1 - f) * s);
    return [[v, t, p], [q, v, p], [p, v, t], [p, q, v], [t, p, v], [v, p, q]][i % 6].map(c => Colour.round(c * 255));
  },
  // Python's round(): halves go to the even number (world_props.shift rounds this way).
  round(v) { const r = Math.round(v); return Math.abs(v % 1) === 0.5 && r % 2 ? r - 1 : r; },
  // world_props.shift: hue towards `hueTo` by `amount`, value scaled, saturation added.
  shift(c, [hueTo, amount, valueMul, satAdd]) {
    let [h, s, v] = Colour.hsv(c);
    h = ((h + (((hueTo - h + 0.5) % 1 + 1) % 1 - 0.5) * amount) % 1 + 1) % 1;
    return Colour.rgb([h, Math.min(1, Math.max(0, s + satAdd)), Math.min(1, Math.max(0, v * valueMul))]);
  },
  cache: new Map(),
  // Five tones, dark to light: line, deep, shadow, base, light.
  ramp(c) {
    const key = c[0] << 16 | c[1] << 8 | c[2];
    if (!Colour.cache.has(key)) Colour.cache.set(key, D.ramp.map(step => step ? Colour.shift(c, step) : c.slice(0, 3)));
    return Colour.cache.get(key);
  },
  mix(a, b, t) { return a.map((v, k) => Math.round(v + (b[k] - v) * t)); },
};

// Stable noise in [0, 1) from two integers and a salt (a small integer hash).
function noise(x, y, salt) {
  let h = (x * 374761393 + y * 668265263 + salt * 2147483647) | 0;
  h = Math.imul(h ^ (h >>> 13), 1274126177);
  return ((h ^ (h >>> 16)) >>> 0) / 4294967296;
}
