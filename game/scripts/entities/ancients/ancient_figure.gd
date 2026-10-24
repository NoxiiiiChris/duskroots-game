class_name AncientFigure
extends LayeredFigure
## What an Ancient looks like (AncientActor's presentation; creature-
## architecture.md 13.2, package 7a): a layered figure of its Blender-pipeline
## export (library.json schema 3), the body and its FX layer (glow, roots,
## soil, leaves), the torn soil in the baked ground set under it, lit like the
## ground (WorldSpriteLight rule), its glow in the reviewed band colour and the
## chest light. The base's FX are its default ground set; a further set is a
## load unit of its own (LookContract.set_key: the user, 2026-10-15, only the
## sets of the biomes round the figure), owned by the figure's actor through
## AncientGround and shown from the first present that finds it held. The set
## worn and the set wanted are kept apart: a wanted set not held leaves the
## figure in the one it wears, a set released while it is worn stays shown
## until another is worn (never an empty frame), and the change is the FX
## look's at present, frames and pose at once (Codex, read l and 13.4.7).

## Terrain biome -> baked FX ground set (library.json fx.grounds); a biome
## without its own set wears the nearest look.
const GROUND_SETS := {"grass":"grass","grove":"grass","forest":"grass","magic":"grass",
	"stone":"stone","ash":"stone","snow":"snow","ice":"snow","desert":"desert","beach":"desert","swamp":"swamp"}

## Its export's root (the base unit's key).
var root := ""
## The baked ground set the torn soil wears, and the one the ground under the
## figure asks for (wear_ground): shown from the next present once it is held.
var ground_set := ""
var wanted_set := ""

## Shows `with_library`, the base unit of its export (`root`, set before),
## in its default ground set.
func configure(with_library: Dictionary, part: String = LookContract.BODY) -> bool:
	if not super.configure(with_library,part): return false
	ground_set = default_set()
	return true

## The ground set of the base (held with the body, never a unit of its own).
func default_set() -> String:
	return str(data.fx.default_ground)

## The ground set this figure wears on a terrain biome (its default one where
## it has none of its own for it).
func set_of(biome: String) -> String:
	var wanted: String = GROUND_SETS.get(biome,default_set())
	return wanted if wanted in data.fx.grounds else default_set()

## The baked ground set of a terrain biome is the one wanted from now on;
## true when it is held (a further set not held yet is the actor's to ask
## for: AncientGround).
func wear_ground(biome: String) -> bool:
	wanted_set = set_of(biome)
	return held_set(wanted_set)

## Whether the ground set `ground` can be shown: the default one with the
## base, a further one once its unit is held.
func held_set(ground: String) -> bool:
	return ground==default_set() or not Creature.held_library(LookContract.set_key(root,ground)).is_empty()

## How much of the figure stands above the ground in a pose (emerge,
## submerge): its share of the rest clip's height.
func share(clip: String, facing: String, pose: int) -> float:
	var stance: Array = data.visible_px[str(runtime.rest_clip)][facing]
	return float(data.visible_px[clip][facing][pose])/maxf(1.0,float(stance[0]))

## Shows a pose (LayeredFigure.present) in the set it wears.
func present(clip: String, facing: String, pose: int, shown: bool, glow: float, pulse: float) -> void:
	_wear()
	super.present(clip,facing,pose,shown,glow,pulse)

## Before a pose is shown: the wanted set where it is held, else the one
## worn. The FX look holds the set worn (its frames stay while it is worn,
## whatever its unit's owners do) and swaps to the next at this present.
func _wear() -> void:
	var next := wanted_set if held_set(wanted_set) else ground_set
	if next.is_empty(): next = default_set()
	if next==ground_set: return
	if ground_set!=default_set(): fx_look.drop_ground(ground_set)
	if next==default_set(): _fx_state.ground = LookContract.OWN_GROUND
	else:
		var unit := Creature.held_library(LookContract.set_key(root,next))
		fx_look.hold_ground(next,(unit.channel_frames as Dictionary).get(LookContract.FX) as SpriteFrames)
		_fx_state.ground = next
	ground_set = next
