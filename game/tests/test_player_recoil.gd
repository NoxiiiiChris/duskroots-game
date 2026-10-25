extends SceneTree
## The figure's optical recoil (spells improvement plan, package 4a; user
## 2026-10-21), headless on a stand-in body:
##   * a shot jolts the drawing whole texels on screen against it, a shot
##     toward the camera upward on the sprite;
##   * the jolt steps home on the beat, whatever the frame rate;
##   * placing the sprite keeps its pivot under the jolt and the body, its
##     place and the ground shadow where they were; the outline follows;
##   * a shot straight up or down jolts nothing.

## The body as PlayerFigure reads it.
class StubBody extends CharacterBody3D:
	var visual: AnimatedSprite3D
	var contact_shadow: Node3D
	var visual_assets_ready := false

const PIVOT := Vector2(3.0,40.0)
const PLACE := Vector3(0.1,0.0,-0.2)
const RECOIL := PlayerFigure.RECOIL_TEXELS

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
	var body := StubBody.new()
	body.visual = AnimatedSprite3D.new()
	body.visual.offset = PIVOT
	body.add_child(body.visual)
	body.contact_shadow = Node3D.new()
	body.add_child(body.contact_shadow)
	root.add_child(body)
	var figure := PlayerFigure.new(body)
	figure.pivot_offset = PIVOT
	figure.outline = AnimatedSprite3D.new()
	body.add_child(figure.outline)
	_check_direction(figure)
	_check_beats(figure)
	_check_place(figure,body)
	body.free()
	print("PLAYER RECOIL TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _check_direction(figure: PlayerFigure) -> void:
	figure.recoil(CardinalFacing.screen_to_world(Vector2.RIGHT))
	check(figure.recoil_texels().is_equal_approx(Vector2(-RECOIL,0.0)),"a shot to the screen's right jolts the drawing left (%s)" % figure.recoil_texels())
	figure.recoil(CardinalFacing.screen_to_world(Vector2.DOWN))
	check(figure.recoil_texels().is_equal_approx(Vector2(0.0,RECOIL)),"a shot toward the camera jolts it up on the sprite (%s)" % figure.recoil_texels())
	figure.recoil(CardinalFacing.screen_to_world(Vector2(1.0,1.0))+Vector3.UP*5.0)
	var diagonal := figure.recoil_texels()
	check(diagonal.x<0.0 and diagonal.y>0.0 and is_equal_approx(diagonal.x,roundf(diagonal.x)) and is_equal_approx(diagonal.y,roundf(diagonal.y)),
		"a shot's height is ignored and the jolt stays in whole texels (%s)" % diagonal)
	_settle(figure)
	figure.recoil(Vector3.UP)
	check(figure.recoil_texels()==Vector2.ZERO,"a shot straight up jolts nothing")

func _check_beats(figure: PlayerFigure) -> void:
	var seen: Array = []
	for frame_s: float in [1.0/60.0,1.0/30.0]:
		var texels: Array[float] = []
		figure.recoil(CardinalFacing.screen_to_world(Vector2.RIGHT))
		var elapsed := 0.0
		while elapsed<PlayerStride.BEAT_S*float(PlayerFigure.RECOIL_BEATS+1):
			figure._step_recoil(frame_s)
			elapsed += frame_s
			texels.append(figure.recoil_texels().x)
		var changes: Array[float] = []
		for index in range(1,texels.size()):
			if not is_equal_approx(texels[index],texels[index-1]): changes.append(float(index+1)*frame_s)
		seen.append(changes)
		check(texels[texels.size()-1]==0.0 and changes.size()==PlayerFigure.RECOIL_BEATS,"the jolt steps home in %d beats (%s)" % [PlayerFigure.RECOIL_BEATS,texels])
	var same := true
	for index in range((seen[0] as Array).size()):
		same = same and absf(float(seen[0][index])-float(seen[1][index]))<=1.0/30.0+0.0001
	check(same,"the jolt steps on the beat whatever the frame rate (%s)" % [seen])

func _check_place(figure: PlayerFigure, body: StubBody) -> void:
	figure.recoil(CardinalFacing.screen_to_world(Vector2.RIGHT))
	figure.place(PLACE)
	check(body.visual.offset.is_equal_approx(PIVOT+figure.recoil_texels()) and figure.recoil_texels()!=Vector2.ZERO,"placing keeps the pivot under the jolt (%s)" % body.visual.offset)
	check(body.visual.position.is_equal_approx(PLACE) and is_equal_approx(body.contact_shadow.position.x,PLACE.x)
		and is_equal_approx(body.contact_shadow.position.z,PLACE.z) and body.position==Vector3.ZERO,"the body, its place and the ground shadow stay")
	figure.sync_outline()
	check(figure.outline.offset.is_equal_approx(body.visual.offset) and figure.outline.position.is_equal_approx(body.visual.position),"the outline follows the jolt")
	_settle(figure)
	figure.place(PLACE)
	check(body.visual.offset.is_equal_approx(PIVOT),"once over the sprite stands on its pivot again")

## The jolt run out.
func _settle(figure: PlayerFigure) -> void:
	figure._step_recoil(PlayerStride.BEAT_S*float(PlayerFigure.RECOIL_BEATS+1))
