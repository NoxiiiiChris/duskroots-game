class_name RiftToolWheel
extends RefCounted
## The mode wheel's part of the rift tool (A4.8 part 6, rift-tool.md §4.2):
## feeds the wheel with what the lists hold right now, turns its selection
## into the tool's band entry, material and piece, and reads the wheel
## input. Keys: Tab the next mode, right click the next layer in Magie (it
## breaks in Bauen and stays free in Kampf: RiftToolInput), mouse wheel
## entries, a held key the matter list. Pad (build-rework.md §6.3): d-pad up
## the next mode, d-pad down the next layer, d-pad left/right entries, L3
## held the matter list; LT is the second button as right click is. Keys
## only switch forward (user 2026-10-09: Shift is the sprint). Bauen's one
## list is the band (A4.8 part 8, BuildCatalogue).

## Seconds between two refreshes of the lists (stock, plot); input refreshes at once.
const SYNC_SECONDS := 0.25
## The wheel's own sounds: an entry turned, the mode and the layer switched,
## and a mode or entry that cannot be chosen.
const SOUND_TICK := &"sfx_ui_wheel_tick"
const SOUND_MODE := &"sfx_ui_wheel_mode"
const SOUND_LAYER := &"sfx_ui_wheel_layer"
const SOUND_REFUSE := &"sfx_ui_wheel_refuse"

var tool: RiftTool
var state := ModeWheel.new()
## The full matter list is shown (G / pad L3 held).
var matter_held: bool = false
var _sync_left: float = 0.0
## The mode key or trigger is down: an analog trigger sends many events per
## pull, the mode switches once.
var _mode_held: bool = false

## Building materials on the wheel: those the memory or a feeding chest holds
## now (user 2026-09-27: an empty material wastes a slot), plus the chosen one.
func materials() -> Array[String]:
	var result: Array[String] = []
	var memory := tool.matter()
	if memory==null: return result
	var chests: Dictionary = tool.world.builds.supply.chest_stock(tool.actor()) if tool.world!=null and tool.world.builds!=null else {}
	for id: String in MaterialRegistry.BUILDABLE:
		if memory.knows(id) and (memory.amount(id)+int(chests.get(id,0))>0 or id==tool.material): result.append(id)
	# Nothing in stock and the tool's material unknown: the first one learned.
	if result.is_empty():
		for id: String in MaterialRegistry.BUILDABLE:
			if memory.knows(id):
				result.append(id)
				break
	return result

## Refreshes the wheel's facts and keeps the tool on a valid selection.
func sync() -> void:
	_sync_left = SYNC_SECONDS
	state.lists = {ModeWheel.BAND:BuildCatalogue.entries(materials()),ModeWheel.FORM:ModeWheel.FORMS,
		ModeWheel.SPELLS:spells(),ModeWheel.ELEMENT:elements()}
	# Magie opens before A6 only with the developer switch (SpellAuthority.unlocked).
	var opened: Array[String] = []
	if tool.magic.unlocked(): opened.append(ModeWheel.MAGIC)
	state.unlocked = opened
	# The focus forms A6 brings are shown dimmed; today's attack stays chosen.
	# Off the own plot the furniture is shown dimmed and turned past (as its
	# layer was skipped before the band).
	var fixed := {ModeWheel.FORM:ModeWheel.FORMS.filter(func(id: String) -> bool: return id!=ModeWheel.STRIKE)}
	if not tool.on_own_plot(): fixed[ModeWheel.BAND] = (state.lists[ModeWheel.BAND] as Array).filter(func(id: String) -> bool: return BuildCatalogue.kind_of(id)==BuildCatalogue.FURN)
	state.fixed = fixed
	state.settle()
	apply()

## The spells on the layer Zauber: every spell of v1 while the developer
## switch is on (spells.md §1), none before A6 without it; never an ult (it
## has its own key: ults, Documentation/plan/ults.md).
func spells() -> Array[String]:
	var result: Array[String] = []
	if tool.magic.unlocked(): result.assign(SpellBook.ids().filter(func(id: String) -> bool: return not SpellKinds.of(SpellBook.spec(id)) is UltimateSpell))
	return result

## The elements on the layer Element: every one with the developer switch,
## else the player's own.
func elements() -> Array[String]:
	var result: Array[String] = []
	if tool.magic.unlocked(): result.assign(Entity.all_elements())
	elif not str(tool.element).is_empty(): result.append(str(tool.element))
	return result

## Why entry `id` of list `list` cannot be used, as a shown text ("" = it can).
func blocked(list: String, id: String) -> String:
	var memory := tool.matter()
	match list:
		ModeWheel.BAND:
			var kind := BuildCatalogue.build_of(id)
			if kind=="ladder" and not RiftTool.CLIMB_READY: return DuskrootLocale.t("TOOL_LADDER_WAITS")
			if BuildCatalogue.kind_of(id)==BuildCatalogue.FURN:
				if id in state.fixed.get(ModeWheel.BAND,[]): return DuskrootLocale.t("TOOL_OWN_PLOT")
				if kind in MaterialRegistry.SPECIAL_PIECES and memory!=null and not memory.has_piece(kind): return DuskrootLocale.t("TOOL_UNKNOWN_PIECE")
		ModeWheel.FORM:
			if id!=ModeWheel.STRIKE: return DuskrootLocale.t("WHEEL_COMING") % ModeWheel.FORMS_PHASE
		ModeWheel.SPELLS:
			return tool.magic.blocked(id)
	return ""

