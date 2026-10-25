class_name RiftToolMatter
extends RefCounted
## The rift tool's matter side (split out of RiftTool in A4.5): the
## TerrainEditAuthority cost hook (energy, building material through
## StructureAuthority.pay, dissolved matter and remnant finds), shape
## discovery from free strokes, and the pixel bursts of accepted strokes,
## placements and removals.

var tool: RiftTool

## Recent free builds for stairs/ramp discovery: {cells, top, centre}.
var _builds: Array[Dictionary] = []

## Props/remnants the last accepted intent dissolved (for their effects).
var fx_props: Array = []

## TerrainEditAuthority cost hook (atomic: checks everything, then charges).
## Removed steps, scooped water and dissolved props cost rift energy; built
## steps cost the intent's material 1:1 and are trimmed in stroke order to
## what the memory and the feeding chests hold (partial build; A4.5: paid
## by StructureAuthority.pay). Dissolved matter and remnant finds are
## credited to the actor's matter memory.
func charge(intent: Dictionary, planned: Dictionary, summary: Dictionary) -> String:
	var authority: DuskrootWorld = tool.app.session.world
	var actor: String = intent.actor
	var memory: MatterMemory = authority.player_matter(actor)
	var vitals: PlayerVitalsState = authority.player_vitals(actor)
	if memory==null or vitals==null: return "energy"
	var id: String = str(intent.get("material",""))
	var trimmed := false
	if intent.op=="swap":
		var left := tool.world.builds.supply.available(actor,id)
		for column: Vector2i in planned.keys():
			if left<int(intent.steps):
				planned.erase(column)
				trimmed = true
			else: left -= int(intent.steps)
		summary = tool.world.authority.matter_of(intent,planned)
		if planned.is_empty(): return "material"
	elif not id.is_empty() and int(summary.raised_steps)>0:
		var left := tool.world.builds.supply.available(actor,id)
		for column: Vector2i in planned.keys():
			var now := tool.world.authority.height(column)
			var target: int = planned[column]
			if target<=now: continue
			var take := mini(target-now,left)
			left -= take
			if take==0: planned.erase(column)
			else: planned[column] = now+take
		summary = tool.world.authority.matter_of(intent,planned,summary.props,int(summary.water))
		if planned.is_empty() and summary.props.is_empty() and int(summary.water)==0: return "material"
	var steps := int(summary.removed_steps)+int(summary.water)+RiftTool.PROP_ENERGY_STEPS*(summary.props as Array).size()
	# A Bruchwelle's ring was paid by the spell (spells.md §1, user
	# 2026-10-16): its dissolve takes no energy, its matter is credited.
	var spell_paid: bool = intent.op=="set" and str(intent.get("fit",""))=="cut" and authority.spells.take_dissolve(actor,str(intent.get("intent_id","")))
	var cost := 0.0 if spell_paid else float(steps)*vitals.rift_energy_max/RiftTool.DISSOLVE_STEPS_PER_POOL
	if cost>0.0 and vitals.rift_energy<cost: return "energy"
	if not tool.world.builds.supply.pay(actor,summary.built): return "material"
	if cost>0.0: authority.spend_rift_energy(actor,cost)
	var gains: Dictionary = summary.dissolved.duplicate()
	var notes: Array[String] = []
	for info: Dictionary in summary.props:
		if not (info.find as Dictionary).is_empty(): notes.append(_take_find(actor,info.find,gains))
	var learned: Array = authority.credit_matter(actor,gains).learned
	# Dissolving is loud: fragment creatures near the site hear it (Glutkaefer,
	# Eisschnepfe); building and swapping without gains are not.
	if not gains.is_empty() and intent.has("center") and tool.app!=null and tool.app.mobs!=null:
		var site := (Vector2(float(intent.center[0]),float(intent.center[1]))+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
		tool.app.mobs.noise(Vector3(site.x,0.0,site.y),gains.keys())
	var discovered := not learned.is_empty() or notes.any(func(n: String) -> bool: return not n.is_empty())
	if discovered and tool.app.audio!=null: tool.app.audio.play(&"sfx_note_discovery")
	for learned_id: String in learned:
		notes.append(DuskrootLocale.t("TOOL_LEARNED_MATERIAL") % DuskrootLocale.t("MAT_"+learned_id.to_upper()))
	if trimmed or (int(summary.raised_steps)>0 and planned.size()>0 and _short(intent,planned)):
		notes.append(DuskrootLocale.t("TOOL_NO_MATERIAL"))
	# A discovery (a learned material, a find) keeps the line in the HUD.
	if not notes.is_empty(): tool.say(" · ".join(notes.filter(func(n: String) -> bool: return not n.is_empty())),not discovered)
	fx_props = (summary.props as Array).duplicate()
	return ""

## Particle bursts for an accepted stroke (A3 feedback): dissolved columns
## throw pixel chunks and dust in the colours of what was removed, built
## columns puff in their material colour, props burst, remnants sparkle.
## At most FX_COLUMNS evenly spread columns per stroke.
const FX_COLUMNS := 28

## `below`: further columns that burst at their own step instead of their
## top ({column: step}; Graben's new hollows on their floors).
func effects(result: Dictionary, fit: String, below: Dictionary = {}) -> void:
	var pool: PixelParticles = tool.app.particles if tool.app!=null else null
	if pool==null: return
	var matter: Dictionary = result.get("matter",{})
	var changed: Array = (result.changed as Array).duplicate()
	var listed := {}
	for column: Vector2i in changed: listed[column] = true
	for column: Vector2i in below:
		if not listed.has(column): changed.append(column)
	var own := changed.size()
	var removed: Array = []
	for id: String in matter.get("dissolved",{}):
		if id!="water": removed.append(MaterialRegistry.COLOURS.get(id,Color.GRAY))
	var built: Array = []
	for id: String in matter.get("built",{}): built.append(MaterialRegistry.COLOURS.get(id,Color.GRAY))
	if own>0:
		var every := maxi(1,ceili(float(own)/FX_COLUMNS))
		var scale := clampf(6.0/sqrt(float(own)),0.35,1.0)
		for index in range(0,own,every):
			var column: Vector2i = changed[index]
			var step := int(below[column]) if below.has(column) else tool.world.authority.height(column)
			var top := Vector3((column.x+0.5)*TerrainEdits.COLUMN_METRES,float(step)*TerrainEdits.STEP_METRES+0.05,
				(column.y+0.5)*TerrainEdits.COLUMN_METRES)
			if fit=="fill" or (fit=="level" and not built.is_empty() and removed.is_empty()):
				pool.emit("place",top,built if not built.is_empty() else [Color("c8b890")],scale)
			else:
				pool.emit("chunks",top,removed if not removed.is_empty() else [Color("8a7a5a")],scale)
				pool.emit("dust",top,removed if not removed.is_empty() else [Color("8a7a5a")],scale)
	if int(matter.get("water",0))>0 and tool.target_column!=null:
		pool.emit("splash",tool.target_point,[Color("4f8fd0"),Color("a8d4f0")],1.5)
	for info: Dictionary in fx_props:
		var at: Vector3 = info.position
		if not (info.find as Dictionary).is_empty():
			var look: Dictionary = RiftFx.REMNANT_STYLES.get(info.find.kind,RiftFx.REMNANT_STYLES.cache)
			pool.emit("sparkle",at+Vector3.UP*0.3,[look.core,look.mid,look.edge],1.5)
			continue
		var colours: Array = []
		for id: String in info.yield: colours.append(MaterialRegistry.COLOURS.get(id,Color.GRAY))
		pool.emit("chunks",at+Vector3.UP*0.4,colours,1.6)
		pool.emit("dust",at+Vector3.UP*0.1,colours,1.2)

## True when the intent wanted more steps than were built (partial build).
func _short(intent: Dictionary, planned: Dictionary) -> bool:
	if intent.op!="set": return false
	for entry: Array in intent.targets:
		var column := Vector2i(int(entry[0]),int(entry[1]))
		if int(entry[2])>tool.world.authority.height(column) and int(planned.get(column,tool.world.authority.height(column)))<int(entry[2]): return true
	return false

## A rift remnant's content (A3 world find): an unknown shape, an unknown
## recipe, else (or for a cache) matter added to `gains`. Returns the note.
func _take_find(actor: String, find: Dictionary, gains: Dictionary) -> String:
	var authority: DuskrootWorld = tool.app.session.world
	var memory: MatterMemory = authority.player_matter(actor)
	authority.found_remnant(actor)
	# Every remnant also holds a little rift essence (A4).
	gains["essence"] = int(gains.get("essence",0))+MaterialRegistry.remnant_essence(int(find.get("seed",0)))
	var ancient := str(find.get("ancient",""))
	if not ancient.is_empty():
		# The newest unseen line, else the last one again (all three known).
		var line := authority.learn_lore(actor,ancient)
		tool.lore_card = {"ancient":ancient,"line":line if line>0 else MatterMemory.LORE_LINES,"time":RiftTool.LORE_SECONDS}
		if tool.app.audio!=null: tool.app.audio.play(&"sfx_note_ancient_teaser")
	# A4.5 shape splinters: a remnant that holds one, or a splinter find,
	# teaches the next unknown special furniture piece.
	var taught := ""
	if bool(find.get("splinter",false)) or find.kind=="splinter":
		for piece: String in MaterialRegistry.SPECIAL_PIECES:
			if not memory.has_piece(piece) and authority.learn_piece(actor,piece):
				taught = DuskrootLocale.t("BASE_LEARNED_PIECE") % DuskrootLocale.t("FURN_"+piece.to_upper())
				break
	if find.kind=="splinter": return taught
	if not taught.is_empty(): tool.say(taught,false)
	if find.kind=="shape":
		for shape: String in MaterialRegistry.DISCOVERABLE_SHAPES:
			if not memory.has_shape(shape) and authority.learn_shape(actor,shape):
				return DuskrootLocale.t("TOOL_LEARNED_SHAPE") % RiftToolWheel.entry_name(ModeWheel.TEMPLATE,shape)
	elif find.kind=="recipe":
		for recipe: String in MaterialRegistry.RECIPES:
			if not memory.has_recipe(recipe) and authority.learn_recipe(actor,recipe):
				return DuskrootLocale.t("TOOL_LEARNED_RECIPE") % DuskrootLocale.t("MAT_"+MaterialRegistry.result_of(recipe).to_upper())
	gains[find.material] = int(gains.get(find.material,0))+int(find.amount)
	return DuskrootLocale.t("TOOL_FOUND_CACHE") % [int(find.amount),DuskrootLocale.t("MAT_"+str(find.material).to_upper())]

## Shape discovery from a free Shape stroke (user rules 2026-09-26).
func discover(cells: Array[Vector2i]) -> void:
	var top := tool.base_level+tool.steps
	var found: Array[String] = []
	var low := cells[0]
	var high := cells[0]
	var centre := Vector2.ZERO
	for cell: Vector2i in cells:
		low = Vector2i(mini(low.x,cell.x),mini(low.y,cell.y))
		high = Vector2i(maxi(high.x,cell.x),maxi(high.y,cell.y))
		centre += Vector2(cell)
	centre /= cells.size()
	if not tool.strokes.closed() and cells.size()>=RiftTool.WALL_MIN_CELLS and cells.size()==tool.path.size() and tool.steps>=RiftTool.WALL_MIN_STEPS: found.append("wall")
	var span := high-low+Vector2i.ONE
	if span.x<=2 and span.y<=2 and tool.steps>=RiftTool.PILLAR_MIN_STEPS: found.append("pillar")
	var own := {}
	for cell: Vector2i in cells: own[cell] = true
	var build := {"cells":own,"top":top,"centre":centre,"rises":[],"dir":Vector2i.ZERO}
	if not _builds.is_empty():
		var last: Dictionary = _builds[-1]
		var rise := top-int(last.top)
		var delta: Vector2 = centre-(last.centre as Vector2)
		var dir := Vector2i(signi(roundi(delta.x)),0) if absf(delta.x)>=absf(delta.y) else Vector2i(0,signi(roundi(delta.y)))
		if rise>=1 and rise<=2 and _touches(own,last.cells) and (last.dir==Vector2i.ZERO or last.dir==dir):
			build.rises = (last.rises as Array)+[rise]
			build.dir = dir
	_builds.append(build)
	if _builds.size()>8: _builds.pop_front()
	var rises: Array = build.rises
	if rises.size()+1>=RiftTool.STAIRS_BUILDS: found.append("stairs")
	if rises.size()+1>=RiftTool.RAMP_BUILDS and rises.all(func(r: int) -> bool: return r==1): found.append("ramp")
	var notes: Array[String] = []
	for shape: String in found:
		if tool.app.session.world.learn_shape(tool.actor(),shape):
			notes.append(DuskrootLocale.t("TOOL_LEARNED_SHAPE") % RiftToolWheel.entry_name(ModeWheel.TEMPLATE,shape))
	if not notes.is_empty():
		tool.say(" · ".join(notes),false)
		tool.changed.emit()
		if tool.app.audio!=null: tool.app.audio.play(&"sfx_note_discovery")

## True when two cell sets touch side by side without overlapping.
static func _touches(a: Dictionary, b: Dictionary) -> bool:
	var touching := false
	for cell: Vector2i in a:
		if b.has(cell): return false
		for step: Vector2i in TerrainEditAuthority.NEIGHBOURS:
			if b.has(cell+step): touching = true
	return touching

## Pixel bursts where pieces and plates appeared or dissolved.
func build_effects(result: Dictionary) -> void:
	var pool: PixelParticles = tool.app.particles if tool.app!=null else null
	if pool==null: return
	var spots: Array[Vector3] = []
	for id: String in result.get("placed",[]):
		var value := tool.world.structures.piece(id)
		if not value.is_empty(): spots.append(_piece_centre(value))
	for value: Dictionary in result.get("removed_pieces",[]): spots.append(_piece_centre(value))
	var plates: Array = result.get("plates",[])
	var every := maxi(1,ceili(float(plates.size())/FX_COLUMNS))
	for index in range(0,plates.size(),every):
		var key: Vector3i = plates[index]
		spots.append(Vector3((key.x+0.5)*TerrainEdits.COLUMN_METRES,key.y*TerrainEdits.STEP_METRES+0.1,(key.z+0.5)*TerrainEdits.COLUMN_METRES))
	var colours := [MaterialRegistry.COLOURS.get(tool.material,Color("c8b890"))]
	for id: String in result.get("refund",{}): colours.append(MaterialRegistry.COLOURS.get(id,Color.GRAY))
	for spot: Vector3 in spots.slice(0,FX_COLUMNS):
		pool.emit("place" if result.get("removed",[]).is_empty() and result.get("refund",{}).is_empty() else "chunks",spot,colours,0.8)

static func _piece_centre(value: Dictionary) -> Vector3:
	var column: Vector2i = value.column
	return Vector3((column.x+0.5)*TerrainEdits.COLUMN_METRES,int(value.level)*TerrainEdits.STEP_METRES+0.3,(column.y+0.5)*TerrainEdits.COLUMN_METRES)
