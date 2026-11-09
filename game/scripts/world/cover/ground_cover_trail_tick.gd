class_name GroundCoverTrailTick
extends RefCounted
## One tick of the trail's cells (GroundCoverTrail), run on a worker: what
## waits is brought to the cells' rules (GroundCoverTrailCells: a print
## pressed, cells sliding, prints closing), tile by tile. It works on the
## plain data handed to it and touches nothing else; the tiles it keeps
## between its ticks are its own while a tick is out.
##
## The cells' bytes live in tiles. A tick joins what moves into regions
## that share no cell, each a buffer of its own read from the tiles under
## it and written back, so a print slides across the tiles' borders. Where
## the layer lies a tile learns from the layers its quadrants were built
## with (`ground`, read COARSE cells apart) when it is first touched, and
## again when a quadrant's cover is built anew: cells the layer left are
## untouched ground from then on.

## What moved wakes this many cells round it for the next tick.
const WAKE := 2
## A region may hold this many times the cells of the rectangles joined in
## it (_place).
const JOIN_SLACK := 1.5
## A cell carries prints where its quadrant's layer is at least this deep
## (m), read once a square of COARSE x COARSE cells (COARSE_SIDE of them
## along a tile).
const LAYER_METRES := 0.03
const COARSE := 4
const COARSE_SIDE := GroundCoverTrailCells.TILE/COARSE
const MSEC_PER_SECOND := 1000.0

## One tick of GroundCoverTrail's cells on a worker. `work`: {tiles (the
## cells it keeps between ticks: tile -> its bytes; no other thread touches
## them while a tick is out), queue ([{stamp} or {rect}], the oldest first),
## window (the cells the map holds now), flip, budget (cells a tick's
## regions may hold; stamps always go), most (what may wait for the next
## tick at most), for where the layer lies: ground ({} before any quadrant
## was told: it lies everywhere; else {metres (a quadrant's side), layers:
## quadrant -> [{origin, span, depths}]}) and masks (kept like tiles: tile
## -> its cells' OFF, COARSE apart), and for the closing of prints: rates (units a second per
## Matter), now (msec), sweep (tiles a tick), swept (kept like tiles: tile
## -> when it was swept last), cursor (where the last tick's sweep ended)}.
## Tiles out of the window are given up; a {ground} of the queue (the
## cells of a quadrant whose cover was built anew) has the tiles there
## learn their layer again (_relayer); each other one finds a region
## (_place) or waits; the tiles under a region with stamps first close up
## to now, then a region's stamps are pressed, it slides one pass, and what
## slid stays awake; then `sweep` tiles close by the time since their last
## turn (close), and one at rest again is given up. `out`
## gets {written (tile -> its new bytes), gone (the tiles given up), later
## (what waits for the next tick, with what still slides), waiting (the
## stamps among it), refused (stamps out of the window), stilled (sliding
## let go past `most`), regions, cells, cursor, usec}. It touches nothing
## but its arguments.
static func run(work: Dictionary, out: Dictionary) -> void:
	var began := Time.get_ticks_usec()
	var tiles: Dictionary = work.tiles
	var window: Rect2i = work.window
	var flip: bool = work.flip
	var budget: int = work.budget
	var most: int = work.most
	var stilled := 0
	var gone: Array[Vector2i] = []
	var swept: Dictionary = work.swept
	var masks: Dictionary = work.masks
	for address: Vector2i in tiles.keys():
		if GroundCoverTrailCells.tile_rect(address).intersects(window): continue
		tiles.erase(address)
		swept.erase(address)
		gone.append(address)
	for address: Vector2i in masks.keys():
		if not GroundCoverTrailCells.tile_rect(address).intersects(window): masks.erase(address)
	var changed := {}   # tile -> true
	var regions: Array[Dictionary] = []
	var later: Array[Dictionary] = []
	var waiting := 0
	var refused := 0
	var held := 0
	for item: Dictionary in work.queue:
		if item.has("ground"):
			_relayer(work,(item.ground as Rect2i).intersection(window),changed)
			continue
		var pressing := item.has("stamp")
		var wanted: Rect2i = GroundCoverTrailCells.stamp_rect(item.stamp).grow(WAKE) if pressing else item.rect
		var rect := wanted.intersection(window)
		if not rect.has_area():
			if pressing: refused += 1
			continue
		var region := {} if not pressing and held>=budget and not regions.is_empty() else _place(regions,rect)
		if region.is_empty():
			later.append(item)
			if pressing: waiting += 1
			continue
		held += int(region.grew)
		if pressing: region.stamps.append(item.stamp)
	var images := {}    # tile -> its cells as this tick's image
	for region: Dictionary in regions:
		if not region.stamps.is_empty(): _close_under(work,changed,region.rect)
	for region: Dictionary in regions:
		var rect: Rect2i = region.rect
		var bytes := _gather(work,images,rect)
		var touched := Rect2i()
		for stamp: Dictionary in region.stamps:
			GroundCoverTrailCells.press(bytes,rect,stamp)
			touched = GroundCoverTrailCells.join(touched,GroundCoverTrailCells.stamp_rect(stamp).intersection(rect))
		for moved: Rect2i in GroundCoverTrailCells.relax(bytes,rect.size.x,rect.size.y,flip):
			moved.position += rect.position
			touched = GroundCoverTrailCells.join(touched,moved)
			if later.size()<most: later.append({"rect":moved.grow(WAKE)})
			else: stilled += 1
		if touched.has_area(): _scatter(work,images,changed,rect,bytes,touched)
	for address: Vector2i in images:
		if changed.has(address): tiles[address] = images[address].get_data()
	out.cursor = _sweep(work,changed,gone)
	var written := {}
	for address: Vector2i in changed: written[address] = tiles[address]
	out.written = written
	out.gone = gone
	out.later = later
	out.waiting = waiting
	out.refused = refused
	out.stilled = stilled
	out.regions = regions.size()
	out.cells = held
	out.usec = Time.get_ticks_usec()-began

