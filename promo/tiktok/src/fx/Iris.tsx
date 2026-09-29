import { AbsoluteFill, interpolate, useCurrentFrame, Easing } from "remotion";
import { COLORS } from "../brand";

/** Black frame that opens as a circle around `center` (percent) between `from` and `to`. */
export const Iris: React.FC<{ from: number; to: number; center: [number, number] }> = ({
  from,
  to,
  center,
}) => {
  const frame = useCurrentFrame();
  if (frame >= to) return null;
  const radius = interpolate(frame, [from, to], [0, 115], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.bezier(0.7, 0, 0.3, 1),
  });
  return (
    <AbsoluteFill
      style={{
        background: `radial-gradient(circle at ${center[0]}% ${center[1]}%, transparent ${radius}%, ${COLORS.ink} ${radius + 1.5}%)`,
      }}
    />
  );
};
