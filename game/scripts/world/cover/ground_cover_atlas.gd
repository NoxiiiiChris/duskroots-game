class_name GroundCoverAtlas
extends RefCounted
## Tuft atlases of the standing ground cover (GroundCover), one per covered
## texture set: one row of its short, then its tall variants and those of
## its spot kinds (GroundCover.variant_kinds), each cell incl. the bend pad
## on both sides, every height drawn in the pixel grid (never scaled). Drawn in the set's nest tones (ground_decals.json = the
## terrain_art PALETTES the ground is painted with), so cover and ground are
## one colour; the instance colour tints it per biome.
##
## Painters: "tuft" (a fan of blades from a shared root: grass, swamp sedge,
## magic), "reed" (upright stems with arching leaves, optionally a cattail
## head on top: swamp), "moss" (a low domed cushion: stone) and "gravel" (a
## few small pebbles, or one larger pebble: stone). A variant kind's own
## "tones" override the set's (the stone's moss). Snow and sand lie as a
## continuous layer (GroundCoverLayer).

## Pad on both sides of a cell, room for the bend (GroundCover shader).
const PAD := 3
## Fallback tones (the calm grass palette) for keys a set's nest lacks.
const DEFAULT_TONES := {"outline":"263f22","shade":"3f6530","base":"55803a","light":"6c9745","high":"8cb45a"}
## Cattail (bulrush) head tones: its lit top row, body and shaded side.
const CATTAIL := {"dark":"4e2f1c","base":"6b4428","light":"8a5a34"}
## Reed stems per clump (min, extra), their spacing and root jitter (px),
## their lean (px per row at most), and the shortest stem (px).
const REED_STEMS := Vector2i(3,3)
const REED_SPACING := 2.0
const REED_JITTER := 2.0
const REED_LEAN := 0.22
const REED_MIN_PX := 4
## A stem's length as a share of the clump's height: min + random extra.
const REED_LENGTH := Vector2(0.7,0.3)
## Share of stems carrying a leaf, where it leaves the stem (share of the
## stem: min + random extra), its span in px (min, extra) and its arch
## (rise per px out minus droop per px squared).
const REED_LEAF_SHARE := 0.6
const REED_LEAF_FROM := Vector2(0.25,0.3)
const REED_LEAF_SPAN := Vector2i(3,3)
const REED_LEAF_ARCH := Vector2(1.2,0.35)
## Share of the longest stems that carry a head (the rest end in a tip),
## the head's rows and how far below the stem's tip it starts (px).
const REED_HEAD_SHARE := 0.55
const REED_HEAD_ROWS := 4
const REED_HEAD_BELOW := 2
## Hash salts per stem: root, length, leaf, leaf height, leaf side, span.
const SALT_ROOT := 5
const SALT_LENGTH := 7
const SALT_LEAF := 9
const SALT_LEAF_FROM := 11
const SALT_LEAF_SIDE := 13
const SALT_LEAF_SPAN := 17
## Moss cushion: width in px per px of height (plus MOSS_WIDTH_MIN), the
## share of its dome kept per column (min + random extra) and the share of
## body texels speckled light or dark.
const MOSS_WIDTH_MIN := 3
const MOSS_WIDTH_PER_PX := 1.4
const MOSS_DOME := Vector2(0.75,0.25)
const MOSS_SPECKLE := 0.3
## Lit from the upper left: columns right of MOSS_SHADE_SIDE (share of the
## half width) are shaded, the top row lit left of MOSS_LIGHT_SIDE, bright
## speckles only left of MOSS_HIGH_SIDE; MOSS_ROW_STRIDE spreads the
## speckle hash over rows.
const MOSS_SHADE_SIDE := 0.35
const MOSS_LIGHT_SIDE := 0.2
const MOSS_HIGH_SIDE := 0.5
const MOSS_ROW_STRIDE := 31
## Gravel: pebbles of this height or taller lie alone (the odd pebble), one
## px wider than tall plus the random extra; smaller ones lie in clusters
## of GRAVEL_CLUSTER pebbles (min, extra) spread over GRAVEL_SPREAD px.
const PEBBLE_ALONE_PX := 4
## A lone pebble is this many px wider than tall (plus the random extra).
const PEBBLE_ALONE_WIDER := 1
const PEBBLE_EXTRA_WIDTH := 2
const GRAVEL_CLUSTER := Vector2i(2,3)
const GRAVEL_SPREAD := 9
## Slag (ash): a jagged lump SLAG_WIDTH (base, per px of height) wide; each
## column reaches SLAG_PEAK (base, random share) of the height under a dome
## that falls by SLAG_TAPER toward the ends; its tops are lit left of
## SLAG_LIGHT_SIDE (-1..1 across) and dark right of it.
const SLAG_WIDTH := Vector2(3.0,1.2)
const SLAG_PEAK := Vector2(0.45,0.55)
const SLAG_TAPER := 0.6
const SLAG_LIGHT_SIDE := 0.1
## Hash salts: moss columns and speckles, pebble places and widths, slag
## columns.
const SALT_MOSS := 19
const SALT_SPECKLE := 23
const SALT_PEBBLE := 29
const SALT_PEBBLE_WIDTH := 37
const SALT_SLAG := 41

