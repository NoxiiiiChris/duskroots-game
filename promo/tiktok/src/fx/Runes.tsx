import { AbsoluteFill, Img, interpolate, staticFile, useCurrentFrame, useVideoConfig } from "remotion";
import { Particles } from "./Atmosphere";

/** Force runes of the finale, in the order of the Ancients (public/runes, tools/rune_glyphs.py). */
export const FORCES = ["nature", "earth", "water", "flame", "frost", "sun", "moon", "star"] as const;

/** Rune opacity before it lights up, and of a rune that stays asleep. */
const RUNE_DIM = 0.12;
const RUNE_ASLEEP = 0.3;

const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;

/**
 * The eight force runes in a circle, lighting up one after another (s, scene-local);
 * runes outside `lit` only stir (the Ancients still asleep).
 */
export const RuneCircle: React.FC<{ startAt: number; step: number; lit?: readonly string[] }> = ({ startAt, step, lit = FORCES }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const t = frame / fps;
  const radius = 300;
  const scale = 12;
  return (
    <AbsoluteFill style={{ background: "radial-gradient(circle at 50% 46%, #141024 0%, #040308 70%)" }}>
      {FORCES.map((force, i) => {
        const angle = -Math.PI / 2 + (i / FORCES.length) * Math.PI * 2;
        const on = interpolate(t, [startAt + i * step, startAt + i * step + 0.4], [RUNE_DIM, lit.includes(force) ? 1 : RUNE_ASLEEP], clamp);
        return (
          <Img
            key={force}
            src={staticFile(`runes/${force}.png`)}
            style={{
              position: "absolute", width: 7 * scale, height: 9 * scale,
              left: 540 + Math.cos(angle) * radius - 3.5 * scale, top: 880 + Math.sin(angle) * radius - 4.5 * scale,
              imageRendering: "pixelated", opacity: on,
              filter: `drop-shadow(0 0 ${on * 22}px rgba(255,255,255,${on * 0.5}))`,
            }}
          />
        );
      })}
      <Particles kind="motes" seed="runes" opacity={0.5} />
    </AbsoluteFill>
  );
};
