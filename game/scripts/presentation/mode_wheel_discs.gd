class_name ModeWheelDiscs
extends RefCounted
## Which ability disc (AbilityIcons) or icon (RiftUiArt) the mode wheel's
## HUD draws for an entry, a layer and a mode, and how an entry's disc
## stands (split from ModeWheelHud in A4.8 part 8 by the ~600-line rule).

const BUILD_ICONS := {"core":"bld_core","door":"bld_door","window":"bld_window","fence":"bld_fence","chest":"bld_chest",
	"plate":"bld_plate","roof_gable":"roof_gable","roof_hip":"roof_hip",
	# A4.5 placeholders until the GPT icons are reviewed.
	"stairs":"tpl_stairs","ladder":"mat_fibre"}
## Ability icons: the prefix of a list's entries and of a mode's disc.
const DISC_PREFIX := {ModeWheel.WORK:"work_",ModeWheel.TEMPLATE:"tpl_",ModeWheel.MATERIAL:"mat_",ModeWheel.BUILDS:"bld_",ModeWheel.FURNISH:"furn_"}
const MODE_DISC := "mode_"
const LAYER_DISC := "layer_"
## The element discs (AbilityIcons): the Element layer's entries.
const ELEMENT_DISC := "element_"
## Stand-ins until the Magie layers and the bolt have discs of their own
## (spells.md §7: the bolt's icon comes through the duskroot-icons skill).
const LAYER_STAND_IN := {ModeWheel.SPELLS:"mode_magic"}

## Icon name (RiftUiArt) of entry `id` of list `list`.
static func entry_icon(list: String, id: String) -> String:
	match list:
		ModeWheel.WORK: return "mode_"+id
		ModeWheel.TEMPLATE: return "tpl_"+id
		ModeWheel.MATERIAL: return "mat_"+id
		ModeWheel.BUILDS: return str(BUILD_ICONS.get(id,""))
		ModeWheel.FURNISH: return "furn_"+id
		ModeWheel.FORM: return "mode_fight" if id==ModeWheel.STRIKE else "form_"+id
	return ""

## The ability icon (AbilityIcons) of entry `id` of list `list`. A spell
## without a disc of its own (the bolt) shows its element's disc meanwhile.
static func entry_disc(list: String, id: String, element: String = "") -> String:
	match list:
		ModeWheel.MATERIAL: return RiftUiArt.ingredient(id)
		ModeWheel.FORM: return id
		ModeWheel.ELEMENT: return ELEMENT_DISC+id
		ModeWheel.SPELLS: return id if AbilityIcons.has(id) else ELEMENT_DISC+element
	return str(DISC_PREFIX.get(list,""))+id

## The disc of layer `id`: its own, or a stand-in (the Element layer shows
## the element of the player, `element`).
static func layer_disc(id: String, element: String) -> String:
	if id==ModeWheel.ELEMENT: return ELEMENT_DISC+element
	return str(LAYER_STAND_IN.get(id,LAYER_DISC+id))

## How the disc of entry `id` of list `list` stands: a rune disc for a shape
## that is not discovered, locked for what cannot be picked, starved while
## the pool does not hold a slash.
static func disc_state(tool: RiftTool, list: String, id: String) -> AbilityDisc.State:
	if not tool.dial.blocked(list,id).is_empty(): return AbilityDisc.State.UNKNOWN if list==ModeWheel.TEMPLATE else AbilityDisc.State.LOCKED
	if list==ModeWheel.FORM and id==ModeWheel.STRIKE and not tool.fight.can_afford(): return AbilityDisc.State.STARVED
	if list==ModeWheel.SPELLS and not tool.magic.can_afford(id): return AbilityDisc.State.STARVED
	return AbilityDisc.State.READY

## The steps of the cooldown veil still closed on the disc of entry `id`.
static func disc_veil(tool: RiftTool, list: String, id: String) -> int:
	if list==ModeWheel.SPELLS: return AbilityDisc.veil_steps(tool.magic.cooldown_left(id),tool.magic.cooldown_of(id))
	return AbilityDisc.veil_steps(tool.fight.cooldown_left(),RiftToolFight.COOLDOWN) if list==ModeWheel.FORM and id==ModeWheel.STRIKE else 0
