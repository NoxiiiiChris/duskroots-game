class_name GroundFramesLook
extends GroundEffectLook
## A clip of its owner's effects (look mode `frames`): an Elemental's piece
## showing the effect alone (ElementalPiece; an earth elemental's rock
## column), at its pose, its light at its height through the creatures'
## light budget. An owner that is not drawn (ElementalActor.drawn) gets no
## piece: its effect works unseen.

var piece: ElementalPiece

func setup(effect: GroundEffect) -> void:
	var owner := effect.creature as ElementalActor
	if owner==null or not owner.drawn: return
	piece = ElementalPiece.create(owner.library)
	piece.light_height = float(effect.spec.look.light_height)
	effect.add_child(piece)

## The piece's shaders are its owner's (CreatureLook): they thin on the Riss-Sog.
func thins_on_sog() -> bool:
	return true

func present(effect: GroundEffect) -> void:
	if piece==null: return
	var shown := effect.spec.look
	piece.show_part(effect.global_position,0.0,"",str(shown.clip),str(shown.facing),effect.pose,float(shown.glow),effect.light_gain())
