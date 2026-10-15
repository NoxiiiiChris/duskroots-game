class_name ElementalPuddle
extends SlagPuddle
## The slag puddle an ember of the flame elemental leaves (user 2026-10-10:
## 6 s, it burns and slows by the Glutkaefer's rule). The rule, the sizzle and
## the lifetime are SlagPuddle's; its picture is the elemental's own effect
## (library.json only_fx clips "puddle" and "puddle_end") with a real light.

const CLIP := "puddle"
const END_CLIP := "puddle_end"
const BEAT_MS := 100.0
const LIGHT_HEIGHT := 0.3
const LIGHT_GAINS := [0.5,0.6,0.5,0.4]
const FACING := "south"

var piece: ElementalPiece
var _timing: Dictionary

static func leave(owner_actor: ElementalActor, at: Vector3, reach: float, lasting: float) -> ElementalPuddle:
	var impacts := WorldImpacts.of(owner_actor)
	var puddle := ElementalPuddle.new()
	puddle.name = "ElementalPuddle"
	puddle.configure(owner_actor.player,impacts.authority if impacts!=null else null,reach,lasting)
	puddle.piece = ElementalPiece.create(owner_actor.root,owner_actor.entry)
	puddle.piece.light_height = LIGHT_HEIGHT
	puddle._timing = owner_actor.data.timing_ms
	puddle.add_child(puddle.piece)
	# Placed before it enters, like every spawn (ActorContact.enter).
	ActorContact.enter(owner_actor.get_parent() as Node3D,puddle,at)
	return puddle

func _ready() -> void:
	super._ready()
	sprite.visible = false

func _process(_delta: float) -> void:
	var ending := age>=seconds-FADE_SECONDS
	var clip := END_CLIP if ending else CLIP
	var beat := int((age-(seconds-FADE_SECONDS) if ending else age)*1000.0/BEAT_MS)
	var count := int(_timing[clip].size())
	var pose := mini(beat,count-1) if ending else beat%count
	piece.show_part(global_position,0.0,"",clip,FACING,pose,1.0,0.0 if ending else float(LIGHT_GAINS[beat%LIGHT_GAINS.size()]))
