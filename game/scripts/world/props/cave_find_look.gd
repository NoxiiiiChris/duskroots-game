class_name CaveFindLook
extends RefCounted
## The placeholder look of a cave's finds (user 2026-10-10: placeholders with
## hint signs now, the props follow through the Blender pixel pipeline and
## its gates): a cluster of pixel shards like a rift remnant's (RiftFx), in
## the ore's colours, the rift's element (crystals) or a fungus's and a
## plant's own, a sign naming it, and a real light for what glows.
## Presentation only: what a find is lies in CaveFinds.

const Typography = preload("res://scripts/presentation/duskroot_typography.gd")

## core, mid, edge of the shards by ore, and of fungi and plants.
const ORE_LOOKS := {
	CaveFinds.COPPER:{"core":Color("f6c08a"),"mid":Color("c8743a"),"edge":Color("6e3a1e")},
	CaveFinds.IRON:{"core":Color("c8bcb4"),"mid":Color("8a6a5e"),"edge":Color("46342e")},
	CaveFinds.SILVER:{"core":Color("f4f8ff"),"mid":Color("b4c0d2"),"edge":Color("5c6880")},
	CaveFinds.DUSK_ORE:{"core":Color("e8d8ff"),"mid":Color("8a5cd8"),"edge":Color("2e2060")},
}
const KIND_LOOKS := {
	CaveFinds.FUNGUS:{"core":Color("d8fff0"),"mid":Color("58d0b0"),"edge":Color("1c5a5c")},
	CaveFinds.PLANT:{"core":Color("f0ffc8"),"mid":Color("9ad85a"),"edge":Color("2e6a34")},
}
## Shards of a cluster by kind: [radius, height] of the main one and of the
## small ones (m, before SCALE), and how far those stand out.
const SHAPES := {
	CaveFinds.ORE:[Vector2(0.13,0.2),Vector2(0.08,0.12),0.2],
	CaveFinds.CRYSTAL:[Vector2(0.09,0.4),Vector2(0.06,0.24),0.2],
	CaveFinds.FUNGUS:[Vector2(0.16,0.1),Vector2(0.1,0.07),0.24],
	CaveFinds.PLANT:[Vector2(0.05,0.34),Vector2(0.04,0.22),0.14],
}
const SHARDS := 4
## The cluster's size over the shards' own (readable beside the figure).
const SCALE := 2.4
const TILT := 0.3
## The light of what glows: its height over the ground (m) and its energy.
const LIGHT_HEIGHT := 0.5
const LIGHT_ENERGY := 1.3
## The sign: its height over the ground (m), font size and texel (m).
const SIGN_HEIGHT := 1.0
const SIGN_FONT := 48
const SIGN_TEXEL := 0.005
const SIGN_OUTLINE := 10

## The colours of a find (core, mid, edge).
static func look(find: Dictionary) -> Dictionary:
	match str(find.kind):
		CaveFinds.ORE: return ORE_LOOKS[str(find.ore)]
		CaveFinds.CRYSTAL: return RiftFx.style(str(find.element))
	return KIND_LOOKS[str(find.kind)]

## The locale key of a find's name.
static func name_key(find: Dictionary) -> String:
	return ("MAT_"+str(find.ore).to_upper()) if str(find.kind)==CaveFinds.ORE else "FIND_"+str(find.kind).to_upper()

static func build(find: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "CaveFind"
	var colours := look(find)
	var shape: Array = SHAPES[str(find.kind)]
	var random := RandomNumberGenerator.new()
	random.seed = int(find.seed)
	var shards: Array[Dictionary] = []
	for index in range(SHARDS):
		var size: Vector2 = shape[0] if index==0 else shape[1]
		var height := size.y*random.randf_range(0.8,1.15)
		var angle := TAU*float(index)/float(SHARDS-1)+random.randf()
		var turn := Vector3(random.randf_range(-TILT,TILT),random.randf()*TAU,random.randf_range(-TILT,TILT))
		var at := Vector3(0.0,height*0.8,0.0) if index==0 else Vector3(cos(angle)*float(shape[2]),height*0.7,sin(angle)*float(shape[2]))
		shards.append({"radius":size.x,"height":height,"transform":Transform3D(Basis.from_euler(turn),at)})
	var sprite := RiftFx._shard_sprite(shards,colours)
	# What does not glow is seen by the light that falls on it.
	sprite.shaded = float(find.light)<=0.0
	# It goes with the cave view and the Riss-Sog as one piece (WorldPieces).
	WorldPieces.dress(sprite)
	sprite.scale = Vector3.ONE*SCALE
	root.add_child(sprite)
	var sign := Label3D.new()
	sign.name = "Sign"
	sign.font = Typography.LORE_BOLD
	sign.font_size = SIGN_FONT
	sign.pixel_size = SIGN_TEXEL
	sign.outline_size = SIGN_OUTLINE
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# A sign at a wall is not cut by the rock behind it.
	sign.no_depth_test = true
	sign.shaded = true
	sign.modulate = colours.core
	sign.text = DuskrootLocale.t(name_key(find))
	sign.position.y = SIGN_HEIGHT
	root.add_child(sign)
	# A label has no shader to cut it: it goes whole with its find's ground.
	CutawayPieces.follow(sign,root)
	if float(find.light)>0.0:
		var light := OmniLight3D.new()
		light.name = "Glow"
		light.light_color = colours.mid
		light.light_energy = LIGHT_ENERGY
		light.omni_range = float(find.light)
		light.shadow_enabled = false
		light.light_specular = 0.0
		light.position.y = LIGHT_HEIGHT
		root.add_child(light)
	return root
