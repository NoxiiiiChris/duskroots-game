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
