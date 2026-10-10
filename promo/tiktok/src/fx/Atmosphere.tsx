import { AbsoluteFill, interpolate, random, useCurrentFrame, useVideoConfig } from "remotion";

/**
 * Cinematic layers drawn over the captured game frames (clip 05). Everything that
 * moves on screen is square pixels at the footage's texel size, so the overlays read
 * as part of the pixel world; only light (rays, haze, bloom) is soft.
 */

/** Screen pixels per game texel at the 3x shots (Rifthollow at 11.33 m ortho). */
export const TEXEL_PX = 3;

export type ParticleKind = "motes" | "fireflies" | "embers";

/** Per kind: count, size (texels), colours, drift (px/s), blink. */
const PARTICLES: Record<ParticleKind, { count: number; size: number; colors: string[]; rise: number; sway: number; blink: number }> = {
  motes: { count: 70, size: 1, colors: ["#fff4d6", "#ffe7a8"], rise: 14, sway: 22, blink: 0.25 },
  fireflies: { count: 46, size: 2, colors: ["#d9ff8a", "#a8f06a", "#fff2a0"], rise: 6, sway: 36, blink: 0.9 },
  embers: { count: 60, size: 1, colors: ["#ffb35c", "#ff7a3a", "#ffd88a"], rise: 42, sway: 16, blink: 0.5 },
};

/**
 * Floating pixel particles; `scatter` (0..1) blows them outward and up (the ground tremor).
 * Positions are seeded, so every render of a frame is identical.
 */
export const Particles: React.FC<{ kind: ParticleKind; opacity?: number; seed?: string; scatter?: number }> = ({
  kind,
  opacity = 1,
  seed = kind,
  scatter = 0,
}) => {
  const frame = useCurrentFrame();
  const { fps, width, height } = useVideoConfig();
  const spec = PARTICLES[kind];
  const t = frame / fps;
  const px = spec.size * TEXEL_PX;
  return (
    <AbsoluteFill style={{ opacity, pointerEvents: "none" }}>
      {Array.from({ length: spec.count }, (_, i) => {
        const r = (k: string) => random(`${seed}-${i}-${k}`);
        const x0 = r("x") * width;
        const y0 = r("y") * height;
        const speed = 0.6 + r("s") * 0.8;
        const y = (((y0 - t * spec.rise * speed - scatter * 600 * r("u")) % height) + height) % height;
        const x = x0 + Math.sin(t * (0.4 + r("w")) + r("p") * 6.28) * spec.sway + scatter * (r("d") - 0.5) * 900;
        const pulse = 1 - spec.blink * (0.5 + 0.5 * Math.sin(t * (1.2 + r("b") * 2) + r("q") * 6.28));
        const color = spec.colors[Math.floor(r("c") * spec.colors.length)];
        return (
          <div
            key={i}
            style={{
              position: "absolute",
              left: Math.round(x / TEXEL_PX) * TEXEL_PX,
              top: Math.round(y / TEXEL_PX) * TEXEL_PX,
              width: px,
              height: px,
              background: color,
              opacity: pulse,
              boxShadow: kind === "motes" ? undefined : `0 0 ${px * 3}px ${color}`,
            }}
          />
        );
      })}
    </AbsoluteFill>
  );
};

/** Soft light shafts from the top corner (dawn and morning), slowly breathing. */
export const LightRays: React.FC<{ color?: string; strength?: number; from?: "left" | "right" }> = ({
  color = "255,214,150",
  strength = 0.35,
  from = "right",
}) => {
  const frame = useCurrentFrame();
  const breathe = 0.85 + 0.15 * Math.sin(frame / 55);
  const angle = from === "right" ? 205 : 155;
  const stripes = [0, 9, 17, 30, 41].map((o, i) => {
    const a = strength * breathe * (i % 2 ? 0.55 : 1);
    return `linear-gradient(${angle + o * 0.4}deg, rgba(${color},0) ${20 + o}%, rgba(${color},${a}) ${24 + o}%, rgba(${color},0) ${29 + o}%)`;
  });
  return (
    <AbsoluteFill
      style={{
        backgroundImage: stripes.join(","),
        mixBlendMode: "screen",
        maskImage: `linear-gradient(${from === "right" ? 225 : 135}deg, black 0%, transparent 75%)`,
        pointerEvents: "none",
      }}
    />
  );
};

