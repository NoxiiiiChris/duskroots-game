class_name RiftweaveFace
extends Control
## The detail panel's face under its frame and content (plan progression.md
## §6.2, user 2026-10-14; the approved round 13 tools/ui_concepts/riftweave/
## panel_face_r13.py): the drawn slate; the three columns as fields let into
## the stone, the shown strand's glyph pressed into the right one; a stepped
## light disc in the element's colour behind the medallion, added through the
## light shader; rift veins down the column gutters, the panel's mask drawn by
## the root layer's one shader with its pulse at the beat; a dozen spores
## drifting up. Stone, fields, relief and light change only with the element
## or the strand; the veins take the beat as a shader value, the spores are
## redrawn on it. Local origin: the panel's top left.

## The fields: the margin above and below, the medallion field's pad left of
## its column and its width, the other fields' pad round their column. Inside,
## the stone keeps FIELD_DARK of its light; a texel of ink edges it above and
## left, a texel of FIELD_SHADE below and right.
const FIELD_MARGIN := 20.0
const MEDAL_FIELD_PAD := 20.0
const MEDAL_FIELD_W := 330.0
const FIELD_PAD := 14.0
const FIELD_DARK := 0.72
const FIELD_SHADE := Color8(46,58,84)
## The strand's glyph pressed in: texels per glyph pixel, how much its face is
## lightened, its edge lit above and left and darkened below and right, and
## texels between it and the panel's lower edge.
const RELIEF_SCALE := 8
const RELIEF_FACE := 1.18
const RELIEF_LIGHT := 1.7
const RELIEF_DARK := 0.55
const RELIEF_BOTTOM := 15
const GLYPH_MARK := "X"
## The veins' pulse: its length and texels per beat, and the stretch after
## each vein's end before it comes round again (the mockups').
const PULSE_LENGTH := 6.0
const PULSE_SPEED := 9.0
const PULSE_TAIL := 24.0
## The mockups' darker tones of the element (its icon's ramp), from RiftFx's:
## a resting vein its edge tone muted, with VEIN_SATURATION of its saturation
## and VEIN_VALUE of its value (for nature as light as round 13's olive, user 2026-10-16),
## the wood beside it WOOD_LIGHT of the vein, the light behind the medallion
## between edge and middle tone, the pulse the accent.
const VEIN_SATURATION := 0.5
const VEIN_VALUE := 0.72
const WOOD_LIGHT := 0.3
const LIGHT_MIX := 0.5
## The spores (the bed's sprites, seed and rise): how many, the spread of their
## phases in beats, beats per frame and per sway and the sway's texels, texels
## kept from the sides and from top and bottom.
const SPORES := 12
const SPORE_SEED := RiftweaveBed.SPORE_SEED
const SPORE_PHASES := 24
const SPORE_RISE := RiftweaveBed.SPORE_RISE
const SPORE_FRAME := 4
const SPORE_SWAY := 6
const SPORE_SWAY_TEXELS := 1
const SPORE_MARGIN := Vector2i(20,10)
const SPORE_FRAMES := RiftweaveBed.SPORE_FRAMES
## Texels of frame before the face begins (tools/riftweave/panel_veins.py).
const FRAME_INSET := 8

var art: RiftweaveArt
var beat := 0
var branch := -1
var element := ""
var _shown := false
var _fields: Array[Rect2] = []
## branch -> its relief, the stone under it already pressed, and where it lies (made at configure)
var _reliefs: Array[Texture2D] = []
var _relief_places: Array[Vector2] = []
var _light := Control.new()
var _light_colour := Color.WHITE
var _veins := TextureRect.new()
var _veins_material := ShaderMaterial.new()
var _spores := Control.new()
var _spore_places: Array[Vector3i] = []