## The atlas of one style (GroundCover.STYLES entry).
static func build(texture_set: String, style: Dictionary) -> Image:
	var tones := _tones(texture_set,style)
	var cell: Vector2i = style.cell
	var kinds := GroundCover.variant_kinds(style)
	var last: Array = kinds[-1]
	var count := int(last[1])+(last[0].px as Array).size()
	var image := Image.create(cell.x*count,cell.y,false,Image.FORMAT_RGBA8)
	for index in range(count):
		var entry: Array = kinds[0]
		for each: Array in kinds:
			if index>=int(each[1]): entry = each
		var kind: Dictionary = entry[0]
		var height: int = (kind.px as Array)[index-int(entry[1])]
		var own := tones
		if kind.has("tones"):
			own = tones.duplicate()
			for key: String in kind.tones: own[key] = _colour(kind.tones[key])
		match str(kind.painter):
			"reed": _reed(image,index*cell.x,cell,height,index,own,str(kind.get("head","")))
			"moss": _moss(image,index*cell.x,cell,height,index,own)
			"gravel": _gravel(image,index*cell.x,cell,height,index,own)
			"slag": _slag(image,index*cell.x,cell,height,index,own)
			_: _tuft(image,index*cell.x,cell,height,index,own)
	return image

## The set's nest tones as Colors (ground_decals.json), grass defaults for
## missing keys; a style's "tones" win (the desert's dry straw on sand,
## whose sand tones would hide the tufts), as hex strings or Colors.
static func _tones(texture_set: String, style: Dictionary) -> Dictionary:
	var nest: Dictionary = PropGroundDecal.index().get("sets",{}).get(texture_set,{}).get("nest",{})
	var own: Dictionary = style.get("tones",{})
	var tones := {}
	for key: String in DEFAULT_TONES: tones[key] = _colour(own.get(key,nest.get("tones",{}).get(key,DEFAULT_TONES[key])))
	return tones

## A tone given as a hex string or a Color.
static func _colour(tone: Variant) -> Color:
	return tone if tone is Color else Color.html(str(tone))

## One tuft: a fan of blades from a shared root, back blades darker, tips
## light with the odd bright one (the ground texture's clumps, upright).
static func _tuft(image: Image, left: int, cell: Vector2i, height: int, salt: int, tones: Dictionary) -> void:
	var half := 3+(salt%3)
	var centre := left+cell.x/2
	var bottom := cell.y-1
	for layer in range(2):
		for dx in range(-half,half+1):
			# Alternate columns: back blades (layer 0), then front blades.
			if posmod(dx+salt,2)!=layer: continue
			var side := float(dx)/(half+0.5)
			var jitter := GroundCover._hash(dx,salt,layer)
			var length := maxi(2,roundi(height*(1.0-0.55*side*side)*(0.7+0.3*jitter)*(0.85 if layer==0 else 1.0)))
			for k in range(length):
				var t := float(k)/float(maxi(1,length-1))
				var colour: Color
				if layer==0: colour = tones.outline if t<0.3 else (tones.shade if t<0.75 else tones.base)
				else: colour = tones.shade if t<0.25 else (tones.base if t<0.6 else (tones.light if t<0.92 or jitter<0.6 else tones.high))
				_put(image,left,cell,centre+dx+roundi(side*k*0.45),bottom-k,colour)

