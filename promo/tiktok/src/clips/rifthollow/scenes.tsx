import { AbsoluteFill, CanvasImage, Easing, Img, interpolate, staticFile, useCurrentFrame, useVideoConfig } from "remotion";
import { COLORS, PIXEL_FONT, pixelOutline } from "../../brand";
import { Bloom, Particles, shake } from "../../fx/Atmosphere";
import { Footage } from "../../Footage";
import { GRADES, gradeEffects } from "./grade";
import { FORCES } from "./plan";

/** A captured shot: its frame count and the frames of its beats (events.json). */
export type Shot = { frames: number; marks: Record<string, number> };

export const shotFolder = (shot: string) => `footage/rifthollow_${shot}`;

const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;

/** Slow push-in over a shot (scale gain). */
const PUSH = 0.05;

/**
 * One graded shot. The source frame follows the output 1:1 from an anchor: output second
 * `anchorAt` (scene-local) shows the shot's beat `anchorMark` (+ `anchorOffset` frames);
 * before the first and after the last captured frame the picture holds.
 */
export const ShotView: React.FC<{
  shot: string;
  data: Shot;
  duration: number;
  anchorAt?: number;
  anchorMark?: string;
  anchorOffset?: number;
  grade?: string;
  shakeFrom?: number;
  shakeTo?: number;
  shakeAmp?: number;
}> = ({ shot, data, duration, anchorAt = 0, anchorMark = "start", anchorOffset = 0, grade, shakeFrom = -1, shakeTo = -1, shakeAmp = 0 }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const anchor = (data.marks[anchorMark] ?? 0) + anchorOffset;
  const source = Math.round(anchor + frame - anchorAt * fps);
  const t = Math.min(1, frame / Math.max(1, duration));
  return (
    <AbsoluteFill style={{ backgroundColor: COLORS.ink }}>
      <AbsoluteFill
        style={{
          scale: interpolate(frame, [0, duration], [1, 1 + PUSH], clamp),
          translate: shake(frame, shakeFrom, shakeTo, shakeAmp),
        }}
      >
        <Footage
          folder={shotFolder(shot)}
          frame={Math.max(0, Math.min(data.frames - 1, source))}
          effects={gradeEffects(GRADES[grade ?? shot], t, frame)}
        />
      </AbsoluteFill>
    </AbsoluteFill>
  );
};

/** Cold open: a rift tears down the black and breathes light (seconds scene-local). */
export const RiftOpen: React.FC<{ tearAt: number; tearFor: number; flareAt: number }> = ({ tearAt, tearFor, flareAt }) => {
  const frame = useCurrentFrame();
  const { fps, width, height } = useVideoConfig();
  const t = frame / fps;
  const draw = interpolate(t, [tearAt, tearAt + tearFor], [0, 1], { ...clamp, easing: Easing.bezier(0.7, 0, 0.3, 1) });
  const flare = interpolate(t, [flareAt, flareAt + 0.5], [0, 1], clamp);
  const breathe = 0.75 + 0.25 * Math.sin(t * 2.4);
  // A jagged vertical crack, fixed shape, drawn top to bottom.
  const points = Array.from({ length: 15 }, (_, i) => {
    const y = height * (0.18 + (i / 14) * 0.64);
    const x = width / 2 + (i % 2 ? 1 : -1) * (18 + ((i * 37) % 41));
    return `${x},${y}`;
  }).join(" ");
  const core = 6 + flare * 26;
  return (
    <AbsoluteFill style={{ backgroundColor: "#040308" }}>
      <Bloom x={0.5} y={0.5} radius={420 + flare * 600} color="#6dff9e" strength={draw * 0.35 * breathe + flare * 0.6} />
      <svg width={width} height={height} style={{ position: "absolute", filter: `drop-shadow(0 0 ${24 + flare * 40}px #7dffa8)` }}>
        <polyline points={points} fill="none" stroke="#7dffa8" strokeWidth={core * 2.2} strokeLinejoin="miter" pathLength={1}
          strokeDasharray={1} strokeDashoffset={1 - draw} opacity={0.55 * breathe} />
        <polyline points={points} fill="none" stroke="#f4fff0" strokeWidth={core} strokeLinejoin="miter" pathLength={1}
          strokeDasharray={1} strokeDashoffset={1 - draw} />
      </svg>
      <Particles kind="motes" seed="rift" opacity={draw * 0.7} />
    </AbsoluteFill>
  );
};

/** The big title word with a rift-green glow and letters settling in. */
export const TitleWord: React.FC<{ text: string; from: number; to: number; size?: number; top?: number; color?: string }> = ({
  text, from, to, size = 150, top = 760, color = COLORS.cream,
}) => {
  const frame = useCurrentFrame();
  if (frame < from || frame > to) return null;
  const k = frame - from;
  const out = to - from;
  return (
    <div
      style={{
        position: "absolute", top, left: 0, right: 0, textAlign: "center",
        fontFamily: PIXEL_FONT,
        // Pixelify Sans has no fi/fl ligature glyphs: keep the letters apart.
        fontVariantLigatures: "none", fontSize: size, color,
        letterSpacing: interpolate(k, [0, 40], [42, 10], { ...clamp, easing: Easing.bezier(0.16, 1, 0.3, 1) }),
        textShadow: `${pixelOutline(Math.round(size / 22))}, 0 0 40px #7dffa8, 0 0 90px #3dcf78`,
        opacity: interpolate(k, [0, 10, out - 14, out], [0, 1, 1, 0], clamp),
        scale: interpolate(k, [0, out], [1.06, 1], clamp),
      }}
    >
      {text}
    </div>
  );
};

