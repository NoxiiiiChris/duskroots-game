class_name SettingsPages
extends RefCounted
## The codex pages of the settings (A4.95). Left: the categories as plain
## text, below Controls its groups with their counts, then the state of the
## draft and Apply, Defaults, Back. Right: the rows of the category; binding
## rows are paged. Builders only: the SettingsMenu owns the draft, the flow
## and the key capture, and is called back by name.

const TAB_KEYS := {"general":"SET_TAB_GENERAL","controls":"SET_TAB_CONTROLS","graphics":"SET_TAB_GRAPHICS","audio":"SET_TAB_AUDIO"}
const WINDOW_MODE_KEYS := ["SET_MODE_WINDOWED","SET_MODE_FULLSCREEN","SET_MODE_EXCLUSIVE"]
## The steps of every quality row and of the presets, strongest first.
const QUALITY_KEYS := ["SET_QUALITY_HIGH","SET_QUALITY_MEDIUM","SET_QUALITY_LOW"]
const LANGUAGE_KEYS := ["SET_LANGUAGE_SYSTEM","SET_LANGUAGE_EN","SET_LANGUAGE_DE"]
## Groups of the Controls category: the bindings, and the controller's page.
const GROUP_KEYS := "keys"
const GROUP_CONTROLLER := "controller"
const GROUPS := [GROUP_KEYS,GROUP_CONTROLLER]
## Groups of the Graphics category: the window, the picture's quality, and
## the HUD's sizes (user 2026-10-16).
const GROUP_DISPLAY := "display"
const GROUP_QUALITY := "quality"
const GROUP_HUD := "hud"
const GRAPHICS_GROUPS := [GROUP_DISPLAY,GROUP_QUALITY,GROUP_HUD]
const GROUP_LABELS := {GROUP_KEYS:"SET_GROUP_KEYS",GROUP_CONTROLLER:"SET_GROUP_CONTROLLER",GROUP_DISPLAY:"SET_GROUP_DISPLAY",GROUP_QUALITY:"SET_GROUP_QUALITY",
	GROUP_HUD:"SET_GROUP_HUD"}
const GROUP_INDENT := 8
## Binding rows on one page: a name of up to two lines and two slots each.
const BINDING_ROWS := 7
const BINDING_ROW_HEIGHT := 18
const BINDING_GAP := 2
const SLOT_GAP := 3
const TURNER_GAP := 8
const NO_MARK := Color(0,0,0,0)
const PERCENT := 100.0
## The voice pitch bar's step, and the node that speaks its sample.
const PITCH_STEP := 0.05
const SAMPLE_SPEAKER := "VoiceSample"

static func _t(key: String) -> String:
	return DuskrootLocale.t(key)

## The groups a category is split into (none: one page).
static func groups_of(category: String) -> Array:
	match category:
		"controls": return GROUPS
		"graphics": return GRAPHICS_GROUPS
	return []

## The actions a group binds (none for the controller's page).
static func actions(group: String) -> Array:
	return SettingsSchema.REBINDABLE if group==GROUP_KEYS else []

## Binding rows run over the spreads like a book (user 2026-10-15): the
## first spread's right page holds the first BINDING_ROWS beside the index;
## every later spread holds the next rows on both pages, the last one shared
## out evenly. No spread repeats the index. The number of spreads:
static func binding_pages(group: String) -> int:
	var rest := maxi(0,actions(group).size()-BINDING_ROWS)
	return 1+ceili(float(rest)/(2*BINDING_ROWS))

## The actions on the page `side` of the spread `spread`.
static func sheet(group: String, spread: int, side: int) -> Array:
	var all := actions(group)
	if spread<=0: return all.slice(0,BINDING_ROWS) if side==CodexBook.Side.RIGHT else []
	var chunk := all.slice(BINDING_ROWS+(spread-1)*2*BINDING_ROWS,BINDING_ROWS+spread*2*BINDING_ROWS)
	var half := ceili(chunk.size()/2.0)
	return chunk.slice(0,half) if side==CodexBook.Side.LEFT else chunk.slice(half)

## Whether the left page holds binding rows: a later spread of a binding group.
static func bindings_left(menu: SettingsMenu) -> bool:
	return menu.category=="controls" and menu.group!=GROUP_CONTROLLER and menu.binding_page>0

static func percent(value: float) -> String:
	return "%d%%" % roundi(value*PERCENT)

# --- left -------------------------------------------------------------------

