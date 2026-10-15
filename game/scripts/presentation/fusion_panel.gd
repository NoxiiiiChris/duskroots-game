class_name FusionPanel
extends ArtefactPanel
## Fusion altar (A3 fusion, A4 artefact look, alpha-plan §5.1 / §7.1): F /
## controller Back unfolds the slate altar beside the player. Its two
## crucibles take the ingredients (click a crucible to empty it), the rift
## channels light up once both are filled, the diamond socket shows the
## result of a known recipe and the plaque below counts how much of it the
## memory holds. Holding the socket or plaque (LMB / A) fuses continuously
## (FUSE_RATE per second) through DuskrootWorld.fuse; matter streams along
## the channels in hard steps. A matching pair is discovered on the first
## try (+XP); a wrong pair costs nothing. Under the altar: the ingredient
## tray (held materials and the element ingredients) and the known recipes
## as icon equations (click one to fill both crucibles). Little text.

const ALTAR := "fusion_altar"
## Altar anatomy (HD texels, measured on fusion_altar_hd).
const CRUCIBLES := [Vector2(47,31),Vector2(224,31)]
const CRUCIBLE_RADIUS := 17.0
## The altar's own inlaid channels (teal texels inside CHANNEL_AREA) light
## up; a spark steps along each channel path (crucible -> socket).
const CHANNEL_AREA := Rect2i(60,18,150,42)
const PATHS := [[Vector2(72,36),Vector2(96,36),Vector2(110,48)],[Vector2(196,36),Vector2(172,36),Vector2(158,48)]]
const SPARK := Color(0.86,1.0,0.96)
const SOCKET := Vector2(134,41)
const PLAQUE := Rect2(112,63,46,15)
const TRAY_TOP := 96.0
## Tray and recipes hold whole 48 px discs (user 2026-10-11): a tray cell with
## the disc and its amount below, a recipe row with three discs and the signs
## between them.
const CELL := Vector2(26,34)
const COLUMNS := 9
const DISC_Y := 13.0
const RECIPE := Vector2(82,26)
const RECIPE_COLUMNS := 3
const RECIPE_DISCS := [13.0,41.0,69.0]
const RECIPE_SIGNS := [21.0,49.0]
const RECIPE_SIGN_Y := 16.0
const FUSE_RATE := 5.0
const MESSAGE_SECONDS := 1.8
const STREAM_SECONDS := 0.4

var slots: Array[String] = ["",""]
var message := ""
var fusing := false
var _message_time := 0.0
var _fuse_timer := 0.0
var _stream := 0.0
static var _channels: Texture2D

func toggle() -> void:
	if is_open(): close()
	else: open()

func open() -> void:
	fusing = false
	var anchor_at: Variant = null
	if app!=null and app.player!=null and is_instance_valid(app.player): anchor_at = (app.player.global_position as Vector3)+Vector3.UP*1.0
	open_at(anchor_at)

func close() -> void:
	fusing = false
	super.close()

func memory() -> MatterMemory:
	return app.session.world.player_matter(app.session.actor_id) if app!=null and app.session!=null and app.session.world!=null else null

## A4.5 QOL: the matter in the chests that feed the player's fusion (its
## own or trusted plot it stands on), {material: amount}.
func stock() -> Dictionary:
	var builds: StructureAuthority = app.world_root.builds if app!=null and app.world_root!=null else null
	return builds.supply.chest_stock(app.session.actor_id) if builds!=null else {}

## What the player can fuse with: memory plus feeding chests.
func amount(known: MatterMemory, id: String, chests: Dictionary) -> int:
	return known.amount(id)+int(chests.get(id,0))

## Ingredients offered: materials the memory (and the feeding chests) hold
## now, then the element ingredients (an empty material wastes a slot, like
## on the mode wheel).
func ingredients() -> Array[String]:
	var result: Array[String] = []
	var known := memory()
	if known==null: return result
	var chests := stock()
	for id: String in MaterialRegistry.IDS:
		if known.knows(id) and amount(known,id,chests)>0: result.append(id)
	if not result.is_empty(): result.append_array(MaterialRegistry.elements())
	return result

