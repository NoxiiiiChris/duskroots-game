extends "res://scripts/presentation/app.gd"
## The real app on the step and stuck test's stage (StepStage) instead of
## streamed terrain: input, session and player run as in play.

func create_world() -> WorldRoot:
	return StepStage.new()