static func left(menu: SettingsMenu) -> CodexPage:
	var page := CodexPage.new()
	if bindings_left(menu):
		page.make_scrollable()
		page.heading(_t(GROUP_LABELS[menu.group]))
		_binding_rows(page,menu,sheet(menu.group,menu.binding_page,CodexBook.Side.LEFT))
		return page
	page.heading(_t("SET_HEADING"))
	for which: String in SettingsSchema.CATEGORIES:
		var tab := page.choice(_t(TAB_KEYS[which]),NO_MARK,menu.show_category.bind(which))
		tab.name = "Tab_"+which
		tab.marked = which==menu.category
		if which!=menu.category: continue
		for group: String in groups_of(which):
			var entry := page.choice(_t(GROUP_LABELS[group]),NO_MARK,menu.show_group.bind(group))
			entry.name = "Group_"+group
			entry.indent = GROUP_INDENT
			entry.marked = group==menu.group
			if not actions(group).is_empty(): entry.tail = str(actions(group).size())
	for notice: String in menu.settings.notices: page.note(notice).add_theme_color_override("font_color",CodexPage.INK_RED)
	page.spacer()
	if menu.status_text!="":
		var status := page.note(menu.status_text)
		status.name = "SettingsStatus"
		status.add_theme_color_override("font_color",CodexPage.INK_RED if menu.status_is_error else CodexPage.INK)
	elif menu.settings.dirty():
		page.note(_t("SET_DIRTY")).name = "DirtyNotice"
	var apply := page.button(_t("SET_APPLY"),menu.apply)
	apply.name = "Apply"
	apply.set_usable(menu.settings.dirty())
	page.button(_t("SET_DEFAULTS"),menu.defaults,true).name = "Defaults"
	page.button(_t("COMMON_BACK"),menu.back,true).name = "Back"
	page.remember_focus(page.find_child("Tab_"+menu.category,true,false) as Control)
	return page

## The left page while a display change waits for its confirmation.
static func confirmation_left() -> CodexPage:
	var page := CodexPage.new()
	page.heading(_t("SET_HEADING"))
	page.line(_t("SET_CONFIRM_NOTE") % int(DuskrootSettings.CONFIRM_SECONDS),CodexPage.INK_DIM)
	return page

# --- right ------------------------------------------------------------------

static func right(menu: SettingsMenu) -> CodexPage:
	var page := CodexPage.new()
	# A page's rows may outgrow its sheet (a new setting, a longer language).
	page.make_scrollable()
	match menu.category:
		"general": _general(page,menu)
		"graphics":
			if menu.group==GROUP_QUALITY: _quality(page,menu)
			elif menu.group==GROUP_HUD: _hud(page,menu)
			else: _graphics(page,menu)
		"audio": _audio(page,menu)
		"controls":
			if menu.group==GROUP_CONTROLLER: _controller(page,menu)
			else: _bindings(page,menu)
	_even(page)
	return page

## Rows of one kind look alike on a page: when one of them needs a second
## line for its value, all of that kind take one.
static func _even(page: CodexPage) -> void:
	var width := float(page.page_width-2*CodexPage.MARGIN_SIDE)
	for kind: Script in [InkControls.Option,InkControls.Bar]:
		var rows: Array = page.column.get_children().filter(func(child: Node) -> bool: return child.get_script()==kind)
		if rows.any(func(row: InkControls.Row) -> bool: return row.needs_two_lines(width)):
			for row: InkControls.Row in rows: row.tall = true

static func confirmation_right(menu: SettingsMenu) -> CodexPage:
	var page := CodexPage.new()
	page.heading(_t(TAB_KEYS["graphics"]))
	page.line(_t("SET_KEEP_HEADING"),CodexPage.INK_DARK)
	page.line("",CodexPage.INK_RED).name = "Countdown"
	page.spacer()
	var keep := page.button(_t("SET_KEEP"),menu.confirm)
	keep.name = "Keep"
	page.button(_t("SET_REVERT"),menu.settings.revert_pending,true).name = "Revert"
	page.remember_focus(keep)
	return page

static func _general(page: CodexPage, menu: SettingsMenu) -> void:
	page.heading(_t(TAB_KEYS["general"]))
	_option(page,menu,"general/language",LANGUAGE_KEYS.map(_t)).name = "Language"
	page.note(_t("SET_LANGUAGE_NOTE"))
	_toggle(page,menu,"general/damage_numbers").name = "DamageNumbers"
	_toggle(page,menu,SpellsDevSettingsAdapter.SETTING).name = "DevSpells"
	page.note(_t("SET_DEV_SPELLS_NOTE"))

