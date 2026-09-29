import { loadFont } from "@remotion/fonts";
import { staticFile } from "remotion";

/** Duskroot promo look: the game's pixel font and the logo's palette. */
export const PIXEL_FONT = "Pixelify Sans";

export const COLORS = {
  cream: "#F4E8D0",
  ink: "#1A1220",
  moss: "#9CC45A",
  lantern: "#F2B544",
  rift: "#7FF0E0",
  water: "#5FD4D0",
  foam: "#BDF3EE",
  alarm: "#FF5A6E",
};

// Loaded at module scope so every render tab has it (loadFont delays the render).
loadFont({ family: PIXEL_FONT, url: staticFile("fonts/PixelifySans.ttf") });

/** Hard 8-way outline plus a drop, like the logo lettering. */
export const pixelOutline = (px: number) =>
  [
    [-px, 0], [px, 0], [0, -px], [0, px],
    [-px, -px], [px, -px], [-px, px], [px, px],
  ]
    .map(([x, y]) => `${x}px ${y}px 0 ${COLORS.ink}`)
    .concat(`0 ${px * 2.5}px 0 ${COLORS.ink}`)
    .join(", ");

export type Lang = "en" | "de";

/** Every clip renders portrait 1080x1920 at 60 fps. */
export const VIDEO = { width: 1080, height: 1920, fps: 60 };

/** The end card's call to action and tag (user decision: follow, devlog framing). */
export const OUTRO: Record<Lang, { cta: string; tag: string }> = {
  en: { cta: "Follow for the devlog", tag: "DEVLOG" },
  de: { cta: "Folge für den Devlog", tag: "DEVLOG" },
};

/** TikTok UI keeps these regions busy (1080x1920): stay inside. */
export const SAFE = { left: 80, right: 180, top: 200, bottom: 420 };
