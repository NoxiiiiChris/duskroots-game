extends SceneTree
## Damage numbers (user decision 2026-10-08), headless on the presenter's pure
## helpers and its pooled sprites, driven by hand through _process:
##   * the text ("-N" / "+N", rounded up, at least 1) and the baked image
##     (size, a thin dark outline beside, above and below every fill texel);
##   * the colours: element tint, neutral, the health bar's red on a player,
##     green heal;
##   * a shown number: sprite flags, start position, the stepped rise, the end;
##   * steady damage and healing sum per target (and element) and show once per
##     window at the target's current head; a freed target is skipped;
##   * the switch: off shows nothing and drops pending bundles; the setting
##     (schema, texts, adapter) reaches it;
##   * the pool: more numbers than sprites reuse the oldest.
## The scripts are preloaded because the class cache only learns new class
## names from an editor import.

const NumbersScript := preload("res://scripts/presentation/damage_numbers.gd")
const AdapterScript := preload("res://scripts/settings/damage_numbers_settings_adapter.gd")

const SETTING := "general/damage_numbers"
## Pure channel colours survive the 8-bit image exactly; the others need a tolerance.
const FILL := Color(1.0,0.0,0.0)
const OTHER_FILL := Color(0.0,0.0,1.0)
const OUTLINE: Color = NumbersScript.OUTLINE_COLOUR
## Lit texels of the minus and of the one in the 5x7 font.
const MINUS_TEXELS := 5
const ONE_TEXELS := 10
const MINUS_ROW := 3
## The four neighbours the thin outline covers.
const NEIGHBOURS: Array[Vector2i] = [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]
const COLOUR_TOLERANCE := 0.02
const HEAD := 1.5
## Where a number starts above its target: the head and the gap over it.
const TOP := HEAD+NumbersScript.HEAD_GAP
const EXTRA_NUMBERS := 6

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
	_test_text()
	_test_image()
	_test_colours()
	_test_shown_number()
	_test_steady()
	_test_heal()
	_test_freed_target()
	_test_switch()
	_test_pool()
	_test_lookup()
	_test_setting()
	print("DAMAGE NUMBER TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

## A presenter driven by hand (the tree never ticks it).
func fresh() -> Node3D:
	var numbers: Node3D = NumbersScript.new()
	numbers.set_process(false)
	return numbers

func target_at(position: Vector3) -> Node3D:
	var target := Node3D.new()
	root.add_child(target)
	target.position = position
	return target

func shown(numbers: Node3D) -> Array[Sprite3D]:
	var result: Array[Sprite3D] = []
	for child: Node in numbers.get_children():
		if child is Sprite3D and (child as Sprite3D).visible: result.append(child as Sprite3D)
	return result

func close(a: Color, b: Color) -> bool:
	return absf(a.r-b.r)<COLOUR_TOLERANCE and absf(a.g-b.g)<COLOUR_TOLERANCE and absf(a.b-b.b)<COLOUR_TOLERANCE and absf(a.a-b.a)<COLOUR_TOLERANCE

## How many texels of the sprite's image are (nearly) `colour`.
func count_of(sprite: Sprite3D, colour: Color) -> int:
	var image := sprite.texture.get_image()
	var count := 0
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			if close(image.get_pixel(x,y),colour): count += 1
	return count

func _test_text() -> void:
	check(NumbersScript.text_of(0.2,false)=="-1","A tenth of a point shows as -1")
	check(NumbersScript.text_of(0.0,false)=="-1","The number is at least 1")
	check(NumbersScript.text_of(3.0,false)=="-3","A whole amount shows as it is")
	check(NumbersScript.text_of(3.01,false)=="-4","The amount is rounded up")
	check(NumbersScript.text_of(12.0,true)=="+12","Healing shows a plus")
	check(NumbersScript.text_of(NAN,false)=="-1","An amount that is not a number shows as 1")
	check(NumbersScript.text_of(INF,false)=="-%d" % NumbersScript.MAX_SHOWN,"A huge amount is capped")

func _test_image() -> void:
	var image: Image = NumbersScript.bake("-1",FILL)
	check(image.get_width()==2*NumbersScript.GLYPH_WIDTH+NumbersScript.GLYPH_GAP+2*NumbersScript.OUTLINE,"The image is two glyphs, the gap and the outline wide")
	check(image.get_height()==NumbersScript.GLYPH_HEIGHT+2*NumbersScript.OUTLINE,"The image is a glyph and the outline high")
	var fill_texels := 0
	var outline_texels := 0
	var bare_fill := true
	var open_fill := false
	var stray_outline := false
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var texel := image.get_pixel(x,y)
			if close(texel,FILL):
				fill_texels += 1
				# Beside, above and below a fill texel the image is drawn.
				for step: Vector2i in NEIGHBOURS:
					var at := Vector2i(x,y)+step
					if at.x<0 or at.y<0 or at.x>=image.get_width() or at.y>=image.get_height():
						open_fill = true
					elif image.get_pixelv(at).a<=0.0:
						bare_fill = false
			elif close(texel,OUTLINE):
				outline_texels += 1
				var touches := false
				for step: Vector2i in NEIGHBOURS:
					var at := Vector2i(x,y)+step
					if at.x>=0 and at.y>=0 and at.x<image.get_width() and at.y<image.get_height() and close(image.get_pixelv(at),FILL): touches = true
				if not touches: stray_outline = true
	check(fill_texels==MINUS_TEXELS+ONE_TEXELS,"The glyph texels are baked in the fill colour (%d)" % fill_texels)
	check(outline_texels>0,"The glyphs have an outline")
	check(bare_fill,"No fill texel borders a clear texel")
	check(not open_fill,"The outline leaves room round the image edge")
	check(not stray_outline,"Every outline texel borders a fill texel")
	var minus_x: int = NumbersScript.OUTLINE
	var minus_y: int = NumbersScript.OUTLINE+MINUS_ROW
	check(close(image.get_pixel(minus_x,minus_y),FILL),"The minus sits on the middle row of the first glyph")
	check(close(image.get_pixel(minus_x-1,minus_y),OUTLINE) and image.get_pixel(minus_x-1,minus_y-1).a<=0.0,"The outline is thin: beside the stroke, its corners stay open")
	check(image.get_pixel(0,0).a<=0.0,"Texels away from every glyph stay clear")
	var same: ImageTexture = NumbersScript.texture_of("-1",FILL)
	check(NumbersScript.texture_of("-1",FILL)==same,"A text in the same colour bakes once")
	check(NumbersScript.texture_of("-1",OTHER_FILL)!=same,"Another colour bakes another texture")
	check(NumbersScript.texture_of("-2",FILL)!=same,"Another text bakes another texture")
	for glyph: String in NumbersScript.GLYPHS:
		check((NumbersScript.GLYPHS[glyph] as Array).size()==NumbersScript.GLYPH_HEIGHT,"The glyph %s has every row" % glyph)

func _test_colours() -> void:
	var tints: Dictionary = Entity.ELEMENT_TINTS
	var red: Color = DuskrootHud.BAR_COLOURS[0]
	for element: String in tints:
		check(NumbersScript.fill_colour(element)==tints[element],"What a creature loses to %s is its element colour" % element)
	check(NumbersScript.fill_colour("")==NumbersScript.NEUTRAL_FILL,"Damage without an element is neutral warm white")
	check(NumbersScript.fill_colour("void")==NumbersScript.NEUTRAL_FILL,"An unknown element is neutral too")
	check(NumbersScript.fill_colour("frost",true)==red and NumbersScript.fill_colour("",true)==red,"What a player loses is the health bar's red, whatever hit them")
	var numbers := fresh()
	var target := target_at(Vector3.ZERO)
	numbers.hurt(target,HEAD,5.0,"frost",true)
	var hits := shown(numbers)
	check(hits.size()==1,"A hit shows a number (%d)" % hits.size())
	if hits.size()==1:
		check(count_of(hits[0],red)>0 and count_of(hits[0],tints["frost"])==0 and count_of(hits[0],OUTLINE)>0,"A hit on a player is red with the dark outline")
	numbers.hurt(target,HEAD,5.0)
	var plain := shown(numbers)
	check(plain.size()==2 and count_of(plain[1],NumbersScript.NEUTRAL_FILL)>0 and count_of(plain[1],OUTLINE)>0 and count_of(plain[1],red)==0,"A hit on a creature without an element is neutral with the dark outline")
	numbers._process(NumbersScript.LIFETIME_SECONDS+0.01)
	numbers.heal(target,HEAD,2.0)
	numbers._process(NumbersScript.HEAL_WINDOW_SECONDS+0.01)
	var heals := shown(numbers)
	check(heals.size()==1,"A heal shows a number (%d)" % heals.size())
	if heals.size()==1:
		check(count_of(heals[0],NumbersScript.HEAL_FILL)>0 and count_of(heals[0],OUTLINE)>0,"Healing is green with the dark outline")
	numbers.free()
	target.free()

func _test_shown_number() -> void:
	var numbers := fresh()
	var target := target_at(Vector3(2.0,3.0,-4.0))
	numbers.hurt(target,HEAD,7.0)
	var sprites := shown(numbers)
	check(sprites.size()==1,"A hit shows one number")
	if sprites.size()!=1:
		numbers.free()
		target.free()
		return
	var sprite := sprites[0]
	check(sprite.position.is_equal_approx(Vector3(2.0,3.0+TOP,-4.0)),"The number starts at the head above the target")
	check(sprite.billboard==BaseMaterial3D.BILLBOARD_ENABLED,"The number turns toward the camera")
	check(sprite.texture_filter==BaseMaterial3D.TEXTURE_FILTER_NEAREST,"The digits are pixel sharp")
	check(sprite.no_depth_test,"The terrain never hides a number")
	check(sprite.render_priority==Material.RENDER_PRIORITY_MAX,"The number draws over the world sprites")
	check(not sprite.shaded and sprite.top_level,"The number is unlit and placed in world space")
	check(is_equal_approx(sprite.pixel_size,NumbersScript.TEXEL_METRES),"Without a screen the digits have their plain texel size")
	check(is_equal_approx(NumbersScript.texel_metres(50.0)*50.0,roundf(NumbersScript.TEXEL_METRES*50.0)) and is_equal_approx(NumbersScript.texel_metres(37.3)*37.3,roundf(NumbersScript.TEXEL_METRES*37.3)),"On a screen a texel is a whole number of pixels")
	check(is_equal_approx(NumbersScript.texel_metres(4.0)*4.0,1.0) and NumbersScript.texel_metres(0.0)==NumbersScript.TEXEL_METRES,"A texel is at least one pixel; no screen keeps the plain size")
	check(sprite.texture==NumbersScript.texture_of("-7",NumbersScript.NEUTRAL_FILL),"The number shows -7 in neutral colours")
	var step := float(NumbersScript.RISE_TEXELS)*NumbersScript.TEXEL_METRES
	var base := 3.0+TOP
	numbers._process(NumbersScript.STEP_SECONDS*0.5)
	check(is_equal_approx(sprite.position.y,base),"Within the first step the number has not moved")
	numbers._process(NumbersScript.STEP_SECONDS)
	check(is_equal_approx(sprite.position.y,base+step),"After one step the number is a step higher")
	numbers._process(NumbersScript.STEP_SECONDS*0.45)
	check(is_equal_approx(sprite.position.y,base+step),"Between steps the number does not creep")
	numbers._process(NumbersScript.STEP_SECONDS*0.6)
	check(is_equal_approx(sprite.position.y,base+2.0*step),"After two steps the number is two steps higher")
	check(sprite.position.x==2.0 and sprite.position.z==-4.0,"The number rises straight up")
	numbers._process(NumbersScript.LIFETIME_SECONDS-0.3-0.04)
	check(sprite.visible,"The number stays until its time is up (no fade)")
	numbers._process(0.1)
	check(not sprite.visible,"The number vanishes after its lifetime")
	numbers.hurt(target,HEAD,7.0)
	check(shown(numbers).size()==1 and shown(numbers)[0]==sprite,"The free sprite is reused")
	numbers.free()
	target.free()

func _test_steady() -> void:
	var numbers := fresh()
	var target := target_at(Vector3(1.0,0.0,1.0))
	for i in range(3):
		numbers.hurt(target,HEAD,0.4,"flame",false,true)
	check(shown(numbers).is_empty(),"Steady damage shows nothing at once")
	numbers._process(NumbersScript.STEADY_WINDOW_SECONDS*0.6)
	check(shown(numbers).is_empty(),"Steady damage waits for its window")
	target.position = Vector3(5.0,0.0,6.0)
	numbers._process(NumbersScript.STEADY_WINDOW_SECONDS*0.5)
	var sprites := shown(numbers)
	check(sprites.size()==1,"A steady bundle shows as one number (%d)" % sprites.size())
	if sprites.size()==1:
		check(sprites[0].texture==NumbersScript.texture_of("-2",Entity.ELEMENT_TINTS["flame"]),"The bundle sums 3 x 0.4 and rounds up to -2")
		check(sprites[0].position.is_equal_approx(Vector3(5.0,TOP,6.0)),"The bundle shows at the target's current head")
	numbers._process(NumbersScript.STEADY_WINDOW_SECONDS*1.1)
	check(shown(numbers).size()==1,"The bundle shows once, not again")
	numbers.hurt(target,HEAD,1.0,"flame",false,true)
	numbers.hurt(target,HEAD,1.0,"frost",false,true)
	numbers.hurt(target,HEAD,1.0,"flame",false,true)
	numbers._process(NumbersScript.STEADY_WINDOW_SECONDS+0.01)
	var pairs := shown(numbers)
	check(pairs.size()==2,"Elements sum apart: the old number is gone, two new ones show (%d)" % pairs.size())
	if pairs.size()==2:
		check(pairs[0].texture==NumbersScript.texture_of("-2",Entity.ELEMENT_TINTS["flame"]),"Flame sums to -2")
		check(pairs[1].texture==NumbersScript.texture_of("-1",Entity.ELEMENT_TINTS["frost"]),"Frost stays -1")
	var other := target_at(Vector3(9.0,0.0,0.0))
	numbers.hurt(target,HEAD,1.0,"",false,true)
	numbers.hurt(other,HEAD,1.0,"",false,true)
	numbers._process(NumbersScript.STEADY_WINDOW_SECONDS+0.01)
	check(shown(numbers).size()==4,"Targets sum apart: two more numbers (%d)" % shown(numbers).size())
	# Single hits are never bundled.
	var plain := fresh()
	plain.hurt(target,HEAD,1.0)
	plain.hurt(target,HEAD,1.0)
	check(shown(plain).size()==2,"Single hits show one number each")
	plain.free()
	numbers.free()
	other.free()
	target.free()

func _test_heal() -> void:
	var numbers := fresh()
	var target := target_at(Vector3(0.0,2.0,0.0))
	numbers.heal(target,HEAD,1.0)
	numbers.heal(target,HEAD,1.0)
	numbers.heal(target,HEAD,1.0)
	check(shown(numbers).is_empty(),"Healing shows nothing at once")
	numbers._process(NumbersScript.HEAL_WINDOW_SECONDS*0.9)
	check(shown(numbers).is_empty(),"Healing waits for its window")
	numbers._process(NumbersScript.HEAL_WINDOW_SECONDS*0.2)
	var sprites := shown(numbers)
	check(sprites.size()==1,"Healing shows as one number (%d)" % sprites.size())
	if sprites.size()==1:
		check(sprites[0].texture==NumbersScript.texture_of("+3",NumbersScript.HEAL_FILL),"Healing sums to +3")
		check(sprites[0].position.is_equal_approx(Vector3(0.0,2.0+TOP,0.0)),"Healing shows at the head")
	var other := target_at(Vector3(7.0,0.0,0.0))
	numbers.heal(target,HEAD,0.2)
	numbers.heal(target,HEAD,0.2)
	numbers.heal(other,HEAD,4.0)
	numbers._process(NumbersScript.HEAL_WINDOW_SECONDS+0.01)
	var after := shown(numbers)
	check(after.size()==2,"Each target shows its own heal (%d)" % after.size())
	var small := false
	var big := false
	for sprite: Sprite3D in after:
		if sprite.texture==NumbersScript.texture_of("+1",NumbersScript.HEAL_FILL): small = true
		if sprite.texture==NumbersScript.texture_of("+4",NumbersScript.HEAL_FILL): big = true
	check(small and big,"Two small heals sum to +1 and a big one shows +4")
	numbers.free()
	other.free()
	target.free()

func _test_freed_target() -> void:
	var numbers := fresh()
	var target := target_at(Vector3.ZERO)
	numbers.hurt(target,HEAD,1.0,"",false,true)
	numbers.heal(target,HEAD,1.0)
	target.free()
	numbers._process(NumbersScript.HEAL_WINDOW_SECONDS+0.01)
	check(shown(numbers).is_empty(),"A target that was freed meanwhile shows nothing")
	check(numbers._steady.is_empty() and numbers._heals.is_empty(),"Its bundles are gone")
	numbers.free()

func _test_switch() -> void:
	var numbers := fresh()
	var target := target_at(Vector3.ZERO)
	check(numbers.enabled,"The numbers are on by default")
	numbers.hurt(target,HEAD,1.0)
	numbers.hurt(target,HEAD,1.0,"",false,true)
	numbers.heal(target,HEAD,1.0)
	numbers.enabled = false
	check(shown(numbers).is_empty(),"Switching off hides the numbers on screen")
	numbers.hurt(target,HEAD,1.0)
	numbers.hurt(target,HEAD,1.0,"",false,true)
	numbers.heal(target,HEAD,1.0)
	numbers._process(NumbersScript.HEAL_WINDOW_SECONDS+0.01)
	check(shown(numbers).is_empty(),"Off, nothing is shown")
	numbers.enabled = true
	numbers._process(NumbersScript.HEAL_WINDOW_SECONDS+0.01)
	check(shown(numbers).is_empty(),"Pending bundles were dropped, not kept for later")
	numbers.hurt(target,HEAD,1.0)
	check(shown(numbers).size()==1,"Back on, numbers show again")
	numbers.free()
	target.free()

func _test_pool() -> void:
	var numbers := fresh()
	var target := target_at(Vector3.ZERO)
	var total: int = NumbersScript.POOL_SIZE+EXTRA_NUMBERS
	for i in range(total):
		# Each number is a little younger than the one before; the head tells them apart.
		numbers.hurt(target,HEAD+float(i),1.0)
		numbers._process(0.001)
	check(numbers.get_child_count()==NumbersScript.POOL_SIZE,"The pool never grows past its size (%d sprites)" % numbers.get_child_count())
	var sprites := shown(numbers)
	check(sprites.size()==NumbersScript.POOL_SIZE,"A full pool shows %d numbers (%d)" % [NumbersScript.POOL_SIZE,sprites.size()])
	var heads := {}
	for sprite: Sprite3D in sprites: heads[roundi(sprite.position.y-TOP)] = true
	var oldest_gone := true
	for i in range(EXTRA_NUMBERS):
		if heads.has(i): oldest_gone = false
	check(oldest_gone,"The oldest numbers made room")
	check(heads.has(total-1) and heads.has(EXTRA_NUMBERS),"The newest and the oldest survivor are shown")
	numbers.free()
	target.free()

func _test_lookup() -> void:
	check(NumbersScript.of(null)==null,"No node, no presenter")
	var loose := Node.new()
	check(NumbersScript.of(loose)==null,"A node outside the tree finds no presenter")
	loose.free()
	var numbers: Node3D = NumbersScript.new()
	numbers.set_process(false)
	root.add_child(numbers)
	var lone := Node.new()
	root.add_child(lone)
	check(NumbersScript.of(lone)==numbers,"A node in the tree finds the presenter")
	check(numbers.is_in_group(NumbersScript.GROUP),"The presenter joins its group")
	numbers.free()
	lone.free()

func _test_setting() -> void:
	var entry := SettingsSchema.definition(SETTING)
	check(not entry.is_empty() and entry.type=="bool" and entry.default==true and entry.category=="general","The setting is a general bool, on by default")
	check(entry.get("label","")=="SET_DAMAGE_NUMBERS","The setting has its label key")
	check(SettingsSchema.defaults()[SETTING]==true,"The default value is on")
	check(SettingsSchema.validate(SETTING,false)==false and SettingsSchema.validate(SETTING,"no")==null,"Only a bool is valid")
	DuskrootLocale.install()
	var texts: Dictionary = DuskrootLocale.table.get("SET_DAMAGE_NUMBERS",{})
	check(texts.get("en","")=="Damage numbers" and texts.get("de","")=="Schadenszahlen","The label is localized in English and German")
	check(not SETTING in LocaleSettingsAdapter.new().ids(),"The language adapter leaves the setting alone")
	var adapter: RefCounted = AdapterScript.new()
	check(SETTING in adapter.ids(),"The damage number adapter owns the setting")
	var numbers := fresh()
	check(adapter.apply({SETTING:false})==OK,"The adapter takes a stored value before the presenter exists")
	adapter.bind(numbers)
	check(not numbers.enabled,"Binding hands the stored value over")
	check(adapter.apply({SETTING:true})==OK and numbers.enabled,"A change switches the presenter on")
	check(adapter.apply({SETTING:false})==OK and not numbers.enabled,"A change switches the presenter off")
	check(adapter.apply({SETTING:"yes"})==ERR_INVALID_DATA and not numbers.enabled,"An invalid value is refused and changes nothing")
	numbers.free()
	check(adapter.apply({SETTING:true})==OK,"A freed presenter does not break the adapter")
