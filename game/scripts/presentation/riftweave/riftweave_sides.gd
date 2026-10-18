class_name RiftweaveSides
extends RefCounted
## The detail panel's middle and right columns (plan progression.md §6.2,
## user 2026-10-14 and 2026-10-15; the approved mockups
## tools/ui_concepts/riftweave/detail_mockups_r12.py):
##   * a keystone or a seam (one stage, a spell): its front holds the stage in
##     the spell card, the spell's levels and the next ingredient; its back the
##     knowledge, the parents and socket, fusion, companion and sequence;
##   * a node with stages: its front the stages and its root way; its back the
##     knowledge across both columns and the parents;
##   * a sealed node: as a node, its ring's deed still open;
##   * a node no root reaches: one side, stages and knowledge in runes, readable
##     only the hint and the way there.
## Beside every front but a rune node's: the element's imprint as a seal and
## the ring's deeds as clasps (a seam's of both strands). Laid through the
## panel's helpers, which draw one pass's pixels or words.

const HEAD_Y := 36.0
## The spell card: its crest's top, the card under it, the places in the card.
const CARD_TOP := 64.0
const CARD_GEM := Vector2(30.0,44.0)
const CARD_DISC := Vector2(86.0,44.0)
const CARD_TITLE := Vector2(126.0,18.0)
const CARD_FORM := Vector2(126.0,48.0)
const CARD_TEXT := Vector2(24.0,84.0)
const CARD_MARGIN := 48.0
const CARD_BELOW := 18.0
## The level and uses line below the spell's text.
const LEVEL_LINE_GAP := 4.0
const TITLE_SIZE := 22
## The spell's levels: their heading's drop, the plaques' height and gap, the
## gem, number and text along a plaque.
const LEVELS_DROP := 34.0
const LEVEL_H := 46.0
const LEVEL_GAP := 6.0
const LEVEL_GEM := 26.0
const LEVEL_NUMBER := 50.0
const LEVEL_TEXT := 74.0
const COST_DROP := 6.0
## The stages of a node: first plaque, their pitch (a plaque holds a name and
## two lines of text, a little taller than the mockups' 96), gem, name and text.
const STAGES_TOP := 70.0
const STAGE_PITCH := 112.0
const STAGE_GEM := Vector2(34.0,52.0)
const STAGE_NAME := Vector2(66.0,16.0)
const STAGE_TEXT := Vector2(66.0,46.0)
const STAGE_RUNES := Vector2(66.0,50.0)
const STAGE_MARGIN := 90.0
const STAGE_NAME_SIZE := 21
const RUNE_STAGE := 3
## The root way: its heading's drop, the row's drop, the discs' pitch, the names' drop.
const WAY_HEAD := 8.0
const WAY_ROW := 84.0
const WAY_X := 50.0
const WAY_DX := 126.0
const WAY_NAME := 40.0
const WAY_NAME_SIZE := 15
const ARROW := "›"
const ARROW_SIZE := 22
## Knowledge: the tablet, the text inside, the gap between hint and lore.
const LORE_TOP := 70.0
const LORE_TEXT := Vector2(34.0,100.0)
const LORE_GAP := 10.0
const HINT_SIZE := 19
const BODY_SIZE := 17
## The parents a node grows from: heading, row, pitch, the name beside a disc.
const PARENTS_HEAD := 322.0
const PARENTS_Y := 402.0
const PARENTS_X := 40.0
const PARENTS_DX := 230.0
const PARENTS_NAME := 40.0
## The right column of a spell's back: a heading's drop to its text and the gap after.
const FIELD_DROP := 32.0
const FIELD_GAP := 18.0
const FIELDS := [["SOCKET","socket"],["FUSION","fusion"],["COMPANION","companion"],["COMBO","combo"]]
## The imprint: the seal's middle, the text beside it, its width.
const SEAL := Vector2(46.0,116.0)
const SEAL_INK := 40
const IMPRINT_LINE := Vector2(104.0,84.0)
const IMPRINT_TEXT := Vector2(104.0,112.0)
const IMPRINT_W := 330.0
const IMPRINT_GAP := 4.0
## The deeds: the first's top (lower when the imprint runs long), their pitch,
## the clasp, the text, the "done" line.
const DEEDS_TOP := 226.0
const DEEDS_AFTER := 28.0
const DEED_PITCH := 146.0
const CLASP := Vector2(46.0,64.0)
const DEED_TEXT := Vector2(104.0,42.0)
const DONE_GAP := 2.0
const DEED_DIM := 0.6
## A rune node's hint tablet and the way there.
const RUNE_HINT_TEXT := Vector2(32.0,100.0)
const RUNE_HINT_MARGIN := 64.0
const WAY_THERE_HEAD := 236.0
const WAY_THERE_TOP := 280.0
const WAY_THERE_DISC := Vector2(30.0,24.0)
const WAY_THERE_NAME := Vector2(70.0,8.0)
const WAY_THERE_STATE := Vector2(70.0,34.0)
const WAY_THERE_PITCH := 70.0
const WAY_THERE_CLASP := Vector2(30.0,28.0)
const WAY_THERE_DEED := Vector2(70.0,2.0)
const WAY_THERE_DEED_TEXT := Vector2(70.0,30.0)
const RUNE_LORE_HEAD := 8.0
const RUNE_LORE_TOP := 42.0
const RUNE_LORE_TEXT := Vector2(34.0,72.0)
const QUOTE := "„%s“"