## Finds `rect` its region among `regions` ({rect, stamps, grew}), which
## share no cell (each is one buffer: a cell in two would be written
## twice): a new one where it meets none, else the rectangle round it and
## those it meets, as long as that holds at most JOIN_SLACK times their
## cells and meets no further region (a walker's row of prints would
## otherwise join into the square round its whole way). {} when it has to
## wait a tick. `grew`: the cells the regions gained by it.
static func _place(regions: Array[Dictionary], rect: Rect2i) -> Dictionary:
	var met: Array[int] = []
	var cells := rect.get_area()
	var joined := rect
	for index in range(regions.size()):
		var other: Rect2i = regions[index].rect
		if not other.intersects(rect): continue
		met.append(index)
		cells += other.get_area()
		joined = joined.merge(other)
	if met.is_empty():
		var fresh := {"rect":rect,"stamps":[],"grew":rect.get_area()}
		regions.append(fresh)
		return fresh
	if float(joined.get_area())>float(cells)*JOIN_SLACK: return {}
	for index in range(regions.size()):
		if not met.has(index) and (regions[index].rect as Rect2i).intersects(joined): return {}
	var kept: Dictionary = regions[met[0]]
	kept.grew = joined.get_area()-cells+rect.get_area()
	kept.rect = joined
	for at in range(met.size()-1,0,-1):
		kept.stamps.append_array(regions[met[at]].stamps)
		regions.remove_at(met[at])
	return kept

## A region's cells as bytes of its own, read from the tiles under it.
static func _gather(work: Dictionary, images: Dictionary, rect: Rect2i) -> PackedByteArray:
	var image := GroundCoverTrailCells.blank(rect.size.x,rect.size.y)
	var first := GroundCoverTrailCells.tile_of(rect.position)
	var last := GroundCoverTrailCells.tile_of(rect.end-Vector2i.ONE)
	for tile_v in range(first.y,last.y+1):
		for tile_u in range(first.x,last.x+1):
			var address := Vector2i(tile_u,tile_v)
			var tile := _tile_image(work,images,address)
			var part := GroundCoverTrailCells.tile_rect(address).intersection(rect)
			image.blit_rect(tile,Rect2i(part.position-address*GroundCoverTrailCells.TILE,part.size),part.position-rect.position)
	return image.get_data()

