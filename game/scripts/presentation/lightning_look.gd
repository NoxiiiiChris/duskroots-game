class_name LightningLook
extends RefCounted
## How a SpellLightning looks beyond its fixed shape constants (spells
## improvement plan, package 3; user 2026-10-21: wilder kinks, a living width,
## a leader and its return stroke, forks that crawl, a pixel core with a soft
## halo and an after-image). The defaults are the look the user picked on the
## stills of 2026-10-23 (round 1, "B organisch" for the shape, the halo, the
## leader with its after-image and the bands) over the lightning approved on
## 2026-10-18. Presentation only: its numbers never decide a hit.

## The fractal path: how far a middle strays (share of its piece; `roughness_long`
## while the piece is longer than SpellLightning.LONG_M) and how far off the
## piece's middle a split may fall (share, either way: uneven kinks).
var roughness := 0.36
var roughness_long := 0.16
var split_spread := 0.18
## How far a point the fractal added may be nudged across the view at the end
## (m): fine jags. The polyline's own points never move (a figure's straight
## teeth stay straight).
var micro_jag_m := 0.02
## Forks per metre of a bolt.
var forks_per_m := SpellLightning.FORKS_PER_M
## The width along a strip: by the share of its travelled length (else of its
## points), tapering by this power, swelling and pinching by `pinch` (share)
## in `pinch_waves` soft waves along it, each point wavering by `waver` (share).
var by_length := true
var taper_power := 1.4
var pinch := 0.3
var pinch_waves := Vector2(1.5,3.5)
var waver := 0.15
## A strike's leader: how many steps its way grows before the return stroke
## flashes along it (0: none), and how long one step lasts (s).
var leader_steps := 2
var leader_step_s := 0.03
## Forks and fibrils drawn anew on every bright beat while the trunk stays.
var crawl := true
## Beats a flash's path lingers dim after it (0: none).
var after_beats := 1
## The shader's bands: at least this many screen pixels each (0: the clips'
## texel), and a soft halo beyond them (its strength, 0: the two hard steps)
## out to `halo_reach` times the strip's width.
var band_px := 1.0
var halo_soft := 0.6
var halo_reach := 2.0

## The look the user picked (2026-10-23).
static func standard() -> LightningLook:
	return LightningLook.new()

## How long a strike's leader grows before its return stroke (s).
func lead_s() -> float:
	return float(leader_steps)*leader_step_s
