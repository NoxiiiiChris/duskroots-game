class_name WorldGroves
extends RefCounted
## Forest composition (user 2026-10-03, chosen on mockups): the main layer's
## trees stand in stands, with clearings between them. A smooth field per
## world (value noise of the world seed in octaves, WorldPropCatalog's
## `grove_field`) is high where a stand grows; a biome's `groves` style gives
## the stands' size (`cell_m`) and the field value above which a stand
## stands (`threshold`, the field's quantile for the share of the ground
## above it, `cover` in tools/tile_pack/catalog.py). In a stand the trees
## stand on their own grid (WorldPropScatter's "grove" layer), one model
## leads each stand and the others mix in (user: one main species per
## stand); in the edge band, from `edge` below the threshold to INNER above
## it, berry and other bushes grow; the open ground keeps the scattered main
## layer.
## Only in worlds of the A4.8 world format and later (user 2026-10-03: new
## worlds only): older worlds keep their scattered trees.

const FIRST_GENERATOR_VERSION := 4
const DOMAIN := "groves"
const STAND_DOMAIN := "groves-stand"
## Where a candidate stands in the field: no style, open ground, a stand's
## edge band (bushes) or inside a stand (trees).
enum Zone {NONE,OPEN,EDGE,STAND}
## Inside a stand a grid cell holds a tree with this chance, rising by
## TREE_GAIN per field unit above the threshold (dense in the middle, looser
## at the rim); trees start INNER above the threshold, so the rim shows bushes.
const TREE_CHANCE := 0.55
const TREE_GAIN := 4.0
const INNER := 0.02
## A cell of the edge band holds a bush with this chance.
const EDGE_BUSH := 0.35
## A stand's leading model takes this share of the stand's trees.
const LEADING := 0.7

var _seed: WorldSeed
var _catalog: WorldPropCatalog
## Lattice values already drawn: "octave:i,j" -> value in [0, 1).
var _lattice := {}

## Groves stand in the worlds of this build when its world format has them.
static func enabled() -> bool:
	return WorldDescriptor.GENERATOR_VERSION>=FIRST_GENERATOR_VERSION

static func create(seed: WorldSeed, catalog: WorldPropCatalog) -> WorldGroves:
	if seed==null or catalog==null or catalog.grove_field.is_empty(): return null
	var groves := WorldGroves.new()
	groves._seed = seed
	groves._catalog = catalog
	return groves

## A biome's grove style ({cell_m, threshold}); {} where none grows.
func style(biome: String) -> Dictionary:
	return _catalog.biomes.get(biome,{}).get("groves",{})

## The field at (x, z) for stands of `cell` metres, in [0, 1).
func strength(x: float, z: float, cell: float) -> float:
	var total := 0.0
	var octaves: Array = _catalog.grove_field.octaves
	for index in range(octaves.size()):
		var octave: Vector2 = octaves[index]
		total += octave.y*_noise(x/cell*octave.x,z/cell*octave.x,index)
	return total

## The field at (x, z) above the threshold of the biome's stands (negative
## outside a stand); NAN where the biome has no groves.
func above(x: float, z: float, biome: String) -> float:
	var groves := style(biome)
	if groves.is_empty(): return NAN
	return strength(x,z,float(groves.cell_m))-float(groves.threshold)

## The zone of a field value from `above`.
func zone_of(value: float) -> Zone:
	if is_nan(value): return Zone.NONE
	if value>=INNER: return Zone.STAND
	if value>=-float(_catalog.grove_field.edge): return Zone.EDGE
	return Zone.OPEN

## The chance that a stand's grid cell holds a tree at a field value from `above`.
static func tree_chance(value: float) -> float:
	return TREE_CHANCE+TREE_GAIN*value

## The tree of a stand's grid cell: the stand's leading model (one of its
## turns) or, for 1 - LEADING of the cells, any tree of the biome.
func tree(x: float, z: float, biome: String, roll: float, pick: int) -> Dictionary:
	var stand := _seed.domain_hash(STAND_DOMAIN,biome+"/"+_peak(x,z,float(style(biome).get("cell_m",1.0))))
	var leading := _catalog.pick_kind(WorldPropScatter.roll_at(stand,0),"tree","main",biome)
	if leading.is_empty() or roll>=LEADING: return _catalog.pick_kind(pick,"tree","main",biome)
	var turns: Array = _catalog.turns_of(leading)
	return turns[pick%turns.size()]

## The stand a point belongs to: the coarse octave's lattice point that adds
## the most to the field there ("i,j"). A stand is the blob around a high
## lattice value, so its trees share that point and its leading model; two
## stands meet where their points add the same.
func _peak(x: float, z: float, cell: float) -> String:
	var octave: Vector2 = _catalog.grove_field.octaves[0]
	var u := x/cell*octave.x
	var v := z/cell*octave.x
	var i := floori(u)
	var j := floori(v)
	var fu := _smooth(u-i)
	var fv := _smooth(v-j)
	var best := Vector2i(i,j)
	var most := -1.0
	for corner: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,1)]:
		var share := (fu if corner.x==1 else 1.0-fu)*(fv if corner.y==1 else 1.0-fv)*_value(0,i+corner.x,j+corner.y)
		if share>most:
			most = share
			best = Vector2i(i+corner.x,j+corner.y)
	return str(best.x)+","+str(best.y)

## Value noise of one octave: lattice values blended with smoothstep.
func _noise(u: float, v: float, octave: int) -> float:
	var i := floori(u)
	var j := floori(v)
	var fu := _smooth(u-i)
	var fv := _smooth(v-j)
	var top := lerpf(_value(octave,i,j),_value(octave,i+1,j),fu)
	var low := lerpf(_value(octave,i,j+1),_value(octave,i+1,j+1),fu)
	return lerpf(top,low,fv)

static func _smooth(t: float) -> float:
	return t*t*(3.0-2.0*t)

func _value(octave: int, i: int, j: int) -> float:
	var key := str(octave)+":"+str(i)+","+str(j)
	if not _lattice.has(key):
		_lattice[key] = WorldPropScatter.roll_at(_seed.domain_hash(DOMAIN,key),0)/float(WorldPropScatter.ROLL_SCALE)
	return _lattice[key]
