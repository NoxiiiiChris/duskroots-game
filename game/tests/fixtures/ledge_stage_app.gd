extends "res://scripts/presentation/app.gd"
## The real app on the pull-up and glide test's stage (LedgeStage) instead
## of streamed terrain: input, session and player run as in play.

func create_world() -> WorldRoot:
	return LedgeStage.new()