/** Low haze band (fog over the ground) in a colour, drifting sideways. */
export const Haze: React.FC<{ color: string; strength?: number; top?: number }> = ({ color, strength = 0.35, top = 0.55 }) => {
  const frame = useCurrentFrame();
  const drift = Math.sin(frame / 240) * 4;
  return (
    <AbsoluteFill
      style={{
        background: `linear-gradient(180deg, transparent ${top * 100 - 20}%, ${color} ${top * 100 + 15 + drift}%, transparent 100%)`,
        opacity: strength,
        mixBlendMode: "screen",
        pointerEvents: "none",
      }}
    />
  );
};

/** A radial bloom (the rift's breath, the crystal): position in 0..1, radius in px. */
export const Bloom: React.FC<{ x: number; y: number; radius: number; color: string; strength: number }> = ({
  x, y, radius, color, strength,
}) => (
  <AbsoluteFill
    style={{
      background: `radial-gradient(circle ${radius}px at ${x * 100}% ${y * 100}%, ${color} 0%, transparent 100%)`,
      opacity: strength,
      mixBlendMode: "screen",
      pointerEvents: "none",
    }}
  />
);

/** Cinematic bars; `open` 0..1 slides them away (the end card). */
export const Letterbox: React.FC<{ size: number; open: number }> = ({ size, open }) => {
  const h = Math.round(size * (1 - open));
  const bar = { position: "absolute" as const, left: 0, right: 0, height: h, background: "#000" };
  return (
    <AbsoluteFill style={{ pointerEvents: "none" }}>
      <div style={{ ...bar, top: 0 }} />
      <div style={{ ...bar, bottom: 0 }} />
    </AbsoluteFill>
  );
};

/** A short full-frame flash (hits, the rift's breath). */
export const Flash: React.FC<{ at: number; length: number; color: string; peak?: number }> = ({ at, length, color, peak = 0.8 }) => {
  const frame = useCurrentFrame();
  if (frame < at || frame > at + length) return null;
  const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;
  return (
    <AbsoluteFill
      style={{
        background: color,
        opacity: interpolate(frame, [at, at + 2, at + length], [0, peak, 0], clamp),
        mixBlendMode: "screen",
        pointerEvents: "none",
      }}
    />
  );
};

/** Camera shake offset (px) for a tremor between `from` and `to` frames. */
export const shake = (frame: number, from: number, to: number, amplitude: number): string => {
  if (frame < from || frame > to) return "0px 0px";
  const env = Math.sin(((frame - from) / (to - from)) * Math.PI);
  const x = (random(`sx${frame}`) - 0.5) * 2 * amplitude * env;
  const y = (random(`sy${frame}`) - 0.5) * 2 * amplitude * env;
  return `${Math.round(x / TEXEL_PX) * TEXEL_PX}px ${Math.round(y / TEXEL_PX) * TEXEL_PX}px`;
};

/** A blow that shakes the picture: its frame, the first swing (px) and how long it rings (frames). */
export type Impact = { at: number; amplitude: number; length: number };

/** How hard the impacts still ring on a frame (px): each decays from its amplitude to nothing. */
export const impactEnergy = (frame: number, impacts: Impact[]): number =>
  impacts.reduce((sum, hit) => {
    const k = (frame - hit.at) / hit.length;
    return k < 0 || k > 1 ? sum : sum + hit.amplitude * (1 - k) ** 2;
  }, 0);

/** Camera shake offset (px) from impacts as numbers, snapped to `texel` screen pixels. */
export const impactOffset = (frame: number, impacts: Impact[], texel: number = TEXEL_PX): [number, number] => {
  const energy = impactEnergy(frame, impacts);
  const snap = (axis: string) => Math.round(((random(`${axis}${frame}`) - 0.5) * 2 * energy) / texel) * texel;
  return [snap("ix"), snap("iy")];
};

/** Camera shake offset (px) from impacts, snapped to texels. */
export const impactShake = (frame: number, impacts: Impact[]): string => {
  const [x, y] = impactOffset(frame, impacts);
  return `${x}px ${y}px`;
};
