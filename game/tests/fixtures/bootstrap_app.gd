extends "res://scripts/presentation/app.gd"
## The neutral bootstrap surface is the generated world's fallback floor.
## Suites that pin its exact geometry use this app instead of streamed terrain.

func create_world() -> WorldRoot:
	return WorldRoot.new()
