class_name LoadingScreen
extends Control
## The loading screen (A4.95, menu codex mockup v3): the world's planet in
## the medallion orbit with the crystal circling, the load bar with a mark at
## every phase border, the phase names and what the load is doing right now.
## It knows nothing but a LoadJob: a local world today, joining a server (A5)
## with the same screen.

## Crystal speed while loading (rad/s): livelier than in the world list.
const ORBIT_SPEED := 0.9
const COLUMN_SEPARATION := 6
const PHASE_SEPARATOR := "  ·  "
const PHASE_SIZE := 12
const STATUS_SIZE := 15
## The screen's parts appear over this time once a flown-in planet landed.
const APPEAR_SECONDS := 0.6
const PHASE_KEYS := {LoadJob.TERRAIN:"LOAD_PHASE_TERRAIN",LoadJob.SPAWN:"LOAD_PHASE_SPAWN",
	LoadJob.SURROUNDINGS:"LOAD_PHASE_SURROUNDINGS",LoadJob.WARMUP:"LOAD_PHASE_WARMUP"}
## Phase names: finished, running, still to come.
const PHASE_DONE := MedallionOrbit.VEIN_COLOUR
const PHASE_NOW := MenuStyle.ACCENT
const PHASE_OPEN := MenuStyle.DIM

var job: LoadJob
var orbit: MedallionOrbit
var bar: LoadBar
var status: Label
var cancel: MenuEntry
var _phase_labels := {}
var _parts: Array = []

## Builds the screen into `root`. `pixel_scale` is the whole-number size of
## one planet pixel (PlanetPreview.PIXELS planet pixels across).
## With `preview` null the screen waits for its planet: the ring is not born
## yet and everything else is clear, until planet_arrived() (a new world's
## planet flies in from the codex).
static func open(root: Control, title_text: String, preview: PlanetPreview, load_job: LoadJob, pixel_scale: int, on_cancel: Callable) -> LoadingScreen:
	var screen := LoadingScreen.new()
	screen.name = "LoadingScreen"
	screen.job = load_job
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(screen)
	var holder := CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(holder)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",COLUMN_SEPARATION)
	holder.add_child(column)
	var title := MenuStyle.title(title_text)
	title.name = "LoadTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	screen.orbit = MedallionOrbit.new()
	screen.orbit.name = "LoadOrbit"
	screen.orbit.pixel_scale = pixel_scale
	screen.orbit.speed = ORBIT_SPEED
	column.add_child(screen.orbit)
	if preview!=null: screen.orbit.hold(preview)
	else: screen.orbit.wait_for_birth()
	screen.status = MenuStyle.note(DuskrootLocale.t("LOAD_OPENING"),STATUS_SIZE,MenuStyle.IDLE)
	screen.status.name = "LoadStatus"
	screen.status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(screen.status)
	screen.bar = LoadBar.new()
	screen.bar.name = "LoadProgress"
	var weights := PackedFloat32Array()
	for id: String in LoadJob.PHASES: weights.append(float(LoadJob.WEIGHTS[id]))
	screen.bar.configure(weights)
	column.add_child(screen.bar)
	var phases := HBoxContainer.new()
	phases.name = "LoadPhases"
	phases.alignment = BoxContainer.ALIGNMENT_CENTER
	phases.add_theme_constant_override("separation",0)
	column.add_child(phases)
	for index in range(LoadJob.PHASES.size()):
		var id: String = LoadJob.PHASES[index]
		if index>0: phases.add_child(MenuStyle.note(PHASE_SEPARATOR,PHASE_SIZE,PHASE_OPEN))
		var label := MenuStyle.note(DuskrootLocale.t(PHASE_KEYS[id]),PHASE_SIZE,PHASE_OPEN)
		label.name = "Phase_"+id
		phases.add_child(label)
		screen._phase_labels[id] = label
	screen.cancel = MenuLayout.entry(column,DuskrootLocale.t("COMMON_CANCEL"),on_cancel,MenuStyle.SMALL_SIZE)
	screen.cancel.name = "CancelLoad"
	screen.cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	screen._parts = [title,screen.status,screen.bar,phases,screen.cancel]
	if preview==null:
		for part: Control in screen._parts: part.modulate.a = 0.0
	screen.refresh()
	return screen

## Where the planet will sit, in the coordinates of `host` (valid once the
## screen has been laid out).
func planet_rect_in(host: Control) -> Rect2:
	var slot := orbit.planet_rect()
	return Rect2(orbit.global_position+slot.position-host.global_position,slot.size)

## The planet has landed: the orbit takes it, the ring draws itself round it
## and the rest of the screen appears.
func planet_arrived(preview: PlanetPreview) -> void:
	orbit.hold(preview)
	orbit.begin_birth()
	var tween := create_tween().set_parallel()
	for part: Control in _parts: tween.tween_property(part,"modulate:a",1.0,APPEAR_SECONDS)

func _process(_delta: float) -> void:
	refresh()

## Reads the job: bar, phase colours and the line of what is happening.
func refresh() -> void:
	if job==null: return
	bar.set_value(job.progress())
	status.text = text_for(job)
	var current := job.phase()
	for id: String in _phase_labels:
		var colour: Color = PHASE_DONE if job.phase_done(id) else (PHASE_NOW if id==current else PHASE_OPEN)
		(_phase_labels[id] as Label).add_theme_color_override("font_color",colour)

## What the load is doing right now, from the job's phase and counters.
static func text_for(load_job: LoadJob) -> String:
	match load_job.phase():
		LoadJob.TERRAIN:
			var read := load_job.counters(LoadJob.TERRAIN)
			# Before the first read the world has not named its chunks yet.
			if read.y<=1: return DuskrootLocale.t("LOAD_OPENING")
			return DuskrootLocale.t("LOAD_TERRAIN") % [read.x,read.y]
		LoadJob.SPAWN: return DuskrootLocale.t("LOAD_SPAWN")
		LoadJob.SURROUNDINGS: return DuskrootLocale.t("LOAD_SURROUNDINGS")
		LoadJob.WARMUP: return DuskrootLocale.t("LOAD_WARMUP")
	return DuskrootLocale.t("LOAD_ALMOST")