func pick(id: String) -> void:
	var index := 0 if slots[0].is_empty() else 1
	slots[index] = id
	burst(CRUCIBLES[index],4,["mote_glint","mote_essence"])
	_filled_sound()

## Crucible pour, plus the altar's breath once both are filled.
func _filled_sound() -> void:
	sfx(&"sfx_fus_crucible_fill")
	if not slots[0].is_empty() and not slots[1].is_empty(): sfx(&"sfx_fus_ready_breath")

## One fusion step with the current slots. Returns the world result.
func fuse_once() -> Dictionary:
	if slots[0].is_empty() or slots[1].is_empty(): return {"ok":false,"reason":"nothing"}
	var builds: StructureAuthority = app.world_root.builds
	var result: Dictionary = app.session.world.fuse(app.session.actor_id,slots[0],slots[1],stock(),
		func(shortfall: Dictionary) -> bool: return builds.supply.draw_to_memory(app.session.actor_id,shortfall))
	if result.ok:
		_stream = STREAM_SECONDS
		sfx(&"sfx_fus_discovery" if result.discovered else &"sfx_fus_result")
		if result.discovered: burst(SOCKET,8,MOTES,15.0)
		if result.discovered: _say(DuskrootLocale.t("FUSION_NEW") % matter_name(MaterialRegistry.result_of(result.recipe)))
	else:
		sfx({"nothing":&"sfx_fus_wrong_pair","energy":&"sfx_rift_energy_empty"}.get(result.reason,&"sfx_ui_error"))
		_say(DuskrootLocale.t({"nothing":"FUSION_NOTHING","energy":"TOOL_NO_ENERGY"}.get(result.reason,"FUSION_MATTER")))
	return result

func _say(value: String) -> void:
	message = value
	_message_time = MESSAGE_SECONDS

## A crucible names what lies in it, a recipe what it yields.
func _tip(entry: Dictionary) -> String:
	match str(entry.kind):
		"slot": return matter_name(slots[int(entry.index)]) if not slots[int(entry.index)].is_empty() else ""
		"recipe": return matter_name(MaterialRegistry.result_of(str(entry.id)))
	return super._tip(entry)

# --- Input -----------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if app==null or not app.started or app.menu_open: return
	var riftweave: Variant = app.get("riftweave")
	if riftweave is RiftweaveScreen and riftweave.is_open(): return   # the Rissgeflecht has the input
	if event.is_action_pressed("tool_fusion") or (is_open() and event.is_action_pressed("tool_back")):
		toggle()
		get_viewport().set_input_as_handled()
		return
	if not visible: return
	if (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_A and not event.pressed):
		fusing = false
	super._input(event)

func _sound_prefix() -> String: return "sfx_ui_fusion"

func _activate(entry: Dictionary) -> void:
	match str(entry.kind):
		"ingredient": pick(entry.id)
		"slot": slots[int(entry.index)] = ""
		"recipe":
			slots.assign(MaterialRegistry.RECIPES[entry.id].pair)
			for crucible: Vector2 in CRUCIBLES: burst(crucible,3,["mote_glint","mote_essence"])
			_filled_sound()
		"fuse":
			fusing = true
			_fuse_timer = 0.0

func _process(delta: float) -> void:
	if visible:
		_message_time = maxf(0.0,_message_time-delta)
		if _message_time<=0.0: message = ""
		_stream = maxf(0.0,_stream-delta)
		if fusing:
			_fuse_timer -= delta
			if _fuse_timer<=0.0:
				_fuse_timer += 1.0/FUSE_RATE
				if not fuse_once().ok: fusing = false
	_sync_hold_loop()
	super._process(delta)

## The altar hums while a hold-fuse runs.
func _sync_hold_loop() -> void:
	if app==null or app.audio==null: return
	var humming := fusing and visible
	if humming and not app.audio.is_looping(&"fusion_hold"): app.audio.start_loop(&"fusion_hold",&"sfx_fus_hold_loop")
	elif not humming and app.audio.is_looping(&"fusion_hold"): app.audio.stop_loop(&"fusion_hold")

# --- Drawing ----------------------------------------------------------------------