static func lay(panel: RiftweavePanel) -> void:
	var node := panel.tree.node(panel.focus)
	if panel.progress.node_state(panel.focus)==RiftweaveProgress.State.DORMANT:
		_rune_front(panel,node)
		return
	var spell := panel.tree.spell(String(node.get("spell","")))
	if spell.is_empty():
		if panel.back:
			_node_back(panel,node)
		else:
			_node_front(panel,node)
			_imprint_and_deeds(panel,"")
	elif panel.back:
		_spell_back(panel,node,spell)
	else:
		_spell_front(panel,node,spell)
		_imprint_and_deeds(panel,panel.t(spell.get("imprint",{}).get(panel.progress.element)))

static func _spell_front(panel: RiftweavePanel, node: Dictionary, spell: Dictionary) -> void:
	var x := RiftweavePanel.MID
	panel.heading(Vector2(x,HEAD_Y),panel.s("STAGES_SPELL"))
	var crest: Dictionary = panel.art.parts.get("frames",{}).get("card_crest",{})
	var card := CARD_TOP-float(crest.get("y",0))*RiftweaveArt.TEXEL
	panel.frame("spell",Vector2(x,card))
	var crest_size := panel.art.region("card_crest").size*RiftweaveArt.TEXEL
	panel.part("card_crest",Vector2(x+RiftweavePanel.MID_W*0.5+float(crest.get("centre_dx",0))*RiftweaveArt.TEXEL,CARD_TOP+crest_size.y*0.5),RiftweavePanel.ZOOM)
	var stage: Variant = node.stages[0]
	panel.gem(panel.progress.rank(panel.focus)>0,Vector2(x,card)+CARD_GEM)
	panel.medallion(panel.focus,Vector2(x,card)+CARD_DISC,1,RiftweaveNodes.FRAME_SOCKET)
	var stage_name := panel.t(stage.get("name")) if stage is Dictionary else ""
	var spell_name := panel.t(spell.get("name"))
	var title := spell_name if stage_name.is_empty() or stage_name==spell_name else "%s: %s" % [stage_name,spell_name]   # a seam's stage bears its spell's name
	panel.line(Vector2(x,card)+CARD_TITLE,title,TITLE_SIZE,RiftweaveArt.PALE)
	panel.line(Vector2(x,card)+CARD_FORM,panel.s("SPELL_FORM",{"form":panel.t(panel.tree.form(String(spell.get("form",""))).get("name"))}),RiftweavePanel.SMALL_SIZE,RiftweavePanel.GREY,false)
	var below := panel.wrapped(Vector2(x,card)+CARD_TEXT,panel.t(spell.get("text")),BODY_SIZE,RiftweavePanel.MID_W-CARD_MARGIN)
	var id := String(node.get("spell",""))
	var level := panel.progress.spell_level(id)
	if level>0:
		var level_line := panel.s("LEVEL",{"level":level,"max":panel.progress.max_level()})
		var needed := panel.progress.uses_needed(id)
		if needed>=0: level_line += RiftweavePanel.DOT+panel.s("USES",{"uses":panel.progress.spell_uses(id),"needed":needed})
		panel.line(Vector2(x+CARD_TEXT.x,below+LEVEL_LINE_GAP),level_line,RiftweavePanel.SMALL_SIZE,panel.accent,false)
	var y := card+(RiftweavePanel.FRAMES["spell"][1] as Vector2).y+CARD_BELOW
	panel.heading(Vector2(x,y),panel.s("SPELL_LEVELS"))
	y += LEVELS_DROP
	var levels: Array = spell.get("levels",[])
	for i in levels.size():
		var reached := i+2<=level
		var colour := RiftweaveArt.PALE if reached else RiftweavePanel.GREY
		panel.frame("level",Vector2(x,y))
		panel.gem(reached,Vector2(x+LEVEL_GEM,y+LEVEL_H*0.5))
		panel.middle(Vector2(x+LEVEL_NUMBER,y+LEVEL_H*0.5),str(i+2),RiftweavePanel.SMALL_SIZE,panel.accent if reached else RiftweavePanel.GREY)
		panel.middle(Vector2(x+LEVEL_TEXT,y+LEVEL_H*0.5),panel.t(levels[i]),RiftweavePanel.SMALL_SIZE,colour,false)
		y += LEVEL_H+LEVEL_GAP
	if level>0 and level-1<panel.tree.spell_levels.size():
		var cost := panel.t(panel.tree.spell_levels[level-1].get("cost"))
		panel.wrapped(Vector2(x,y+COST_DROP),panel.s("COST_FOR",{"level":level+1})+"  "+cost,RiftweavePanel.SMALL_SIZE,RiftweavePanel.MID_W,RiftweavePanel.GREY)
	elif level>0:
		panel.line(Vector2(x,y+COST_DROP),panel.s("MAX_LEVEL"),RiftweavePanel.SMALL_SIZE,RiftweavePanel.GREY,false)

