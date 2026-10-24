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
| Tonemap; adjustments + colour-correction LUT; depth and height fog; glow (simplified: no levels, blend mode or map); SSAO (simplified, new in 4.6: radius + intensity only); custom full-screen passes via a camera-attached quad with `hint_screen_texture` / `hint_depth_texture` (HUD CanvasLayers stay outside by construction) | Volumetric fog, SSIL, SDFGI, SSR, depth-of-field/tilt-shift blur, auto exposure, `CompositorEffect`; light projectors (cookies), decals and the normal-roughness buffer (checked in the patched 4.6 build's source and class docs, 2026-10-18) |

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
   (noise quads, soft edges (§16.11), depth fade) that gather in hollows between
   terraces and over water, strongest at dawn and night.
3. **Cloud shadows.** A drifting world-space noise sampled in the terrain,
   sprite and prop lighting (one global shader uniform); gives weather
   `cloudy` its look.
4. **Bioluminescence.** Glowing fungi, moss, crystal veins and Ancient traces
   as real lights (no shadows) plus emissive pixels, coloured from palette v2.
   A light budget keeps the nearest lights real, 8 per terrain chunk
   (§16.11, 2026-10-21), and the rest emissive only.
   Night becomes islands of light.

### 16.3 Tier 2: signature effects

5. **Light shafts** through canopies and at Ancient places (mesh god rays:
   noise, soft alpha (§16.11), dust inside). Screen-space rays do not fit: the sun is
   never on screen in the iso view.
6. ~~Real glow only for magic~~, replaced 2026-10-18 (§16.11): **glow for
   magic and light sources** (rift, element cracks, fireflies, crystals,
   lanterns, lamps, lit windows, fire); the look probe picked a soft halo
   of its own over the engine glow (user 2026-10-18, §16.11).
7. **One shared wind** (global shader uniform: direction, strength, gusts)
   for props, particles, mist, cloud shadows and water, with visible gusts
   crossing the land. Replaces the unlinked wind concepts and the dead
   `wind_strength`. **Pulled forward as a foundation (user 2026-10-23),
   picture unchanged:** `WorldWind` (`game/scripts/world/world_wind.gd`)
   is the one source. `target(seed, minute, weather, in_cave)` is a pure
   function of the authority's state, so every co-op client computes the
   same wind and nothing about it is sent or saved; `follow()` eases the
   shown wind (one unit per 4 s, a cave's still air at once); `publish()`
   writes the global shader uniforms `world_wind_dir` (vec2, the direction
   on the ground, normalised by the reader), `world_wind` (strength by
   weather), `world_gust` (vec3: band spacing m, speed m/s, width share)
   and `world_rain`, read through `wind_gusts.gdshaderinc` (`wind_along`,
   `wind_gust`, `wind_side`); scripts read `DuskrootSession.wind`. The start
   values are the old material defaults (0.94/0.33, 11 m, 2.4 m/s, 0.2), so
   the cover, props and floating leaves look as before. Every later reader
   (the waterfall spray in `WindParticles`, rain, mist, cloud shadows, water
   ripples, the loose mass of world matter W5, the look probe's wind block)
   reads this source and keeps no wind of its own; the wind's turning by
   seed and minute, the air's drift and the cat's paws on water join it in
   A8.5. `test_world_wind.gd` guards the start values, the determinism and
   that no shader declares a gust uniform of its own again.
8. ~~Stepped falloffs + ordered dithering~~, replaced 2026-10-18 (§16.11):
   **soft gradients** for light radii, mist, shafts, cones, glow, wet sheen,
   reflection streaks, rain curtains and the lightning's after-image; sprites
   and textures stay pixel art, a sprite's glow bands keep their steps, and
   the rift transitions keep their dithered style.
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
    cloud shadows). Must respect §14 (the Alpha only teases); the user
    2026-10-18: yes, as quiet teasers (§16.11).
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
  draw a pixel bolt (stepped, branching, 2–4 frames, then a soft
  after-image, §16.11) and a 1–2 frame light burst: the directional light turns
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
  darker soft rain curtains (§16.11); indoors it stays audible and lightning lights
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
  lightning as short soft streaks (§16.11; extends the one water surface, `terrain_water_surface.gdshaderinc`);
  ice mirrors dimmer and softer.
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
full-screen white flashes, blur filters, and a vignette (user 2026-10-18,
§16.11).

### 16.10 Order and exit criteria

Suggested order: the look probe (§16.11) first, now; then in A8.5 dusk +
moon → mist, cloud shadows, shared wind → weather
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

### 16.11 Look direction and the look probe (user, 2026-10-18)

Decided in the concept workshop after a research pass (the user's three
captures of *Graytail* by teamconcode, the engine's limits checked in the
patched 4.6 build, the sources below), an interactive light lab and four
question rounds, checked by Codex (`gpt-6.1-sol`) before it was written down.
It sharpens §16.1 to §16.10; where a row says "replaces", the older item is
superseded and marked there.

| Topic | Decision |
|---|---|
| Guiding look | **The user's pick in the light lab**: islands of light (lanterns, lit windows), glow on lamps, light shafts with dust, light patterns (blinds at night, leaf dapples by day), mist and ground fog, rain with wet ground and reflections, figures side-lit by lamps, soft gradients, **no vignette**. Reference: *Graytail*'s light shafts with glinting dust, the stripes of blinds, and a lamp's glow and halo in the rain with a stretched wet reflection |
| Look probe | **A look probe now, the build stays last**: on a branch of its own, never in the game before A8.5, a reference the user approves, first a **forest edge by a lake** (a house with a window, a lantern, at dusk and at night), then a **cave with lava and crystals**, each with its own approval. It carries the comparisons below. This relaxes §16's "nothing earlier" for the probe alone; everything else stays in A8.5 |
| Glow | **Magic and light sources**: lanterns, lamps, lit windows and fire glow too; replaces §16.3 item 6. The probe compared the engine glow with a soft halo of its own: **the halo** (user 2026-10-18, scene 1 below) |
| Gradients | **Soft** light radii, mist, shafts, cones, glow, wet sheen, reflection streaks, rain curtains and the lightning's after-image; replaces §16.3 item 8. Sprites and textures stay pixel art, a sprite's own glow bands keep their steps at the world's 100 ms beat, and the rift transitions keep their dithered style (§16.8) |
| Figures' light | **Lit by the local lights, without normal maps** (the probe's pick, user 2026-10-18, scene 1 below): the workshop's plan, a normal pass rendered from Blender and proved first on the player, then every figure in its own package, was built in the probe and passed its checks; the user chose the figure without it, so no figure gets normal maps in A8.5. The local lights and the rim light (§16.3 item 10) light a figure on the ground normal; sun, moon and ambient keep it as today (`dr_lighting_sprite_world.gdshaderinc`, user 2026-09-26) |
| Light shadows | **Shadow twins**: near light sources, figures and props get up to two ground silhouettes of the nearest lights, turned away from them (the *Graveyard Keeper* technique), beside the sun or moon shadow (`SpriteSunShadow`, silhouettes and no blobs, user 2026-09-23) and the `ContactShadow`; no omni-light shadow maps |
| Light patterns | **A world-space light mask** sampled by the terrain, prop and sprite shaders like the cloud shadows (§16.2 item 3): the stripes of windows and blinds at night, leaf dapples under canopies by day. Compatibility has neither light projectors nor decals |
| World resolution | **Decided on images**: the probe set today's picture (the smooth zoom of 14.5 to 24 m and the user's `graphics/render_resolution` steps high, medium and low, scaled up texel by texel by the third engine patch) beside a world buffer locked to the texel grid (nearest upscale, HUD at full resolution, zoom in whole steps): **today's picture stays** (user 2026-10-18, scene 1 below) |
| Outline | **None**: the probe's A/B of a depth-only outline pass (the A4.7 carry-over; Compatibility has no normal buffer) went to the picture without it (user 2026-10-18, scene 1 below); the carry-over is closed |
| Moon | **Its own direction and arc** (still one `DirectionalLight3D`, with keyframes of its own, §16.2 item 1); night shadows and the rim light come from the moon's side |
| Sky events | **Quiet teasers of the celestial Ancients** (§16.4 item 12): a pale moon, star fall, an eclipse, a giant shadow crossing the land; nothing manifests (§14) |
| Renderer | **Compatibility stays**, and the look takes the maximum out of it (the user's words). **Shaders first**: every effect is built with shaders and the techniques of this plan (the light mask instead of projectors, mesh shafts instead of volumetric fog, mirror twins instead of SSR); a rendering patch of the engine comes only when the probe shows that a technique cannot reach the look, and then it is asked and read by Codex like every engine patch |

Binding for the build:

- **In the world shaders first.** Effects live in the existing world
  shaders (terrain, props, sprites, water) wherever they can: the light
  mask, cloud shadows, soft falloffs, the rim light. Of our own there is at
  most **one post pass** (the grade of §16.9; the outline is dropped);
  the engine's glow, SSAO, fog and tonemap are counted separately in the
  final performance test.
- **Fill rate.** Mist and haze are world-space quads near the focus with a
  depth fade, never stacked full-screen layers. Every pass runs at the 3D
  picture's size, which `graphics/render_resolution` sets (on the built-in
  display "high" is 2940 × 1837).
