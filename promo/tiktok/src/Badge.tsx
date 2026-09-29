import { Img, staticFile } from "remotion";
import { COLORS, PIXEL_FONT, pixelOutline, SAFE } from "./brand";

/** The logo and the devlog tag, top left for the whole clip. */
export const Badge: React.FC<{ tag: string }> = ({ tag }) => (
  <div
    style={{
      position: "absolute",
      top: SAFE.top - 40,
      left: SAFE.left - 20,
      display: "flex",
      flexDirection: "column",
      alignItems: "center",
      width: 300,
    }}
  >
    <Img src={staticFile("brand/duskroot_logo.png")} style={{ width: 300 }} />
    <div
      style={{
        marginTop: -6,
        fontFamily: PIXEL_FONT,
        fontSize: 34,
        letterSpacing: 4,
        color: COLORS.moss,
        textShadow: pixelOutline(3),
      }}
    >
      {tag}
    </div>
  </div>
);
