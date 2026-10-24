class_name GroundEffectLook
extends RefCounted
## What a ground effect shows (GroundEffect's look, creature-architecture.md
## 11.2.1): set up once it is placed, then told each tick or frame (its spec's
## `present`) to show what its clock and light decided. Presentation only:
## nothing in the effect's simulation reads it.

func setup(_effect: GroundEffect) -> void:
	pass

func present(_effect: GroundEffect) -> void:
	pass

## Whether its own shaders thin it on the Riss-Sog's raster (sog_discards),
## as a creature's do: the views then hide it whole by their cut only
## (CutawayPieces.follow, user 2026-10-23).
func thins_on_sog() -> bool:
	return false