## Writes a region's `touched` cells back into the tiles under them (a tile
## first touched is made) and notes those tiles in `changed`.
static func _scatter(work: Dictionary, images: Dictionary, changed: Dictionary, rect: Rect2i, bytes: PackedByteArray, touched: Rect2i) -> void:
	var image := Image.create_from_data(rect.size.x,rect.size.y,false,Image.FORMAT_RG8,bytes)
	var first := GroundCoverTrailCells.tile_of(touched.position)
	var last := GroundCoverTrailCells.tile_of(touched.end-Vector2i.ONE)
	for tile_v in range(first.y,last.y+1):
		for tile_u in range(first.x,last.x+1):
			var address := Vector2i(tile_u,tile_v)
			var part := GroundCoverTrailCells.tile_rect(address).intersection(touched)
			_tile_image(work,images,address).blit_rect(image,Rect2i(part.position-rect.position,part.size),part.position-address*GroundCoverTrailCells.TILE)
			changed[address] = true

## A tile's cells as an image of this tick (`images` keeps it), from its
## bytes; without any, untouched cells that know where their layer lies
## (_untouched). Only a tile a region changes is kept past the tick.
static func _tile_image(work: Dictionary, images: Dictionary, address: Vector2i) -> Image:
	if images.has(address): return images[address]
	var tiles: Dictionary = work.tiles
	var image := Image.create_from_data(GroundCoverTrailCells.TILE,GroundCoverTrailCells.TILE,false,Image.FORMAT_RG8,tiles[address]) if tiles.has(address) else _untouched(work,address)
	images[address] = image
	return image

## A tile nothing touched yet: its cells at rest, OFF where the ground
## carries no layer (everywhere a layer while no quadrant was told).
static func _untouched(work: Dictionary, address: Vector2i) -> Image:
	var ground: Dictionary = work.ground
	if ground.is_empty(): return GroundCoverTrailCells.blank(GroundCoverTrailCells.TILE,GroundCoverTrailCells.TILE)
	var masks: Dictionary = work.masks
	if not masks.has(address): masks[address] = _layer_mask(ground,address)
	var mask: PackedByteArray = masks[address]
	var data := PackedByteArray()
	data.resize(mask.size()*GroundCoverTrailCells.BYTES)
	for index in range(mask.size()):
		data[index*GroundCoverTrailCells.BYTES] = GroundCoverTrailCells.REST
		data[index*GroundCoverTrailCells.BYTES+1] = mask[index]
	# A mask entry stands for COARSE x COARSE cells.
	var image := Image.create_from_data(COARSE_SIDE,COARSE_SIDE,false,Image.FORMAT_RG8,data)
	image.resize(GroundCoverTrailCells.TILE,GroundCoverTrailCells.TILE,Image.INTERPOLATE_NEAREST)
	return image

## Where a tile's ground carries no layer: OFF or 0 for each square of
## COARSE x COARSE cells, read at its middle from the layers of the
## quadrant there (GroundCoverLayer.depth_at; none told: no layer).
static func _layer_mask(ground: Dictionary, address: Vector2i) -> PackedByteArray:
	var metres: float = ground.metres
	var quadrants: Dictionary = ground.layers
	var mask := PackedByteArray()
	mask.resize(COARSE_SIDE*COARSE_SIDE)
	for square_v in range(COARSE_SIDE):
		var v := address.y*GroundCoverTrailCells.TILE+(square_v+0.5)*COARSE
		for square_u in range(COARSE_SIDE):
			var u := address.x*GroundCoverTrailCells.TILE+(square_u+0.5)*COARSE
			var x := GroundCoverTrailCells.U_METRES*u+GroundCoverTrailCells.V_METRES*v
			var z := GroundCoverTrailCells.V_METRES*v-GroundCoverTrailCells.U_METRES*u
			var depth := 0.0
			for layer: Dictionary in quadrants.get(Vector2i(floori(x/metres),floori(z/metres)),[]): depth = maxf(depth,GroundCoverLayer.depth_at(layer,x,z))
			mask[square_v*COARSE_SIDE+square_u] = 0 if depth>=LAYER_METRES else GroundCoverTrailCells.OFF
	return mask

