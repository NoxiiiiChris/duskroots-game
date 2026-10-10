import { Easing, interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { COLORS, PIXEL_FONT, pixelOutline, SAFE } from "./brand";

/**
 * One beat caption between `from` and `to` (frames). Entrances:
 * pop (scale up) and whisper (slow fade and a small rise, for quiet moments).
 */
export type Entrance = "pop" | "whisper";

/** Fade lengths (s): the pop's quick one, the whisper's slow in and out. */
const FADE_S = 0.15;
const WHISPER_IN_S = 0.5;
const WHISPER_OUT_S = 0.4;
const WHISPER_RISE_PX = 14;
const WHISPER_OPACITY = 0.95;
const POP_FROM = 0.82;

export const Caption: React.FC<{
  text: string;
  from: number;
  to: number;
  top: number;
  size?: number;
  color?: string;
  entrance?: Entrance;
}> = ({ text, from, to, top, size = 88, color = COLORS.cream, entrance = "pop" }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  if (frame < from || frame >= to) return null;
  const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;
  const fade = Math.round(FADE_S * fps);
  const whisper = entrance === "whisper";
  const fadeIn = whisper ? Math.round(WHISPER_IN_S * fps) : fade;
  const fadeOut = whisper ? Math.round(WHISPER_OUT_S * fps) : fade;
  const peak = whisper ? WHISPER_OPACITY : 1;
  return (
    <div
      style={{
        position: "absolute",
        top,
        left: SAFE.left,
        right: SAFE.right,
        textAlign: "center",
        fontFamily: PIXEL_FONT,
        // Pixelify Sans has no fi/fl ligature glyphs: keep the letters apart.
        fontVariantLigatures: "none",
        // A text may set its own line break ("\n").
        whiteSpace: "pre-line",
        fontSize: size,
        lineHeight: 1.12,
        color,
        textShadow: pixelOutline(Math.max(3, Math.round(size / 22))),
        opacity: interpolate(frame, [from, from + fadeIn, to - fadeOut, to], [0, peak, peak, 0], clamp),
        scale: whisper
          ? 1
          : interpolate(frame, [from, from + fade * 2], [POP_FROM, 1], {
              ...clamp,
              easing: Easing.bezier(0.34, 1.56, 0.64, 1),
            }),
        translate: whisper
          ? interpolate(frame, [from, from + fadeIn * 1.3], [`0px ${WHISPER_RISE_PX}px`, "0px 0px"], {
              ...clamp,
              easing: Easing.bezier(0.16, 1, 0.3, 1),
            })
          : undefined,
      }}
    >
      {text}
    </div>
  );
};

const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;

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
