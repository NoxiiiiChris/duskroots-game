class_name RiftweaveTree
extends RefCounted
## The Rissgeflecht's static data (plan progression.md §6.1 and §6.2): branches,
## nodes with their stages, seams, spells and their casting forms, the core's
## ranks, the turning ring's lens seats, the spell levels and the texts in
## every language. Read once from
## res://data/riftweave/riftweave.json, which tools/riftweave/tree_data.py
## writes from the prototype's one source and checks against the art version.
## Read-only and shared; a player's state is a RiftweaveProgress. Loaded through
## the resource system like SfxCatalogue, so exported builds read it the same
## way; anything malformed leaves the tree invalid (fail closed) and is named.

const PATH := "res://data/riftweave/riftweave.json"
const CORE := "core"
const SEAM := "seam"
const KINDS := ["node","keystone",SEAM]
const LANGUAGES := ["de","en"]
const FIELDS := ["art","rings","branches","nodes","spells","lenses","core","spellLevels","strings","progress"]

var valid := false
var problem := ""
var art := ""
## The tree's name in every language.
var title: Dictionary = {}
var rings := 0
var branches: Array = []
var nodes: Dictionary = {}
var spells: Dictionary = {}
## casting form id -> its entry (name, how, mastery)
var forms: Dictionary = {}
var lenses: Array = []
var core_ranks: Array = []
var spell_levels: Array = []
var strings: Dictionary = {}
## The sample state shown until the A6 balancing (user 2026-10-15): nothing is
## saved yet, so a world opens the screen with this.
var sample_progress: Dictionary = {}
var _total_stages := 0

static func load_default() -> RiftweaveTree:
	var resource: Variant = load(PATH) if ResourceLoader.exists(PATH) else null
	return from_data(resource.data if resource is JSON else null)

static func from_data(value: Variant) -> RiftweaveTree:
	var tree := RiftweaveTree.new()
	tree.problem = tree._read(value)
	tree.valid = tree.problem.is_empty()
	if not tree.valid: push_warning("RiftweaveTree: %s" % tree.problem)
	return tree

func node(id: String) -> Dictionary:
	return nodes.get(id,{})

func has_node_id(id: String) -> bool:
	return nodes.has(id)

func spell(id: String) -> Dictionary:
	return spells.get(id,{})

func form(id: String) -> Dictionary:
	return forms.get(id,{})

## Every stage of every node: no player holds more points than this.
func total_stages() -> int:
	return _total_stages

func stages(id: String) -> int:
	return node(id).get("stages",[]).size()

## The branches a node belongs to: a seam's two, a node's one (indices).
func branches_of(id: String) -> Array:
	var entry := node(id)
	return entry.branches if entry.get("kind")==SEAM else [entry.get("branch",-1)]

## A seam between two rings counts as the lower one.
func ring_of(id: String) -> int:
	return int(floor(float(node(id).get("ring",0))))

func branch_id(index: int) -> String:
	return String(branches[index].id) if index>=0 and index<branches.size() else ""

## The deed that opens `ring` of branch `index` (the first ring is open).
func deed(index: int, ring: int) -> Dictionary:
	var deeds: Array = branches[index].deeds if index>=0 and index<branches.size() else []
	return deeds[ring-2] if ring>=2 and ring-2<deeds.size() else {}

## A text of the data in `language`, the first language when it is missing.
static func text(value: Variant, language: String) -> String:
	if not value is Dictionary: return ""
	return String(value.get(language,value.get(LANGUAGES[0],"")))

