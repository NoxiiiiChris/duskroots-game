// Look probe (visual-finish.md §16.3 item 7, §16.11): one shared wind for
// everything that moves with the air. Set by LookProbeWind; while
// probe_wind.w is zero every shader keeps its own wind, so the picture
// stays today's.
//   probe_wind: xy the wind's direction on the ground (x, z, unit), z the
//     air's drift (m/s: clouds, mist, rain), w 1 while the probe sets it.
//   probe_gust: the gust bands wind_gusts.gdshaderinc draws over the land
//     and the water: x their spacing (m), y their speed (m/s), z their
//     width (share of the spacing), w how much a gust ruffles and darkens
//     water (cat's paws).
// Included by wind_gusts.gdshaderinc and dr_probe_light.gdshaderinc; the
// guard keeps a shader that includes both from declaring them twice.
#ifndef DR_PROBE_WIND
#define DR_PROBE_WIND

global uniform vec4 probe_wind;
global uniform vec4 probe_gust;

#endif