## The cover over the cells of `rect` was built anew (run): each tile
## there learns where its layer lies again. A cell the layer left is
## untouched ground from now on, whatever it held; one the layer came to
## takes prints. A tile not touched yet reads it when it is.
static func _relayer(work: Dictionary, rect: Rect2i, changed: Dictionary) -> void:
	if not rect.has_area(): return
	var ground: Dictionary = work.ground
	var tiles: Dictionary = work.tiles
	var masks: Dictionary = work.masks
	var first := GroundCoverTrailCells.tile_of(rect.position)
	var last := GroundCoverTrailCells.tile_of(rect.end-Vector2i.ONE)
	for tile_v in range(first.y,last.y+1):
		for tile_u in range(first.x,last.x+1):
			var address := Vector2i(tile_u,tile_v)
			if not tiles.has(address):
				masks.erase(address)
				continue
			var mask := _layer_mask(ground,address)
			var same: bool = masks.has(address) and masks[address]==mask
			masks[address] = mask
			if same: continue
			var bytes: PackedByteArray = tiles[address]
			for v in range(GroundCoverTrailCells.TILE):
				for u in range(GroundCoverTrailCells.TILE):
					var at := (v*GroundCoverTrailCells.TILE+u)*GroundCoverTrailCells.BYTES
					if mask[v/COARSE*COARSE_SIDE+u/COARSE]==GroundCoverTrailCells.OFF:
						bytes[at] = GroundCoverTrailCells.REST
						bytes[at+1] = GroundCoverTrailCells.OFF
					elif bytes[at+1]>=GroundCoverTrailCells.OFF:
						bytes[at+1] = GroundCoverTrailCells.Matter.NONE
			tiles[address] = bytes
			changed[address] = true

## The closing of prints in a tick (run): the next `sweep` tiles after the
## cursor close by the time since each was swept last. A tile that changed
## joins `changed`; one whose every cell is at rest again is given up
## (`gone`). The cursor for the next tick.
static func _sweep(work: Dictionary, changed: Dictionary, gone: Array[Vector2i]) -> int:
	var rates: PackedFloat32Array = work.rates
	var tiles: Dictionary = work.tiles
	var swept: Dictionary = work.swept
	var now: int = work.now
	var cursor: int = work.cursor
	var addresses: Array = tiles.keys()
	for turn in range(mini(int(work.sweep),addresses.size())):
		cursor = (cursor+1)%addresses.size()
		var address: Vector2i = addresses[cursor]
		var since := now-int(swept.get(address,now))
		swept[address] = now
		if since<=0: continue
		var bytes: PackedByteArray = tiles[address]
		var result := GroundCoverTrailCells.close(bytes,rates,since/MSEC_PER_SECOND,now)
		if result.y>0:
			if result.x==0: continue
			tiles[address] = bytes
			changed[address] = true
			continue
		# No cell away from its rest (a tile a print's corner only reached
		# over is so from the start).
		tiles.erase(address)
		swept.erase(address)
		changed.erase(address)
		gone.append(address)
	return cursor

## The tiles under `rect` close up to now, before stamps are pressed there
## (run): a tile closes by the whole time since its last turn, and a fresh
## print must not age by the time its tile waited for that turn.
static func _close_under(work: Dictionary, changed: Dictionary, rect: Rect2i) -> void:
	var tiles: Dictionary = work.tiles
	var swept: Dictionary = work.swept
	var now: int = work.now
	var first := GroundCoverTrailCells.tile_of(rect.position)
	var last := GroundCoverTrailCells.tile_of(rect.end-Vector2i.ONE)
	for tile_v in range(first.y,last.y+1):
		for tile_u in range(first.x,last.x+1):
			var address := Vector2i(tile_u,tile_v)
			if not tiles.has(address): continue
			var since := now-int(swept.get(address,now))
			swept[address] = now
			if since<=0: continue
			var bytes: PackedByteArray = tiles[address]
			if GroundCoverTrailCells.close(bytes,work.rates,since/MSEC_PER_SECOND,now).x==0: continue
			tiles[address] = bytes
			changed[address] = true