## One reed clump: a few upright stems, back ones darker, some with a leaf
## arching out and drooping; the longest carry a cattail head when `head`
## is "cattail".
static func _reed(image: Image, left: int, cell: Vector2i, height: int, salt: int, tones: Dictionary, head: String) -> void:
	var centre := left+cell.x/2
	var bottom := cell.y-1
	var stems := REED_STEMS.x+salt%REED_STEMS.y
	# Back stems first, so the front ones draw over them.
	for layer in range(2):
		for s in range(stems):
			if s%2!=layer: continue
			var r := GroundCover._hash(s,salt,SALT_ROOT)
			var root := centre+roundi((float(s)-(stems-1)*0.5)*REED_SPACING+(r-0.5)*REED_JITTER)
			var full := GroundCover._hash(s,salt,SALT_LENGTH)
			var length := maxi(REED_MIN_PX,roundi(height*(REED_LENGTH.x+REED_LENGTH.y*full)))
			var lean := (r-0.5)*REED_LEAN*2.0
			for k in range(length):
				var t := float(k)/float(maxi(1,length-1))
				var colour: Color
				if layer==0: colour = tones.outline if t<0.3 else tones.shade
				else: colour = tones.shade if t<0.2 else (tones.base if t<0.7 else tones.light)
				_put(image,left,cell,root+roundi(lean*k),bottom-k,colour)
			if GroundCover._hash(s,salt,SALT_LEAF)<REED_LEAF_SHARE:
				var from := roundi(length*(REED_LEAF_FROM.x+REED_LEAF_FROM.y*GroundCover._hash(s,salt,SALT_LEAF_FROM)))
				var side := 1 if GroundCover._hash(s,salt,SALT_LEAF_SIDE)>0.5 else -1
				var span := REED_LEAF_SPAN.x+int(GroundCover._hash(s,salt,SALT_LEAF_SPAN)*REED_LEAF_SPAN.y)
				for d in range(1,span+1):
					# Up and out, then drooping: an arch in whole pixels.
					var rise := roundi(REED_LEAF_ARCH.x*d-REED_LEAF_ARCH.y*d*d)
					var colour: Color = (tones.light if d==span else tones.base) if layer==1 else tones.shade
					_put(image,left,cell,root+roundi(lean*from)+side*d,bottom-from-rise,colour)
			if head!="cattail" or full<1.0-REED_HEAD_SHARE: continue
			# A brown spike two pixels wide just below the tip.
			var top := root+roundi(lean*(length-1))
			for k in range(REED_HEAD_ROWS):
				var y := bottom-length+REED_HEAD_BELOW+k
				_put(image,left,cell,top,y,Color.html(CATTAIL.light if k==0 else CATTAIL.base))
				_put(image,left,cell,top+1,y,Color.html(CATTAIL.dark))