/** Pilot frames (s facing) of an Ancient clip: frame durations in ms, played once. */
const SYLVAROTH = {
  emerge: [400, 300, 300, 300, 300, 300, 400, 400, 500, 600],
  resonance_awaken: [600, 400, 400, 500, 300, 300, 600, 500, 700, 700],
  walk_heavy: [400, 400, 400, 400, 400, 400, 400, 400],
  idle_ambient: [500, 500, 500, 500, 500, 500, 500, 500],
};
type AncientClip = keyof typeof SYLVAROTH;
export const clipSeconds = (clip: AncientClip) => SYLVAROTH[clip].reduce((a, b) => a + b, 0) / 1000;

const clipFrame = (clip: AncientClip, seconds: number, loop: boolean) => {
  const total = clipSeconds(clip);
  let t = loop ? seconds % total : Math.min(seconds, total - 0.001);
  for (let i = 0; i < SYLVAROTH[clip].length; i++) {
    t -= SYLVAROTH[clip][i] / 1000;
    if (t < 0) return i;
  }
  return SYLVAROTH[clip].length - 1;
};

/** Sprite scale of the pilot frames (320 px frames, ~6 m tall at the 3x shots). */
const ANCIENT_SCALE = 3;

/**
 * Sylvaroth teaser (placeholder until his game integration lands, then an in-game shot):
 * the crystal pulses under the ground in the dark, he rises, awakens, walks toward the camera.
 * Times in seconds, scene-local.
 */
export const SylvarothTeaser: React.FC<{
  night: Shot;
  riseAt: number;
  walkFor: number;
  from: [number, number];
  to: [number, number];
}> = ({ night, riseAt, walkFor, from, to }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const t = frame / fps;
  const emergeEnd = riseAt + clipSeconds("emerge");
  const awakeEnd = emergeEnd + clipSeconds("resonance_awaken");
  const walkEnd = awakeEnd + walkFor;
  const [clip, local, loop] =
    t < emergeEnd ? (["emerge", t - riseAt, false] as const)
      : t < awakeEnd ? (["resonance_awaken", t - emergeEnd, false] as const)
        : t < walkEnd ? (["walk_heavy", t - awakeEnd, true] as const)
          : (["idle_ambient", t - walkEnd, true] as const);
  const index = clipFrame(clip, Math.max(0, local), loop);
  const walk = interpolate(t, [awakeEnd, walkEnd], [0, 1], clamp);
  const x = from[0] + (to[0] - from[0]) * walk;
  const feet = from[1] + (to[1] - from[1]) * walk;
  const size = 320 * ANCIENT_SCALE;
  const beat = (t % 1.2) / 1.2;
  const pulse = t < riseAt + 1 ? Math.max(0, 1 - beat * 3) : 0;
  const reveal = interpolate(t, [riseAt, awakeEnd], [0.25, 0.7], clamp);
  const flare = interpolate(t, [emergeEnd + 1.2, emergeEnd + 1.6, emergeEnd + 2.6], [0, 1, 0.35], clamp);
  const pad = (n: number) => String(n).padStart(3, "0");
  const fx = clip === "emerge" || clip === "resonance_awaken";
  return (
    <AbsoluteFill style={{ backgroundColor: "#020204" }}>
      <AbsoluteFill style={{ opacity: interpolate(t, [riseAt - 0.5, riseAt + 1.5], [0, 1], clamp), translate: shake(frame, Math.round(riseAt * fps), Math.round(emergeEnd * fps), 12) }}>
        <Footage folder={shotFolder("night")} frame={night.frames - 1} effects={gradeEffects({ ...GRADES.night, exposure: -1.0 }, 0, frame)} />
        {[`${clip}`, fx ? `${clip}_fx` : ""].filter(Boolean).map((layer) => (
          <CanvasImage
            key={layer}
            src={staticFile(`footage/sylvaroth_pilot/${layer}/sylvaroth_${clip}${layer.endsWith("_fx") ? "_fx" : ""}_s_${pad(index)}.png`)}
            style={{
              position: "absolute", width: size, height: size, left: x - size / 2, top: feet - size * 0.86,
              imageRendering: "pixelated",
              filter: `brightness(${reveal + flare * 0.5}) saturate(0.85) drop-shadow(0 0 ${10 + flare * 30}px #7dffa8)`,
            }}
          />
        ))}
      </AbsoluteFill>
      <Bloom x={from[0] / 1080} y={(feet - 180) / 1920} radius={260} color="#7dffa8" strength={pulse * 0.9 + flare * 0.5} />
      <Particles kind="fireflies" seed="sylvaroth" opacity={interpolate(t, [riseAt, riseAt + 2], [0, 0.8], clamp)} scatter={interpolate(t, [riseAt, riseAt + 1.5], [0, 1], clamp)} />
    </AbsoluteFill>
  );
};

/** Finale: the eight force runes light up in a circle, one after another (s, scene-local). */
export const RuneCircle: React.FC<{ startAt: number; step: number }> = ({ startAt, step }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const t = frame / fps;
  const radius = 300;
  const scale = 12;
  return (
    <AbsoluteFill style={{ background: "radial-gradient(circle at 50% 46%, #141024 0%, #040308 70%)" }}>
      {FORCES.map((force, i) => {
        const angle = -Math.PI / 2 + (i / FORCES.length) * Math.PI * 2;
        const on = interpolate(t, [startAt + i * step, startAt + i * step + 0.4], [0.12, 1], clamp);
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
