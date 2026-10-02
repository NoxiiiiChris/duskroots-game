import { Easing, interpolate, useCurrentFrame } from "remotion";
import { COLORS, PIXEL_FONT, SAFE } from "../../brand";

/** Detail tag look (px at 1080 wide): a framed label with a moss gem, like a codex margin note. */
const TAG = { size: 44, border: 4, gem: 18, padX: 22, padY: 10, slide: 36, fade: 10 };

const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;

/** One detail tag sliding in from the left between `from` and `to` (frames). */
export const Tag: React.FC<{ text: string; from: number; to: number; top: number }> = ({ text, from, to, top }) => {
  const frame = useCurrentFrame();
  if (frame < from || frame >= to) return null;
  const slide = interpolate(frame, [from, from + TAG.fade * 2], [-TAG.slide, 0], { ...clamp, easing: Easing.bezier(0.16, 1, 0.3, 1) });
  return (
    <div
      style={{
        position: "absolute",
        top,
        left: SAFE.left,
        display: "flex",
        alignItems: "center",
        gap: TAG.gem,
        padding: `${TAG.padY}px ${TAG.padX}px`,
        background: `${COLORS.ink}d9`,
        border: `${TAG.border}px solid ${COLORS.cream}`,
        boxShadow: `0 ${TAG.border * 2}px 0 ${COLORS.ink}`,
        fontFamily: PIXEL_FONT,
        fontVariantLigatures: "none",
        fontSize: TAG.size,
        color: COLORS.cream,
        opacity: interpolate(frame, [from, from + TAG.fade, to - TAG.fade, to], [0, 1, 1, 0], clamp),
        // Whole pixels: the tag moves like the pixel world under it.
        translate: `${Math.round(slide / TAG.border) * TAG.border}px 0px`,
      }}
    >
      <div style={{ width: TAG.gem, height: TAG.gem, background: COLORS.moss, boxShadow: `0 0 ${TAG.gem}px ${COLORS.moss}` }} />
      {text}
    </div>
  );
};
