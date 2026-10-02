import { contrast } from "@remotion/effects/contrast";
import { exposure } from "@remotion/effects/exposure";
import { glow } from "@remotion/effects/glow";
import { noise } from "@remotion/effects/noise";
import { saturation } from "@remotion/effects/saturation";
import { tint } from "@remotion/effects/tint";
import { vignette } from "@remotion/effects/vignette";
import { EffectsProp, interpolateColors } from "remotion";

/**
 * A colour grade for captured game frames (post-processing in the edit):
 * exposure (stops), contrast, saturation, a colour wash (tint), bloom on bright pixels
 * (glow above a luminance threshold: rift lines, lava cracks, water spray), vignette and a
 * fine animated film grain. `to` values blend in over the shot (light changes, e.g. dusk).
 */
export type Grade = {
  exposure: number;
  contrast: number;
  saturation: number;
  tint: [string, number];
  bloom: { threshold: number; intensity: number; radius: number; color?: string };
  vignette: number;
  to?: Partial<Pick<Grade, "exposure" | "tint">>;
};

/** Film grain strength and the vignette's shape. */
const GRAIN = 0.035;
const VIGNETTE_SHAPE = { radius: 0.6, feather: 0.5 };

const mix = (a: number, b: number, t: number) => a + (b - a) * t;

/** The effect chain of a grade at progress `t` (0..1 through the shot) on output frame `frame`. */
export const gradeEffects = (grade: Grade, t: number, frame: number): EffectsProp => {
  const stops = grade.to?.exposure !== undefined ? mix(grade.exposure, grade.to.exposure, t) : grade.exposure;
  const [color, amount] = grade.to?.tint && t > 0.5 ? grade.to.tint : grade.tint;
  const washAmount = grade.to?.tint ? Math.abs(t - 0.5) * 2 * amount : amount;
  return [
    exposure({ stops }),
    contrast({ amount: grade.contrast }),
    saturation({ amount: grade.saturation }),
    tint({ color, amount: washAmount }),
    glow({ ...grade.bloom }),
    vignette({ amount: grade.vignette, ...VIGNETTE_SHAPE }),
    noise({ amount: GRAIN, seed: frame % 97 }),
  ];
};

/** A grade between `a` and `b` at `t` (0..1): numbers and the wash blend, the bloom is `a`'s until halfway. */
export const blendGrade = (a: Grade, b: Grade, t: number): Grade => ({
  exposure: mix(a.exposure, b.exposure, t),
  contrast: mix(a.contrast, b.contrast, t),
  saturation: mix(a.saturation, b.saturation, t),
  tint: [interpolateColors(t, [0, 1], [a.tint[0], b.tint[0]]), mix(a.tint[1], b.tint[1], t)],
  bloom: {
    threshold: mix(a.bloom.threshold, b.bloom.threshold, t),
    intensity: mix(a.bloom.intensity, b.bloom.intensity, t),
    radius: mix(a.bloom.radius, b.bloom.radius, t),
    color: t < 0.5 ? a.bloom.color : b.bloom.color,
  },
  vignette: mix(a.vignette, b.vignette, t),
});
