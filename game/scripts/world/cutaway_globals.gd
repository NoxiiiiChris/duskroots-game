class_name CutawayGlobals
extends RefCounted
## The cutaway's shader globals (cutaway.gdshaderinc), set in one place
## (2026-10-13): the housing cutaway, the depth, cave and tunnel views and the
## Riss-Sog write them through `put`, so it is known whether any cut, view or
## raster is on. While none is, no fragment of the ground is discarded, and
## the terrain casts with shaders that hold no discard in the sun's shadow
## passes (TerrainCastShaders).
##
## This device's picture only, never world state. Main thread only.

## The globals that are a rectangle (world x0, z0, x1, z1): on while x1 > x0.
const RECTS: Array[StringName] = [&"cutaway_rect",&"cutaway_near_row",&"cutaway_near_col",&"cutaway_outer",&"cutaway_fade"]
const CAVE_CUT := &"cave_cut"
const VIEW_BAND := &"cutaway_view_band"
const RIFT_SOG := &"rift_sog"

## The values as last set; the project's defaults are all off.
static var _values := {}
## Whether any cut, view or raster is on, as of the last settle.
static var active := false

## Sets the shader global `name`. A view sets several in a row (the cave's
## cut off, the tunnel's band on), so the ground's shaders follow once,
## before the frame that shows them is drawn (settle).
static func put(name: StringName, value: Variant) -> void:
	RenderingServer.global_shader_parameter_set(name,value)
	_values[name] = value
	if not RenderingServer.frame_pre_draw.is_connected(settle): RenderingServer.frame_pre_draw.connect(settle,CONNECT_ONE_SHOT)
	# What no shader can cut goes with the views too.
	CutawayPieces.watch()

## The global `name` as last set, `otherwise` before.
static func value(name: StringName, otherwise: Variant) -> Variant:
	return _values.get(name,otherwise)

## Brings `active` and the ground's shaders in step with the globals as
## they stand. A frame does it before it draws; a run that draws nothing
## (a server, a test) calls it itself where it reads `active`.
static func settle() -> void:
	var now := _any()
	if now==active: return
	active = now
	TerrainCastShaders.cut_in_shadows(active)

## What can discard a fragment at all (cutaway_discards, term by term).
static func _any() -> bool:
	for rect: StringName in RECTS:
		var area: Vector4 = _values.get(rect,Vector4.ZERO)
		if area.z>area.x: return true
	if float(_values.get(CAVE_CUT,DepthCutaway.CAVE_OFF))<DepthCutaway.CAVE_OFF: return true
	# The depth view's band reaches forward (w > 0), the tunnel view's is negative.
	var band: Vector4 = _values.get(VIEW_BAND,Vector4.ZERO)
	if band.w!=0.0: return true
	var sog: Vector4 = _values.get(RIFT_SOG,Vector4.ZERO)
	return sog.w>0.0
