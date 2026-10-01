import { AbsoluteFill, Easing, Img, interpolate, staticFile, useCurrentFrame } from "remotion";
import { COLORS, Lang, PIXEL_FONT, pixelOutline, RELEASE } from "./brand";

/** Logo size and spacing on the end card (px at 1080 wide). */
const LOGO_WIDTH = 820;
const LOGO_LIFT = 160;
const LOGO_GLOW_PX = 36;
const RELEASE_SIZE = 76;

/** The logo and the localised closed-Playtest date; fades in over `fadeIn` frames from `from`. */
export const Endcard: React.FC<{ from: number; fadeIn: number; lang: Lang }> = ({ from, fadeIn, lang }) => {
  const frame = useCurrentFrame();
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
          marginTop: 36,
          fontFamily: PIXEL_FONT,
          fontSize: RELEASE_SIZE,
          letterSpacing: 4,
          color: COLORS.cream,
          textShadow: pixelOutline(4),
          opacity: interpolate(t, [fadeIn * 1.5, fadeIn * 2.5], [0, 1], clamp),
          translate: interpolate(t, [fadeIn * 1.5, fadeIn * 2.5], ["0px 24px", "0px 0px"], {
            ...clamp,
            easing: Easing.bezier(0.16, 1, 0.3, 1),
          }),
        }}
      >
        {RELEASE[lang]}
      </div>
    </AbsoluteFill>
  );
};
