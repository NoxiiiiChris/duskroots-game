class_name LoadingScreen
extends Control
## The loading screen (A4.95; ring v2 user 2026-10-24): the world's planet in
## the rift ring, whose lit arc is the load progress with a notch at every
## phase border, and one line of what the load is doing right now. Cancel is
## the key hint along the bottom (Esc / pad B), nothing else. It knows
## nothing but a LoadJob: a local world today, joining a server (A5) with the
## same screen.

## Glint speed while waiting for the first progress (rad/s).
const ORBIT_SPEED := 0.9
const COLUMN_SEPARATION := 6
const STATUS_SIZE := 15
## The screen's parts appear over this time once a flown-in planet landed.
const APPEAR_SECONDS := 0.6

var job: LoadJob
var orbit: MedallionOrbit
var status: Label
var _parts: Array = []

## Builds the screen into `root`. `pixel_scale` is the whole-number size of
## one planet pixel (PlanetPreview.PIXELS planet pixels across).
## With `preview` null the screen waits for its planet: the ring is not born
## yet and everything else is clear, until planet_arrived() (a new world's
## planet flies in from the codex).
static func open(root: Control, title_text: String, preview: PlanetPreview, load_job: LoadJob, pixel_scale: int) -> LoadingScreen:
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
	var weights := PackedFloat32Array()
	for id: String in LoadJob.PHASES: weights.append(float(LoadJob.WEIGHTS[id]))
	screen.orbit.set_phases(weights)
	# The HUD's experience bar art is read now, not in play.
	BarParts.load_all()
	screen._parts = [title,screen.status]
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

## Reads the job: the ring's progress and the line of what is happening.
## Until the first share is loaded the glint circles.
func refresh() -> void:
	if job==null: return
	if job.progress()>0.0: orbit.set_progress(job.progress())
	status.text = text_for(job)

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