- **What performance.md §8 asks of new work holds**: a new full-screen layer
  is read on the renderer before it stays, `RenderWarmup` draws every new
  spatial shader before a world's reveal, and the 3D picture's size stays the
  setting. Beside that, the frames are measured once, in the final test
  before the alpha release, and image quality is never traded.
- **A light budget per mesh** (changed by the probe's scene 2, user
  2026-10-21; before: one pool for every light). The engine pairs at most 8
  omni lights with a mesh, and with every visible light whose box reaches
  it, one without energy too. Each terrain chunk keeps its own budget of 8:
  the figure's and the tool's lights first, then the world lights nearest
  the focus, then the effects by `EffectLights`' own rule, each light kept
  while every chunk it reaches has a place left; lights the budget does not
  manage count first (the figure's `CharacterLight` stands visible with no
  energy and still takes a place). A light left out still glows in its own
  colour. Only lights the budget keeps real cast shadow twins, and
  overlapping twins never darken more than one shadow.
- **No normal maps for figures** (the probe's pick). The normal pass stays
  a tool on the probe's branch (`tools/blender_pixel/normal_pass.py`,
  `blender_entry.py --normals`); should a figure ever need it, it is asked
  first, costs a second texture per clip packed into the sprite sheets, and
  passes the art gates of `.claude/rules/art-and-creatures.md`.
