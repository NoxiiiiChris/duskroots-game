class_name MobBars
extends Control
## Health bars of the creatures the player fights (user 2026-10-11): over a
## creature that has the player as its aim or took a blow, while it stands
## within NEAR metres, a bar of five segments in its element's colour with
## the pale rest of the last blow, its element's symbol, its level and its
## name; it fades LINGER seconds after the fight. A creature shows no bar
## until its first blow or until its health falls below full (user
## 2026-10-14). A large enemy (`boss`) has its bar at the top of the screen
## instead, as long as its fight lasts, struck or not.
## Drawn in HUD units scaled by the HUD factor like the mode wheel, over the
## creature's projected head. Presentation only: it reads each creature's
## Entity and asks the creature whether it fights (a Callable of its own).
## Status effects of creatures will stand under the bar (later package).

const GROUP := &"mob_bars"
const NEAR := 12.0
const LINGER := 4.0
## Seconds a blow keeps a creature's bar up by itself.
const HIT_SECONDS := 4.0
const FADE_SECONDS := 0.25
## The pale rest of a blow stands this long, then falls away.
const TRAIL_SECONDS := 0.6
## The bar over a creature (HUD units): its size, its segments, how far over
## the head it floats (m), and what stands around it.
const BAR := Vector2(44,6)
const SEGMENTS := 5
const HEAD_GAP := 0.35
const SYMBOL := 9.0
const SYMBOL_GAP := 2.0
const TEXT_SIZE := 7.0
const NAME_RISE := 3.0
const LEVEL_GAP := 3.0
## The boss bar: top centre, one under the other.
const BOSS_BAR := Vector2(220,9)
const BOSS_SEGMENTS := 10
const BOSS_TOP := 26.0
const BOSS_STEP := 30.0
const BOSS_SYMBOL := 21.0
const BOSS_TEXT := 10.0
## The fill is liquid (user 2026-10-11): steps per second of its front, how
## fast it rocks, how the rows trail each other, units it rocks at rest and
## right after a blow, what calms per second, and its lighter surface.
const LIQUID_STEPS := 8.0
const LIQUID_SPEED := 2.6
const LIQUID_ROW := 1.3
const LIQUID_REST := 0.7
const LIQUID_STIRRED := 2.4
const LIQUID_CALM := 0.9
const SURFACE_LIGHT := 0.45
const EDGE := Color("110c0e")
const PALE := Color("f3ead2")
const EMPTY_SHADE := 0.25
const LIGHT_SHADE := 1.35
const NAME_PREFIX := "CREATURE_"

var app: Node
var _entries: Array[Dictionary] = []
var _serial := 0
## Physical pixels per HUD unit (the tool layer cancels the engine's stretch).
var _pixel := 2.0
## The player's size for this segment (1.0 = 100 %; user 2026-10-16,
## through HudScaleSettingsAdapter).
var hud_size := 1.0
var _now := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_to_group(GROUP)

## The bars of the tree `node` is in, or null (a stage without a HUD).
static func of(node: Node) -> MobBars:
	return node.get_tree().get_first_node_in_group(GROUP) as MobBars if node!=null and node.is_inside_tree() else null

## Registers a creature: `record` is its Entity, `body` the node the bar
## floats over, `head` its height (m), `fights` answers whether it has the
## player as its aim right now. Nothing happens on a stage without bars.
static func track(from: Node, record: Entity, body: Node3D, head: float, fights: Callable, boss: bool = false) -> void:
	var bars := of(from)
	if bars!=null and record!=null and body!=null: bars.add(record,body,head,fights,boss)

## Shows a creature's health on the HUD: damage numbers over its head and,
## unless `bar` is false, its bar (track). A body not yet in the world (one
## placed before add_child) is shown once it enters, so every spawn order
## works. The one entry point for creatures; its head is the creature's
## (Creature.head), so its speech bubble stands where its bar does.
static func show_creature(record: Entity, body: Node3D, head: float, fights: Callable, boss: bool = false, bar: bool = true) -> void:
	if record==null or body==null: return
	if body is Creature and head>0.0 and is_finite(head): (body as Creature).head = head
	if not body.is_inside_tree():
		body.tree_entered.connect(func() -> void: show_creature(record,body,head,fights,boss,bar),CONNECT_ONE_SHOT)
		return
	record.damaged.connect(DamageNumbers.on_creature.bind(body,head))
	if bar: track(body,record,body,head,fights,boss)

func add(record: Entity, body: Node3D, head: float, fights: Callable, boss: bool = false) -> void:
	_serial += 1
	# The signal carries the entry's number, never the entry: no cycle holds a record.
	var link := _on_damaged.bind(_serial)
	_entries.append({"id":_serial,"link":link,"entity":record,"body":body,"head":head,"fights":fights,"boss":boss,"until":-1.0,
		"hit":-HIT_SECONDS,"struck":false,"alpha":0.0,"trail":share_of(record),"trail_at":0.0,"seen":share_of(record),"stir":0.0})
	record.damaged.connect(link)