## One moss cushion: a low dome, its bottom row dark, the body speckled,
## lit from the upper left (lighter left top, shaded right side).
static func _moss(image: Image, left: int, cell: Vector2i, height: int, salt: int, tones: Dictionary) -> void:
	var half := (MOSS_WIDTH_MIN+roundi(height*MOSS_WIDTH_PER_PX))/2
	var centre := left+cell.x/2
	var bottom := cell.y-1
	for dx in range(-half,half+1):
		var side := float(dx)/(half+0.5)
		var dome := sqrt(maxf(0.0,1.0-side*side))*(MOSS_DOME.x+MOSS_DOME.y*GroundCover._hash(dx,salt,SALT_MOSS))
		var rows := maxi(1,roundi(height*dome))
		for k in range(rows):
			var colour: Color = tones.outline if k==0 else (tones.shade if side>MOSS_SHADE_SIDE else tones.base)
			if k==rows-1 and k>0: colour = tones.light if side<MOSS_LIGHT_SIDE else tones.base
			# Half the speckles dark, half bright.
			var speckle := GroundCover._hash(dx*MOSS_ROW_STRIDE+k,salt,SALT_SPECKLE)
			if k>0 and speckle<MOSS_SPECKLE*0.5: colour = tones.shade
			elif k>0 and speckle>1.0-MOSS_SPECKLE*0.5 and side<MOSS_HIGH_SIDE: colour = tones.high
			_put(image,left,cell,centre+dx,bottom-k,colour)

## Gravel: a cluster of small pebbles, or one larger pebble when `height` is
## PEBBLE_ALONE_PX or more.
static func _gravel(image: Image, left: int, cell: Vector2i, height: int, salt: int, tones: Dictionary) -> void:
	var centre := left+cell.x/2
	if height>=PEBBLE_ALONE_PX:
		_pebble(image,left,cell,centre,height+PEBBLE_ALONE_WIDER+int(GroundCover._hash(salt,0,SALT_PEBBLE_WIDTH)*PEBBLE_EXTRA_WIDTH),height,tones)
		return
	var count := GRAVEL_CLUSTER.x+salt%GRAVEL_CLUSTER.y
	for p in range(count):
		var x := centre+roundi((GroundCover._hash(p,salt,SALT_PEBBLE)-0.5)*GRAVEL_SPREAD)
		_pebble(image,left,cell,x,height+int(GroundCover._hash(p,salt,SALT_PEBBLE_WIDTH)*PEBBLE_EXTRA_WIDTH),height,tones)

## Slag: one jagged lump of irregular columns, its top facets lit from the
## left and dark on the right, a shaded foot.
static func _slag(image: Image, left: int, cell: Vector2i, height: int, salt: int, tones: Dictionary) -> void:
	var width := roundi(SLAG_WIDTH.x+SLAG_WIDTH.y*height)
	var from := left+cell.x/2-width/2
	var bottom := cell.y-1
	for dx in range(width):
		var side := (dx+0.5)/width*2.0-1.0
		var top := maxi(1,roundi(height*(SLAG_PEAK.x+SLAG_PEAK.y*GroundCover._hash(dx,salt,SALT_SLAG))*(1.0-SLAG_TAPER*side*side)))
		for k in range(top):
			var colour: Color = tones.base
			if k==top-1: colour = (tones.high if k==height-1 else tones.light) if side<SLAG_LIGHT_SIDE else tones.outline
			elif dx==0 or dx==width-1: colour = tones.outline
			elif k==0: colour = tones.shade
			_put(image,left,cell,from+dx,bottom-k,colour)

## One pebble `width` x `height` px resting on the cell's bottom row round
## x: rounded top corners, outlined ends, lit top row, shaded bottom.
static func _pebble(image: Image, left: int, cell: Vector2i, x: int, width: int, height: int, tones: Dictionary) -> void:
	var bottom := cell.y-1
	var from := x-width/2
	for k in range(height):
		var inset := 1 if k==height-1 and width>2 else 0
		for dx in range(inset,width-inset):
			var edge := dx==inset or dx==width-inset-1
			var colour: Color = tones.base
			if k==0: colour = tones.shade
			elif k==height-1: colour = tones.high if dx==inset+1 else tones.light
			if edge and k<height-1: colour = tones.outline
			_put(image,left,cell,from+dx,bottom-k,colour)

## Sets a texel inside the cell's drawable width (the pad stays free).
static func _put(image: Image, left: int, cell: Vector2i, x: int, y: int, colour: Color) -> void:
	if x>=left+PAD and x<left+cell.x-PAD and y>=0 and y<cell.y: image.set_pixel(x,y,colour)
