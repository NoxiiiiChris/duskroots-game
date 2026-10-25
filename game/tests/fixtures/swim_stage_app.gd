extends "res://scripts/presentation/app.gd"
## The real app on the swim test's stage (SwimStage) instead of streamed
## terrain: input, session and player run as in play.

func create_world() -> WorldRoot:
	return SwimStage.new()