func _panel_size() -> Vector2:
	var recipes := memory().recipes.size() if memory()!=null else 0
	var rows := ceili(ingredients().size()/float(COLUMNS))
	var height := TRAY_TOP+rows*CELL.y+8.0
	if recipes>0: height += 6.0+ceili(recipes/float(RECIPE_COLUMNS))*RECIPE.y+6.0
	return Vector2(art_size(ALTAR).x,height)

func _draw_panel(_at: Vector2) -> void:
	var known := memory()
	var items := ingredients()
	var extent := _panel_size()
	# Tray and recipe slab behind the altar's feet.
	RiftUiArt.frame(self,"panel",Rect2(Vector2(10,TRAY_TOP-14),Vector2(extent.x-20,extent.y-TRAY_TOP+14)))
	draw_art(ALTAR,Vector2.ZERO)
	_draw_crucibles()
	_draw_socket(known)
	_draw_tray(items,known)
	_draw_recipes(known)
	if not message.is_empty():
		text(Vector2(0,-6),message,HORIZONTAL_ALIGNMENT_CENTER,extent.x,8,WARN if message==DuskrootLocale.t("FUSION_NOTHING") else ACCENT,true)

func _draw_crucibles() -> void:
	var filled := not slots[0].is_empty() and not slots[1].is_empty()
	var flowing := fusing or _stream>0.0
	# The inlaid channels: a faint breath once both crucibles are filled, a
	# little brighter while matter flows. Never more than a glow on the stone.
	if filled and channels()!=null:
		var lit := 0.12+0.1*pulse()
		if flowing: lit = [0.3,0.42][int(_time*8.0)%2]
		draw_texture(channels(),Vector2.ZERO,Color(1,1,1,lit))
	for index in range(2):
		var centre: Vector2 = CRUCIBLES[index]
		var rect := Rect2(centre-Vector2.ONE*CRUCIBLE_RADIUS,Vector2.ONE*CRUCIBLE_RADIUS*2.0)
		var slot := target("slot",rect,{"index":index})
		if slots[index].is_empty(): continue
		# A stepped bob of the ingredient inside its crucible.
		var bob := float([0,-1,-1,0][int(_time*4.0+index*2)%4])
		icon(RiftUiArt.ingredient(slots[index]),centre+Vector2(0,bob),20.0,hovered(slot))
		# Matter on its way: one small spark steps along the channel.
		if filled and (fusing or _stream>0.0): _spark(PATHS[index])

## A 2 x 2 spark at one of 8 stepped positions along a channel path.
func _spark(path: Array) -> void:
	var first: Vector2 = path[0]
	var bend: Vector2 = path[1]
	var last: Vector2 = path[2]
	var t := float(int(_time*10.0)%8)/7.0
	var along := first.distance_to(bend)
	var total := along+bend.distance_to(last)
	var at := first.lerp(bend,t*total/along) if t*total<=along else bend.lerp(last,(t*total-along)/(total-along))
	draw_rect(Rect2(at.floor()-Vector2.ONE,Vector2(2,2)),SPARK)

## The altar's teal channel texels as a light mask (built once).
static func channels() -> Texture2D:
	if _channels!=null: return _channels
	var source := art(ALTAR)
	if source==null: return null
	var image := source.get_image()
	if image.is_compressed(): image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var mask := Image.create(image.get_width(),image.get_height(),false,Image.FORMAT_RGBA8)
	for y in range(CHANNEL_AREA.position.y,CHANNEL_AREA.end.y):
		for x in range(CHANNEL_AREA.position.x,CHANNEL_AREA.end.x):
			var texel := image.get_pixel(x,y)
			if texel.a>0.5 and texel.g>0.55 and texel.r<0.55: mask.set_pixel(x,y,SPARK)
	_channels = ImageTexture.create_from_image(mask)
	return _channels