static func _spell_back(panel: RiftweavePanel, node: Dictionary, spell: Dictionary) -> void:
	_knowledge(panel,node,"lore",RiftweavePanel.MID_W)
	_parents(panel,node)
	var y := HEAD_Y
	for field: Array in FIELDS:
		panel.heading(Vector2(RiftweavePanel.RIGHT,y),panel.s(field[0]))
		y = panel.wrapped(Vector2(RiftweavePanel.RIGHT,y+FIELD_DROP),panel.t(spell.get(field[1])),BODY_SIZE,RiftweavePanel.RIGHT_W)+FIELD_GAP

static func _node_front(panel: RiftweavePanel, node: Dictionary) -> void:
	var x := RiftweavePanel.MID
	panel.heading(Vector2(x,HEAD_Y),panel.s("TAB_STAGES"))
	var done := panel.progress.rank(panel.focus)
	var y := STAGES_TOP
	var stages: Array = node.get("stages",[])
	for i in stages.size():
		var stage: Dictionary = stages[i] if stages[i] is Dictionary else {}
		var colour := RiftweaveArt.PALE if i<=done else RiftweavePanel.GREY
		panel.frame("stage",Vector2(x,y))
		panel.gem(i<done,Vector2(x,y)+STAGE_GEM)
		panel.line(Vector2(x,y)+STAGE_NAME,panel.t(stage.get("name")),STAGE_NAME_SIZE,colour)
		panel.wrapped(Vector2(x,y)+STAGE_TEXT,panel.t(stage.get("text")),BODY_SIZE,RiftweavePanel.MID_W-STAGE_MARGIN,colour)
		y += STAGE_PITCH
	panel.heading(Vector2(x,y+WAY_HEAD),panel.s("ROOT_WAY"))
	_root_way(panel,node,y+WAY_ROW)

