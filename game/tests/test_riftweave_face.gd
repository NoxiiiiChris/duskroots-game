extends SceneTree
## The detail panel's stone face (user decisions 2026-10-14, round 13), headless:
##   * the slab is cut out over the face; plaques and cards take the slate,
##     as light against the slab's as their own face was; tablets keep their
##     face; making them leaves the source pictures as they were;
##   * three fields let into the stone inside the panel, apart; every strand's
##     relief made once, inside the right field, each its own, its stone
##     darkened like the field and pressed by the mockups' factors;
##   * the veins: every texel of the panel's mask names a segment of its
##     table, every segment always grown with its own pulse gap, drawn by the
##     root layer's one shader at the panel's size; the beat reaches it;
##   * a dozen spores inside the face; the element's tones reach the veins and the light;
##     a resting vein is muted toward round 13's olive (user 2026-10-16).

## Round 13's resting vein (the approved mockup) and how far in luminance the game's may lie from it.
const ROUND_13_VEIN := Color8(51,76,41)
const ROUND_13_SPAN := 0.03

var checks := 0
var failures := 0

func _initialize() -> void:
	var art := RiftweaveArt.load_default()
	var tree := RiftweaveTree.load_default()
	_frames(art)
	_face(art,tree)
	print("RIFTWEAVE FACE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func _frames(art: RiftweaveArt) -> void:
	var slab_size := Vector2i(RiftweavePanel.SIZE/RiftweaveArt.TEXEL)
	var slab := art.nine("slab",slab_size,RiftweaveArt.FACE_CLEAR).get_image()
	check(slab.get_pixelv(slab_size/2).a==0.0 and slab.get_pixel(0,0).a>0.0,"the slab is cut out over the face, its frame kept")
	var size := Vector2i(120,40)
	var rough := art.nine("plaque",size,RiftweaveArt.FACE_SLATE).get_image()
	var lift := art.face_brightness("plaque")/art.face_brightness(RiftweaveArt.SLATE_GROUND)
	var stone := art.slate_image()
	var middle := size/2
	var expected := stone.get_pixelv(middle)
	var got := rough.get_pixelv(middle)
	var near := func(a: float, b: float) -> bool: return absf(a-b)<=1.0/255.0   # stored in 8 bits
	check(not is_equal_approx(lift,1.0) and near.call(got.r,minf(expected.r*lift,1.0)) and near.call(got.b,minf(expected.b*lift,1.0)),
		"a plaque's face is the slate, %.2f times as light as the slab's (its own face's share)" % lift)
	var tablet := art.nine("tablet",size).get_image()
	var tones := art._face_tones("tablet")
	check(tones.has(tablet.get_pixelv(middle)) and tablet.get_pixelv(middle)!=stone.get_pixelv(middle),"a tablet keeps its own face")
	var card := art.nine("card",size,RiftweaveArt.FACE_SLATE).get_image()
	var card_lift := art.face_brightness("card")/art.face_brightness(RiftweaveArt.SLATE_GROUND)
	check(near.call(card.get_pixelv(middle).g,minf(expected.g*card_lift,1.0)),"a card's face is the slate too (%.2f)" % card_lift)
	check(art.nine("plaque",size,RiftweaveArt.FACE_SLATE)==art.nine("plaque",size,RiftweaveArt.FACE_SLATE),"a frame is made once per size and face")
	# Regression (2026-10-15): an editor build's get_image() hands out the texture's cached image itself.
	var drawn := Image.load_from_file(ProjectSettings.globalize_path(RiftweaveArt.FOLDER+"slate.png"))
	drawn.convert(Image.FORMAT_RGBA8)
	var colour := RiftFx.STYLES.nature.core
	art.turned("root_vein",colour)
	check((art.textures.slate as Texture2D).get_image().get_pixel(3,3).is_equal_approx(drawn.get_pixel(3,3)) \
		and art.tinted("root_vein",colour).get_image().get_size()==Vector2i(art.region("root_vein").size),"lifting the slate or turning a piece leaves their source pictures as they were")

func _face(art: RiftweaveArt, tree: RiftweaveTree) -> void:
	var face := RiftweaveFace.new()
	root.add_child(face)
	face.configure(art,tree)
	var panel := Rect2(Vector2.ZERO,RiftweavePanel.SIZE)
	var fields := face._fields
	check(fields.size()==3 and fields.all(func(field: Rect2) -> bool: return panel.encloses(field)) \
		and not fields[0].intersects(fields[1]) and not fields[1].intersects(fields[2]),"three fields let into the stone, inside the panel and apart")
	var reliefs_inside := true
	var distinct := {}
	for index in tree.branches.size():
		var relief: Texture2D = face._reliefs[index]
		reliefs_inside = reliefs_inside and relief!=null and fields[2].encloses(Rect2(face._relief_places[index],relief.get_size()*RiftweaveArt.TEXEL))
		if relief!=null: distinct[relief.get_image().get_data()] = true
	check(reliefs_inside and distinct.size()==tree.branches.size(),"every strand's relief is made once, inside the right field, each its own")
	var glyph: Array = tree.branches[0].glyph
	var cell := Vector2i(-1,-1)
	for gy in glyph.size():
		for gx in String(glyph[gy]).length():
			var lone := String(glyph[gy])[gx]==RiftweaveFace.GLYPH_MARK and (gy==0 or String(glyph[gy-1])[gx]!=RiftweaveFace.GLYPH_MARK) \
				and (gx==0 or String(glyph[gy])[gx-1]!=RiftweaveFace.GLYPH_MARK)
			if lone and cell.x<0: cell = Vector2i(gx,gy)
	var relief := face._reliefs[0].get_image()
	var corner := Vector2i(face._relief_places[0]/RiftweaveArt.TEXEL)
	var stone := art.slate_image()
	var under := func(at: Vector2i) -> Color: return stone.get_pixel((corner.x+at.x)%stone.get_width(),(corner.y+at.y)%stone.get_height())
	var inner := cell*RiftweaveFace.RELIEF_SCALE+Vector2i.ONE*(RiftweaveFace.RELIEF_SCALE/2)
	var edge := cell*RiftweaveFace.RELIEF_SCALE
	var pressed := RiftweaveFace.FIELD_DARK*RiftweaveFace.RELIEF_FACE
	var lit := pressed*RiftweaveFace.RELIEF_LIGHT*RiftweaveFace.RELIEF_LIGHT
	var near := func(a: float, b: float) -> bool: return absf(a-b)<=1.0/255.0
	check(cell.x>=0 and near.call(relief.get_pixelv(inner).g,minf(under.call(inner).g*pressed,1.0)) and near.call(relief.get_pixelv(edge).g,minf(under.call(edge).g*lit,1.0)),
		"the relief: its face lightened on the darkened stone, its top left edge lit twice")
	var material := face._veins.material as ShaderMaterial
	var fills: PackedFloat32Array = material.get_shader_parameter("fill")
	var gaps: PackedFloat32Array = material.get_shader_parameter("gaps")
	var segments: Array = art.panel_veins.segments
	var longest := 0.0
	var grown := true
	var own_gaps := true
	var ids := {}
	for segment: Dictionary in segments:
		ids[int(segment.id)] = true
		grown = grown and is_equal_approx(fills[int(segment.id)],1.0)
		own_gaps = own_gaps and is_equal_approx(gaps[int(segment.id)],float(segment.texels)+RiftweaveFace.PULSE_TAIL)
		longest = maxf(longest,float(segment.texels))
	check(not segments.is_empty() and grown,"every vein of the panel's mask is grown")
	check(own_gaps and is_equal_approx(float(material.get_shader_parameter("pulse_gap")),longest+RiftweaveFace.PULSE_TAIL) and material.shader==RiftweaveRoots.SHADER,
		"the root layer's one shader, every vein its own pulse gap")
	var mask: Image = (art.textures.panel_veins_mask as Texture2D).get_image()
	var named := true
	for y in mask.get_height():
		for x in mask.get_width():
			var texel: Color = mask.get_pixel(x,y)
			if texel.a>0.5 and not ids.has(texel.r8): named = false
	check(named,"every texel of the panel's mask names a segment of its table")
	check(face._veins.texture==art.textures.panel_veins_mask and is_equal_approx(face._veins.size.x,art.textures.panel_veins_mask.get_width()*RiftweaveArt.TEXEL),"the mask spans the panel at two canvas units per texel")
	face.step(5)
	check(int(material.get_shader_parameter("beat"))==5,"the beat reaches the veins")
	var face_texels := Rect2i(Vector2i.ONE*RiftweaveFace.FRAME_INSET,Vector2i(RiftweavePanel.SIZE/RiftweaveArt.TEXEL)-Vector2i.ONE*RiftweaveFace.FRAME_INSET*2)
	check(face._spore_places.size()==RiftweaveFace.SPORES and face._spore_places.all(func(place: Vector3i) -> bool: return face_texels.has_point(Vector2i(place.x,place.y))),"a dozen spores inside the face")
	face.show_strand("flame",0)
	var flame: Dictionary = RiftFx.STYLES.flame
	var vein := RiftweaveFace.resting_vein(flame.edge)
	check(material.get_shader_parameter("vein_colour")==vein and material.get_shader_parameter("pulse_colour")==RiftweaveArt.accent("flame") \
		and material.get_shader_parameter("glow_colour")==Color(vein*RiftweaveFace.WOOD_LIGHT,1.0) and face._light_colour==(flame.edge as Color).lerp(flame.mid,RiftweaveFace.LIGHT_MIX),
		"the element's tones reach the veins and the light")
	# User 2026-10-16: the resting veins as muted as round 13's olive (#334c29), not the edge's full green.
	var nature: Color = RiftFx.STYLES.nature.edge
	var muted := RiftweaveFace.resting_vein(nature)
	check(is_equal_approx(muted.s,nature.s*RiftweaveFace.VEIN_SATURATION) and is_equal_approx(muted.v,nature.v*RiftweaveFace.VEIN_VALUE) \
		and absf(muted.get_luminance()-ROUND_13_VEIN.get_luminance())<ROUND_13_SPAN,
		"a resting vein is muted: nature's as light as round 13's (%s)" % muted.to_html(false))
	face.free()
