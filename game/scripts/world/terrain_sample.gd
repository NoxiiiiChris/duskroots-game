class_name TerrainSample
extends RefCounted
## The layout of one sample of TerrainContourField (natural_at, evaluate,
## sample_at): an Array read by these slots. A sample was a Dictionary with
## String keys until 2026-10-11; reading those from several worker threads at
## once took ten times as long as alone, an array slot by a constant does
## not. Slots without a value hold null. The files that read samples alias
## the slots they use as S_<NAME>.

## The sample's world point (Vector2, x and z).
const POINT := 0
## The Gaussian weights and the levels of the 5x5 cells round the point
## (PackedFloat32Array each), the weights' sum, the edge noise's shift.
const WEIGHTS := 1
const LEVELS := 2
const TOTAL := 3
const SHIFT := 4
## The lake cells' fields: open water, ice, both together
## (TerrainContourField.NO_FIELD without), and the frost margin.
const WATER := 5
const ICE := 6
const LAKE := 7
const FROST := 8
## The lake's level within one cell (NO_LEVEL without).
const WATER_LEVEL := 9
## Memo of TerrainContourField.g: threshold (int) -> field.
const G := 10
## Whether edit columns alter the sample (TerrainContourEdits.compose), their flood field and
## its level.
const EDITED := 11
const FLOOD := 12
const FLOOD_LEVEL := 13
## The level the sample lies on and its sorted thresholds.
const LEVEL := 14
const THRESHOLDS := 15
## Only with a stream bed among the 5x5 cells: their flags and flows.
const FLAGS := 16
const FLOWS := 17
## Only on edited samples: the edit window's table, heights and styles.
const TABLE := 18
const WIN_HEIGHTS := 19
const WIN_STYLES := 20
## Memos: bed_owner's cell index and whether the sample lies on a bank;
## TerrainContourWater._channel per surface; TerrainContourStream's beds
## and wetness per level.
const OWNER := 21
const BANK := 22
const CHANNEL_WATER := 23
const CHANNEL_ICE := 24
const BEDS := 25
const WETNESS := 26
## Memos of the mesher's flat path (TerrainContourMesher._own_top): the
## top's distances at the sample's own level (Vector2: to its drop edge, to
## a real edge) and its lowest threshold above that level.
const TOP := 27
const ABOVE := 28
const SIZE := 29

## An empty sample: every slot null.
static func create() -> Array:
	var sample: Array = []
	sample.resize(SIZE)
	return sample
