extends SceneTree
## The Rissgeflecht's words find their glyphs rastered (6f reading 2026-10-16:
## the first detail page rastered 356 glyphs of the screen font in a 22 ms
## frame; user: raster them at the app's start), headless:
##   * RiftweaveTexts.warm fills the screen font's cache for both weights;
##   * after it, the first screen, the strip and the panel of every kind of
##     node on both sides add no glyph and no size to the cache: every size
##     drawn is one of RiftweaveTexts.SIZES and every character is warmed;
##   * a second warm does nothing.

## The panels drawn: [node, back side]; an empty id takes the first sealed
## node, RUNE is a dormant node (the rune panel).
const RUNE := "body.tough"
const PANELS := [["shape.bridge",false],["shape.bridge",true],["shape.lasso",false],["shape.lasso",true],
	["",false],[RUNE,false],["seam.shape|dissolve",false],["seam.shape|dissolve",true]]
const SETTLE_FRAMES := 3
## Fewer glyphs per size than the letters, digits and marks would mean the texts were not read.
const MIN_GLYPHS := 80

var checks := 0
var failures := 0
var _rids: Array[RID] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

## Glyphs in the screen fonts' caches, per size: "rid|size" -> count.
func cache() -> Dictionary:
	var server := TextServerManager.get_primary_interface()
	var counts := {}
	for rid: RID in _rids:
		for size: Vector2i in server.font_get_size_cache_list(rid):
			counts["%s|%s" % [rid,size]] = server.font_get_glyph_list(rid,size).size()
	return counts

func grown(before: Dictionary, after: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for key: String in after:
		if int(after[key])>int(before.get(key,0)): out.append("%s +%d" % [key,int(after[key])-int(before.get(key,0))])
	return out

func settle() -> void:
	for frame in range(SETTLE_FRAMES): await process_frame

func run() -> void:
	for font: Font in [DuskrootTypography.SCREEN_REGULAR,DuskrootTypography.SCREEN_BOLD]:
		for rid: RID in font.get_rids(): _rids.append(rid)
	var art := RiftweaveArt.load_default()
	var tree := RiftweaveTree.load_default()
	var progress := RiftweaveProgress.from_data(tree,tree.sample_progress,"nature")
	RiftweaveTexts.warm(tree)
	var warmed := cache()
	var even := true
	for rid: RID in _rids:   # each weight: the same glyphs in every size, with and without the outline
		var counts := {}
		for key: String in warmed:
			if key.begins_with(str(rid)+"|"): counts[warmed[key]] = true
		even = even and counts.size()==1 and int(counts.keys()[0])>=MIN_GLYPHS
	check(warmed.size()==_rids.size()*RiftweaveTexts.SIZES.size()*2 and even,
		"warm fills every size with and without the outline for both weights, each with the same glyphs (%d caches)" % warmed.size())
	RiftweaveTexts.warm(tree)
	check(cache()==warmed,"warm runs once per app")
	var holder := Control.new()
	holder.size = Vector2(1440,900)
	root.add_child(holder)
	var page := RiftweavePage.new()
	holder.add_child(page)
	page.configure(art,tree)
	page.show_state(progress)
	page.set_focus("shape.lasso")
	await settle()
	var first := grown(warmed,cache())
	check(first.is_empty(),"the first screen's words are all warmed %s" % [first])
	warmed = cache()
	page.visible = false
	var detail := RiftweaveDetail.new()
	holder.add_child(detail)
	detail.configure(art,tree,page.nodes)
	check(progress.node_state(RUNE)==RiftweaveProgress.State.DORMANT,"the rune panel's node is dormant in the sample state")
	var missed: Array[String] = []
	for panel: Array in PANELS:
		var id: String = panel[0]
		if id.is_empty():
			for other: String in tree.nodes:
				if id.is_empty() and progress.node_state(other)==RiftweaveProgress.State.SEALED and tree.node(other).kind=="node": id = other
			check(not id.is_empty(),"the sample state has a sealed node for the sealed panel")
		detail.show_state(progress,id)
		detail.panel.back = panel[1]
		detail.panel.redraw()
		await settle()
		for grew: String in grown(warmed,cache()): missed.append("%s %s: %s" % [id,"back" if panel[1] else "front",grew])
		warmed = cache()
	check(missed.is_empty(),"the strip and every panel's words are all warmed %s" % [missed])
	holder.free()
	print("RIFTWEAVE GLYPH TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