- **Approvals.** Each probe approval and every later integration keeps the
  rules of [post-processing.md](../domains/art-and-presentation/post-processing.md):
  `tools/blender_pixel/compare.py` palette checks before and after, the HUD
  crisp, every parameter a user decision, and the art gates for every
  sprite change.
- **Presentation only.** Everything reads the authoritative time and
  weather; nothing decides an outcome.

**Look probe scene 1, the forest edge by a lake: the user's picks
(2026-10-18).** Built on the branch `claude/angry-banach-b4dd8d`, never
merged before A8.5: the stage, its lights and effects in
`game/tests/look_probe/`, their shaders in `game/art/shaders/probe/`, opt-in
hooks in the terrain, water and prop shaders that leave today's picture
exact while the probe is off, the captures by
`game/tests/capture_look_probe.gd`. Shot at dusk, at night, at night in the
rain and by day and decided on comparison sheets in four rounds; A8.5 builds
these values into the game's own systems (§16.10) as its start values.

| Topic | Decision |
|---|---|
| Stage | The light lab's layout: the forest edge, the house with a lit window and blinds, the build kit's lantern on a post, the figure beside it, the lake; dusk is the **blue hour** |
| Glow | **A soft halo of its own** per light, not the engine glow: at dusk and at night a camera-facing additive quad in a soft radial gradient (2.2 m across, strength 0.5, exponent 2.2; the window's 0.8 of that size), standing half its size before the light so only what stands in front of it hides it; the lamp's shade and the window pane drawn in an emissive glow material; no blur, so the pixel art beside it stays exact. The figure's rift light has no halo (it greyed the figure). The engine glow, read beside it (in Compatibility it shows only above its threshold: intensity 2.0, threshold 0.9), was not taken, so the glow adds no full-screen pass |
| Light islands | **Medium soft falloff**: a local light fades over its range on (1 − t²)², t the share of the range; the lantern (1.0, 0.72, 0.42) at 1.6 over 6.5 m, the window (1.0, 0.78, 0.5) at 0.55 over 3.5 m from 0.45 m before the pane, the rift light over 5 m |
| Moon | **Its own direction**: from the upper right, so the night's shadows fall to the lower left (yaw 180°, pitch −42°); the sun keeps today's direction |
| Times of day | Dusk: light `7287e6` at 0.26 and −24°, ambient `5465a6` at 0.72, sky `1b2547`, lamps at 0.85. Night: moon `9fb4e6` at 0.26, ambient `41558f` at 0.42, sky `080d20`, lamps full. Night in the rain: moon `8ea2cc` at 0.12, ambient `3c4c7c` at 0.4, sky `070b18`. Day: sun `ffd8ad` at 0.58 and −62°, ambient `87959b` at 0.5, sky `687b78` |
| Light shafts | **Stronger, with dust**: soft mesh shafts through the canopy, 0.6 by day, 0.25 at dusk, 0.12 at night, none in the rain, 0.9 m wide; dust motes at 0.8 drift and twinkle at the world's 100 ms beat |
| Light mask | A 32 m square round the focus at the terrain's 32 texels per metre. **The blinds' stripes stronger** at night (energy 40, the lamp 6 cm across, so the slats of 5.5 cm with 6.5 cm gaps stay sharp); **leaf dapples** by day as proposed: 150 spots of 0.22 m under the crowns, full light out to 55 % of their radius |
| Mist | As proposed: 0.08 by day, 0.32 at dusk, 0.28 at night, 0.38 in the rain, two and a half times as thick over the lake (1.5 added, full within 0.6 of its radius and gone at 1.25); three world planes (0.06, 0.3 and 0.62 m up) of drifting noise (0.18 features per metre) within 14 m of the focus, thinning out over 8 m and fading into what they meet; lamps light it fully, sun and moon at half |
| Rain | As proposed: the ground wet at 0.85 (darker and glossier), the lights' reflection streaks 1.4 m long and 0.22 m wide at 0.5, the water's mirror at 0.35 at dusk, 0.45 at night and 0.6 in the rain, rings and splashes, 2500 drops |
| Shadow twins | As proposed: darkness 0.45, up to two per caster from the two nearest lights the pool keeps, overlapping twins no darker than one shadow (a stencil), beside `SpriteSunShadow` and `ContactShadow` |
| Figures' light | **Lit without normal maps** (the user's pick; the recommendation was the normal pass): the frame keeps its authored look as its own light, the local lights add diffuse light and a glint (0.5, roughness 0.45) on the ground normal; the figure's own rift light lights the world round it, not its body. The rim terms (0.6, width 0.4, the moon's at half) need a shape normal: on the ground normal, which meets the iso camera at sin 35.26° (0.58), they stay at zero, so the probe shows no rim and the rim light's look (§16.3 item 10) is still open. The Rifthollow's normal pass (idle, all eight directions) had passed its checks: 48 of 48 colour frames byte-identical to the active ones and to their recorded hashes, no texel missing or outside the frame |
| World resolution | **Today's picture stays**: the texel-locked buffer, compared on stills and on pans, was not taken. Locked to the terrain's 32 texels per metre at the display's 2940 × 1837 it shows one fixed view of 19.1 m (a twofold lock only 14.3 m), the figure (56.5 texels per metre) and the props (24) lose or double texels, and the terrain's rows (1/0.8165 more per metre than its columns) never lock with them |
| Outline | **None**: the depth-only pass (inner and outer edges, one and three pixels wide) was not taken |

