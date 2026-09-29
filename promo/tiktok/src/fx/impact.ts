import { random } from "remotion";

/** A hit on the beat: punch zoom, shake, flash and blur that decay over `decay` frames. */
export type Impact = { at: number; strength: number; decay: number };

/** 1 at the hit, easing to 0 after `decay` frames (0 before the hit). */
export const impactLevel = (frame: number, impacts: Impact[]) =>
  impacts.reduce((sum, i) => {
    const t = frame - i.at;
    if (t < 0 || t > i.decay) return sum;
    return sum + i.strength * Math.pow(1 - t / i.decay, 2);
  }, 0);

/** Deterministic camera shake in px for the current impact level. */
export const shake = (frame: number, level: number, maxPx: number) => ({
  x: (random(`shake-x-${frame}`) - 0.5) * 2 * maxPx * level,
  y: (random(`shake-y-${frame}`) - 0.5) * 2 * maxPx * level,
});
