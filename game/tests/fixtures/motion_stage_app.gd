extends "res://scripts/presentation/app.gd"
## The real app on the trajectory test's stage (MotionStage) instead of
## streamed terrain: input, session and player run as in play.

func create_world() -> WorldRoot:
	return MotionStage.new()
