import { AbsoluteFill } from "remotion";

/** Full-frame colour flash; `level` 0..1 comes from the impact curve. */
export const Flash: React.FC<{ level: number; color: string }> = ({ level, color }) =>
  level <= 0.01 ? null : (
    <AbsoluteFill style={{ backgroundColor: color, opacity: Math.min(0.7, level), mixBlendMode: "screen" }} />
  );
