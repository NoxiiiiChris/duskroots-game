class_name ModeWheel
extends RefCounted
## State and rules of the mode wheel (A4.8 part 6, rift-tool.md §4.2): the one
## selection of the rift tool. A mode holds layers, a layer is a list of
## entries, and every list remembers its chosen entry. The owner (RiftToolWheel)
## supplies what the lists hold right now and which layers have no effect; the
## wheel itself knows nothing about the world, so it can be saved, sent and
## tested on its own. Presentation (ModeWheelHud) only reads it.

const BUILD := "build"
const FIGHT := "fight"
const MAGIC := "magic"
const BIND := "bind"
const MODES: Array[String] = [BUILD,FIGHT,MAGIC,BIND]
## Modes that dock in later, and the phase that brings them.
const LOCKED_PHASE := {MAGIC:"A6",BIND:"A7"}

const WORK := "work"
const TEMPLATE := "template"
const MATERIAL := "material"
const BUILDS := "builds"
const FURNISH := "furnish"
const FORM := "form"
## Magie (spells v1, Documentation/plan/spells.md §7): the equipped spells and
## the element they carry.
const SPELLS := "spells"
const ELEMENT := "element"
const LAYERS := {BUILD:[WORK,TEMPLATE,MATERIAL,BUILDS,FURNISH],FIGHT:[FORM],MAGIC:[SPELLS,ELEMENT],BIND:[]}
## Lists whose entry is what the use button builds; the one visited last counts.
const PIECE_LISTS: Array[String] = [TEMPLATE,BUILDS,FURNISH]
## Layers only building needs: skipped while dissolving.
const DISSOLVE_IDLE: Array[String] = [MATERIAL,BUILDS,FURNISH]

## Layers digging leaves without effect: skipped while Graben is chosen
## (user 2026-10-10; its width and slope are set by the size keys and the
## mouse wheel, rift-tool.md §4.2 row "Graben").
const DIG_IDLE: Array[String] = [TEMPLATE,MATERIAL,BUILDS,FURNISH]

const SHAPE := "shape"
const DISSOLVE := "dissolve"
const DIG := "dig"
const WORKS: Array[String] = [SHAPE,DISSOLVE,DIG]
## Today's attack and the four focus forms A6 brings (shown dimmed until then).
const STRIKE := "strike"
const FORMS: Array[String] = [STRIKE,"blade","force","thread","shard"]
const FORMS_PHASE := "A6"

## Seconds without input until the wheel collapses to hub and chosen entry.
const REST_SECONDS := 2.5
## Seconds the names of all modes or layers show after a switch.
const HINT_SECONDS := 1.2
const HINT_MODE := "mode"
const HINT_LAYER := "layer"

var mode: int = 0
## Mode id -> index of its active layer.
var layer: Dictionary = {}
## List id -> chosen entry id.
var chosen: Dictionary = {}
var piece: String = TEMPLATE

## Facts from the owner: list id -> entry ids, the layers without effect
## here (furnishing off the own plot), and per list the entries that are shown
## but cannot be turned to (focus forms still to come).
var lists: Dictionary = {}
var idle: Array[String] = []
var fixed: Dictionary = {}
## Modes the owner opened before their phase (the developer switch for
## spells, SpellAuthority.unlocked).
var unlocked: Array[String] = []

## Transient: seconds since the last input, the running name hint, and the
## last turn and mode switch (direction and age) for the stepped animation.
var rest: float = 0.0
var hint: String = ""
var hint_left: float = 0.0
## Counts the hints shown, so the presentation sends each new one once to the
## player's speech bubble (transient, like the timers).
var hint_serial: int = 0
var turn_dir: int = 0
var turn_age: float = 0.0
var switch_age: float = 0.0

func mode_id() -> String:
	return MODES[mode]

## The phase that unlocks the current mode, or "" when it works.
func locked() -> String:
	return locked_phase(mode_id())

## The phase that unlocks mode `id`, or "" when it works.
func locked_phase(id: String) -> String:
	return "" if id in unlocked else str(LOCKED_PHASE.get(id,""))

func layers() -> Array:
	return LAYERS[mode_id()]

## The active layer's list id, or "" in a mode without layers.
func list() -> String:
	var all := layers()
	return str(all[clampi(int(layer.get(mode_id(),0)),0,all.size()-1)]) if not all.is_empty() else ""

func entries(id: String) -> Array:
	return lists.get(id,[])

## The chosen entry of list `id` ("" for an empty list).
func selected(id: String) -> String:
	var all := entries(id)
	if all.is_empty(): return ""
	var value := str(chosen.get(id,""))
	return value if value in all else str(all[0])

func index_of(id: String) -> int:
	return maxi(0,entries(id).find(selected(id)))

## What the use button does: "shape", "dissolve" or "dig" in Bauen, else the mode.
func action() -> String:
	if mode_id()!=BUILD: return mode_id()
	var work := str(chosen.get(WORK,SHAPE))
	return work if work in WORKS else SHAPE

