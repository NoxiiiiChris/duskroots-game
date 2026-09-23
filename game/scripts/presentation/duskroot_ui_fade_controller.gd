class_name DuskrootUiFadeController
extends RefCounted
## Deterministic presentation state; never consumes input or alters visibility.
var idle_delay := 2.5
var idle_alpha := 0.8
var hover_alpha := 1.0
var fade_duration := 0.2
var alpha := 1.0
var hovered := false
var idle_elapsed := 0.0

func set_hovered(value: bool) -> void:
	if value or value != hovered:
		idle_elapsed = 0.0
	hovered = value

func reset_fade() -> void:
	alpha = hover_alpha
	hovered = false
	idle_elapsed = 0.0

func advance(delta: float) -> float:
	var elapsed := maxf(delta,0.0)
	var previous := idle_elapsed
	if not hovered:
		idle_elapsed += elapsed
	var target := hover_alpha if hovered or idle_elapsed < idle_delay else idle_alpha
	# Only the part after crossing idle_delay contributes to the fade.
	if not hovered and previous < idle_delay:
		elapsed = maxf(0.0,idle_elapsed-idle_delay)
	var speed := absf(hover_alpha-idle_alpha)/maxf(fade_duration,0.001)
	alpha = move_toward(alpha,target,elapsed*speed)
	return alpha