## Parents › the node › its children (the strand's nodes, no seam), in one row at `y`.
static func _root_way(panel: RiftweavePanel, node: Dictionary, y: float) -> void:
	var parents := _parents_of(panel,node)
	var children: Array = []
	for other: String in panel.tree.nodes:
		var entry := panel.tree.node(other)
		if entry.get("kind")!=RiftweaveTree.SEAM and (entry.get("from",[]) as Array).has(panel.focus): children.append(other)
	var row: Array = parents+[panel.focus]+children
	var pitch := minf(WAY_DX,(RiftweavePanel.MID_W-WAY_X*2.0)/maxf(row.size()-1,1))
	for i in row.size():
		var at := Vector2(RiftweavePanel.MID+WAY_X+i*pitch,y)
		var own: bool = row[i]==panel.focus
		panel.medallion(row[i],at,1,RiftweaveNodes.FRAME_CHOSEN if own else RiftweaveNodes.FRAME_SOCKET)
		panel.middle(at+Vector2(0,WAY_NAME),panel.t(panel.tree.node(row[i]).get("name")),WAY_NAME_SIZE,RiftweaveArt.PALE if own else RiftweavePanel.GREY,own,0.5)
		if (i==parents.size()-1 or i==parents.size()) and i<row.size()-1:   # arrows into and out of the node only
			panel.middle(at+Vector2(pitch*0.5,0),ARROW,ARROW_SIZE,RiftweavePanel.BRONZE_DIM,true,0.5)

static func _node_back(panel: RiftweavePanel, node: Dictionary) -> void:
	_knowledge(panel,node,"lore_wide",RiftweavePanel.RIGHT+RiftweavePanel.RIGHT_W-RiftweavePanel.MID)
	_parents(panel,node)

## The hint and the lore on the tablet `frame`, `width` wide, in the middle column.
static func _knowledge(panel: RiftweavePanel, node: Dictionary, frame: String, width: float) -> void:
	var x := RiftweavePanel.MID
	panel.heading(Vector2(x,HEAD_Y),panel.s("LORE"))
	panel.frame(frame,Vector2(x,LORE_TOP))
	var below := panel.wrapped(Vector2(x,0)+LORE_TEXT,QUOTE % panel.t(node.get("hint")),HINT_SIZE,width-LORE_TEXT.x*2.0,RiftweaveArt.PALE,true)
	panel.wrapped(Vector2(x+LORE_TEXT.x,below+LORE_GAP),panel.t(node.get("lore")),BODY_SIZE,width-LORE_TEXT.x*2.0)

## The parents the node grows from, as discs with their names.
static func _parents(panel: RiftweavePanel, node: Dictionary) -> void:
	var x := RiftweavePanel.MID
	panel.heading(Vector2(x,PARENTS_HEAD),panel.s("GROWS_FROM"))
	var parents := _parents_of(panel,node)
	for i in parents.size():
		var at := Vector2(x+PARENTS_X+i*PARENTS_DX,PARENTS_Y)
		panel.medallion(parents[i],at,1,RiftweaveNodes.FRAME_SOCKET)
		panel.middle(at+Vector2(PARENTS_NAME,0),panel.t(panel.tree.node(parents[i]).get("name")),BODY_SIZE,RiftweaveArt.PALE,false)

static func _parents_of(panel: RiftweavePanel, node: Dictionary) -> Array:
	return (node.get("from",[]) as Array).filter(func(parent: Variant) -> bool: return panel.tree.has_node_id(String(parent)))

