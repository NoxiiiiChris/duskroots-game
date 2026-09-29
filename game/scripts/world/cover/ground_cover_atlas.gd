class_name GroundCoverAtlas
extends RefCounted
## Tuft atlases of the standing ground cover (GroundCover), one per covered
## texture set: one row of GroundCover.SHORT_VARIANTS short then
## GroundCover.TALL_VARIANTS tall variants, each cell incl. the bend pad on
## both sides. Drawn in the set's nest tones (ground_decals.json = the
## terrain_art PALETTES the ground is painted with), so cover and ground are
## one colour; the instance colour tints it per biome.
##
## Painters: "tuft" (a fan of blades from a shared root: grass, swamp sedge,
## magic) and "reed" (upright stems with arching leaves, optionally a cattail
## head on top: swamp). Snow and sand lie as a continuous layer (GroundCoverLayer).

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

## The atlas of one style (GroundCover.STYLES entry).
static func build(texture_set: String, style: Dictionary) -> Image:
	var tones := _tones(texture_set,style)
	var cell: Vector2i = style.cell
	var count := GroundCover.SHORT_VARIANTS+GroundCover.TALL_VARIANTS
	var image := Image.create(cell.x*count,cell.y,false,Image.FORMAT_RGBA8)
	for index in range(count):
		var tall := index>=GroundCover.SHORT_VARIANTS
		var kind: Dictionary = style.tall if tall else style.short
		var height: int = (kind.px as Array)[index-GroundCover.SHORT_VARIANTS if tall else index]
		match str(kind.painter):
			"reed": _reed(image,index*cell.x,cell,height,index,tones,str(kind.get("head","")))
			_: _tuft(image,index*cell.x,cell,height,index,tones)
	return image

## The set's nest tones as Colors (ground_decals.json), grass defaults for
## missing keys; a style's "tones" win (the desert's dry straw on sand,
## whose sand tones would hide the tufts).
static func _tones(texture_set: String, style: Dictionary) -> Dictionary:
	var nest: Dictionary = PropGroundDecal.index().get("sets",{}).get(texture_set,{}).get("nest",{})
	var own: Dictionary = style.get("tones",{})
	var tones := {}
	for key: String in DEFAULT_TONES: tones[key] = Color.html(str(own.get(key,nest.get("tones",{}).get(key,DEFAULT_TONES[key]))))
	return tones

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

## Sets a texel inside the cell's drawable width (the pad stays free).
static func _put(image: Image, left: int, cell: Vector2i, x: int, y: int, colour: Color) -> void:
	if x>=left+PAD and x<left+cell.x-PAD and y>=0 and y<cell.y: image.set_pixel(x,y,colour)
