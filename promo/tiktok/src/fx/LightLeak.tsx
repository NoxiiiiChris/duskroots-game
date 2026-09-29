import { lightLeak } from "@remotion/effects/light-leak";
import { AbsoluteFill, interpolate, Solid, useCurrentFrame, useVideoConfig } from "remotion";

/** A light leak washing over the frame between `from` and `to` (screen blend, `opacity` caps it). */
export const LightLeak: React.FC<{ from: number; to: number; hueShift: number; seed?: number; opacity?: number }> = ({
  from,
  to,
  hueShift,
  seed = 0,
  opacity = 1,
}) => {
  const frame = useCurrentFrame();
  const { width, height } = useVideoConfig();
  if (frame < from || frame >= to) return null;
  return (
    <AbsoluteFill style={{ mixBlendMode: "screen", opacity }}>
      <Solid
        width={width}
        height={height}
        effects={[
          lightLeak({
            seed,
            hueShift,
            progress: interpolate(frame, [from, to - 1], [0, 1], {
              extrapolateLeft: "clamp",
              extrapolateRight: "clamp",
            }),
          }),
        ]}
      />
    </AbsoluteFill>
  );
};