## The element's imprint as a seal beside its line (`imprint`, a spell's own,
## leads its strands' lines; a seam lists both strands'), then the deed of every
## ring up to the node's, per strand.
static func _imprint_and_deeds(panel: RiftweavePanel, imprint: String) -> void:
	var x := RiftweavePanel.RIGHT
	var element := panel.progress.element
	panel.heading(Vector2(x,HEAD_Y),panel.s("IMPRINT_HEAD"))
	if panel.pixels!=null:
		var ink := panel.art.ink_disc(SEAL_INK)
		var extent := ink.get_size()*RiftweaveArt.TEXEL
		panel.pixels.draw_texture_rect(ink,Rect2(Vector2(x,0)+SEAL-extent*0.5,extent),false)
		var disc := panel.nodes.disc(RiftweaveTree.CORE)
		if disc!=null: panel.pixels.draw_texture(disc,(Vector2(x,0)+SEAL-disc.get_size()*0.5).round())
	panel.part("seal",Vector2(x,0)+SEAL,RiftweavePanel.ZOOM)
	var element_name := DuskrootLocale.t("ELEMENT_"+element.to_upper()) if not element.is_empty() else ""
	var rank: String = RiftweaveTexts.ROMAN[clampi(panel.progress.core_rank(),0,RiftweaveTexts.ROMAN.size()-1)]
	panel.line(Vector2(x,0)+IMPRINT_LINE,panel.s("CORE_RANK_LONG",{"element":element_name,"rank":rank}),RiftweavePanel.LINE_SIZE,panel.accent)
	var branches := panel.tree.branches_of(panel.focus)
	var lines: Array = []
	for index: Variant in branches:
		var branch: Dictionary = panel.tree.branches[int(index)]
		lines.append([panel.t(branch.get("name")),panel.t(branch.get("imprint",{}).get(element))])
	var lead := imprint if not imprint.is_empty() else (String(lines[0][1]) if lines.size()==1 else "")
	var listed := not element.is_empty() and (not imprint.is_empty() or lines.size()>1)   # the strands' lines below a spell's own, or a seam's two
	if element.is_empty() or (lead.is_empty() and not listed): lead = panel.s("IMPRINT_SEALED")   # no element yet: its force is silent
	var below := IMPRINT_TEXT.y
	if not lead.is_empty(): below = panel.wrapped(Vector2(x,0)+IMPRINT_TEXT,lead,BODY_SIZE,IMPRINT_W)+IMPRINT_GAP
	if listed:
		for entry: Array in lines:
			var text := panel.s("BRANCH_IMPRINT",{"text":entry[1]}) if lines.size()==1 else "%s: %s" % entry
			below = panel.wrapped(Vector2(x+IMPRINT_TEXT.x,below),text,RiftweavePanel.SMALL_SIZE,IMPRINT_W,RiftweavePanel.GREY)+IMPRINT_GAP
	var y := maxf(DEEDS_TOP,below+DEEDS_AFTER)
	var ring := panel.tree.ring_of(panel.focus)
	for index: Variant in branches:
		var branch: Dictionary = panel.tree.branches[int(index)]
		var opened := int(panel.progress.deeds.get(String(branch.get("id","")),1))
		for step in range(ring,1,-1):
			var lit := step==ring
			var done := step<=opened
			var head := panel.s("DEED_OF",{"ring":RiftweaveTexts.ROMAN[clampi(step,0,RiftweaveTexts.ROMAN.size()-1)]})
			if branches.size()>1: head += RiftweavePanel.DOT+panel.t(branch.get("name"))
			panel.heading(Vector2(x,y),head,lit)
			panel.part("clasp_open" if done else "clasp_closed",Vector2(x,y)+CLASP,RiftweavePanel.ZOOM,1.0 if lit else DEED_DIM)
			var deed := panel.t(panel.tree.deed(int(index),step))
			var after := panel.wrapped(Vector2(x,y)+DEED_TEXT,deed,BODY_SIZE if lit else RiftweavePanel.SMALL_SIZE,IMPRINT_W,RiftweaveArt.PALE if lit else RiftweavePanel.GREY)
			panel.line(Vector2(x+DEED_TEXT.x,after+DONE_GAP),panel.s("DONE" if done else "NOT_DONE"),RiftweavePanel.SMALL_SIZE,panel.accent if lit and done else RiftweavePanel.GREY,false)
			y += DEED_PITCH

