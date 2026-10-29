class_name TerrainSpots
extends RefCounted
## Open spots on the generated terrain (split out of TerracedWorldGenerator
## 2026-09-29): the spawn anchor and the starter creatures' places. Pure data.

## The climate a spot is looked for in by default (near).
const GRASS := "grass"

## Nearest cell centre in a `climate` biome (grass; "" any) whose
## (2*clear+1)^2 neighbourhood is dry, flat and level, at least
## `avoid_radius` metres from `avoid`, on `level` (0.25 m steps) unless it is
## ANY_LEVEL. Searches densely nearby, then on a coarser grid further out.
static func near(generator: TerracedWorldGenerator, position: Vector3, max_ring: int = 160, clear: int = 2, avoid: Vector3 = Vector3.ZERO, avoid_radius: float = 0.0, level: int = TerracedWorldGenerator.ANY_LEVEL, climate: String = GRASS) -> Vector3:
	if not generator.valid(): return position
	var metres := generator.cell_metres()
	var cx := floori(position.x/metres)
	var cy := floori(position.z/metres)
	var field := TerracedWorldGenerator.Field.new(generator)
	var ring := 0
	while ring<=max_ring:
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var centre := Vector2((cx+dx+0.5)*metres,(cy+dy+0.5)*metres)
				if avoid_radius>0.0 and centre.distance_to(Vector2(avoid.x,avoid.z))<avoid_radius: continue
				if level!=TerracedWorldGenerator.ANY_LEVEL and field.level(cx+dx,cy+dy)!=level: continue
				if (climate.is_empty() or field.climate(cx+dx,cy+dy)==climate) and _open(field,cx+dx,cy+dy,clear):
					return Vector3(centre.x,float(field.level(cx+dx,cy+dy)*TerracedWorldGenerator.STEP_MM)/1000.0,centre.y)
		ring += 1 if ring<24 else 4
	return position

static func _open(field: TerracedWorldGenerator.Field, x: int, y: int, radius: int) -> bool:
	var own := field.level(x,y)
	for dy in range(-radius,radius+1):
		for dx in range(-radius,radius+1):
			var cell := field.cell(x+dx,y+dy)
			if cell.kind!="ground" or field.bank(x+dx,y+dy) or int(cell.level)!=own: return false
	return true