## False for a layer that does nothing right now; it stays in place, dimmed,
## and the layer switch skips it.
func usable(id: String) -> bool:
	if id in idle or entries(id).is_empty(): return false
	if id in DIG_IDLE and action()==DIG: return false
	return not (id in DISSOLVE_IDLE and action()==DISSOLVE)

func touch() -> void:
	rest = 0.0

func collapsed() -> bool:
	return rest>=REST_SECONDS

## Advances the timers; `hold` keeps the wheel open (a stroke is drawn, the
## matter list is held).
func tick(delta: float, hold: bool = false) -> void:
	rest = 0.0 if hold else rest+delta
	hint_left = maxf(0.0,hint_left-delta)
	turn_age += delta
	switch_age += delta

## The entry beside the chosen one of list `id` in direction `dir` ("" for none).
func neighbour(id: String, dir: int) -> String:
	var all := entries(id)
	return str(all[posmod(index_of(id)+signi(dir),all.size())]) if not all.is_empty() else ""

## Turns the active list one entry in direction `dir` (wrapping), passing
## over entries that cannot be turned to. False when nothing turns.
func turn(dir: int) -> bool:
	touch()
	var id := list()
	var all := entries(id)
	var way := signi(dir)
	if way==0 or not locked().is_empty() or all.is_empty(): return false
	var skip: Array = fixed.get(id,[])
	var at := index_of(id)
	var next := at
	for step in range(1,all.size()):
		var candidate := posmod(at+way*step,all.size())
		if not all[candidate] in skip:
			next = candidate
			break
	if next==at: return false
	chosen[id] = all[next]
	turn_dir = way
	turn_age = 0.0
	if id in PIECE_LISTS: piece = id
	return true

## Switches to the next usable layer in `dir`. False in a mode with one layer.
func switch_layer(dir: int) -> bool:
	touch()
	var all := layers()
	if all.size()<2: return false
	layer[mode_id()] = _usable_from(int(layer.get(mode_id(),0))+dir,dir)
	_show_hint(HINT_LAYER)
	if list() in PIECE_LISTS: piece = list()
	return true

func switch_mode(dir: int) -> void:
	set_mode(posmod(mode+dir,MODES.size()))

func set_mode(index: int) -> void:
	touch()
	mode = clampi(index,0,MODES.size()-1)
	switch_age = 0.0
	settle()
	_show_hint(HINT_MODE)

## Chooses entry `value` of list `id` directly (pipette, tests, captures).
func choose(id: String, value: String) -> void:
	chosen[id] = value
	if id in PIECE_LISTS: piece = id
	settle()

## Keeps the selection valid after the facts changed: chosen entries exist,
## the active layer is usable, the piece list has an effect. True on a change.
func settle() -> bool:
	var before := [chosen.duplicate(),layer.duplicate(),piece]
	for id: String in lists:
		if entries(id).is_empty(): continue
		chosen[id] = selected(id)
		# An entry that cannot be turned to is never the chosen one.
		if chosen[id] in fixed.get(id,[]):
			for entry: String in entries(id):
				if not entry in fixed[id]:
					chosen[id] = entry
					break
	if not layers().is_empty(): layer[mode_id()] = _usable_from(int(layer.get(mode_id(),0)),1)
	if piece in idle: piece = TEMPLATE
	return before!=[chosen,layer,piece]

## Serialisable selection (the timers and facts are not part of it).
func to_dict() -> Dictionary:
	return {"mode":mode_id(),"layer":layer.duplicate(),"chosen":chosen.duplicate(),"piece":piece}

## Restores a selection; anything unknown is ignored (fails closed).
func from_dict(data: Dictionary) -> void:
	var index := MODES.find(str(data.get("mode","")))
	if index>=0: mode = index
	var stored_layer: Variant = data.get("layer")
	if stored_layer is Dictionary:
		for id: Variant in stored_layer:
			if LAYERS.has(id) and (stored_layer[id] is int or stored_layer[id] is float): layer[str(id)] = int(stored_layer[id])
	var stored_chosen: Variant = data.get("chosen")
	if stored_chosen is Dictionary:
		for id: Variant in stored_chosen:
			if id is String and stored_chosen[id] is String: chosen[id] = stored_chosen[id]
	if str(data.get("piece","")) in PIECE_LISTS: piece = str(data.piece)
	settle()

func _show_hint(kind: String) -> void:
	hint = kind
	hint_left = HINT_SECONDS
	hint_serial += 1

## The first usable layer from `index` on, walking in `dir`; `index` itself
## (wrapped) when none is.
func _usable_from(index: int, dir: int) -> int:
	var all := layers()
	for i in range(all.size()):
		var at := posmod(index+dir*i,all.size())
		if usable(str(all[at])): return at
	return posmod(index,all.size())