## Lets a creature's entry go: its record no longer reaches the bars.
func _forget(entry: Dictionary) -> void:
	var record: Entity = entry.entity
	var link: Callable = entry.link
	if record!=null and record.damaged.is_connected(link): record.damaged.disconnect(link)

func _exit_tree() -> void:
	for entry: Dictionary in _entries: _forget(entry)
	_entries.clear()

## The bodies that fight the player now or took a blow within HIT_SECONDS:
## body -> true (SimTiers keeps them at full rate).
func engaged() -> Dictionary:
	var bodies := {}
	for entry: Dictionary in _entries:
		if is_instance_valid(entry.body) and _engaged(entry): bodies[entry.body] = true
	return bodies

func _engaged(entry: Dictionary) -> bool:
	var fights: Callable = entry.fights
	return _now-float(entry.hit)<HIT_SECONDS or (fights.is_valid() and bool(fights.call()))

## The share of health `record` has left (0..1).
static func share_of(record: Entity) -> float:
	return clampf(record.health/record.health_max,0.0,1.0) if record.health_max>0.0 else 0.0

## The shown name of a creature kind, in capitals like the HUD's other
## words: its translation, else the kind itself.
static func name_of(archetype: String) -> String:
	var key := NAME_PREFIX+archetype.to_upper()
	var named := DuskrootLocale.t(key)
	return (named if named!=key else archetype.capitalize()).to_upper()

## The entries that show right now (alpha above zero), for tests.
func shown() -> Array[Dictionary]:
	return _entries.filter(func(entry: Dictionary) -> bool: return float(entry.alpha)>0.0)

func _on_damaged(_amount: float, _element: String, steady: bool, id: int) -> void:
	# A blow raises the bar; damage over time (lava, a burn) does not.
	if steady: return
	for entry: Dictionary in _entries:
		if int(entry.id)!=id: continue
		entry.struck = true
		entry.hit = _now
		# The pale rest is what this blow took: the health seen before it.
		entry.trail = entry.seen
		entry.trail_at = _now
		entry.stir = 1.0

func _process(delta: float) -> void:
	step(delta,app.player.global_position if app!=null and app.get("player")!=null else Vector3.ZERO)
	_pixel = DuskrootUiScale.segment_scale(DuskrootUiScale.render_size(get_viewport()),hud_size)

## One frame of every bar: who shows, how far it has faded, the pale rest.
func step(delta: float, player_at: Vector3) -> void:
	_now += delta
	var drawn := false
	for index in range(_entries.size()-1,-1,-1):
		var entry: Dictionary = _entries[index]
		var record: Entity = entry.entity
		if not is_instance_valid(entry.body) or record==null or not record.alive():
			_forget(entry)
			_entries.remove_at(index)
			drawn = true
			continue
		# A body taken out of the world for a while (the overworld's mobs
		# while the player is in a cave) keeps its entry, hidden, so its bar
		# comes back when the body returns (Codex review 2026-10-15).
		if not (entry.body as Node).is_inside_tree():
			if float(entry.alpha)>0.0: drawn = true
			entry.alpha = 0.0
			entry.until = -1.0
			continue
		var near := bool(entry.boss) or (entry.body as Node3D).global_position.distance_to(player_at)<=NEAR
		var engaged := _engaged(entry)
		# Health below its maximum counts as struck (a burn, a fall, lost before it was tracked).
		if share_of(record)<1.0: entry.struck = true
		if engaged and near and (bool(entry.struck) or bool(entry.boss)): entry.until = _now+LINGER
		var target := 1.0 if near and _now<float(entry.until) else 0.0
		var alpha := move_toward(float(entry.alpha),target,delta/FADE_SECONDS)
		if alpha!=float(entry.alpha) or alpha>0.0: drawn = true
		entry.alpha = alpha
		# The pale rest follows the health once its time is over.
		if _now-float(entry.trail_at)>=TRAIL_SECONDS: entry.trail = share_of(record)
		entry.seen = share_of(record)
		entry.stir = maxf(0.0,float(entry.stir)-delta*LIQUID_CALM)
	if drawn: queue_redraw()

