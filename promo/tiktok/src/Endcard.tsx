import { AbsoluteFill, Easing, Img, interpolate, staticFile, useCurrentFrame } from "remotion";
import { COLORS, Lang, OUTRO, PIXEL_FONT, pixelOutline } from "./brand";

/** Logo size and spacing on the end card (px at 1080 wide). */
const LOGO_WIDTH = 820;
const LOGO_LIFT = 260;
const LOGO_GLOW_PX = 36;
const CTA_SIZE = 72;
const TAG_SIZE = 38;

/** Logo reveal and call to action; fades in over `fadeIn` frames from `from`. */
export const Endcard: React.FC<{ from: number; fadeIn: number; lang: Lang }> = ({ from, fadeIn, lang }) => {
  const frame = useCurrentFrame();
  const { cta, tag } = OUTRO[lang];
  if (frame < from) return null;
  const t = frame - from;
  const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;
  return (
    <AbsoluteFill
      style={{
        opacity: interpolate(t, [0, fadeIn], [0, 1], clamp),
        background: `radial-gradient(circle at 50% 42%, #2a2140 0%, ${COLORS.ink} 70%)`,
        alignItems: "center",
        justifyContent: "center",
      }}
    >
      <Img
        src={staticFile("brand/duskroot_logo.png")}
        style={{
          width: LOGO_WIDTH,
          marginTop: -LOGO_LIFT,
          scale: interpolate(t, [0, fadeIn * 2.5], [0.86, 1], { ...clamp, easing: Easing.bezier(0.16, 1, 0.3, 1) }),
          filter: `drop-shadow(0 0 ${interpolate(t, [fadeIn, fadeIn * 3], [0, LOGO_GLOW_PX], clamp)}px ${COLORS.lantern}66)`,
        }}
      />
      <div
        style={{
          marginTop: 40,
          fontFamily: PIXEL_FONT,
          fontSize: CTA_SIZE,
          color: COLORS.lantern,
          textShadow: pixelOutline(4),
          opacity: interpolate(t, [fadeIn * 1.5, fadeIn * 2.5], [0, 1], clamp),
          translate: interpolate(t, [fadeIn * 1.5, fadeIn * 2.5], ["0px 30px", "0px 0px"], {
            ...clamp,
            easing: Easing.bezier(0.16, 1, 0.3, 1),
          }),
        }}
      >
        {cta}
      </div>
      <div
        style={{
          marginTop: 18,
          fontFamily: PIXEL_FONT,
          fontSize: TAG_SIZE,
          letterSpacing: 6,
          color: COLORS.moss,
          textShadow: pixelOutline(3),
          opacity: interpolate(t, [fadeIn * 2, fadeIn * 3], [0, 1], clamp),
        }}
      >
        {tag}
      </div>
    </AbsoluteFill>
  );
};
