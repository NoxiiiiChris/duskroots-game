import { contrast } from "@remotion/effects/contrast";
import { exposure } from "@remotion/effects/exposure";
import { glow } from "@remotion/effects/glow";
import { noise } from "@remotion/effects/noise";
import { saturation } from "@remotion/effects/saturation";
import { tint } from "@remotion/effects/tint";
import { vignette } from "@remotion/effects/vignette";
import { EffectsProp } from "remotion";

/**
 * The trailer's colour grade per shot (post-processing on the captured frames, clip 05):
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

export const GRADES: Record<string, Grade> = {
  // Dawn over the falls: warm wash, soft bloom on the spray.
  establish: { exposure: -0.05, contrast: 1.08, saturation: 0.95, tint: ["#ff9f6a", 0.12], bloom: { threshold: 0.78, intensity: 0.6, radius: 28 }, vignette: 0.45 },
  // Night ash: deep blue, the lava veins bloom orange.
  veins: { exposure: -0.35, contrast: 1.18, saturation: 1.05, tint: ["#1b2a70", 0.16], bloom: { threshold: 0.5, intensity: 1.4, radius: 24, color: "#ff9a4a" }, vignette: 0.6 },
  // Sunrise while he wakes: cool and dim to warm.
  wake: { exposure: -0.3, contrast: 1.08, saturation: 0.9, tint: ["#6f7fd0", 0.16], bloom: { threshold: 0.7, intensity: 0.9, radius: 22, color: "#b8ff9a" }, vignette: 0.55, to: { exposure: 0.02, tint: ["#ffb27a", 0.12] } },
  walk: { exposure: 0.02, contrast: 1.06, saturation: 1.0, tint: ["#ffc98a", 0.1], bloom: { threshold: 0.8, intensity: 0.5, radius: 26 }, vignette: 0.45 },
  // Montage: punchier.
  stone: { exposure: 0, contrast: 1.14, saturation: 1.02, tint: ["#ffd9a8", 0.06], bloom: { threshold: 0.72, intensity: 0.9, radius: 20, color: "#b8ff9a" }, vignette: 0.5 },
  water: { exposure: 0, contrast: 1.12, saturation: 1.05, tint: ["#a8d8ff", 0.08], bloom: { threshold: 0.75, intensity: 0.8, radius: 24 }, vignette: 0.5 },
  root: { exposure: 0, contrast: 1.12, saturation: 1.05, tint: ["#d8ffb0", 0.06], bloom: { threshold: 0.8, intensity: 0.6, radius: 22 }, vignette: 0.5 },
  ash: { exposure: -0.1, contrast: 1.16, saturation: 1.05, tint: ["#ff8a5a", 0.1], bloom: { threshold: 0.55, intensity: 1.2, radius: 22, color: "#ff9a4a" }, vignette: 0.55 },
  // Dusk into night at the falls.
  dusk: { exposure: -0.05, contrast: 1.1, saturation: 1.0, tint: ["#ff7a4a", 0.2], bloom: { threshold: 0.7, intensity: 0.9, radius: 26 }, vignette: 0.55, to: { exposure: -0.55, tint: ["#2a2f80", 0.26] } },
  // Night grove: blue-green, his rift lines and the fireflies bloom.
  night: { exposure: -0.5, contrast: 1.15, saturation: 0.95, tint: ["#0f2250", 0.26], bloom: { threshold: 0.45, intensity: 1.3, radius: 22, color: "#b8ff9a" }, vignette: 0.65 },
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
