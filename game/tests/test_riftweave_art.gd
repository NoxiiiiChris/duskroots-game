extends SceneTree
## The Rissgeflecht's art in the game (art v1, plan progression.md §6.2):
##   * the six textures and their tables load, every atlas sprite the layers
##     draw is there;
##   * the root fill rule of the export: a root between two set sockets is
##     full, one toward an unset node empty, the growing node's root partly;
##   * the seals glimmer one after the other and light only while glimmering;
##   * the page hands the element's colours and the fills to the one shader,
##     and its layers only change on a beat.

const SPRITES := ["light_node","light_core","sealed","sealed_glimmer_1","sealed_glimmer_2","glint_1","glint_2",
	"spore_1","spore_2","beetle_1","beetle_2","worm_1","worm_2","stone_0"]

var checks := 0
var failures := 0

func _initialize() -> void:
	var art := RiftweaveArt.load_default()
	var tree := RiftweaveTree.load_default()
	var progress := RiftweaveProgress.from_data(tree,tree.sample_progress,"nature")
	_loading(art)
	_fills(art,tree,progress)
	_seals()
	_page(art,progress)
	print("RIFTWEAVE ART TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func _loading(art: RiftweaveArt) -> void:
	check(art.valid,"art v1 loads")
	check(art.textures.roots.get_size()==Vector2(720,480) and art.textures.bed.get_size()==Vector2(720,480),"root layer and bed are 720 x 480 texels")
	var missing := SPRITES.filter(func(id: String) -> bool: return art.region(id).size==Vector2.ZERO)
	check(missing.is_empty(),"every sprite the layers draw is in the atlas (missing %s)" % [missing])
	check(art.socket(RiftweaveTree.CORE).x>0.0 and art.socket("ancient.7").y>art.socket("shape.bridge").y,"the sockets: the core above, the seals in the deep")
	check(art.life.get("crystals",[]).size()>0,"the deep has crystals to twinkle")
	var tint := art.tinted("gem_full",Color.RED).get_image()
	var reds := 0
	for y in tint.get_height():
		for x in tint.get_width():
			if tint.get_pixel(x,y).is_equal_approx(Color.RED): reds += 1
	check(reds>0 and art.tinted("gem_full",Color.RED)==art.tinted("gem_full",Color.RED),"a lit gem takes the colour on its pale texels, made once")
	var rune := art.rune_disc().get_image()
	check(rune.get_size()==Vector2i(RiftweaveArt.DISC,RiftweaveArt.DISC) and rune.get_pixel(0,0).a==0.0 and rune.get_pixel(24,24).a==1.0,
		"the rune disc is a whole-pixel disc of the disc's size")
	var bed := Rect2(Vector2.ZERO,art.textures.bed.get_size())
	var stones_inside: bool = art.life.stones.all(func(stone: Dictionary) -> bool:
		return bed.encloses(Rect2(Vector2(stone.at[0],stone.at[1]),art.region(String(stone.sprite)).size)))
	var crystals_inside: bool = art.life.crystals.all(func(at: Array) -> bool: return bed.has_point(Vector2(at[0],at[1])))
	var area: Dictionary = art.life.spores
	var paths_inside := bed.has_point(Vector2(area.left,area.top)) and bed.has_point(Vector2(area.right-1,area.bottom-1)) \
		and bed.has_point(Vector2(art.life.beetle[0]+RiftweaveArt.LOOP/RiftweaveBed.BEETLE_FRAME_BEATS,art.life.beetle[1])) \
		and bed.has_point(Vector2(art.life.worm[0]-RiftweaveArt.LOOP/RiftweaveBed.WORM_CRAWL,art.life.worm[1]))
	check(stones_inside and crystals_inside and paths_inside,"every stone, crystal, spore area and the beetle's and worm's paths lie in the bed")
	check(RiftweaveArt.TEXEL==float(art.roots.screen_pixels_per_texel),"the texel's size agrees with roots.json")

## The roots of the tree toward `node`, as the art lists them.
func _roots_to(art: RiftweaveArt, node: String) -> Array:
	return art.roots.roots.filter(func(root: Dictionary) -> bool: return String(root.to).get_slice(":",0)==node)

func _fills(art: RiftweaveArt, tree: RiftweaveTree, progress: RiftweaveProgress) -> void:
	var fills := art.fills(progress)
	var full := _roots_to(art,"shape.bridge").filter(func(root: Dictionary) -> bool: return progress.rank(String(root.from))>0)
	check(not full.is_empty() and full.all(func(root: Dictionary) -> bool: return root.segments.all(func(segment: Variant) -> bool: return is_equal_approx(fills.get(int(segment),0.0),1.0))),
		"a root between two set sockets is full")
	var own: Array = _roots_to(art,"shape.span")[0].segments
	check(is_equal_approx(fills.get(int(own[own.size()-1]),0.0),0.0),"a root toward an unset node stays dark at its end")
	var growing := art.fills(progress,{"shape.span":0.5})
	var parts := own.map(func(segment: Variant) -> float: return growing.get(int(segment),0.0))
	check(parts[0]>0.0 and parts[parts.size()-1]<1.0,"the growing node's root fills partly (%s)" % [parts])
	var dormant := art.fills(progress,{"body.tough":1.0})
	check(_roots_to(art,"body.tough").all(func(root: Dictionary) -> bool: return is_equal_approx(dormant.get(int(root.segments[root.segments.size()-1]),0.0),0.0)),
		"a root from an unset parent never fills")

func _seals() -> void:
	var lit := []
	for beat in range(RiftweaveSeals.LOOP):
		lit.append(range(RiftweaveSeals.SEALS).filter(func(i: int) -> bool: return RiftweaveSeals.frame(i,beat)!=RiftweaveSeals.SEALED).size())
	check(lit.max()<=2 and lit.max()>=1,"the seals glimmer one after the other (at most %d at once)" % lit.max())
	check(RiftweaveSeals.frame(0,0)!=RiftweaveSeals.SEALED and RiftweaveSeals.frame(0,10)==RiftweaveSeals.SEALED,"a seal glimmers a moment and rests")

func _page(art: RiftweaveArt, progress: RiftweaveProgress) -> void:
	var page := RiftweavePage.new()
	page.configure(art,progress.tree)
	page.show_state(progress)
	var shader := page.roots.material as ShaderMaterial
	var fill: PackedFloat32Array = shader.get_shader_parameter("fill")
	check(fill.size()==RiftweaveRoots.SEGMENTS and fill.count(1.0)>0,"the page hands the fills to the shader")
	check(shader.get_shader_parameter("vein_colour")==RiftFx.STYLES.nature.core,"the veins take the element's pale core")
	check(page.size.y==RiftweavePage.GROUND+960.0 and page.bed.position.y==RiftweavePage.GROUND,"the root layer begins %d units below the page's top" % RiftweavePage.GROUND)
	# Regression 2026-10-15: a layer of no size was culled once its corner left the screen (the seals at the deep).
	check([page.bed,page.roots,page.light,page.nodes,page.seals,page.texts].all(func(layer: Control) -> bool: return layer.size==page.roots.size and layer.size.y>0.0),
		"every layer spans the root layer (its rect is its visibility rect)")
	page.step(7)
	check(shader.get_shader_parameter("beat")==7 and page.bed.beat==7 and page.seals.beat==7 and page.light.beat==7,"a beat reaches every layer")
	page.free()