static func _graphics(page: CodexPage, menu: SettingsMenu) -> void:
	page.heading(_t(TAB_KEYS["graphics"]))
	if not DisplaySettingsAdapter.has_display(): page.note(_t("SET_NO_DISPLAY"))
	_option(page,menu,"graphics/window_mode",WINDOW_MODE_KEYS.map(_t)).name = "WindowMode"
	var window_size := _option(page,menu,"graphics/window_size",SettingsSchema.WINDOW_SIZES)
	window_size.name = "WindowSize"
	window_size.disabled = menu.settings.draft_value("graphics/window_mode")!="windowed"
	var screens := DisplaySettingsAdapter.screen_count()
	var monitors := []
	for index in range(screens): monitors.append(_t("SET_MONITOR_N") % (index+1))
	var monitor := InkControls.Option.new(_t("SET_MONITOR"),monitors,clampi(int(menu.settings.draft_value("graphics/monitor")),0,screens-1))
	monitor.name = "Monitor"
	monitor.disabled = screens<2
	monitor.value_changed.connect(func(index: int) -> void: menu.edit("graphics/monitor",index,"Monitor"))
	page.add(monitor)
	_toggle(page,menu,"graphics/vsync").name = "VSync"
	var caps := []
	for cap: int in SettingsSchema.FPS_CAPS:
		if cap==DisplaySettingsAdapter.FPS_CAP_SCREEN: caps.append(_t("SET_FPS_SCREEN"))
		else: caps.append(_t("SET_FPS_UNLIMITED") if cap==DisplaySettingsAdapter.FPS_UNCAPPED else _t("SET_FPS_N") % cap)
	_option(page,menu,"graphics/fps_cap",caps).name = "FpsCap"
	_toggle(page,menu,DisplaySettingsAdapter.SHOW_FPS).name = "ShowFps"

static func _quality(page: CodexPage, menu: SettingsMenu) -> void:
	page.heading(_t(GROUP_LABELS[GROUP_QUALITY]))
	_preset(page,menu)
	_option(page,menu,RenderResolution.SETTING,QUALITY_KEYS.map(_t)).name = "RenderResolution"
	page.note(_t("SET_RENDER_RESOLUTION_NOTE"))
	_option(page,menu,TerrainShadowMesh.SETTING,QUALITY_KEYS.map(_t)).name = "TerrainShadows"
	page.note(_t("SET_TERRAIN_SHADOWS_NOTE"))

## A size per HUD segment; the row is named after its setting (HudVitals...).
static func _hud(page: CodexPage, menu: SettingsMenu) -> void:
	page.heading(_t(GROUP_LABELS[GROUP_HUD]))
	var labels := HudScaleSettingsAdapter.SIZES.map(percent)
	for id: String in HudScaleSettingsAdapter.SEGMENTS: _option(page,menu,id,labels).name = id.get_file().to_pascal_case()
	page.note(_t("SET_HUD_NOTE"))

static func _audio(page: CodexPage, menu: SettingsMenu) -> void:
	page.heading(_t(TAB_KEYS["audio"]))
	for id: String in AudioSettingsAdapter.VOLUME_BUSES: _bar(page,menu,id,0.0,1.0,0.01)
	_toggle(page,menu,"audio/master_mute").name = "Mute"
	# the player's voice: a new voice speaks its sample at once, the button
	# speaks it for a new pitch (a bar would restart it with every step)
	var voice := _option(page,menu,VoiceSettingsAdapter.VOICE,VoiceChoice.VOICES.map(func(id: StringName) -> String: return _t(VoiceChoice.name_key(id))))
	voice.name = "PlayerVoice"
	voice.value_changed.connect(func(_index: int) -> void: voice_sample(menu))
	_bar(page,menu,VoiceSettingsAdapter.PITCH,VoiceChoice.MIN_PITCH,VoiceChoice.MAX_PITCH,PITCH_STEP)
	page.button(_t("SET_VOICE_SAMPLE"),voice_sample.bind(menu),true).name = "VoiceSample"

## Speaks the sample line in the draft's voice and pitch (over a sample before).
static func voice_sample(menu: SettingsMenu) -> void:
	var speaker := menu.get_node_or_null(NodePath(SAMPLE_SPEAKER)) as VoiceSpeaker
	if speaker==null:
		speaker = VoiceSpeaker.new()
		speaker.name = SAMPLE_SPEAKER
		menu.add_child(speaker)
	var choice := VoiceChoice.make(menu.settings.draft_value(VoiceSettingsAdapter.VOICE),menu.settings.draft_value(VoiceSettingsAdapter.PITCH))
	speaker.configure(choice.voice,choice.pitch)
	speaker.speak(speaker.line_for(_t("VOICE_SAMPLE_LINE")),float(Time.get_ticks_msec()))

static func _controller(page: CodexPage, menu: SettingsMenu) -> void:
	page.heading(_t(GROUP_LABELS[GROUP_CONTROLLER]))
	var entry := SettingsSchema.definition("controls/stick_deadzone")
	_bar(page,menu,"controls/stick_deadzone",float(entry.min),float(entry.max),0.01)
	page.note(_t("SET_CONTROLLER_NOTE"))

## The right page of a spread of binding rows, and the page turner below
## when there are more spreads.
static func _bindings(page: CodexPage, menu: SettingsMenu) -> void:
	page.heading(_t(GROUP_LABELS[menu.group]))
	var pages := binding_pages(menu.group)
	_binding_rows(page,menu,sheet(menu.group,menu.binding_page,CodexBook.Side.RIGHT))
	if pages<2: return
	_turner(page,menu,pages)

