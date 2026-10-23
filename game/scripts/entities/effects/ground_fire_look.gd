class_name GroundFireLook
extends GroundEffectLook
## Shader fire (look mode `fire`; ElementalFireCard, user 2026-10-15) by a
## program of its spec, its owner's heats and light: `ember` (a smouldering
## ring tightening round where it lands, the ember falling, a dome and a
## column of fire with sparks), `puddle` (crust plates on glowing melt,
## cooling heat by heat in its fade; overlapping puddles lie in layers, the
## newest on top) and `trail` (a wall of tongues on its segment of a ring,
## burning down a step a beat). The card's rects and sizes are its spec's;
## the formulas are here.

## The seed of a picture by its place (the same on every host and in every run).
const SEED_X := 13.1
const SEED_Z := 7.7
const SEED_SPAN := 100.0

## Puddles left so far in the run (their layers).
static var puddles_left := 0

var card: ElementalFireCard
## An ember's burst (its pose).
var _burst := 0

static func place_seed(at: Vector3) -> float:
	return fposmod(at.x*SEED_X+at.z*SEED_Z,SEED_SPAN)

func setup(effect: GroundEffect) -> void:
	var shown := effect.spec.look
	var owner := effect.creature as ElementalActor
	var texel := float(owner.data.pixel_size)
	match str(shown.program):
		"ember":
			card = ElementalFireCard.create(owner,ElementalFireCard.EMBER,shown.mark_rect,float(shown.light_height))
			_burst = effect.edge([shown.burst_phase,0])
			card.set_fire(&"burst",_burst)
			card.set_fire(&"reach",float(shown.reach)/texel)
			card.set_fire(&"seed",place_seed(effect.placed_at))
		"puddle":
			# The card reaches past the puddle's radius and leaves room for its flames above it.
			var reach := effect.radius
			var margin := float(shown.card_margin)
			var ground := reach*margin*CardinalFacing.VIEW_SIN/CardinalFacing.VIEW_COS
			card = ElementalFireCard.create(owner,ElementalFireCard.PUDDLE,
				Rect2(-reach*margin,-ground,reach*margin*2.0,ground*2.0+float(shown.flame_room_m)/CardinalFacing.VIEW_COS),float(shown.light_height))
			card.set_fire(&"reach",reach/texel)
			card.set_fire(&"seed",place_seed(effect.placed_at))
			card.set_fire(&"layer",float(puddles_left%int(shown.layers))*float(shown.layer_m))
			puddles_left += 1
		"trail":
			card = ElementalFireCard.create(owner,ElementalFireCard.TRAIL,shown.rect,float(shown.light_height))
			# A ring's stretches share their lights: the one that lights reaches farther.
			if effect.spec.light.has("share"): card.light.omni_range *= float(effect.spec.light.share.range)
			card.set_fire(&"seg_a",effect.segment.from)
			card.set_fire(&"seg_b",effect.segment.to)
			card.set_fire(&"arc_a",effect.segment.arc_a)
			card.set_fire(&"arc_b",effect.segment.arc_b)
			card.set_fire(&"seed",effect.segment.seed)
	effect.add_child(card)

## The card's shaders thin on the Riss-Sog (dr_fire_fx, sog_discards).
func thins_on_sog() -> bool:
	return true

func present(effect: GroundEffect) -> void:
	var shown := effect.spec.look
	match str(shown.program):
		"ember":
			var since := effect.pose-_burst
			card.set_fire(&"stage",effect.pose)
			card.span(shown.burst_rect if since>=0 else (shown.fall_rect if since>=-int(shown.fall_beats) else shown.mark_rect))
		"puddle":
			card.set_fire(&"stage",effect.beat())
			card.set_fire(&"cooling",effect.cooling())
		"trail":
			# Burning down, the wall sinks a step each beat.
			var left := 1.0-float(mini(effect.beat()+1,effect.spec.end_beats))/float(effect.spec.end_beats) if effect.burning_down() else 1.0
			card.set_fire(&"wall",float(shown.wall_texels)*left)
	card.shine(effect.light_gain())
