import { AbsoluteFill, CanvasImage, EffectsProp, staticFile } from "remotion";

/**
 * One frame of a PNG sequence captured by game/tests/capture_promo_clip.gd
 * (f_00000.png ...). The caller picks the source frame (time remapping) and
 * the effects; scaling stays nearest-neighbour so the pixel art keeps its edges.
 */
export const Footage: React.FC<{ folder: string; frame: number; effects?: EffectsProp }> = ({
  folder,
  frame,
  effects,
}) => (
  <AbsoluteFill>
    <CanvasImage
      src={staticFile(`${folder}/f_${String(frame).padStart(5, "0")}.png`)}
      effects={effects}
      style={{ width: "100%", height: "100%", imageRendering: "pixelated" }}
    />
  </AbsoluteFill>
);
