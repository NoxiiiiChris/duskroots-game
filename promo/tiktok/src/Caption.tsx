import { Easing, interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { COLORS, PIXEL_FONT, pixelOutline, SAFE } from "./brand";

/**
 * One beat caption between `from` and `to` (frames). Entrances:
 * pop (scale up), slam (drops in from large, for hits), type (typewriter),
 * whisper (slow fade and a small rise, for quiet clips).
 */
export type Entrance = "pop" | "slam" | "type" | "whisper";

const TYPE_FRAMES_PER_CHAR = 2;
/** Fade lengths (s): the usual quick one, the slam's snap, the whisper's slow in and out. */
const FADE_S = 0.15;
const SLAM_IN_FRAMES = 3;
const WHISPER_IN_S = 0.5;
const WHISPER_OUT_S = 0.4;
const WHISPER_RISE_PX = 14;
const WHISPER_OPACITY = 0.95;
const POP_FROM = 0.82;
const SLAM_FROM = 1.9;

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
  const fadeIn = whisper ? Math.round(WHISPER_IN_S * fps) : entrance === "slam" ? SLAM_IN_FRAMES : fade;
  const fadeOut = whisper ? Math.round(WHISPER_OUT_S * fps) : fade;
  const peak = whisper ? WHISPER_OPACITY : 1;
  const shown =
    entrance === "type" ? text.slice(0, Math.floor((frame - from) / TYPE_FRAMES_PER_CHAR) + 1) : text;
  const [scaleFrom, scaleEasing] =
    entrance === "slam" ? [SLAM_FROM, Easing.bezier(0.2, 0, 0, 1)] : [POP_FROM, Easing.bezier(0.34, 1.56, 0.64, 1)];
  return (
    <div
      style={{
        position: "absolute",
        top,
        left: SAFE.left,
        right: SAFE.right,
        textAlign: "center",
        fontFamily: PIXEL_FONT,
        fontSize: size,
        lineHeight: 1.12,
        color,
        textShadow: pixelOutline(Math.max(3, Math.round(size / 22))),
        opacity: interpolate(frame, [from, from + fadeIn, to - fadeOut, to], [0, peak, peak, 0], clamp),
        scale:
          entrance === "pop" || entrance === "slam"
            ? interpolate(frame, [from, from + fade * 2], [scaleFrom, 1], { ...clamp, easing: scaleEasing })
            : 1,
        translate: whisper
          ? interpolate(frame, [from, from + fadeIn * 1.3], [`0px ${WHISPER_RISE_PX}px`, "0px 0px"], {
              ...clamp,
              easing: Easing.bezier(0.16, 1, 0.3, 1),
            })
          : undefined,
      }}
    >
      {shown}
    </div>
  );
};