func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	var p := float(_pixel)
	draw_set_transform(Vector2.ZERO,0.0,Vector2(p,p))
	var screen := Vector2(DuskrootUiScale.render_size(get_viewport()))/p
	var stretch := DuskrootUiScale.stretch_of(get_viewport())
	var bosses := 0
	for entry: Dictionary in _entries:
		var alpha := float(entry.alpha)
		if alpha<=0.0: continue
		var record: Entity = entry.entity
		if bool(entry.boss):
			_bar(Vector2(roundf((screen.x-BOSS_BAR.x)*0.5),BOSS_TOP+bosses*BOSS_STEP),BOSS_BAR,BOSS_SEGMENTS,entry,alpha,BOSS_SYMBOL,BOSS_TEXT,p)
			bosses += 1
			continue
		if camera==null: continue
		# Over the head where it is drawn (PhysicsRate), not its tick pose.
		var over: Vector3 = (entry.body as Node3D).get_global_transform_interpolated().origin+Vector3.UP*(float(entry.head)+HEAD_GAP)
		if camera.is_position_behind(over): continue
		var at := (camera.unproject_position(over)*stretch/p).round()
		_bar(Vector2(at.x-roundf(BAR.x*0.5),at.y-BAR.y),BAR,SEGMENTS,entry,alpha,SYMBOL,TEXT_SIZE,p)

## Where the liquid ends in `row` of a bar `inner` units wide filled to
## `share` (units from the left): the level, rocked in steps of the HUD's
## beat, wider while stirred (0..1). An empty or a full bar stands still.
func front_of(share: float, inner: float, row: int, stir: float, phase: float) -> float:
	if share<=0.0: return 0.0
	if share>=1.0: return inner
	var beat := floorf(_now*LIQUID_STEPS)/LIQUID_STEPS
	var rock := sin(beat*LIQUID_SPEED+row*LIQUID_ROW+phase)*lerpf(LIQUID_REST,LIQUID_STIRRED,stir)
	return clampf(roundf(inner*share+rock),1.0,inner)

## One bar with its symbol, level and name; `corner` is its top left.
func _bar(corner: Vector2, extent: Vector2, segments: int, entry: Dictionary, alpha: float, symbol: float, text: float, p: float) -> void:
	var record: Entity = entry.entity
	var colour: Color = ElementMatrix.palette(record.primary_element).get("hud",PALE)
	var share := share_of(record)
	var rest := maxf(share,float(entry.trail))
	# The dark frame with its corners taken off by one unit, on the pixel grid.
	draw_rect(Rect2(corner+Vector2(1.0,0.0),extent-Vector2(2.0,0.0)),Color(EDGE,alpha))
	draw_rect(Rect2(corner+Vector2(0.0,1.0),extent-Vector2(0.0,2.0)),Color(EDGE,alpha))
	var inner := extent.x-2.0
	var rows := int(extent.y)-2
	for index in segments:
		var left := roundf(inner*index/segments)
		var right := roundf(inner*(index+1)/segments)-1.0
		_run(corner,extent,left,right,0.0,inner,Color(colour.darkened(1.0-EMPTY_SHADE),alpha))
		_run(corner,extent,left,right,0.0,roundf(inner*rest),Color(PALE,alpha))
		# The fill is liquid: its front rocks row by row, in steps.
		for row in rows:
			var front := front_of(share,inner,row,float(entry.stir),float(int(entry.id)))
			var end := minf(right,front)
			if end<=left: continue
			var tone := colour.lightened(LIGHT_SHADE-1.0) if row==0 else colour
			draw_rect(Rect2(corner+Vector2(1.0+left,1.0+row),Vector2(end-left,1.0)),Color(tone,alpha))
			# The surface: one brighter unit where the liquid ends.
			if front<=right and front>left and front<inner: draw_rect(Rect2(corner+Vector2(front,1.0+row),Vector2.ONE),Color(colour.lightened(SURFACE_LIGHT),alpha))
	# The fill's own corners follow the frame's rounding.
	for at: Vector2 in [Vector2(1.0,1.0),Vector2(extent.x-2.0,1.0),Vector2(1.0,extent.y-2.0),Vector2(extent.x-2.0,extent.y-2.0)]:
		draw_rect(Rect2(corner+at,Vector2.ONE),Color(EDGE,alpha))
	var white := Color(1,1,1,alpha)
	RiftUiArt.icon(self,RiftUiArt.ELEMENT_PREFIX+record.primary_element,corner+Vector2(-symbol*0.5-SYMBOL_GAP,extent.y*0.5),symbol,white)
	var font := DuskrootTypography.SCREEN_BOLD
	RiftUiArt.text(self,font,corner+Vector2(extent.x+LEVEL_GAP,extent.y+1.0),str(record.level),HORIZONTAL_ALIGNMENT_LEFT,-1.0,text,Color(RiftToolHud.GOLD,alpha),p)
	RiftUiArt.text(self,font,corner+Vector2(0.0,-NAME_RISE),name_of(record.archetype_id),HORIZONTAL_ALIGNMENT_CENTER,extent.x,text,Color(PALE,alpha),p)

## The part of a segment (`left`..`right`, inner units) that lies inside
## `from`..`to`, in `colour`.
func _run(corner: Vector2, extent: Vector2, left: float, right: float, from: float, to: float, colour: Color) -> void:
	var start := maxf(left,from)
	var end := minf(right,to)
	if end>start: draw_rect(Rect2(corner+Vector2(1.0+start,1.0),Vector2(end-start,extent.y-2.0)),colour)
