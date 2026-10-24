class_name LookProbeWind
extends Node3D
## One shared wind for the look probe (visual-finish.md §16.3 item 7,
## §16.11): one direction, strength and field of gust bands for the grass,
## the props, the water, the clouds, the mist and the rain. The game's own
## wind (wind_gusts.gdshaderinc: world_wind and its gust bands) takes the
## probe's direction and bands through probe_wind and probe_gust, so the
## grass and the props sway with the same gusts that ruffle the lake
## (dr_probe_water.gdshaderinc) and the clouds and mist drift the same way.
## The game's standing grass (ground cover) grows on scene 1's meadow round
## the focus, so the gusts can be seen crossing it; it is grown from the
## stage's own cells (GroundCoverBuild's grow and finish steps, with the
## plan read from the stage instead of a world).

## The game's own wind strength in clear weather (project.godot world_wind).
const TODAY_STRENGTH := 1.0
## Grass grows in 8 m quadrants within this reach of the focus (m), where
## the quadrant and its pad lie on level ground away from water.
const QUADRANT := 8.0
const GRASS_REACH := 26.0
## The mist drifts at this share of the air's speed; rain slants this far
## (m per m of fall) per unit of strength.
const MIST_SHARE := 0.04
const RAIN_SLANT := 0.12

var grass: Node3D

## Grows the game's grass on `stage` (LookProbeStage) round its centre.
func grow_grass(stage: LookProbeStage) -> void:
	grass = Node3D.new()
	grass.name = "ProbeGrass"
	add_child(grass)
	var centre := Vector2(LookProbeStage.CENTRE.x,LookProbeStage.CENTRE.z)
	var side := float(LookProbeStage.CHUNKS*8)*LookProbeStage.CELL_METRES
	var count := int(side/QUADRANT)
	for qy in range(count):
		for qx in range(count):
			var origin := Vector2(qx,qy)*QUADRANT
			if (origin+Vector2.ONE*QUADRANT*0.5).distance_to(centre)>GRASS_REACH: continue
			var plan := _plan(stage.cells,origin)
			if plan.is_empty(): continue
			var node := GroundCoverBuild.finish(plan,GroundCoverBuild.grow(plan))
			if node!=null: grass.add_child(node)

## A quadrant's cover plan read from the stage's cells (flat ground at level
## 0 only; {} where water, a bank or another level lies in reach): no props,
## paving, structures, edits, pools or rifts, the bare patches without their
## edge bands.
static func _plan(cells: Dictionary, origin: Vector2) -> Dictionary:
	var pad := GroundCover.GRID_PAD
	var cell_metres := LookProbeStage.CELL_METRES
	var reach := Rect2(origin-Vector2.ONE*(pad+cell_metres),Vector2.ONE*(QUADRANT+2.0*(pad+cell_metres)))
	for y in range(floori(reach.position.y/cell_metres),ceili(reach.end.y/cell_metres)):
		for x in range(floori(reach.position.x/cell_metres),ceili(reach.end.x/cell_metres)):
			var cell: Dictionary = cells.get(Vector2i(x,y),{})
			if cell.is_empty() or str(cell.get("kind",""))!="ground" or int(cell.get("level",0))!=0: return {}
	var per_side := int(ceilf(QUADRANT/cell_metres))
	var ground: Array = []
	var bare: Array = []
	var present := {}
	for j in range(per_side):
		for i in range(per_side):
			var cell: Dictionary = cells[Vector2i(floori(origin.x/cell_metres)+i,floori(origin.y/cell_metres)+j)]
			var cover: Variant = GroundCover.cover_of(cell)
			ground.append(cover)
			if cover!=null: present[cover[0]] = true
			var biome := str(cell.biome)
			bare.append([biome,false] if TerrainBare.OF.has(biome) else null)
	if present.is_empty(): return {}
	var n := int(QUADRANT+2.0*pad)+1
	var grid := PackedFloat32Array()
	grid.resize(n*n)
	grid.fill(0.0)
	var masks := {}
	for texture_set: String in present:
		if not GroundCover.has_tufts(texture_set): continue
		var style := GroundCover.style_of(texture_set)
		masks[texture_set] = {
			GroundCoverBuild.MASK_FREE:GroundCoverMasks.tone_mask(texture_set,GroundCoverMasks.FREE,style.get("free_tones",[]),GroundCover.FREE_MARGIN),
			GroundCoverBuild.MASK_SHORT:GroundCoverMasks.tone_mask(texture_set,GroundCoverMasks.SHORT,style.short.get("on_tones",[]),0),
			GroundCoverBuild.MASK_TALL:GroundCoverMasks.tone_mask(texture_set,GroundCoverMasks.TALL,style.tall.get("on_tones",[]),0)}
	return {"origin":origin,"size":QUADRANT,"offset":Vector3.ZERO,"grid":grid,"from":origin-Vector2.ONE*pad,"stands":[],"paving":[],
		"buckets":GroundCoverProps.buckets(origin,QUADRANT,[],[],[]),"cells":ground,"edited":{},"edited_base":Vector2i.ZERO,
		"structures":null,"built":{},"present":present,"pools":[],"bare_cells":bare,"natural":null,"covered":{},"masks":masks,
		"liquid":{},"rifts":[],"threaded":false}

## The variant's wind (`look`: wind, wind_dir, wind_strength, wind_speed,
## gust_*, grass) on the probe's mist planes and rain; returns the wind's
## direction and the air's drift (m/s) for the clouds. Off: the game's own
## wind (world_wind 1, every material's own bands) and the mist's own drift.
func apply(look: Dictionary, mist: LookProbeMist, rain_material: ShaderMaterial) -> Array:
	var on := bool(look.wind)
	var direction := (look.wind_dir as Vector2).normalized()
	var strength := float(look.wind_strength) if on else TODAY_STRENGTH
	var speed := float(look.wind_speed) if on else 0.0
	LookProbeLook.set_global("world_wind",strength)
	LookProbeLook.set_global("probe_wind",Vector4(direction.x,direction.y,speed,1.0) if on else Vector4.ZERO)
	LookProbeLook.set_global("probe_gust",Vector4(float(look.gust_metres),float(look.gust_speed),float(look.gust_width),float(look.gust_water)) if on else Vector4.ZERO)
	if grass!=null: grass.visible = bool(look.grass)
	if mist!=null:
		for plane: MeshInstance3D in mist.planes:
			var material := plane.material_override as ShaderMaterial
			if on: material.set_shader_parameter("wind",direction*speed*MIST_SHARE)
			else: material.set_shader_parameter("wind",LookProbeMist.TODAY_DRIFT)
	if rain_material!=null and on: rain_material.set_shader_parameter("slant",direction*RAIN_SLANT*strength)
	return [direction,speed]
