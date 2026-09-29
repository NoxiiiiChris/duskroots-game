/**
 * Render settings for the Duskroot TikTok clips. The footage is pixel art:
 * frames go through PNG (no JPEG smearing) and the H.264 output keeps a low CRF.
 * Note: the Node.js render APIs ignore this file; pass options there directly.
 */

import { Config } from "@remotion/cli/config";

Config.setRspack(true);
Config.setVideoImageFormat("png");
Config.setCrf(14);
Config.setOverwriteOutput(true);
// The effects (@remotion/effects) run on WebGL2.
Config.setChromiumOpenGlRenderer("angle");
