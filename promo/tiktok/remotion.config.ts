/**
 * Render settings for the Duskroot TikTok clips. The footage is pixel art:
 * frames go through PNG (no JPEG smearing); renders pass --crf=14 (a low CRF) themselves,
 * since an audio-only render rejects a CRF set here (tools/render_chunked.sh).
 * Note: the Node.js render APIs ignore this file; pass options there directly.
 */

import { Config } from "@remotion/cli/config";

Config.setRspack(true);
Config.setVideoImageFormat("png");
Config.setOverwriteOutput(true);
// The effects (@remotion/effects) run on WebGL2.
Config.setChromiumOpenGlRenderer("angle");
