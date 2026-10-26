class_name CaveWaters
extends RefCounted
## The liquids of one natural cave (A4.8 cave waters, user 2026-10-17):
## lakes in deep halls and flooded side chambers, springs at the foot of the
## walls whose brooks run across the floor into a lake or a pond, lava pools
## that well up in hard and flame caves, and in flame caves lava springs
## whose stream runs into a pool. Built once per cave from the world seed,
## the rift's id and the cave's layout (CaveLayout.create; the rolls are
## CaveWaterPlan's), so every host holds the same and a revisit, a reconnect
## or a load never rolls it again. Pure data, read-only after create: safe
## on worker threads.
##
## The generator takes it as natural water (TerracedWorldGenerator.Field in a
## cave): a lake is ground below its own water table, as a crater lake, so the
## water model treats it as a lake (an unlimited source with gates); a
## spring's stream and a lava pool are TerrainStreams trace records
## (`traces`), so their beds, widths, basins, banks and diversion are the
## overworld's. Lakes lower the layout's floor (CaveLayout.level reads
## `bed`); the climate round cave lava is ash (`ash`), a frost cave's lakes
## are ice (`frozen`).
##
## Counts (user 2026-10-17, "mittel"): lakes and springs 0-1 / 1 / 2 by tier,
## lava pools only in hard caves (one, in the lower half); a water cave one
## more lake and spring (at least one lake), a flame cave lava instead of
## water (1-2 lava pools on every tier and its springs as lava springs), a
## frost cave's lakes frozen. The arrival hall, the landings and the warden's
## chamber stay dry (user 2026-10-18: the chamber's waters come with the boss
## rooms), and so does the ground round the arrival and the way back.

## Counted into the cave generator's identity (a cave's terrain changes with
## its waters).
const VERSION := 1
## The rift elements with rules of their own (CaveWaterPlan).
const WATER := "water"
const FLAME := "flame"
const FROST := "frost"

## The rift's element (CaveLayout.element). No reference back to the layout,
## which holds this (both are RefCounted).
var element := ""
## [{room, level (the water's surface, steps), cells (cell -> bed steps),
## frozen, kind ("hall", "side")}]
var lakes: Array[Dictionary] = []
## TerrainStreams trace records (lava pools, lava springs, water springs).
var traces: Array = []
## The lava lakes for their light (CaveLavaLight): [{room, cell, centre (m),
## radius (m, the light's reach), key, level (steps)}].
var pools: Array[Dictionary] = []
## Lake cell -> its water's level and its bed (steps).
var lake_water := {}
var lake_beds := {}
## The cells a liquid may reach: lava (its trace cells grown by the lava
## lake's reach, and the floor behind it), water (the lakes, the streams'
## cells grown by their side cells' reach); the ash ring round the lava (a
## cell round its planned cells, ash climate).
var lava_zone := {}
var water_zone := {}
var ash_ring := {}
## Floor no way needs to lead to (in lava_zone): the lava's cells as planned
## (the generator thins a lava lake's corners, which may stay dry between
## the lava and the rock) and the dry floor the lava cuts off in its room.
var behind := {}
## A flame boss hall's lava channel's cells (CaveBossChannel); the room's
## pieces keep off them (BossRoom).
var channel: Array[Vector2i] = []
var _carved := {}

## The waters of `cave` (a connected layout), or null for no cave.
static func create(seed: WorldSeed, cave: CaveLayout) -> CaveWaters:
	if seed==null or cave==null or cave.id.is_empty(): return null
	var result := CaveWaters.new()
	result.element = cave.element
	result._carved = cave.floors()
	CaveWaterPlan.make(seed,result,cave)
	result._freeze()
	return result

## The water table of a cell (steps), TerrainEdits.MIN_HEIGHT off the lakes.
func water_at(cell: Vector2i) -> int:
	return int(lake_water.get(cell,TerrainEdits.MIN_HEIGHT))

## A lake cell's bed (steps), or `floor` off the lakes.
func bed(cell: Vector2i, floor: int) -> int:
	return int(lake_beds.get(cell,floor))

## Whether a lake cell's water is ice (a frost cave's lakes).
func frozen(cell: Vector2i) -> bool:
	return element==FROST and lake_water.has(cell)

## Whether lava may lie on a cell (TerrainStreamRoute.own_ground in a cave):
## carved floor outside every water zone.
func lava_ground(cell: Vector2i) -> bool:
	return _carved.has(cell) and not water_zone.has(cell)

## Whether water may lie on a cell: carved floor off the lava's zone.
func water_ground(cell: Vector2i) -> bool:
	return _carved.has(cell) and not lava_zone.has(cell)

## Whether a cell lies in the ash ring round cave lava (its climate is ash).
func ash(cell: Vector2i) -> bool:
	return ash_ring.has(cell)

## Whether a liquid may reach a cell (a lake, a stream's or a lava zone and
## its ash ring, the floor behind the lava): finds, spawn sites and the
## chamber's pillars keep off.
func wet(cell: Vector2i) -> bool:
	return liquid(cell) or ash_ring.has(cell)

## Whether a liquid itself may reach a cell (wet, the ash ring left out): a
## boss room's pieces stand beside the lava (BossRoom).
func liquid(cell: Vector2i) -> bool:
	return water_zone.has(cell) or lava_zone.has(cell)

## Whether a point (m) lies on a wet cell.
func wet_at(point: Vector2) -> bool:
	return wet(CaveLayout.cell_at(point))

## Every container read-only: safe on worker threads.
func _freeze() -> void:
	for record: Dictionary in traces:
		(record.cells as Array).make_read_only()
		(record.floors as Array).make_read_only()
		record.make_read_only()
	for lake: Dictionary in lakes:
		(lake.cells as Dictionary).make_read_only()
		lake.make_read_only()
	for pool: Dictionary in pools: pool.make_read_only()
	for frozen_set: Dictionary in [lake_water,lake_beds,lava_zone,water_zone,ash_ring,behind]: frozen_set.make_read_only()
	traces.make_read_only()
	lakes.make_read_only()
	pools.make_read_only()
	channel.make_read_only()