func configure(source: RiftweaveArt, tree: RiftweaveTree) -> void:
	art = source
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED   # the slate is tiled
	size = RiftweavePanel.SIZE
	var tall := size.y-FIELD_MARGIN*2.0
	_fields = [Rect2(RiftweavePanel.LEFT-MEDAL_FIELD_PAD,FIELD_MARGIN,MEDAL_FIELD_W,tall),
		Rect2(RiftweavePanel.MID-FIELD_PAD,FIELD_MARGIN,RiftweavePanel.MID_W+FIELD_PAD*2.0,tall),
		Rect2(RiftweavePanel.RIGHT-FIELD_PAD,FIELD_MARGIN,RiftweavePanel.RIGHT_W+FIELD_PAD*2.0,tall)]
	_reliefs.clear()
	_relief_places.clear()
	for index in tree.branches.size():
		var glyph: Variant = tree.branches[index].get("glyph",[])
		_relief_places.append(_relief_place(glyph if glyph is Array else []))
		_reliefs.append(_relief(glyph if glyph is Array else [],_relief_places[index]))
	for layer: Control in [_light,_veins,_spores]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED   # only the slate repeats
		layer.size = size   # a Control's own rect is its visibility rect
		add_child(layer)
	var light := ShaderMaterial.new()
	light.shader = RiftweaveLight.SHADER
	_light.material = light
	_light.draw.connect(_draw_light)
	_veins.texture = art.textures.panel_veins_mask
	_veins.stretch_mode = TextureRect.STRETCH_SCALE
	_veins.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_veins_material.shader = RiftweaveRoots.SHADER
	_veins.material = _veins_material
	_veins_lines()
	_spores.draw.connect(_draw_spores)
	var random := RandomNumberGenerator.new()
	random.seed = SPORE_SEED
	var texels := Vector2i(size/RiftweaveArt.TEXEL)
	_spore_places.clear()
	for _spore in SPORES:
		_spore_places.append(Vector3i(random.randi_range(SPORE_MARGIN.x,texels.x-SPORE_MARGIN.x-1),
			random.randi_range(SPORE_MARGIN.y,texels.y-SPORE_MARGIN.y-1),random.randi_range(0,SPORE_PHASES-1)))

## The face for `element_id`'s colours and strand `index`'s relief; nothing is redrawn while both stay.
func show_strand(element_id: String, index: int) -> void:
	if _shown and element_id==element and index==branch: return
	_shown = true
	element = element_id
	branch = index
	var style: Dictionary = RiftFx.STYLES.get(element,RiftFx.STYLES[""])
	var edge: Color = style.edge
	var vein := resting_vein(edge)
	_light_colour = edge.lerp(style.mid,LIGHT_MIX)
	_veins_material.set_shader_parameter("vein_colour",vein)
	_veins_material.set_shader_parameter("glow_colour",Color(vein*WOOD_LIGHT,1.0))
	_veins_material.set_shader_parameter("pulse_colour",RiftweaveArt.accent(element))
	queue_redraw()
	_light.queue_redraw()

## A resting vein's tone: the element's edge tone muted toward round 13's olive.
static func resting_vein(edge: Color) -> Color:
	return Color.from_hsv(edge.h,edge.s*VEIN_SATURATION,edge.v*VEIN_VALUE)

## One beat: the veins' pulse moves on, the spores rise.
func step(next: int) -> void:
	beat = next
	_veins_material.set_shader_parameter("beat",beat)
	_spores.queue_redraw()

func _draw() -> void:
	if art==null: return
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE*RiftweaveArt.TEXEL)   # the slate at two canvas units per texel
	draw_texture_rect(art.textures.slate,Rect2(Vector2.ZERO,size/RiftweaveArt.TEXEL),true)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var edge := RiftweaveArt.TEXEL
	for field: Rect2 in _fields:   # let into the stone: darker inside, dark above and left, light below and right
		draw_rect(field,Color(0,0,0,1.0-FIELD_DARK))
		draw_rect(Rect2(field.position,Vector2(field.size.x,edge)),RiftweaveArt.INK)
		draw_rect(Rect2(field.position,Vector2(edge,field.size.y)),RiftweaveArt.INK)
		draw_rect(Rect2(field.position.x,field.end.y-edge,field.size.x,edge),FIELD_SHADE)
		draw_rect(Rect2(field.end.x-edge,field.position.y,edge,field.size.y),FIELD_SHADE)
	if branch>=0 and branch<_reliefs.size() and _reliefs[branch]!=null:
		draw_texture_rect(_reliefs[branch],Rect2(_relief_places[branch],_reliefs[branch].get_size()*RiftweaveArt.TEXEL),false)

## The stepped light disc behind the medallion, added in the element's colour.
func _draw_light() -> void:
	var source := art.region("light_panel")
	if source.size==Vector2.ZERO: return
	var at := Vector2(RiftweavePanel.MEDAL_X,RiftweavePanel.MEDAL_Y)/RiftweaveArt.TEXEL
	_light.draw_texture_rect_region(art.textures.parts,Rect2((at-(source.size*0.5).floor())*RiftweaveArt.TEXEL,source.size*RiftweaveArt.TEXEL),source,_light_colour)

@warning_ignore("integer_division")
func _draw_spores() -> void:
	var rise := int(size.y/RiftweaveArt.TEXEL)-FRAME_INSET*2
	for spore: Vector3i in _spore_places:
		var at := beat+spore.z
		var texel := Vector2(spore.x+(SPORE_SWAY_TEXELS if (at/SPORE_SWAY)%2 else 0),posmod(spore.y-at/SPORE_RISE,rise)+FRAME_INSET)
		var source := art.region(SPORE_FRAMES[0] if (at/SPORE_FRAME)%2 else SPORE_FRAMES[1])
		if source.size!=Vector2.ZERO:
			_spores.draw_texture_rect_region(art.textures.parts,Rect2(texel*RiftweaveArt.TEXEL,source.size*RiftweaveArt.TEXEL),source)

