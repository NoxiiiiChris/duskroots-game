class_name TerrainShore
extends RefCounted
## The lakes' shore field per chunk (split out of TerracedWorldGenerator
## 2026-09-30): the distance (m) from each of the chunk's 9x9 cell corners to
## the nearest dry cell, capped at REACH cells. Wet are the lakes and the
## stream beds at lake level (Field.holds_lake). Lakes keep the cell grid as
## their outline; the water and ice shaders band by this distance
## (terrain_shore.gdshaderinc). Shared corners match the neighbour chunk
## exactly. Empty when the chunk holds no lake water. Pure data.

const REACH := 4

static func distances(generator: TerracedWorldGenerator, coord: ChunkCoord) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	if not generator.valid() or coord==null or not coord.valid(): return result
	var size := generator.chunk_cells()
	var metres := generator.cell_metres()
	var field := TerracedWorldGenerator.Field.new(generator)
	var wet := false
	for y in range(size):
		for x in range(size):
			wet = wet or field.holds_lake(coord.x*size+x,coord.y*size+y)
	if not wet: return result
	for j in range(size+1):
		for i in range(size+1):
			var vx := coord.x*size+i
			var vy := coord.y*size+j
			var best := float(REACH)*metres
			for cy in range(vy-REACH,vy+REACH):
				for cx in range(vx-REACH,vx+REACH):
					if field.holds_lake(cx,cy): continue
					# Distance from the vertex to the dry cell's square.
					var dx := maxf(maxf(float(cx-vx),0.0),float(vx-cx-1))*metres
					var dy := maxf(maxf(float(cy-vy),0.0),float(vy-cy-1))*metres
					best = minf(best,sqrt(dx*dx+dy*dy))
			result.append(best)
	return result