## Why the use button does nothing with the current selection ("" = it works).
func refusal() -> String:
	var phase := state.locked()
	if not phase.is_empty(): return DuskrootLocale.t("TOOL_LOCKED") % phase
	match state.action():
		ModeWheel.FIGHT: return blocked(ModeWheel.FORM,state.selected(ModeWheel.FORM))
		ModeWheel.MAGIC: return blocked(ModeWheel.SPELLS,state.selected(ModeWheel.SPELLS))
		ModeWheel.BUILD: return blocked(ModeWheel.BAND,state.selected(ModeWheel.BAND))
	return ""

## Writes the wheel's selection into the tool: the band's entry, the piece or
## furniture it places, and a block's material (the shapes keep the last
## block's). A piece that cannot be used stays chosen on the wheel; the use
## button then names the reason.
func apply() -> void:
	var entry := state.selected(ModeWheel.BAND)
	var material := BuildCatalogue.material_of(entry)
	if material.is_empty(): material = tool.material
	var build := BuildCatalogue.build_of(entry)
	if entry==tool.entry and material==tool.material and build==tool.build: return
	tool.entry = entry
	tool.material = material
	tool.build = build
	tool.changed.emit()

## Picks entry `id` of `list` directly (pipette, captures); the band also
## brings the wheel to Bauen.
func choose(list: String, id: String) -> void:
	if list in ModeWheel.LAYERS[ModeWheel.BUILD] and state.mode_id()!=ModeWheel.BUILD: state.mode = ModeWheel.MODES.find(ModeWheel.BUILD)
	state.choose(list,id)
	apply()
	tool.changed.emit()

func tick(delta: float) -> void:
	matter_held = Input.is_action_pressed("wheel_matter")
	if _mode_held and not Input.is_action_pressed("wheel_mode_next"): _mode_held = false
	state.tick(delta,tool.using or matter_held)
	_sync_left -= delta
	if _sync_left<=0.0: sync()

## Reads one input event; true when the wheel used it.
func handle(event: InputEvent) -> bool:
	if InputBindings.is_wheel_zoom(event): return false
	if event.is_action_pressed("wheel_mode_next"):
		if _mode_held: return true
		_mode_held = true
		tool.drop_stroke()
		state.switch_mode(1)
		_sound(SOUND_MODE)
	elif event.is_action_released("wheel_mode_next"):
		_mode_held = false
		return false
	elif event.is_action_pressed("wheel_layer_next"):
		_switch_layer()
	elif event.is_action_pressed("wheel_entry_next") or event.is_action_pressed("wheel_entry_prev"):
		if not tool.using:
			var dir := 1 if event.is_action_pressed("wheel_entry_next") else -1
			if state.turn(dir):
				state.settle()
				_sound(SOUND_TICK)
			elif not state.locked().is_empty():
				tool.say(DuskrootLocale.t("TOOL_LOCKED") % state.locked())
				_sound(SOUND_REFUSE)
			else: _say_fixed(state.neighbour(state.list(),dir))
	elif event.is_action_pressed("wheel_matter"):
		state.touch()
	else:
		return false
	sync()
	tool.changed.emit()
	return true

## The second button in Magie (RiftToolInput): the next layer, as the pad's
## d-pad down.
func next_layer() -> void:
	_switch_layer()
	sync()
	tool.changed.emit()

## The next usable layer, forward only (not while a stroke is drawn).
func _switch_layer() -> void:
	if tool.using: return
	var before := state.list()
	state.switch_layer(1)
	if state.list()!=before: _sound(SOUND_LAYER)

## A turn met an entry that cannot be chosen yet: its name and the reason.
func _say_fixed(id: String) -> void:
	var list := state.list()
	if id.is_empty() or not id in state.fixed.get(list,[]): return
	tool.say("%s · %s" % [entry_name(list,id,tool.magic.cast_element()),blocked(list,id)])
	_sound(SOUND_REFUSE)

## One of the wheel's own sounds (user 2026-10-11: wood and leather); silent
## outside the game.
func _sound(id: StringName) -> void:
	var audio: Variant = tool.app.get("audio") if tool.app!=null else null
	if audio!=null: audio.play(id)

## Display name of entry `id` of list `list`; a spell cast with `element`
## takes that element's name when it has one (`spell_name`).
static func entry_name(list: String, id: String, element: String = "") -> String:
	match list:
		ModeWheel.BAND: return BuildCatalogue.label(id)
		ModeWheel.FORM: return DuskrootLocale.t("WHEEL_FORM_"+id.to_upper())
		ModeWheel.SPELLS: return spell_name(id,element)
		ModeWheel.ELEMENT: return DuskrootLocale.t("ELEMENT_"+id.to_upper())
	return ""

## A spell's name, the element's own where the texts hold one ("SPELL_<ID>_<ELEMENT>";
## user 2026-10-21: the element bolt is named per element, Glutkugel ... Sternsplitter).
static func spell_name(id: String, element: String = "") -> String:
	var key := "SPELL_"+id.to_upper()
	if not element.is_empty():
		var own_key := key+"_"+element.to_upper()
		var own := DuskrootLocale.t(own_key)
		if own!=own_key: return own
	return DuskrootLocale.t(key)
