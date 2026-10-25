extends SceneTree
## The cover's looks picked on 2026-10-24 (W4), on data without a world:
##   * GroundCoverZones: a pick without lean is the old uniform one, a lean
##     slides it along the heights, a transition lowers and thins it; the
##     meadow field reaches both its short and its high zone; the open map's
##     chamfer distance stays within its bounds of the true distance, and the
##     map never reads the height grid's rim (no part of the signature) but
##     knows a rock past the quadrant.
##   * TerrainBare spots: every kind of a biome turns up; the drawn kinds
##     are bare ground, every spot keeps props off; magic has none; the
##     tops' uniforms say the same per biome slot.
##   * GroundCover's variant table: the atlas has a cell per height of every
##     kind, the stiffness table one entry per cell.

const PICKS := 64
const MOST_COUNT := 7
## Meadow and spot samples: a square of this many metres, this step.
const AREA_METRES := 120.0
const AREA_STEP := 0.5
## The chamfer metric overshoots the true distance by at most this share.
const CHAMFER_SLACK := 0.09
const RASTER := 21
## _rock_outside: a rock this far past the quadrant's edge, its radius, a
## point this far inside the edge.
const ROCK_PAST := 0.6
const ROCK_RADIUS := 0.2
const ROCK_NEAR := 0.1
const EPSILON := 0.0001

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_picks()
	_meadow()
	_chamfer()
	_open_map_rim()
	_rock_outside()
	_thinning()
	_spots()
	_variant_table()
	print("COVER ZONES: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

## Without a lean and in the open, the old pick (int(pick * count)); a lean
## keeps to its window of the heights; right at what the cover gives way to
## only the lowest.
func _picks() -> void:
	var old := 0
	var window := 0
	var lowest := 0
	for count in range(1,MOST_COUNT+1):
		for k in range(PICKS):
			var pick := float(k)/PICKS
			if GroundCoverZones.pick_variant(count,pick,-1.0,1.0)!=int(pick*count): old += 1
			var short := GroundCoverZones.pick_variant(count,pick,0.0,1.0)
			var high := GroundCoverZones.pick_variant(count,pick,1.0,1.0)
			if short>=ceili(count*GroundCoverZones.PICK_WINDOW)+1 or high<floori(count*(1.0-GroundCoverZones.PICK_WINDOW)): window += 1
			if GroundCoverZones.pick_variant(count,pick,0.7,0.0)!=0: lowest += 1
	check(old==0,"no lean, in the open: the old uniform pick (%d differ)" % old)
	check(window==0,"a lean keeps the pick to its window of heights (%d outside)" % window)
	check(lowest==0,"at what the cover gives way to only the lowest variant (%d higher)" % lowest)

## The grass meadow reaches its short zone and its high one, its lean
## always within [0, 1].
func _meadow() -> void:
	var style := GroundCover.style_of("grass")
	check(style.has("meadow") and style.has("transition"),"grass carries a meadow and a transition (user pick 2026-10-24)")
	if not style.has("meadow"): return
	var corners := {}
	var details := {}
	var short := 0
	var high := 0
	var outside := 0
	var steps := int(AREA_METRES/AREA_STEP)
	for j in range(steps):
		for i in range(steps):
			var lean := GroundCoverZones.meadow(style,i*AREA_STEP,j*AREA_STEP,GroundCover._hash(i,j,GroundCoverZones.BORDER_SALT),corners,details)
			if lean<0.0 or lean>1.0: outside += 1
			if lean<=0.0: short += 1
			if lean>=1.0: high += 1
	check(outside==0,"the meadow's lean stays within [0, 1] (%d outside)" % outside)
	check(short>0 and high>0,"the meadow has short and high zones (%d short, %d high samples)" % [short,high])
	check(GroundCoverZones.tall_share(style,0.0)<GroundCoverZones.tall_share(style,1.0),"the high zone grows more tall cover than the short one")

## One feature in a raster: its neighbours a cell and a diagonal away, every
## cell within the chamfer's slack of the true distance.
func _chamfer() -> void:
	var distance := PackedFloat32Array()
	distance.resize(RASTER*RASTER)
	distance.fill(INF)
	var centre := RASTER/2
	distance[centre*RASTER+centre] = 0.0
	GroundCoverZones._chamfer(distance,RASTER)
	var cell := GroundCoverZones.OPEN_CELL
	check(absf(distance[centre*RASTER+centre+1]-cell)<EPSILON,"a cell's neighbour lies one cell away")
	check(absf(distance[(centre+1)*RASTER+centre+1]-cell*GroundCoverZones.DIAGONAL)<EPSILON,"its diagonal neighbour one diagonal away")
	var off := 0
	for j in range(RASTER):
		for i in range(RASTER):
			var real := Vector2(i-centre,j-centre).length()*cell
			var got := distance[j*RASTER+i]
			if got<real-EPSILON or got>real*(1.0+CHAMFER_SLACK)+EPSILON: off += 1
	check(off==0,"the chamfer distance stays within its slack of the true distance (%d off)" % off)

## The grass open map of a level quadrant with one dug column inside: the
## same whatever the height grid's rim holds (none hit: a neighbour not yet
## resident, or other ground), and the dug column gives way.
func _open_map_rim() -> void:
	var size := GroundCoverField.QUADRANT_METRES
	var nodes := GroundCover.grid_nodes(size)
	var inner := GroundCover.inner_nodes(size)
	var dug := Vector2i(inner.x+5,inner.x+7)
	var maps: Array = []
	for rim: float in [1.0,NAN,3.0]:
		var heights := PackedFloat32Array()
		heights.resize(nodes*nodes)
		var support := PackedByteArray()
		support.resize(nodes*nodes)
		for j in range(nodes):
			for i in range(nodes):
				var inside := i>=inner.x and j>=inner.x and i<inner.x+inner.y and j<inner.x+inner.y
				heights[j*nodes+i] = 1.0 if inside else rim
				support[j*nodes+i] = 0 if Vector2i(i,j)==dug else 1
		heights[dug.y*nodes+dug.x] = 0.0
		var cells := []
		for k in range(int(ceilf(size/TerrainPresenter.CELL_METRES))**2): cells.append(null)
		var plan := {"origin":Vector2.ZERO,"size":size,"offset":Vector3.ZERO,
			"grid":{"heights":heights,"nodes":nodes,"first":-Vector2.ONE*GroundCover.GRID_PAD,"step":GroundCover.GRID_STEP},
			"support":support,"pools":[],"liquid":{},"solids":[],"buckets":GroundCoverProps.buckets(Vector2.ZERO,size,[],[],[]),
			"bare_cells":cells,"natural":null}
		maps.append(GroundCoverZones.open_map(plan,GroundCover.style_of("grass")))
	var first: Dictionary = maps[0]
	check(not first.is_empty(),"grass builds an open map")
	if first.is_empty(): return
	for k in range(1,maps.size()):
		check((maps[k] as Dictionary).distance==first.distance,"the open map never reads the grid's rim (rim %d)" % k)
	var at := -Vector2.ONE*GroundCover.GRID_PAD+Vector2(dug)*GroundCover.GRID_STEP
	check(GroundCoverZones.open_at(GroundCover.style_of("grass"),first,at.x,at.y)<0.5,"a dug column gives way")
	check(GroundCoverZones.open_at(GroundCover.style_of("grass"),first,size*0.5+3.0,size*0.5-3.0)>=1.0,"open ground away from it is open")

## A rock wholly past the quadrant's edge thins the cover inside it
## (found by Codex's review, 2026-10-24: the map read the quadrant's own
## buckets only).
func _rock_outside() -> void:
	var size := GroundCoverField.QUADRANT_METRES
	var nodes := GroundCover.grid_nodes(size)
	var heights := PackedFloat32Array()
	heights.resize(nodes*nodes)
	heights.fill(1.0)
	var support := PackedByteArray()
	support.resize(nodes*nodes)
	support.fill(1)
	var cells := []
	for k in range(int(ceilf(size/TerrainPresenter.CELL_METRES))**2): cells.append(null)
	var rock := CylinderShape3D.new()
	rock.radius = ROCK_RADIUS
	var plan := {"origin":Vector2.ZERO,"size":size,"offset":Vector3.ZERO,
		"grid":{"heights":heights,"nodes":nodes,"first":-Vector2.ONE*GroundCover.GRID_PAD,"step":GroundCover.GRID_STEP},
		"support":support,"pools":[],"liquid":{},"solids":[[Transform3D(Basis(),Vector3(size+ROCK_PAST,0.0,size*0.5)).affine_inverse(),rock,1.0]],
		"buckets":GroundCoverProps.buckets(Vector2.ZERO,size,[],[],[]),"bare_cells":cells,"natural":null}
	var style := GroundCover.style_of("grass")
	var map := GroundCoverZones.open_map(plan,style)
	var near := GroundCoverZones.open_at(style,map,size-ROCK_NEAR,size*0.5)
	check(near<1.0,"a rock past the quadrant's edge thins the cover inside it (open %.2f)" % near)
	check(GroundCoverZones.open_at(style,map,size*0.5,size*0.5)>=1.0,"far from it the cover is open")

## Away from what it gives way to every tuft grows; right at it about the
## transition's keep share.
func _thinning() -> void:
	var style := GroundCover.style_of("grass")
	if not style.has("transition"): return
	var kept := 0
	var open_kept := 0
	for k in range(PICKS*PICKS):
		var thin := GroundCover._hash(k,7,GroundCoverZones.THIN_SALT)
		if GroundCoverZones.grows(style,0.0,thin): kept += 1
		if GroundCoverZones.grows(style,1.0,thin): open_kept += 1
	var share := float(kept)/(PICKS*PICKS)
	check(open_kept==PICKS*PICKS,"in the open every tuft grows")
	check(absf(share-float(style.transition.keep))<0.05,"right at it the keep share grows (%.2f)" % share)

## The spots of the green biomes: every kind turns up, drawn kinds are bare,
## every spot keeps props off; none in magic; the tops' uniforms agree.
func _spots() -> void:
	for biome: String in TerrainBare.SPOTS:
		var spec: Array = TerrainBare.SPOTS[biome]
		var seen := {}
		var bare_wrong := 0
		var props_wrong := 0
		var steps := int(AREA_METRES/AREA_STEP)
		for j in range(steps):
			for i in range(steps):
				var x := i*AREA_STEP
				var z := j*AREA_STEP
				var kind := TerrainBare.spot_at(biome,x,z)
				if kind.is_empty(): continue
				seen[kind] = true
				var drawn := not str(TerrainBare.KINDS[kind]).is_empty()
				if drawn and not TerrainBare.bare_at(biome,x,z): bare_wrong += 1
				if not TerrainBare.clear_at(biome,x,z): props_wrong += 1
		check(seen.size()==(spec[1] as Array).size(),"%s: every spot kind turns up (%s)" % [biome,seen.keys()])
		check(bare_wrong==0,"%s: a drawn kind's spot is bare ground (%d not)" % [biome,bare_wrong])
		check(props_wrong==0,"%s: every spot keeps props off (%d not)" % [biome,props_wrong])
	var magic := 0
	for k in range(PICKS*PICKS): magic += 0 if TerrainBare.spot_at("magic",k*0.37,k*0.71).is_empty() else 1
	check(magic==0,"magic has no spots (user 2026-10-23)")
	var material := ShaderMaterial.new()
	TerrainBare.spot_parameters(material)
	var kinds: PackedInt32Array = material.get_shader_parameter("spot_kinds")
	var upto: PackedFloat32Array = material.get_shader_parameter("spot_upto")
	var shares: PackedFloat32Array = material.get_shader_parameter("spot_share")
	check(shares.size()==TerrainPresenter.BIOME_SLOTS and kinds.size()==TerrainPresenter.BIOME_SLOTS*TerrainBare.MOST_KINDS and upto.size()==kinds.size(),"the tops get a share per biome slot and MOST_KINDS kinds each")
	var wrong := 0
	for slot in range(TerrainPresenter.BIOME_SLOTS):
		var biome: String = TerrainPresenter.BIOME_INDEX[mini(slot,TerrainPresenter.BIOME_INDEX.size()-1)]
		var spec: Array = TerrainBare.SPOTS.get(biome,[0.0,[]])
		if absf(shares[slot]-float(spec[0]))>EPSILON: wrong += 1
		for k in range(TerrainBare.MOST_KINDS):
			var code := kinds[slot*TerrainBare.MOST_KINDS+k]
			if k>=(spec[1] as Array).size():
				if code!=TerrainBare.NO_KIND: wrong += 1
				continue
			var entry: Array = spec[1][k]
			var drawn := str(TerrainBare.KINDS[str(entry[0])])
			var worn := float(entry[2]) if entry.size()>2 else 0.0
			var expected := TerrainBare.SETS.find(drawn) if not drawn.is_empty() else (TerrainBare.slot(biome) if worn>0.0 else TerrainBare.COVER_KIND)
			if code!=expected: wrong += 1
			var share: float = (material.get_shader_parameter("spot_wear") as PackedFloat32Array)[slot*TerrainBare.MOST_KINDS+k]
			if absf(share-(1.0 if not drawn.is_empty() else worn))>EPSILON: wrong += 1
		if not (spec[1] as Array).is_empty() and absf(upto[slot*TerrainBare.MOST_KINDS+(spec[1] as Array).size()-1]-1.0)>EPSILON: wrong += 1
	check(wrong==0,"the tops' spot uniforms mirror SPOTS (%d wrong)" % wrong)

## A cell per height of every kind (short, tall, spot kinds) in the atlas,
## a stiffness per cell, the spot kinds after the tall ones.
func _variant_table() -> void:
	for texture_set: String in GroundCover.STYLES:
		if not GroundCover.has_tufts(texture_set): continue
		var style := GroundCover.style_of(texture_set)
		var cells := 0
		for entry: Array in GroundCover.variant_kinds(style): cells += ((entry[0] as Dictionary).px as Array).size()
		var image := GroundCoverAtlas.build(texture_set,style)
		check(image.get_width()==cells*(style.cell as Vector2i).x,"%s: the atlas holds a cell per height of every kind" % texture_set)
		check(GroundCover._stiffness(texture_set).size()==cells,"%s: a stiffness per atlas cell" % texture_set)
		var counts := GroundCover.variant_counts(style)
		for spot: String in GroundCover.spot_variants(style):
			var kinds: Vector2i = GroundCover.spot_variants(style)[spot]
			check(kinds.x>=counts.x+counts.y and kinds.x+kinds.y<=cells,"%s: the %s spot's cells follow the tall ones" % [texture_set,spot])
	check(not GroundCover.spot_variants(GroundCover.style_of("grass")).is_empty(),"grass grows its own kinds on moss and trampled spots")
