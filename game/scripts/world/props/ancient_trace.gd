class_name AncientTrace
extends RefCounted
## Ancient trace sites (A3 teaser, alpha-plan §14.3): pipeline props placed by
## `WorldRemnants.trace_candidate`. A trace with an Ancient shows "[E]" when
## the player stands close; E shows the next tier-1 line about its Ancient
## (user decision 2026-09-26). Traces cannot be dissolved; the meteorite
## (no terrestrial Ancient) is scenery only.

const Typography = preload("res://scripts/presentation/duskroot_typography.gd")
const GROUP := "ancient_trace"
const RADIUS := 2.6

## Marks a spawned trace body and gives it a hidden prompt above its sprite.
static func attach(body: Node3D, ancient: String, height: float) -> void:
	body.set_meta("ancient",ancient)
	if ancient.is_empty(): return
	body.add_to_group(GROUP)
	var prompt := Label3D.new()
	prompt.name = "TracePrompt"
	prompt.font = Typography.LORE_BOLD
	prompt.font_size = 64
	prompt.pixel_size = 0.008
	prompt.outline_size = 12
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.no_depth_test = true
	prompt.text = "[E]"
	prompt.position.y = height+0.3
	prompt.visible = false
	body.add_child(prompt)

## The trace nearest to `at` within RADIUS (null: none); shows only its prompt.
static func nearest(tree: SceneTree, at: Vector3) -> Node3D:
	var best: Node3D = null
	var best_distance := RADIUS
	for node: Node in tree.get_nodes_in_group(GROUP):
		var body := node as Node3D
		if body==null or not body.is_inside_tree(): continue
		var distance := Vector2(body.global_position.x-at.x,body.global_position.z-at.z).length()
		if distance<best_distance:
			best = body
			best_distance = distance
	for node: Node in tree.get_nodes_in_group(GROUP):
		var prompt := node.get_node_or_null("TracePrompt") as Label3D
		if prompt!=null: prompt.visible = node==best
	return best
