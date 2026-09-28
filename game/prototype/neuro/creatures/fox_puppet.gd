extends RefCounted
## Presentation only: drives the real Fadenfuchs node (sprites, shaders,
## shadows, clips) as a puppet of the prototype simulation. The fox's own
## decision code (_physics_process) is switched off; nothing in fadenfuchs.gd
## is changed. Intention -> clip mapping mirrors Fadenfuchs._animate.

const MAX_ANIMATION_RATE := Fadenfuchs.MAX_ANIMATION_RATE
const MOVING_SPEED := 0.15

static func create(parent: Node, element: String = "nature") -> Fadenfuchs:
	var fox := Fadenfuchs.new()
	fox.configure(Entity.create("proto_fox", "fadenfuchs", 1, element, "wild", 40.0), null, Callable(), 7, false)
	parent.add_child(fox)
	fox.set_physics_process(false)
	return fox

static func present(fox: Fadenfuchs, state: Dictionary) -> void:
	var pos: Vector2 = state.pos
	fox.global_position = Vector3(pos.x, 0.0, pos.y)
	var heading: Vector2 = state.heading
	fox._face(Vector3(heading.x, 0.0, heading.y))
	var speed: float = (state.vel as Vector2).length()
	var intention: Dictionary = state.intention
	var part := "idle"
	match intention.action:
		"rest": part = str(intention.get("rest_kind", "sit"))+"_loop"
		"flee": part = "flee" if speed>MOVING_SPEED else "curious"
		"watch": part = "curious"
		_: part = "walk" if speed>MOVING_SPEED else "idle"
	fox._play(part)
	if part=="walk" or part=="flee":
		var cycle := 0.0
		for ms in fox.data.timing_ms[part]: cycle += float(ms)/1000.0
		var metres := float(fox.data.get("ground_cycle_m", {}).get(part, 0.4))
		fox.visual.speed_scale = clampf(speed/(metres/maxf(0.05, cycle)), 0.5, MAX_ANIMATION_RATE)
	else:
		fox.visual.speed_scale = 1.0