func _read(value: Variant) -> String:
	if not value is Dictionary: return "%s is missing or not an object" % PATH
	for field: String in FIELDS:
		if not value.has(field): return "the data has no '%s'" % field
	if not (value.rings is int or value.rings is float): return "rings is a number"
	if not value.branches is Array or not value.nodes is Dictionary or not value.spells is Dictionary \
			or not value.core is Array or not value.lenses is Array or not value.spellLevels is Array:
		return "branches, core, lenses and spell levels are lists, nodes and spells objects"
	art = String(value.art)
	rings = int(value.rings)
	branches = value.branches
	spells = value.spells
	lenses = value.lenses
	core_ranks = value.core
	spell_levels = value.spellLevels
	strings = value.strings if value.strings is Dictionary else {}
	title = value.get("title") if value.get("title") is Dictionary else {}
	sample_progress = value.progress if value.progress is Dictionary else {}
	if rings<1 or branches.is_empty(): return "the tree needs a ring and a branch"
	for branch: Variant in branches:
		if not branch is Dictionary or not branch.get("id") is String or not branch.get("deeds") is Array or branch.deeds.size()!=rings-1:
			return "every branch needs an id and a deed per ring after the first"
	for id: String in spells:
		var record: Variant = spells[id]
		if not record is Dictionary or not record.get("source") is Dictionary or not record.get("form") is String:
			return "spell %s needs a source and a casting form" % id
	# A spell's numbers come from its combat data (SpellText), filled once
	# here, so every page and the glyph warm-up read the final texts.
	var texts: Variant = SpellText.filled(spells,LANGUAGES)
	if texts is String: return texts
	spells = texts
	if not value.get("forms",[]) is Array: return "the casting forms are a list"
	for entry: Variant in value.get("forms",[]):
		if not entry is Dictionary or not entry.get("id") is String: return "every casting form needs an id"
		forms[entry.id] = entry
	if core_ranks.is_empty() or not _rows(core_ranks,["at","lenses","slots"]) or int(core_ranks[0].at)!=0:
		return "every core rank needs at, lenses and slots, the first at 0 stages"
	if spell_levels.is_empty() or not _rows(spell_levels,["uses"]): return "every spell level needs its uses"
	for seat: Variant in lenses:
		if not (seat is int or seat is float) or int(seat)<0 or int(seat)>=branches.size(): return "a lens seat names no branch"
	for id: String in value.nodes:
		var entry: Variant = value.nodes[id]
		var wrong := _node_problem(id,entry)
		if not wrong.is_empty(): return wrong
		nodes[id] = entry
		_total_stages += entry.stages.size()
	for id: String in nodes:
		for parent: Variant in nodes[id].from:
			if parent!=CORE and not nodes.has(parent): return "%s grows from unknown %s" % [id,parent]
		if nodes[id].has("spell") and not spells.has(nodes[id].spell): return "%s unlocks unknown spell %s" % [id,nodes[id].spell]
	return ""

## Every row an object whose `keys` are numbers.
static func _rows(rows: Array, keys: Array) -> bool:
	for row: Variant in rows:
		if not row is Dictionary: return false
		for key: String in keys:
			if not (row.get(key) is int or row.get(key) is float): return false
	return true

func _node_problem(id: String, entry: Variant) -> String:
	if not entry is Dictionary: return "%s is not an object" % id
	if not entry.get("kind") in KINDS: return "%s has an unknown kind" % id
	if not entry.get("from") is Array or entry.from.is_empty(): return "%s grows from nothing" % id
	if not entry.get("stages") is Array or entry.stages.is_empty(): return "%s has no stage" % id
	var count := branches.size()
	if entry.kind==SEAM:
		if not entry.get("branches") is Array or entry.branches.size()!=2: return "%s needs its two branches" % id
		for index: Variant in entry.branches:
			if not (index is int or index is float) or int(index)<0 or int(index)>=count: return "%s names an unknown branch" % id
	elif not (entry.get("branch") is int or entry.get("branch") is float) or int(entry.branch)<0 or int(entry.branch)>=count:
		return "%s names an unknown branch" % id
	if not (entry.get("ring") is int or entry.get("ring") is float): return "%s has no ring" % id
	var ring := float(entry.ring)
	if ring<1.0 or ring>float(rings): return "%s lies outside rings 1..%d" % [id,rings]
	return ""
