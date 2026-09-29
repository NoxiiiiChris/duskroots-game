import { Easing, interpolate, useCurrentFrame } from "remotion";
import { COLORS, PIXEL_FONT, pixelOutline } from "./brand";

/** Callout geometry: a pixel line from the subject to a small label box. */
const LINE_PX = 4;
const BOX_PAD = { x: 18, y: 10 };
const FONT_SIZE = 44;
const IN_FRAMES = 9;
const OUT_FRAMES = 9;

/**
 * A documentary-style detail tag pointing at a subject on screen: the line
 * grows from `at` toward `offset`, the label pops at its end.
 */
export const Callout: React.FC<{
  text: string;
  at: [number, number];
  offset: [number, number];
  from: number;
  to: number;
}> = ({ text, at, offset, from, to }) => {
  const frame = useCurrentFrame();
  if (frame < from || frame >= to) return null;
  const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;
  const grow = interpolate(frame, [from, from + IN_FRAMES], [0, 1], { ...clamp, easing: Easing.bezier(0.16, 1, 0.3, 1) });
  const fade = interpolate(frame, [to - OUT_FRAMES, to], [1, 0], clamp);
  const end: [number, number] = [at[0] + offset[0] * grow, at[1] + offset[1] * grow];
  const length = Math.hypot(end[0] - at[0], end[1] - at[1]);
  const angle = Math.atan2(end[1] - at[1], end[0] - at[0]);
  const left = offset[0] < 0;
  return (
    <div style={{ position: "absolute", inset: 0, opacity: fade }}>
      <div
        style={{
          position: "absolute",
          left: at[0],
          top: at[1] - LINE_PX / 2,
          width: length,
          height: LINE_PX,
          backgroundColor: COLORS.cream,
          boxShadow: `0 0 0 2px ${COLORS.ink}`,
          transformOrigin: "0 50%",
          rotate: `${angle}rad`,
        }}
      />
      <div
        style={{
          position: "absolute",
          top: end[1],
          left: left ? undefined : end[0],
          right: left ? 1080 - end[0] : undefined,
          translate: "0 -50%",
          padding: `${BOX_PAD.y}px ${BOX_PAD.x}px`,
          backgroundColor: `${COLORS.ink}d9`,
          border: `3px solid ${COLORS.cream}`,
          fontFamily: PIXEL_FONT,
          fontSize: FONT_SIZE,
          color: COLORS.cream,
          textShadow: pixelOutline(2),
          whiteSpace: "nowrap",
          opacity: interpolate(frame, [from + IN_FRAMES - 3, from + IN_FRAMES + 2], [0, 1], clamp),
          scale: interpolate(frame, [from + IN_FRAMES - 3, from + IN_FRAMES + 4], [0.85, 1], clamp),
        }}
      >
        {text}
      </div>
    </div>
  );
};