Checks of scene 1: none of the picks adds a full-screen layer (the halo
instead of the engine glow, no outline, no world buffer), so the HUD's path
is untouched and performance.md §8 has no new layer to read; `RenderWarmup`
draws the probe's shaders from `res://art/shaders` (the dust and the rain as
instanced ones); the probe changes no sprite, palette or glow shader of a
figure (the inputs of `tools/blender_pixel/compare.py` are unchanged on the
branch, and the normal pass proved the colour frames byte-identical).

**Look probe scene 2, the cave with lava and crystals: the user's picks
(2026-10-18 and 2026-10-21).** On the same branch: the hall in
`game/tests/look_probe/look_probe_cave.gd`, its variants in
`look_probe_cave_look.gd`, the embers in `look_probe_embers.gd` and
`dr_probe_ember.gdshader`, captured by `capture_look_probe.gd --scene=cave`.
The hall is real terrain (a stone floor, rock the cave view cuts at 1.5 m,
the pool laid in as the water model's pool columns and drawn by the lava
shader, its ash ring), catalogue crystals and fungi, the game's rift gate
(`RiftGates`' own overlay, light and chips) and Glimmfalter held in flight,
the cave memory and today's lights of the finds. Decided on a sketch of three
layouts (round 0) and six comparison sheets (round 1); the techniques are
scene 1's (soft islands, own halos, shadow twins, the figure lit without
normal maps).

