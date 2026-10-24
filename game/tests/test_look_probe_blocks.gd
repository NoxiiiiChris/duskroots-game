extends SceneTree
## The look probe's six blocks (visual-finish.md §16.11, 2026-10-23), their
## logic without a picture: the storm's timeline never flashes more than
## three times in any second, "flash off" turns every burst into a soft
## light change with no sheet lightning, the water map marks open water,
## the band beside it and ice where the stage's cells hold them, and the
## light mask's square stays laid for the water features while the mask
## itself is off (a variant that turns the mask off keeps its caustics and
## mirror twins), but not for today's picture. Headless:
## Godot --headless --path game --script res://tests/test_look_probe_blocks.gd

## The timeline is sampled this often (s), over two cycles.
const SAMPLE := 0.005
## WCAG 2.3.1: at most this many flashes in any second.
const MOST_FLASHES := 3
## The test stage's cells (2 m) round the light mask's square: open water
## and ice, and the ground points read back (m).
const WATER_CELL := Vector2i(14,14)
const ICE_CELL := Vector2i(17,14)
const WATER_AT := Vector2(29.0,29.0)
const ICE_AT := Vector2(35.0,29.0)
const BESIDE_AT := Vector2(30.6,29.0)
const FAR_AT := Vector2(50.0,50.0)
const OUTSIDE_AT := Vector2(-100.0,-100.0)
const REACH := 1.2
## The light mask's low corner round the stage centre (m).
const MASK_LOW := Vector2(24.0,24.0)

var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: failures.append(what)
	print(("ok   " if ok else "FAIL ")+what)

func run() -> void:
	_storm()
	_water()
	_square()
	print("LOOK PROBE BLOCKS: %d checks, %d failures" % [checks,failures.size()])
	print("LOOK_PROBE_BLOCKS "+("PASS" if failures.is_empty() else "FAIL"))
	quit(0 if failures.is_empty() else 1)

func _storm() -> void:
	var storm := LookProbeStorm.new()
	storm.look = LookProbeLook.variant("probe","storm_night")
	var onsets: Array[float] = []
	var was := false
	var t := 0.0
	while t<LookProbeStorm.CYCLE*2.0:
		var now := storm.state(fmod(t,LookProbeStorm.CYCLE))
		var lit := float(now.burst)>0.0 or float(now.sheet)>0.0
		if lit and not was: onsets.append(t)
		was = lit
		t += SAMPLE
	var most := 0
	for start: float in onsets:
		most = maxi(most,onsets.filter(func(at: float) -> bool: return at>=start and at<start+1.0).size())
	_check(not onsets.is_empty(),"the storm flashes (%d onsets in two cycles)" % onsets.size())
	_check(most<=MOST_FLASHES,"at most %d flashes in any second (%d)" % [MOST_FLASHES,most])
	storm.look = LookProbeLook.variant("flash_off","storm_night")
	var sheet := 0.0
	var peak := 0.0
	var jump := 0.0
	var last := 0.0
	t = 0.0
	while t<LookProbeStorm.CYCLE:
		var now := storm.state(t)
		sheet = maxf(sheet,float(now.sheet))
		peak = maxf(peak,float(now.burst))
		jump = maxf(jump,absf(float(now.burst)-last))
		last = float(now.burst)
		t += SAMPLE
	var smooth := LookProbeStorm.SOFT_SHARE*SAMPLE/LookProbeStorm.SOFT_RISE
	_check(sheet==0.0,"'flash off' has no sheet lightning")
	_check(peak>0.0 and peak<=LookProbeStorm.SOFT_SHARE+1e-6,"'flash off' rises to its soft share only (%.3f)" % peak)
	_check(jump<=smooth*1.01,"'flash off' changes softly (largest step %.4f)" % jump)
	storm.free()

func _water() -> void:
	var cells := {}
	for y in range(10,22):
		for x in range(10,22): cells[Vector2i(x,y)] = {"level":0,"kind":"ground","biome":"grass"}
	cells[WATER_CELL] = {"level":-2,"kind":"water_shallow","biome":"water","water":-1}
	cells[ICE_CELL] = {"level":-2,"kind":"ice","biome":"ice","water":-1}
	var mask := LookProbeLightMask.new()
	var water := LookProbeWater.new()
	water.build(cells,LookProbeStage.CELL_METRES,mask,REACH)
	var open: Color = water.map_texel(WATER_AT)
	var ice: Color = water.map_texel(ICE_AT)
	var beside: Color = water.map_texel(BESIDE_AT)
	var far: Color = water.map_texel(FAR_AT)
	_check(open.r>=0.99 and open.b<=0.01,"open water is water, not ice")
	_check(ice.b>=0.99 and ice.r<=0.01,"ice is ice, not water")
	_check(beside.r<0.5 and beside.g>0.0,"the band beside the water is lit from it, not water (%.2f, %.2f)" % [beside.r,beside.g])
	_check(far.r==0.0 and far.g==0.0 and far.b==0.0,"dry ground far off is none of them")
	_check(water.map_texel(OUTSIDE_AT)==null,"outside the mask's square the map has nothing")
	water.free()

func _square() -> void:
	var off := LookProbeLook.variant("dapples_off","day")
	_check(not bool(off.mask) and LookProbeLook.needs_square(off),"a variant without the mask keeps the square for its water features")
	_check(LookProbeLightMask.rect(MASK_LOW,LookProbeLook.needs_square(off)).z>0.0,"the square stays laid while the mask is off")
	var today := LookProbeLook.variant("probe","day")
	today.merge(LookProbeLook.OFF,true)
	_check(not LookProbeLook.needs_square(today),"today's picture needs no square")
	_check(LookProbeLightMask.rect(MASK_LOW,false)==Vector4.ZERO,"with nothing to lay, the square is none (every hook off)")