## The veins' segments, always grown, with their lengths and each its own
## pulse gap: a short rootlet's pulse comes round as often as the mockups'.
func _veins_lines() -> void:
	var fills := PackedFloat32Array()
	var spans := PackedFloat32Array()
	var starts := PackedFloat32Array()
	var gaps := PackedFloat32Array()
	for list: PackedFloat32Array in [fills,spans,starts,gaps]: list.resize(RiftweaveRoots.SEGMENTS)
	var longest := 0.0
	for segment: Variant in art.panel_veins.get("segments",[]):
		if not segment is Dictionary: continue
		var id := int(segment.get("id",0))
		if id<=0 or id>=RiftweaveRoots.SEGMENTS: continue
		fills[id] = 1.0
		spans[id] = float(segment.get("texels",0))
		gaps[id] = spans[id]+PULSE_TAIL
		longest = maxf(longest,spans[id])
	_veins_material.set_shader_parameter("mask",art.textures.panel_veins_mask)
	_veins_material.set_shader_parameter("fill",fills)
	_veins_material.set_shader_parameter("span",spans)
	_veins_material.set_shader_parameter("start",starts)
	_veins_material.set_shader_parameter("gaps",gaps)
	_veins_material.set_shader_parameter("glow_share",1.0)   # no drawn wood under the mask: the wood is its glow
	_veins_material.set_shader_parameter("pulse_length",PULSE_LENGTH)
	_veins_material.set_shader_parameter("pulse_speed",PULSE_SPEED)
	_veins_material.set_shader_parameter("pulse_gap",longest+PULSE_TAIL)

## Where the relief of `glyph` lies: centred in the right field, RELIEF_BOTTOM
## texels above the panel's lower edge, on whole texels (canvas units).
@warning_ignore("integer_division")
func _relief_place(glyph: Array) -> Vector2:
	var field := _fields[2]
	var extent := Vector2i(String(glyph[0]).length() if not glyph.is_empty() else 0,glyph.size())*RELIEF_SCALE
	var texels := Vector2i(size/RiftweaveArt.TEXEL)
	return Vector2(int(field.position.x/RiftweaveArt.TEXEL)+(int(field.size.x/RiftweaveArt.TEXEL)-extent.x)/2,texels.y-RELIEF_BOTTOM-extent.y)*RiftweaveArt.TEXEL

## The strand glyph `glyph` (rows of GLYPH_MARK) pressed into the right field's
## stone at `at`, the stone under it darkened like the field: one picture, made once.
@warning_ignore("integer_division")
func _relief(glyph: Array, at: Vector2) -> Texture2D:
	if glyph.is_empty() or not glyph[0] is String: return null
	var cells := Vector2i(String(glyph[0]).length(),glyph.size())
	var extent := cells*RELIEF_SCALE
	var corner := Vector2i(at/RiftweaveArt.TEXEL)
	var stone := art.slate_image()
	var out := Image.create(extent.x,extent.y,false,Image.FORMAT_RGBA8)
	var marked := func(gx: int, gy: int) -> bool:
		return gy>=0 and gy<cells.y and gx>=0 and gx<cells.x and String(glyph[gy]).substr(gx,1)==GLYPH_MARK
	for y in extent.y:
		for x in extent.x:
			var gx := x/RELIEF_SCALE
			var gy := y/RELIEF_SCALE
			var factor := FIELD_DARK
			if marked.call(gx,gy):
				factor *= RELIEF_FACE
				if y%RELIEF_SCALE==0 and not marked.call(gx,gy-1): factor *= RELIEF_LIGHT
				if x%RELIEF_SCALE==0 and not marked.call(gx-1,gy): factor *= RELIEF_LIGHT
				if y%RELIEF_SCALE==RELIEF_SCALE-1 and not marked.call(gx,gy+1): factor *= RELIEF_DARK
				if x%RELIEF_SCALE==RELIEF_SCALE-1 and not marked.call(gx+1,gy): factor *= RELIEF_DARK
			var texel := stone.get_pixel((corner.x+x)%stone.get_width(),(corner.y+y)%stone.get_height())
			out.set_pixel(x,y,Color(minf(texel.r*factor,1.0),minf(texel.g*factor,1.0),minf(texel.b*factor,1.0),1.0))
	return ImageTexture.create_from_image(out)
