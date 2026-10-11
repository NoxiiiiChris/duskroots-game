# Alpha plan — Visual finish

Decisions and specifications of §16 of the former single-file alpha
plan (split on 2026-09-30; section numbers kept, so references such as
"alpha-plan §16.x" still resolve here). Order, status and open questions:
the [roadmap](../alpha-plan.md). Every decision here was given by the user;
open details are asked, not decided.

## 16. Visual finish (user decision 2026-09-28)

Scheduled **last** (user, 2026-09-28): this phase starts only when the game
stands and the visual finish is the only thing missing. Nothing below is built
earlier, and nothing may be added before as a stopgap (see
[post-processing.md](../domains/art-and-presentation/post-processing.md)).
It runs **before the A9 closed Playtest** (user, 2026-09-28), so the
Playtest builds carry it. Open points: the A8.5 questions in the
[roadmap](../alpha-plan.md) (former §13.16).

Goal: a mystical world with character, not a generic RPG sandbox. In the
spirit of the Ancients' guiding sentence (§14: *"it was here the whole time"*)
the light makes the world feel old, alive and inhabited by forces: **air**
(mist, haze, light shafts), **transitions** (dusk carries the game's name) and
**light that comes from the world itself**.

### 16.1 Frame

Binding rules from post-processing.md: real post-processing, never a UI
overlay; HUD and text stay outside and crisp; pixel art stays pixel-exact;
asset palettes survive (`tools/blender_pixel/compare.py` before/after); light
and world shaders first, a global grade last and restrained; every parameter
is a user decision; performance is measured in the final test before the
alpha release (§11), never bought with image quality.

Renderer support (Godot 4.6 Compatibility, checked against the 4.6 docs on
2026-09-28; re-check at phase start):

| Available | Not available |
|---|---|
| Tonemap; adjustments + colour-correction LUT; depth and height fog; glow (simplified: no levels, blend mode or map); SSAO (simplified, new in 4.6: radius + intensity only); custom full-screen passes via a camera-attached quad with `hint_screen_texture` / `hint_depth_texture` (HUD CanvasLayers stay outside by construction) | Volumetric fog, SSIL, SDFGI, SSR, depth-of-field/tilt-shift blur, auto exposure, `CompositorEffect` |

Light budget: at most 8 omni + 8 spot lights per mesh (Rendering > Limits >
OpenGL), so many world lights need a pool.

Baseline 2026-09-28 (re-inventory at phase start): the `Environment` has a
background colour, colour ambient and linear tonemap only; one
`DirectionalLight3D` is sun and moon, lerped between two states by
`TimeSystem.night_factor`; hard stepped shadows with `SpriteSunShadow` +
`ContactShadow`; the only local light is the player's rift night light; every
glow is an additive shader effect (nothing blooms); night fireflies/wisps in
`WindParticles`; weather `cloudy` has no visual, `rain` is drop particles only;
three unlinked wind concepts, and `wind_strength` in
`world_prop_wind.gdshader` is never set.

Removed on 2026-10-11 (user, during the performance clean-up): the ambient
drifting particles (leaves, petals, seeds, dust, snow, fireflies, wisps,
sparks, embers), the leaves falling from tree crowns (`TreeLeafEmitter`)
and the rain's drops. They return reworked with this plan's
post-processing. `WindParticles` only switches waterfall spray and steam
on near the focus now; the weather state `rain` and what reads it stay.
The particle textures and the registry's particle entries are kept.

### 16.2 Tier 1: biggest mood gain, cheap

1. **Dusk as the signature.** Time-of-day keyframes (dawn, day, golden hour,
   blue hour, night) for light colour, ambient, background and fog replace the
   two-state lerp; the moon gets its own direction and arc. The authoritative
   clock (`world.state.minute`) stays the only time source.
2. **Ground mist and haze.** Height fog for depth plus stylised mist layers
   (noise quads, dithered edges, depth fade) that gather in hollows between
   terraces and over water, strongest at dawn and night.
3. **Cloud shadows.** A drifting world-space noise sampled in the terrain,
   sprite and prop lighting (one global shader uniform); gives weather
   `cloudy` its look.
4. **Bioluminescence.** Glowing fungi, moss, crystal veins and Ancient traces
   as real lights (no shadows) plus emissive pixels, coloured from palette v2.
   A light pool keeps the nearest N lights real and the rest emissive only.
   Night becomes islands of light.

### 16.3 Tier 2: signature effects

5. **Light shafts** through canopies and at Ancient places (mesh god rays:
   noise, stepped alpha, dust inside). Screen-space rays do not fit: the sun is
   never on screen in the iso view.
6. **Real glow only for magic** (rift, element cracks, fireflies, crystals):
   engine glow with a high threshold, or the existing stepped pixel halo
   extended (§13.16).
7. **One shared wind** (global shader uniform: direction, strength, gusts)
   for props, particles, mist, cloud shadows and water, with visible gusts
   crossing the land. Replaces the unlinked wind concepts and the dead
   `wind_strength`.
8. **Stepped falloffs + ordered dithering** for every soft gradient (mist,
   light radii, cones, glow edges): 3–5 bands with Bayer dither, like the
   3-tone lake shader, so atmosphere stays pixel art.
9. **SSAO** for contact darkness in terrace joints, walls and roots; check
   the look against the hard pixel shadows (its cost goes into the final
   performance test, §11).
10. **One-pixel rim light at night** on the side facing the moon or a rift
    light, in the shared sprite lighting include; creatures stay readable.

### 16.4 Tier 3: moments with character (lore-bound ideas, each needs the user)

11. **Biome light character:** frost clear and cold with diamond dust; forest
    green-gold light and spores; wetland haze and wisps; flame heat shimmer
    (offsets in whole pixels) and embers.
12. **Rare sky events** for the celestial Ancients (sun/moon/star): a pale
    moon, star fall, an eclipse, a giant shadow crossing the land (reuses the
    cloud shadows). Must respect §14 (the Alpha only teases).
13. **The world answers the rift tool:** a short real light pulse on
    dissolve; traces glow on.

The sky mirror moved to 16.6 (R2), the after-rain mood to 16.5 (W6).

### 16.5 Weather and thunderstorms (user request 2026-09-29)

Today `Weather.for_day` picks `clear`, `cloudy` or `rain` per day from the
seed (the save schema accepts exactly these three); `rain` is 70 drop
particles, hidden indoors.

- **W1 Thunderstorm as its own weather state** (`storm`): authority-side like
  the others, deterministic from seed and day, persisted; the save schema
  gains the value and old saves stay valid. A storm builds up and passes:
  the front arrives (wind rises, cloud cover closes, light drops), the peak
  (heavy rain, lightning), the tail (distant flicker, rain eases, mist
  rises). Phases derive from the authoritative minute, so every co-op client
  sees the same storm. Storms come **often**, and **more often at special
  events and times** (user 2026-09-29; which ones is open, §13.16).
- **W2 Darkening sky.** The iso camera hardly sees the sky, so the world
  carries it: cloud shadows close to full cover, sun/moon and ambient energy
  drop, colours shift to slate and green-grey, background and fog darken, and
  the sky mirror (R2) shows heavy, fast clouds. Readability floor as at
  night: the world never goes black.
- **W3 Lightning.** Far strikes are sheet lightning: the clouds in the sky
  mirror and the ambient light flicker for 2–3 frames, no bolt. Near strikes
  draw a pixel bolt (stepped, branching, 2–4 frames, then a dithered
  after-image) and a 1–2 frame light burst: the directional light turns
  white-blue, a strong omni light sits at the strike point, and every sprite
  shadow snaps away from the strike for that moment. Strikes are
  deterministic (seed + minute) or a host event, so all players see the same
  strike at the same time. Photosensitivity: no full-screen white flash (the
  burst is world light, not an overlay), at most three flashes per second
  (WCAG 2.3.1), and the A9 accessibility toggle "flash off" (§15) reduces
  bursts to a soft light change.
- **W4 Thunder feel.** Thunder follows the flash with the distance delay
  (~343 m/s: near strikes crack at once, far ones rumble seconds later);
  sound in A8 (§9). Near strikes add a short camera rumble in whole pixels
  (respects "screen shake off") and a wind gust that jolts props and
  particles.
- **W5 Rain done properly.** Rain slants with the shared wind (7), splashes
  pixels on the ground and rings on water, and moves across the land as
  darker dithered rain curtains; indoors it stays audible and lightning lights
  up doors and windows.
- **W6 After the rain.** The ground is darker and glossy, puddles fill hollows
  and dry over time, mist rises.
- **W7 Lightning changes the world** (user 2026-09-29: yes, all proposed
  effects). Strikes hit terrain and trees, leave charred ground and can
  leave a rare material such as fulgurite (storm glass). Because strikes now
  change the world, the host decides them: they run through the existing
  edit-intent authority (A1) and the material registry (A3), never a
  parallel system, and persist like any edit. Storm stays no element
  (palette v2, §14). Built together with the storm in this phase, not
  earlier (user 2026-09-29). Details are open (§13.16).
- **W8 Fog and snow** as further weather states (user 2026-09-29): fog
  mornings through the height fog and mist layers (2), snow with snow cover
  (T3) and trails (T2). Weather only, no seasons (T7).

### 16.6 Reflections in the pixel style

The Compatibility renderer has no SSR; `ReflectionProbe` exists in 4.6 but
reflects a cube map, not pixel-exact sprites. Reflections therefore follow
classic pixel art:

- **R1 Mirror twins for sprites.** The player, creatures and props near water
  get a flipped twin below the surface (same idea as the `SpriteSunShadow`
  twin), clipped to the water, tinted and darkened by it and broken by ripple
  offsets in whole pixels; only near visible water (budget).
- **R2 Sky mirror.** A stylised sky layer (clouds, stars, moon, aurora, storm
  clouds and lightning, shooting stars) sampled by the water shaders: water
  is the window to a sky the camera never shows.
- **R3 Terrain and structure reflections** (optional, larger lakes): a
  low-resolution planar reflection camera (SubViewport at game pixel size,
  nearest filter), only if R1 + R2 are not enough and only after measuring.
  The user decides once R1 + R2 run in the game ("depends", 2026-09-29).
- **R4 Wet reflections.** Puddles and wet ground mirror lamps, rift glow and
  lightning as short stepped streaks (extends the one water surface, `terrain_water_surface.gdshaderinc`);
  ice mirrors dimmer and dithered.
- **R5 Glints.** Crystals, ice, wet stone and the rift core catch the sun or
  moon with a stepped pixel glint that moves with the light.
- **R6 Water interaction.** Ring ripples where the player and creatures wade,
  rain rings, stepped shoreline foam.

### 16.7 Terrain surfaces

- **T1 Stepped ambient occlusion from the level field.** The contour mesher
  already knows terrace joints and hollows; 2–3 AO steps baked into vertex
  colours on rebuild (worker thread). Cheaper and more pixel-consistent than
  SSAO (9); compare both and keep one.
- **T2 Trails.** Footprints and trails in snow, sand and mud (stepped decals
  that fade); the standing grass cover bends where someone walks.
- **T3 Snow and frost.** Snow settles on terrace and prop tops during snow and
  melts again; frost rims plants on frost nights.
- **T4 Worked ground remembers.** Dug or dissolved ground starts darker and
  moist and weathers into the biome colour; built surfaces age subtly (moss
  in the joints over days).
- **T5 Water edges.** Stepped animated caustics on shallow ground, depth
  bands, a wet dark rim along shores.
- **T6 Height haze.** Lower terraces read slightly hazier than the plateau
  the player stands on (aerial perspective through the height fog, 2).
- ~~**T7 Seasons**~~ — dropped (user 2026-09-29): no seasonal visuals.

### 16.8 Transitions and UI motion

Transitions are UI effects on their own layer that run only while the
transition plays; afterwards the image is untouched (no screen filter by the
back door).

**One rift style for every transition** (user 2026-09-29): U1–U3 and the
cutaway wipe in U7 share one transition system with one rift look (palette,
dither pattern, edge shape, timing, sound cue); no per-screen variants.

- **U1 Scene transitions** (title → loading → world, back to the title, world
  switch): a rift opens from the player (or the screen centre) as a dithered
  pixel wipe, instead of a hard cut or a soft black fade.
- **U2 Sleep and wake** (bed, A4.5): the rift wipe closes into a dithered
  night with a few stars, time lapses visibly (light sweeps over the land),
  wake-up at dawn.
- **U3 Respawn.** The rift pulls the player back: dissolve into rift pixels,
  reassembly at the bed or core. The figure's dissolve and assembly exist
  since 2026-10-01 (`PlayerFate`); the respawn screen with a timer is built in
  A5 and gets its final transition look here.
- **U4 Pause, menus and map.** The world behind is dimmed and desaturated
  through the real post pass (world only, HUD crisp), in steps instead of an
  alpha fade; the map overlay (A5.5, T3) uses the same look.
- **U5 HUD motion.** Panels move and fade in whole pixels with stepped easing
  (no sub-pixel smear); gains, losses and element feedback flicker in palette
  colours; one shared tween helper, not one per panel.
- **U6 Region entry.** Crossing into another biome crossfades its light
  character (11) over a few seconds; the first visit shows a short, quiet
  region name (user 2026-09-29: yes; who names them and how is open).
- **U7 Inside and outside.** Entering a house crossfades to warm interior
  light, the cutaway opens with a dithered wipe instead of popping, and lit
  windows glow outward at night.
- **U8 Pixel-stable camera.** Check for pixel creep and shimmer while the
  camera moves (texel-grid snap plus a screen-space offset, as in the
  David Holland/t3ssel8r technique); every effect above looks cheaper on a
  shimmering world.

### 16.9 Final grade and what stays out

Last step: a restrained colour grade per time of day (`Environment`
adjustment LUT), only once 16.2–16.8 carry the mood. Stays out, because it
reads generic or breaks the pixel art: chromatic aberration, lens flares,
depth of field/tilt-shift, film grain on sprites, global darkening overlays,
full-screen white flashes, blur filters.

### 16.10 Order and exit criteria

Suggested order: dusk + moon → mist, cloud shadows, shared wind → weather
and storms (W1–W8, built on those three) → sky mirror and reflections →
bioluminescence + light pool → light shafts + glow → terrain surfaces →
transitions and UI motion (U1–U8, can run in parallel once the post pass
exists) → final grade; tier-3 items as the user picks them.

Exit: captures of every biome at dawn, day, golden hour, blue hour and night,
plus a storm, reviewed by the user; `compare.py` palette check before/after
for every pipeline asset; HUD crisp above every effect; the densest scene
(lights, particles, mist, storm) goes into the final performance test (§11);
lightning
never exceeds three flashes per second and honours "flash off";
multiplayer-safe (presentation only reads authoritative time and weather; the
same strike on every co-op client); lightning edits (W7) are host-decided,
persist through save/load and respect the protection rules.

References (research 2026-09-28): Godot 4.6 *Environment and
post-processing* docs; David Holland, *3D Pixel Art Rendering* (Godot: cloud
shadows, volumetrics, grain/vignette); t3ssel8r-style pixel 3D; *Sea of Stars*
(dynamic light on pixel art, eclipses); *Octopath Traveler* HD-2D (bloom, fog,
vignette; its depth of field is often switched off by players); LUT-based
day/night grading. Added 2026-09-29: WCAG 2.3.1 (three flashes or below
threshold) for lightning; Godot 4.6 `ReflectionProbe` support in
Compatibility.
