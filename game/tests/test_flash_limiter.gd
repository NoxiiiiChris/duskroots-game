extends SceneTree
## The shared flash limiter (spells improvement plan, package 3; user
## 2026-10-21; visual-finish.md §16.5), headless:
##   * at most three bright flashes in any second, overlapping sources share
##     the budget, and a flash past it shows dimmed instead of flashing;
##   * the window slides: a second after the first, a flash is granted again;
##   * flashes starting within a beat of a flash moment ride on it: three
##     moments a second, each with its riders (user 2026-10-23);
##   * a flash reserved ahead counts when it shows, not when it asked, also
##     with sources asking out of order; confirmed as it really shows, a late
##     one counts from then on, and one without room left by then does not
##     count (its source shows it steady); a cancelled one gives its place
##     back (Codex 2026-10-23);
##   * A9's "flash off" grants none;
##   * one limiter per scene tree, none outside one;
##   * every blow's glow (WorldGlows) asks the same budget: whole within it,
##     dimmed past it beside other sources' flashes (user 2026-10-24).

## When a re-flash reserved early shows (ms after the first flash's ask), and
## when one reserved for 60 ms shows after a hitch (ms).
const RESERVED_SHOW_MS := 267
const LATE_SHOW_MS := 260
## A flash this soon after a flash moment's first (ms, within a beat).
const RIDER_MS := 50
## Other sources' flashes reserved ahead of a blow (ms after it, each its own
## moment), and a frame (s).
const AHEAD_MS: Array[int] = [200,400,700]
const FRAME := 0.05

## The app a world's glows read: no tool in hand.
class BareApp extends Node3D:
	var tool: RiftTool = null

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	var holder := Node.new()
	root.add_child(holder)
	var other := Node.new()
	root.add_child(other)
	var loose := Node.new()
	var limiter := FlashLimiter.of(holder)
	check(limiter!=null and FlashLimiter.of(other)==limiter and FlashLimiter.of(loose)==null,"one limiter per tree, none outside one")
	loose.free()
	var start := 5000
	# Three sources (a strike, a crackle, a hail bolt) flash within one second.
	check(limiter.flash(start) and limiter.flash(start+100) and limiter.flash(start+250),"three flashes in a second are granted")
	check(not limiter.flash(start+400) and not limiter.flash(start+999),"a fourth within the second is not")
	check(is_equal_approx(limiter.brightness(1.0,start+500),FlashLimiter.DIMMED),"past the budget a flash shows dimmed, not flashing")
	check(limiter.flash(start+FlashLimiter.WINDOW_MS) and limiter.flash(start+FlashLimiter.WINDOW_MS+RIDER_MS),
		"the window slides: a second after the first one more is granted, and one within a beat of it rides on it")
	check(is_equal_approx(limiter.brightness(0.8,start+5000),0.8),"after a quiet second a flash is whole again")
	limiter.off = true
	check(not limiter.flash(start+20000) and is_equal_approx(limiter.brightness(1.0,start+20000),FlashLimiter.DIMMED),"with flashes off none is granted")
	limiter.off = false
	# A re-flash reserved early (asked at about 83 ms) for its show at 267 ms
	# keeps its place until a second after it shows.
	var ahead := FlashLimiter.new()
	var base := 40000
	check(ahead.flash(base+RESERVED_SHOW_MS) and ahead.flash(base+500) and ahead.flash(base+1000) and not ahead.flash(base+1100)
		and ahead.flash(base+RESERVED_SHOW_MS+FlashLimiter.WINDOW_MS),"a flash reserved ahead counts when it shows: no fourth within a second of it")
	ahead.free()
	var mixed := FlashLimiter.new()
	check(mixed.flash(base+900) and mixed.flash(base+100) and mixed.flash(base+500) and not mixed.flash(base+300)
		and mixed.flash(base+100+FlashLimiter.WINDOW_MS),"sources reserving out of order keep the budget by when their flashes show")
	mixed.free()
	var grouped := FlashLimiter.new()
	check(grouped.flash(base) and grouped.flash(base+40) and grouped.flash(base+90) and grouped.flash(base+300) and grouped.flash(base+600)
		and grouped.flash(base+650) and not grouped.flash(base+900) and grouped.flash(base+620),
		"flashes within a beat of a flash moment ride on it: three moments a second, each with its riders")
	grouped.free()
	var late := FlashLimiter.new()
	var first := late.reserve(base+60)
	check(first>0 and late.flash(base+500) and late.flash(base+1000) and late.confirm(first,base+LATE_SHOW_MS)
		and not late.flash(base+1150) and late.flash(base+LATE_SHOW_MS+FlashLimiter.WINDOW_MS),"a reserved flash that shows late counts from when it shows")
	late.free()
	var squeezed := FlashLimiter.new()
	var early := squeezed.reserve(base+100)
	check(squeezed.flash(base+300) and squeezed.flash(base+500) and squeezed.flash(base+1200) and not squeezed.confirm(early,base+200)
		and squeezed._shows.size()==3,"a reserved flash with no room left when it really shows no longer counts")
	squeezed.free()
	var dropped := FlashLimiter.new()
	dropped.cancel(dropped.reserve(base+100))
	check(dropped.flash(base+200) and dropped.flash(base+300) and dropped.flash(base+400),"a cancelled reservation gives its place back")
	dropped.free()
	holder.free()
	other.free()
	limiter.free()
	_check_glows()
	print("FLASH LIMITER TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

## Every blow's glow asks the shared budget (user 2026-10-24: spells, melee
## and creatures alike): within it whole, past it dimmed beside the other
## sources' flashes.
func _check_glows() -> void:
	var app := BareApp.new()
	root.add_child(app)
	var world := GeneratedWorld.new()
	var glows := WorldGlows.create(app,world)
	app.add_child(glows)
	glows.set_process(false)
	var blow := {"at":Vector3.ZERO,"element":"flame","reach":1.0}
	var whole := float(WorldGlows.FLASH_ENERGY[WorldGlows.FLASH_ENERGY.size()-1])
	glows._on_blow(blow,{})
	glows._process(FRAME)
	var first: OmniLight3D = glows._flashes[0].light
	check(first.visible and is_equal_approx(first.light_energy,whole),"a blow's glow within the budget shows whole")
	FlashLimiter.of(glows).free()
	var busy := FlashLimiter.of(glows)
	var now := Time.get_ticks_msec()
	for ahead: int in AHEAD_MS: check(busy.flash(now+ahead),"other sources reserve their flashes")
	glows._on_blow(blow,{})
	glows._process(FRAME)
	var second: OmniLight3D = glows._flashes[1].light
	check(second.visible and is_equal_approx(second.light_energy,whole*FlashLimiter.DIMMED),"past the budget a blow's glow shows dimmed")
	busy.free()
	app.free()
	world.free()
