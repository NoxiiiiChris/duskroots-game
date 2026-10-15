class_name RiftweaveTree
extends RefCounted
## The Rissgeflecht's static data (plan progression.md §6.1 and §6.2): branches,
## nodes with their stages, seams, spells, the core's ranks, the turning ring's
## lens seats, the spell levels and the texts in every language. Read once from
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
var rings := 0
var branches: Array = []
var nodes: Dictionary = {}
var spells: Dictionary = {}
var lenses: Array = []
var core_ranks: Array = []
var spell_levels: Array = []
var strings: Dictionary = {}
## The sample state shown until the A6 balancing (user 2026-10-15): nothing is
## saved yet, so a world opens the screen with this.
var sample_progress: Dictionary = {}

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
	sample_progress = value.progress if value.progress is Dictionary else {}
	for id: String in value.nodes:
		var entry: Variant = value.nodes[id]
		var wrong := _node_problem(id,entry)
		if not wrong.is_empty(): return wrong
		nodes[id] = entry
	for id: String in nodes:
		for parent: Variant in nodes[id].from:
			if parent!=CORE and not nodes.has(parent): return "%s grows from unknown %s" % [id,parent]
		if nodes[id].has("spell") and not spells.has(nodes[id].spell): return "%s unlocks unknown spell %s" % [id,nodes[id].spell]
	if core_ranks.is_empty() or int(core_ranks[0].get("at",-1))!=0: return "the core's first rank starts at 0 stages"
	return ""

func _node_problem(id: String, entry: Variant) -> String:
	if not entry is Dictionary: return "%s is not an object" % id
	if not entry.get("kind") in KINDS: return "%s has an unknown kind" % id
	if not entry.get("from") is Array or entry.from.is_empty(): return "%s grows from nothing" % id
	if not entry.get("stages") is Array or entry.stages.is_empty(): return "%s has no stage" % id
	var count := branches.size()
	if entry.kind==SEAM:
		if not entry.get("branches") is Array or entry.branches.size()!=2: return "%s needs its two branches" % id
		for index: Variant in entry.branches:
			if int(index)<0 or int(index)>=count: return "%s names an unknown branch" % id
	elif int(entry.get("branch",-1))<0 or int(entry.get("branch",-1))>=count:
		return "%s names an unknown branch" % id
	var ring := float(entry.get("ring",0))
	if ring<1.0 or ring>float(rings): return "%s lies outside rings 1..%d" % [id,rings]
	return ""