## A row per action: its name and its slots.
static func _binding_rows(page: CodexPage, menu: SettingsMenu, shown: Array) -> void:
	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation",BINDING_GAP)
	page.add(rows)
	for action: String in shown:
		var id := "controls/"+action
		var row := HBoxContainer.new()
		row.name = "Bind_"+action
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.custom_minimum_size.y = BINDING_ROW_HEIGHT
		row.add_theme_constant_override("separation",SLOT_GAP)
		rows.add_child(row)
		var label := CodexPage.ink(_t(SettingsSchema.ACTION_LABELS[action]))
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var bound: Array = menu.settings.draft_value(id)
		for slot in range(SettingsSchema.SLOTS):
			var cell := InkControls.Slot.new(bound[slot],menu.capturing.get("id","")==id and menu.capturing.get("slot",-1)==slot,_t("SET_PRESS"))
			cell.name = slot_name(action,slot)
			cell.pressed.connect(menu.start_capture.bind(id,slot))
			cell.reset_requested.connect(menu.reset_action.bind(id,cell.name))
			row.add_child(cell)

## The page turner at the foot of the right page: back, the spread, on.
static func _turner(page: CodexPage, menu: SettingsMenu, pages: int) -> void:
	page.spacer()
	var turner := HBoxContainer.new()
	turner.name = "PageTurner"
	turner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Close together in the middle: the sheet's corners carry ornaments.
	turner.alignment = BoxContainer.ALIGNMENT_CENTER
	turner.add_theme_constant_override("separation",TURNER_GAP)
	page.add(turner)
	var earlier := InkControls.Turn.new(-1)
	earlier.name = "PagePrev"
	earlier.set_usable(menu.binding_page>0)
	earlier.pressed.connect(menu.turn_page.bind(-1))
	turner.add_child(earlier)
	var count := CodexPage.ink(_t("SET_PAGE") % [menu.binding_page+1,pages],CodexPage.INK_DIM,HORIZONTAL_ALIGNMENT_CENTER)
	count.name = "PageCount"
	turner.add_child(count)
	var later := InkControls.Turn.new(1)
	later.name = "PageNext"
	later.set_usable(menu.binding_page<pages-1)
	later.pressed.connect(menu.turn_page.bind(1))
	turner.add_child(later)

static func slot_name(action: String, slot: int) -> String:
	return "Slot%d_%s" % [slot,action]

# --- rows -------------------------------------------------------------------

static func _option(page: CodexPage, menu: SettingsMenu, id: String, labels: Array) -> InkControls.Option:
	var entry := SettingsSchema.definition(id)
	var option := InkControls.Option.new(_t(entry.label),labels,maxi(0,entry.options.find(menu.settings.draft_value(id))))
	option.value_changed.connect(func(index: int) -> void: menu.edit(id,entry.options[index],option.name))
	page.add(option)
	return option

## The preset row writes every quality row at once and reads itself back from
## them; a mix of the player's own shows as one more, last step.
static func _preset(page: CodexPage, menu: SettingsMenu) -> InkControls.Option:
	var order := GraphicsQualitySettingsAdapter.PRESET_ORDER
	var labels := QUALITY_KEYS.map(_t)
	var current := order.find(GraphicsQualitySettingsAdapter.preset_of(menu.settings.draft))
	if current<0:
		current = labels.size()
		labels.append(_t("SET_QUALITY_OWN"))
	var preset := InkControls.Option.new(_t("SET_QUALITY_PRESET"),labels,current)
	preset.name = "QualityPreset"
	preset.value_changed.connect(func(index: int) -> void:
		if index<order.size(): menu.edit_many(GraphicsQualitySettingsAdapter.PRESETS[order[index]],preset.name))
	page.add(preset)
	return preset

static func _toggle(page: CodexPage, menu: SettingsMenu, id: String) -> InkControls.Option:
	var toggle := InkControls.Option.new(_t(SettingsSchema.definition(id).label),[_t("SET_OFF"),_t("SET_ON")],1 if bool(menu.settings.draft_value(id)) else 0)
	toggle.value_changed.connect(func(index: int) -> void: menu.edit(id,index==1,toggle.name))
	page.add(toggle)
	return toggle

static func _bar(page: CodexPage, menu: SettingsMenu, id: String, low: float, high: float, step: float) -> InkControls.Bar:
	var bar := InkControls.Bar.new(_t(SettingsSchema.definition(id).label),float(menu.settings.draft_value(id)),low,high,step,percent)
	bar.name = id.get_file().to_pascal_case()
	bar.value_changed.connect(func(value: float) -> void: menu.slide(id,value))
	page.add(bar)
	return bar