static func _rune_front(panel: RiftweavePanel, node: Dictionary) -> void:
	var x := RiftweavePanel.MID
	var light := RiftweavePanel.RUNE_LIGHT
	panel.heading(Vector2(x,HEAD_Y),panel.s("TAB_STAGES"),false)
	var y := STAGES_TOP
	for stage: Variant in node.get("stages",[]):
		var entry: Dictionary = stage if stage is Dictionary else {}
		panel.frame("stage",Vector2(x,y),light)
		panel.gem(false,Vector2(x,y)+STAGE_GEM,light)
		panel.runes(Vector2(x,y)+STAGE_NAME,panel.t(entry.get("name")),RUNE_STAGE,RiftweavePanel.GREY)
		panel.rune_lines(Vector2(x,y)+STAGE_RUNES,panel.t(entry.get("text")),RiftweavePanel.MID_W-STAGE_MARGIN,RiftweavePanel.DIM_TEXT)
		y += STAGE_PITCH
	panel.heading(Vector2(x,y+RUNE_LORE_HEAD),panel.s("LORE"),false)   # the knowledge waits in runes too, on the same side
	panel.frame("rune_lore",Vector2(x,y+RUNE_LORE_TOP),light)
	panel.rune_lines(Vector2(x,y)+RUNE_LORE_TEXT,panel.t(node.get("lore")),RiftweavePanel.MID_W-RUNE_LORE_TEXT.x*2.0,RiftweavePanel.DIM_TEXT)
	x = RiftweavePanel.RIGHT
	panel.heading(Vector2(x,HEAD_Y),panel.s("HINT"))
	panel.frame("hint",Vector2(x,LORE_TOP))
	panel.wrapped(Vector2(x,0)+RUNE_HINT_TEXT,QUOTE % panel.t(node.get("hint")),HINT_SIZE,RiftweavePanel.RIGHT_W-RUNE_HINT_MARGIN,RiftweaveArt.PALE,true)
	panel.heading(Vector2(x,WAY_THERE_HEAD),panel.s("WAY_THERE"))
	y = WAY_THERE_TOP
	for parent: Variant in _parents_of(panel,node):
		var id := String(parent)
		panel.medallion(id,Vector2(x,y)+WAY_THERE_DISC,1,RiftweaveNodes.FRAME_SOCKET)
		panel.line(Vector2(x,y)+WAY_THERE_NAME,panel.t(panel.tree.node(id).get("name")),RiftweavePanel.LINE_SIZE,RiftweaveArt.PALE)
		panel.line(Vector2(x,y)+WAY_THERE_STATE,panel.s("IS_SET" if panel.progress.rank(id)>0 else "TAKE_FIRST"),RiftweavePanel.SMALL_SIZE,RiftweavePanel.GREY,false)
		y += WAY_THERE_PITCH
	for closed: Dictionary in panel.progress.closed_rings(panel.focus):   # a ring still closed by its deed
		panel.part("clasp_closed",Vector2(x,y)+WAY_THERE_CLASP,RiftweavePanel.ZOOM)
		panel.line(Vector2(x,y)+WAY_THERE_DEED,panel.s("DEED_OF",{"ring":RiftweaveTexts.ROMAN[clampi(int(closed.ring),0,RiftweaveTexts.ROMAN.size()-1)]}),RiftweavePanel.LINE_SIZE,RiftweaveArt.PALE)
		y = panel.wrapped(Vector2(x,y)+WAY_THERE_DEED_TEXT,panel.t(panel.tree.deed(int(closed.branch),int(closed.ring))),RiftweavePanel.SMALL_SIZE,RiftweavePanel.RIGHT_W-WAY_THERE_DEED_TEXT.x,RiftweavePanel.GREY)
