class_name DuskrootHudEffects
extends Control
## HUD row of active buffs/debuffs (fragment mobs, user decision 2026-09-29:
## icons + figure feedback). Draws in the HUD's native pixel viewport: one
## 9x9 pixel icon per effect inside a 13x13 frame whose rim is a stepped
## duration ring (lit clockwise from the top, RING_STEPS levels). Icons are
## pixel data here, so no image imports are needed. Presentation only: the
## list comes from StatusEffects.shown().

const CELL := 13
const GAP := 1
const MAX_SHOWN := 10
const RING_STEPS := 12
const ICON_SIZE := 9
const BACK := Color(0.05,0.05,0.07,0.85)
const RING_DIM := Color(0.18,0.16,0.2,1.0)
const RING_DEBUFF := Color("d93b55")
const RING_BUFF := Color("26c7a3")
## Rows of ICON_SIZE characters: "." = transparent, other characters index `colours`.
const ICONS := {
	"burn": {"colours":{"a":Color8(160,40,30),"b":Color8(240,120,40),"c":Color8(255,220,120)},
		"rows":["....a....","...aa....","...aba...","..abba.a.","..abbbaa.",".abbcbba.",".abcccba.",".abcccba.","..abbba.."]},
	"chilled": {"colours":{"a":Color8(150,220,255),"b":Color8(220,245,255),"c":Color8(255,255,255)},
		"rows":["....a....",".a..a..a.","..a.a.a..","...aba...","aaabcbaaa","...aba...","..a.a.a..",".a..a..a.","....a...."]},
	"slag": {"colours":{"a":Color8(40,30,30),"b":Color8(110,60,40),"c":Color8(255,140,50)},
		"rows":[".........","...aaa...","..abbba..",".abbcbba.",".abbbbba.","aabbbbbaa","abbbcbbba",".aaaaaaa.","........."]},
	"webbed": {"colours":{"a":Color8(135,129,114),"b":Color8(178,170,150),"c":Color8(232,222,196)},
		"rows":["a...b...a",".a..b..a.","..abbba..","..b.c.b..","bbbcccbbb","..b.c.b..","..abbba..",".a..b..a.","a...b...a"]},
	"fire_ward": {"colours":{"a":Color8(60,130,150),"b":Color8(120,210,220),"c":Color8(255,150,60)},
		"rows":[".aaaaaaa.","abbbbbbba","abbbcbbba","abbccbbba","abbcccbba","abbbcbbba",".abbbbba.","..abbba..","...aaa..."]},
	"stagger": {"colours":{"a":Color8(255,230,120),"b":Color8(255,255,220),"c":Color8(220,180,90)},
		"rows":[".a.....a.","aba...aba",".a..c..a.","...cbc...","..cb.bc..","...cbc...",".a..c..a.","aba...aba",".a.....a."]},
}

## The icon sits centred in its frame.
const ICON_INSET := Vector2((CELL-ICON_SIZE)/2,(CELL-ICON_SIZE)/2)

var entries: Array[Dictionary] = []
var _drawn_key: Array = []
static var _ring: Array[Vector2i] = []

## Takes StatusEffects.shown(); redraws only when an icon or a ring step changes.
func show_effects(list: Array) -> void:
	var next: Array[Dictionary] = []
	var key: Array = []
	for effect: Dictionary in list:
		if not ICONS.has(effect.id) or next.size()>=MAX_SHOWN: continue
		var left := clampf(float(effect.remaining)/maxf(float(effect.duration),StatusEffects.MIN_DURATION),0.0,1.0)
		var step := ceili(left*RING_STEPS)
		next.append({"id":effect.id,"step":step,"buff":bool(effect.buff)})
		key.append([effect.id,step])
	if key==_drawn_key: return
	_drawn_key = key
	entries = next
	queue_redraw()

func _draw() -> void:
	if _ring.is_empty(): _ring = _ring_cells()
	var ring := _ring
	for index in entries.size():
		var entry: Dictionary = entries[index]
		var origin := Vector2(index*(CELL+GAP),0)
		draw_rect(Rect2(origin,Vector2(CELL,CELL)),BACK)
		var lit := int(round(float(ring.size())*float(entry.step)/RING_STEPS))
		for i in ring.size():
			draw_rect(Rect2(origin+Vector2(ring[i]),Vector2.ONE),(RING_BUFF if entry.buff else RING_DEBUFF) if i<lit else RING_DIM)
		var icon: Dictionary = ICONS[entry.id]
		var offset := origin+ICON_INSET
		for y in ICON_SIZE:
			var row: String = icon.rows[y]
			for x in ICON_SIZE:
				var mark := row[x]
				if mark!=".": draw_rect(Rect2(offset+Vector2(x,y),Vector2.ONE),icon.colours[mark])

## Rim cells of the CELL x CELL frame, clockwise from the top middle.
static func _ring_cells() -> Array[Vector2i]:
	var last := CELL-1
	var mid := CELL/2
	var cells: Array[Vector2i] = []
	for x in range(mid,last+1): cells.append(Vector2i(x,0))
	for y in range(1,last+1): cells.append(Vector2i(last,y))
	for x in range(last-1,-1,-1): cells.append(Vector2i(x,last))
	for y in range(last-1,-1,-1): cells.append(Vector2i(0,y))
	for x in range(1,mid): cells.append(Vector2i(x,0))
	return cells