func _draw_socket(known: MatterMemory) -> void:
	var recipe := MaterialRegistry.recipe_for(slots[0],slots[1]) if not slots[0].is_empty() and not slots[1].is_empty() else ""
	var shown := MaterialRegistry.result_of(recipe) if known!=null and known.has_recipe(recipe) else ""
	var fuse := target("fuse",Rect2(SOCKET-Vector2(14,16),Vector2(28,32)))
	var plaque := target("fuse",PLAQUE)
	var focused := hovered(fuse) or hovered(plaque) or fusing
	if shown.is_empty():
		var filled := not slots[0].is_empty() and not slots[1].is_empty()
		text(SOCKET+Vector2(-10,4),"?",HORIZONTAL_ALIGNMENT_CENTER,20,10,ACCENT if filled else DIM,true)
		return
	var lift := -1.0 if fusing and int(_time*8.0)%2==0 else 0.0
	icon("mat_"+shown,SOCKET+Vector2(0,lift),18.0,focused)
	text(PLAQUE.position+Vector2(0,11),_short(counted("result"+shown,known.amount(shown))),HORIZONTAL_ALIGNMENT_CENTER,PLAQUE.size.x,7.5,ACCENT if focused else IDLE,true)

func _draw_tray(items: Array[String], known: MatterMemory) -> void:
	var chests := stock()
	var left := (art_size(ALTAR).x-COLUMNS*CELL.x)*0.5
	for index in range(items.size()):
		var id := items[index]
		var at := Vector2(left+(index%COLUMNS)*CELL.x,TRAY_TOP+(index/COLUMNS)*CELL.y)
		var rect := Rect2(at,CELL)
		var entry := target("ingredient",rect,{"id":id})
		var chosen := id in slots
		icon(RiftUiArt.ingredient(id),at+Vector2(CELL.x*0.5,DISC_Y),14.0,hovered(entry) or chosen,Color.WHITE if not chosen else Color(1,1,1,0.55))
		if not MaterialRegistry.is_element(id) and known!=null:
			text(at+Vector2(0,CELL.y-1),_short(amount(known,id,chests)),HORIZONTAL_ALIGNMENT_CENTER,CELL.x,7,ACCENT if hovered(entry) else IDLE)

## Known recipes as icon equations: A + B = result.
func _draw_recipes(known: MatterMemory) -> void:
	if known==null or known.recipes.is_empty(): return
	var rows := ceili(ingredients().size()/float(COLUMNS))
	var top := TRAY_TOP+rows*CELL.y+8.0
	var width := art_size(ALTAR).x
	draw_line(Vector2(24,top),Vector2(width-24,top),Color(RiftToolHud.BRONZE,0.5),1.0)
	var count := known.recipes.size()
	for index in range(count):
		var id: String = known.recipes[index]
		# Every row is centred in the frame (a short last row too).
		var in_row := mini(RECIPE_COLUMNS,count-(index/RECIPE_COLUMNS)*RECIPE_COLUMNS)
		var left := floorf((width-in_row*RECIPE.x)*0.5)
		var at := Vector2(left+(index%RECIPE_COLUMNS)*RECIPE.x,top+6.0+(index/RECIPE_COLUMNS)*RECIPE.y)
		var entry := target("recipe",Rect2(at,RECIPE),{"id":id})
		var hot := hovered(entry)
		var pair: Array = MaterialRegistry.RECIPES[id].pair
		var colour := ACCENT if hot else DIM
		icon(RiftUiArt.ingredient(pair[0]),at+Vector2(RECIPE_DISCS[0],DISC_Y),11.0,hot)
		text(at+Vector2(RECIPE_SIGNS[0],RECIPE_SIGN_Y),"+",HORIZONTAL_ALIGNMENT_CENTER,12,7,colour,true)
		icon(RiftUiArt.ingredient(pair[1]),at+Vector2(RECIPE_DISCS[1],DISC_Y),11.0,hot)
		text(at+Vector2(RECIPE_SIGNS[1],RECIPE_SIGN_Y),"=",HORIZONTAL_ALIGNMENT_CENTER,12,7,colour,true)
		icon("mat_"+MaterialRegistry.result_of(id),at+Vector2(RECIPE_DISCS[2],DISC_Y),12.0,hot)

static func _short(amount: int) -> String:
	return str(amount) if amount<1000 else ("%dk" % (amount/1000))
