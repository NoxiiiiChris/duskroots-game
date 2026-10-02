import { Grade } from "../../fx/grade";

/** The trailer's colour grade per shot (clip 05); the effect chain is fx/grade.ts. */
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