| Topic | Decision |
|---|---|
| Stage | **One hall**: the lava pool with its ash ring, frost crystals at a wall with a Glimmfalter swarm, glowing fungi and moss, the rift gate as the way back, the figure at the lava's shore between warm and cold; the cave's element (frost) tints the crystals and the rift. Shots: the whole hall at today's zoom (21 m) and close at the lava and at the crystals (14.5 m) |
| What glows | Besides the lava, the crystals and the rift: **glowing fungi, glowing moss, the Glimmfalter (with a small light of its own) and embers over the lava**, each with a real light |
| Lava light | **As the cave-waters package sets it** (`CaveLavaLight`, the values the user chose there): colour (1.0, 0.52, 0.2), energy 1.6, 1 m over the pool's floor, reaching the pool's radius and 4 m beyond, a stepped flicker of ±18 % at the 100 ms beat; on the probe's soft falloff |
| Crystals | **Today's light of a crystal find** (energy 1.3, 4 m, the element's mid tone) on the soft falloff |
| Fungi | **Both colours usable**: a teal bioluminescence (the probe's tint (0.35, 0.95, 0.72), glow 0.9, light 0.8 over 3 m) and the catalogue fungi's own warm glow with a warm light (1.0, 0.45, 0.22) |
| Moss | **As proposed**: dim clumps on the ground with single texels glowing as specks (the light mask, a glow of the ground itself at 0.9, the moss green (0.32, 0.9, 0.62)), a weak light per patch (0.35, the patch's radius and 1 m) |
| Halos | **A soft halo round every light that glows** (lava, crystals, fungi, swarm, rift), scene 1's halo; none on the moss and the embers |
| Embers | **160** over the pool, 5 cm, rising 1.6 m while they cool from (1.0, 0.62, 0.22) to (0.62, 0.14, 0.04), at the 100 ms beat, with one weak light (0.5, 4 m, 1.4 m up) |
| Rift gate | **Both places possible**: in a wall (where the 1.5 m cave cut may clip its top) and on the floor, as a cave's way back lies today |
| Darkness | **As today**: the cave's ambient light (0.06) and background; between the light islands only the memory grey |
| Memory grey | **Kept as today**: seen ground stays a faint cold grey |
| Light budget | **Per terrain chunk** (8 each), not one pool of 8: in the whole hall the one pool dropped distant lights (a crystal, the lava in the close shots); the binding item above is changed accordingly |

Checks of scene 2: the probe's scene 1 stills are unchanged after the shared
code was split out (only what animates differs); the budget has a test
(`test_look_probe_pool.gd`); a window run found the figure's light dropped in
one chunk, because the figure's `CharacterLight` stands visible with no
energy and the engine pairs it (counted since). The figure is lit by the lava
only faintly: its light hangs low and the figure takes the ground normal.

**Look probe, six blocks: the user's picks (2026-10-23).** On the same
branch, asked by the user on 2026-10-23 (liquid reflections and cloud
shadows, then a rim light at night, a thunderstorm, one shared wind and
water caustics from the suggestions): set up in round 0, decided on nine
comparison sheets and five short clips in one round; reference sheet
`artifacts/look-probe/sheets/bloecke_referenz.png`. The pieces live in
`game/tests/look_probe/` (`LookProbeWind`, `LookProbeClouds`,
`LookProbeMirrors`, `LookProbeWater`, `LookProbeShine`, `LookProbeStorm`) and
their shaders in `game/art/shaders/probe/`; opt-in hooks in the terrain water
and ice, ground cover, prop and rift-gate shaders leave today's picture as it
is while the probe's globals are off, and the wind is the world's one wind
(`WorldWind`, set to the variant's values). Every block works with the techniques decided above.

| Topic | Decision |
|---|---|
| Setup | Scene 1 gains a shore shot at dusk and at night (the figure on the lake's far bank, 14.5 m) and a storm by day and at night (the whole stage); scene 2 gains a water pool at the hall's left wall and a frozen pool before the crystals with the figure on its rim (14.5 m); the game's own grass grows on scene 1's meadow. **Lava does not mirror, ice does.** House and lantern are build-kit meshes: their mirror is R3 (a reflection camera, decided only after a measurement in the game); their light mirrors as streaks (R4) |
| Mirror twins (R1) | **As proposed**: a sprite (figure, creature, prop) whose flipped image falls on visible water gets a twin hanging from the mirror image of its feet, lit where the caster stands; opacity 0.75 at the feet, fading by 0.4 toward the far end, darkened by 0.2 and tinted 0.2 toward the water's mid colour, broken by the ripples into rows shifted by one whole texel per two rows at the water's 4 steps a second; what glows on a prop glows in its image. Drawn after the water and under mist and rain; it reads the depth texture the water already reads, no screen copy, and only casters whose image reaches the water get one. **Ice** mirrors dimmer and softer: 0.3, each texel 0.6 toward its neighbours' mean, no ripples |
| Sky mirror (R2) | **As proposed**: the water shows the sky at 0.2 by day, 0.45 at dusk, 0.5 at night (0.35 in the rain and the day storm, 0.4 in the night storm). The camera is orthographic, so every water texel looks along one reflected ray: the clouds are the cloud shadows' layer (60 m up) where that ray meets it, in the time's cloud colour; stars on 0.6 % of the water texels at night (0.15 % at dusk); the sun's (day) or moon's (night) disc of 0.3 m radius, stretched into a tall oval, on the water where its light stands; the ripples shift the sky by up to 0.35 m, so the disc breaks into a glitter path |
| Cloud shadows | **As proposed**: one cloud layer drifting with the shared wind, cover 0.45 by day and 0.4 at dusk (none at night, 0.85 in the rain, 0.95 in the storm), clouds about 12 m across, a cloud takes 0.55 of the sun or moon (0.45 at dusk, 0.6 in the rain, 0.75 and 0.7 in the storms) with soft edges (0.12 of the noise range); terrain, water, props, grass and mist take it; **the figure loses half** of what the ground under it loses. One tiling noise texture (equalised, so the cover is the share of the sky), one read per pixel |
| Rim light | **Figures and creatures only** (the user's pick; props without): one texel on the side facing a light, found from the sprite's silhouette (the neighbour toward the light on screen is empty), so no normal maps; strength 1.6 at night and in the rain, none by day and at dusk; the moon's full share. In A8.5 it lives in the shared sprite lighting (the probe drew the Glimmfalter's as an overlay pass, their shaders being another package's) |
| Glints (R5) | **Sparser than proposed** (the user's pick, cut 0.85): stepped one-texel glints on wet stone (1.6, times the wetness; moss and lichen stay matt), on crystals (1.2, a glitter that jumps with the light's direction, since a sprite has no faces of its own), on ice (1.2, facets mirroring the lights) and in the rift's opening (0.6, sparkles); a third of them dark at each 100 ms beat |
| Thunderstorm | **As proposed**: own sky keys by day (light `b8c4c0` at 0.3 and −55°, ambient `5c6966` at 0.55, background `3a4442`) and at night (`8a9cc0` at 0.08, ambient `2f3a52` at 0.38, background `05080f`), wind 2.6, heavy rain, full cloud cover. A near strike draws a stepped, branching pixel bolt (24 texels per metre) on the far bank for two strokes (0.05 s, then 0.1 s at 0.7), then a soft after-image (0.8, fading over 0.7 s); a light burst at the strike (white-blue, 5.0 over 14 m, in the light budget, so the shadow twins snap away from it and the lake mirrors bolt and light); the sun or moon turns white-blue and 1.5 times brighter for the burst. Sheet lightning lifts the ambient light by 0.8 and the mirrored clouds by 1.5 for two frames. At most three flashes in any second. **"Flash off"** (A9): a soft rise to 30 % over 0.3 s and a fall over 0.7 s, the bolt dimmed, no sheet lightning |
| Shared wind | **As proposed**: one direction (the game's gust direction 0.94, 0.33) and one field of gust bands (the game's own: every 11 m, 2.4 m/s, 20 % wide) for grass, props, water, clouds, mist and rain; strength day 1.0, dusk 0.8, night 0.6, rain 1.6, storm 2.6; a gust ruffles and darkens the water in patches (0.18); the clouds drift with the air (3 m/s by day, 2 at dusk, 1.5 at night, 4 in the rain, 9 in the storm), the mist at 4 % of it, the rain slants with it; the game's grass stays. The probe sets these on the world's one wind (`WorldWind`, pulled forward as a foundation, §16.3 item 7), whose strength in the game follows the weather only until A8.5 brings these strengths by time of day and storm |
| Caustics | **As proposed**: a drifting web of light on the bed under open water (strength 0.8 by day, 0.45 at dusk, 0.3 at night, 0.8 in the cave; between its lines the light falls to 0.55, on them it rises to 2.4) and the light the water throws back onto banks, walls and rocks up to 0.6 m over it (0.8 m in the cave); 0.9 cells per metre (1.2 in the cave), drifting at 0.25 m/s (0.2); from every light, so in the cave from its own; a water map over the light mask's square marks open water, the band beside it and ice |

Checks of the six blocks: none adds a full-screen layer or a screen copy;
the cloud shadows read one texture, the caustics only what lies over the
water map; the hooks in the game's shaders keep today's picture while the
probe's globals are off (a multiplication by one, an addition of zero);
`test_look_probe_blocks.gd` checks the storm's timeline (never more than
three flashes in a second), "flash off", the water map and that a variant
without the light mask keeps its water features; the pool test passes;
Codex read the diff and its four findings were fixed (the mask's switch took
the water features along, the clouds came before the leaf dapples, the
creatures' rim pass had no depth test, a test was missing).

Open (asked at the phase start): which tier-1 and tier-2 items first after
the probe, the storm's triggers, the lightning's gameplay (damage, fire,
strikes on protected plots, the rare material; its look is decided above),
R3 for structures after a measurement in the game, where snow falls.

References (research 2026-10-18): *Graytail* by teamconcode
(<https://itch.io/t/3706679/graytail>); *Graveyard Keeper*, "How the graphics
effects are made" (time-of-day gradient, about ten LUTs, sprite normal maps,
shadow sprites from the nearest lights, layered fog); *Dead Cells* (pixel art
redrawn as normal maps for dynamic light, 80.lv interview); "Drawing the line
on 3D pixel art" (outlines from depth and normals on a low-resolution grid);
Godot 4.6 "Advanced post-processing" (a full-screen quad with the depth
texture, Compatibility's NDC range); the 4.6 class docs of `Light3D`
(projectors only in Forward+ and Mobile), `Decal` and `Environment`
(Compatibility's glow and SSAO); pixelated god-ray shaders and
`SimplestGodRay3D` (light shafts from quads).
