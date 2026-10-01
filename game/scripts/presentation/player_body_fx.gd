class_name PlayerBodyFx
extends Node
## Presentation of the player's body events (Player.body_event, user
## 2026-09-30): the foley of sitting down, rising and skidding by ground
## surface and the idle voices (A8), and the rift pixels of death and
## respawn with their sounds: the figure dissolves into element-coloured
## sparks that rise, and on respawn sparks gather from a ring into the
## figure. Presentation only.

## Body events with one fixed sound (the other events are surface foley).
const BODY_SOUNDS := {&"stretch":&"sfx_vox_stretch",&"shiver":&"sfx_vox_shiver",&"yawn":&"sfx_vox_yawn",
	&"dissolve":&"sfx_ply_dissolve",&"assemble":&"sfx_ply_assemble"}
## Dissolve: sparkle bursts from the figure's middle.
const DISSOLVE_BURSTS := 3
const DISSOLVE_BURST_SECONDS := 0.2
const DISSOLVE_SCALE := 1.4
const FIGURE_MIDDLE := 0.9
## Assemble: single sparks start on a ring and are pulled into the figure.
const ASSEMBLE_SPARKS := 14
const ASSEMBLE_RING := 0.9
const ASSEMBLE_PULL := 2.2
const ASSEMBLE_SPARK_SCALE := 0.08

var app: Node
var particles: PixelParticles
var _bursts_left := 0
var _burst_wait := 0.0

static func create(owner_app: Node, pool: PixelParticles) -> PlayerBodyFx:
	var fx := PlayerBodyFx.new()
	fx.app = owner_app
	fx.particles = pool
	fx.name = "PlayerBodyFx"
	if owner_app.player!=null: owner_app.player.body_event.connect(fx._on_body_event)
	return fx

func _on_body_event(kind: StringName) -> void:
	if not is_instance_valid(app.player): return
	var feet: Vector3 = app.player.global_position
	match kind:
		&"dissolve":
			_bursts_left = DISSOLVE_BURSTS
			_burst_wait = 0.0
		&"assemble":
			_assemble(feet)
	if app.audio==null: return
	if BODY_SOUNDS.has(kind): app.audio.play(BODY_SOUNDS[kind],feet)
	else: app.audio.play(GroundSurface.body_id(kind,GroundSurface.at(app.world_root as GeneratedWorld,feet)),feet)

func _process(delta: float) -> void:
	if _bursts_left<=0 or particles==null or not is_instance_valid(app.player): return
	_burst_wait -= delta
	if _burst_wait>0.0: return
	_burst_wait = DISSOLVE_BURST_SECONDS
	_bursts_left -= 1
	particles.emit("sparkle",app.player.global_position+Vector3.UP*FIGURE_MIDDLE,_colours(),DISSOLVE_SCALE)

func _assemble(feet: Vector3) -> void:
	if particles==null: return
	var middle := feet+Vector3.UP*FIGURE_MIDDLE
	for index in range(ASSEMBLE_SPARKS):
		var angle := TAU*float(index)/float(ASSEMBLE_SPARKS)
		var offset := Vector3(cos(angle),0.0,sin(angle))*ASSEMBLE_RING
		particles.emit("sparkle",middle+offset,_colours(),ASSEMBLE_SPARK_SCALE,-offset.normalized()*ASSEMBLE_PULL)

## The player's element colours (RiftFx looks).
func _colours() -> Array:
	var look := RiftFx.style(str(app.player.element))
	return [look.core,look.mid,look.edge]
