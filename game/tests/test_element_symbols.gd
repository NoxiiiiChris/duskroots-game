extends SceneTree
## Element symbols (user review 2026-10-09), headless: every base and special
## element has its symbol in both styles and both sizes, inside its atlas and
## of the indexed size; the styles differ and share one layout; textures are
## cached; an unknown element, style or size gives null; the index validation;
## the HUD's split of a symbol into body and sparks.

const GOOD_INDEX := "{\"symbols\":{\"flame\":{\"large\":[0,0,21,21],\"small\":[0,21,9,9]}}}"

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
	var sides := {ElementSymbols.SIZE_LARGE:21,ElementSymbols.SIZE_SMALL:9}
	check(ElementSymbols.side(ElementSymbols.SIZE_LARGE)==21 and ElementSymbols.side(ElementSymbols.SIZE_SMALL)==9,"the symbols are 21 and 9 texels")
	for element: String in Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS:
		var complete := ElementSymbols.has(element)
		for size: String in ElementSymbols.SIZES:
			var regions := []
			for style: String in ElementSymbols.STYLES:
				var symbol := ElementSymbols.texture(element,style,size) as AtlasTexture
				if symbol==null:
					complete = false
					continue
				var sheet := Rect2(Vector2.ZERO,symbol.atlas.get_size())
				complete = complete and sheet.encloses(symbol.region) and symbol.region.size==Vector2.ONE*sides[size] and _painted(symbol)
				regions.append(symbol.region)
			complete = complete and regions.size()==2 and regions[0]==regions[1]
		check(complete,"%s has its symbol in both styles and sizes" % element)
	var ink := ElementSymbols.texture("flame",ElementSymbols.STYLE_INK)
	var coloured := ElementSymbols.texture("flame",ElementSymbols.STYLE_ELEMENT)
	check(ink!=null and coloured!=null and ink.get_image().get_data()!=coloured.get_image().get_data(),"the ink drawing differs from the coloured symbol")
	check(ElementSymbols.texture("flame")==coloured,"textures are cached")
	check(ElementSymbols.texture("storm")==null and ElementSymbols.texture("flame","stone")==null and ElementSymbols.texture("flame",ElementSymbols.STYLE_INK,"huge")==null,"an unknown element, style or size has no symbol")
	check(ElementSymbols.parse_index(GOOD_INDEX).has("flame"),"a good index is read")
	for bad: String in ["","[]","{\"symbols\":{\"flame\":{\"large\":[0,0,21,21]}}}","{\"symbols\":{\"flame\":{\"large\":[0,0,21,21],\"small\":[0,-1,9,9]}}}","{\"symbols\":{\"flame\":{\"large\":[0,0,21.5,21],\"small\":[0,21,9,9]}}}"]:
		check(ElementSymbols.parse_index(bad).is_empty(),"a malformed index is refused: "+bad.left(40))
	# The HUD glow follows the symbol's body: its loose sparks are a layer of their own.
	var layers := RiftUiArt._symbol_layers("nature")
	var whole := ElementSymbols.texture("nature").get_image()
	var body: Image = (layers.body as Texture2D).get_image()
	var motes: Image = (layers.motes as Texture2D).get_image()
	var split := not motes.is_invisible() and body.get_size()==whole.get_size()
	for y in range(whole.get_height()):
		for x in range(whole.get_width()):
			var parts := int(body.get_pixel(x,y).a>=0.5)+int(motes.get_pixel(x,y).a>=0.5)
			if parts!=int(whole.get_pixel(x,y).a>=0.5): split = false
	check(split,"the HUD splits a symbol into its body and its sparks without losing a texel")
	check(RiftUiArt._symbol_layers("storm").is_empty(),"an unknown element has no HUD symbol")
	print("ELEMENT SYMBOL TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _painted(symbol: Texture2D) -> bool:
	var image := symbol.get_image()
	return image!=null and not image.is_invisible()
