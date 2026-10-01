class_name GroundCoverStyles
extends RefCounted
## Standing cover per texture set (grass, grove and forest use "grass"):
## the atlas cell (incl. the bend pad), tuft spacing (jittered grid), the
## tall-patch share of the ground, each variant kind's painter and heights
## in px (GroundCoverAtlas, "tones" overrides its nest tones), free ground,
## particle tones per GroundCoverField.PARTICLES kind and shader overrides
## (ground_cover.gdshader). A layer (GroundCoverLayer) has its depth, hills,
## print refill ("drift_seconds") and depth ("print_depth") and its own
## shader overrides ("layer_shader", ground_layer.gdshader). A biome with a
## cover of its own on another biome's ground tile is keyed by its biome and
## names that tile's set as "tile" (ash on the stone set); its layer keeps
## "lava_clear_metres" off lava (the dense hot cracks at its rim stay open).
const STYLES := {
	"grass":{"cell":Vector2i(18,16),"spacing":0.33,"tall_share":0.3,
		"short":{"painter":"tuft","px":[6,7,8,9]},"tall":{"painter":"tuft","px":[11,13,13,15]},
		"bits":["8cb45a","6c9745"],"shader":{}},
	"swamp":{"cell":Vector2i(18,32),"spacing":0.34,"tall_share":0.35,
		"short":{"painter":"tuft","px":[7,8,9,10]},"tall":{"painter":"reed","head":"cattail","px":[19,21,23,25]},
		"free_tones":["2c3d33","3f5b4a"],"clearing":0.12,
		"bits":["8b9a3a","6f7a2c"],"drops":["3f5b4a","2c3d33"],
		# Swamp liveliness (user 2026-09-29, "sumpfig"): a wet, darker root
		# band, more dead brown stalks, warmer tips.
		"shader":{"bend_px":4.0,"wind_px":1.5,"root_shade":Vector3(0.6,0.74,0.76),"root_px":3.0,
			"dry_share":0.16,"dry_tint":Vector3(1.06,0.86,0.66),"tip_light":Vector3(1.12,1.06,0.86)}},
	# Magic (user 2026-09-29, look C): violet grass a little taller than the
	# grass (~0.4 m, patches ~0.8 m) on the flagstones, the glowing rift
	# joints stay free, pale violet glowing tips on about one tuft in eight,
	# no dry tufts; blade bits plus rising glowing sparks.
	"magic":{"cell":Vector2i(18,24),"spacing":0.33,"tall_share":0.3,
		"short":{"painter":"tuft","px":[8,9,10,11]},"tall":{"painter":"tuft","px":[16,18,18,20]},
		"free_tones":["2bb8ee","7ff4ff"],
		"bits":["7d6bc0","6250a3"],"sparks":["c9b8ff"],
		"shader":{"glow_share":0.12,"glow_strength":0.4,"tip_glow":Vector3(0.79,0.72,1.0),"dry_share":0.0}},
	# Snow (user 2026-09-29): a continuous layer (GroundCoverLayer) with small
	# hills (look C: up to ~0.4 m, ~2 m across, fBm), prints that drift shut
	# in 30 s, snow dust while walking and a burst thrown aside on landing;
	# particles start above the layer's surface.
	"snow":{"layer":true,"base_metres":0.14,"hill_metres":0.38,"hill_scale":2.2,"drift_seconds":30.0,"print_depth":0.9,
		"bits":["f6f9fe","e2eaf8"],"burst":["cbd8ee","a9bbdd"],"particle_lift":0.45,"layer_shader":{}},
	# Desert (user 2026-09-29, look A): a thin sand layer (~5 cm, low waves
	# up to ~12 cm over 4 m) the feet sink into a little, shallow prints
	# shaded by their slope that drift shut in 30 s, sparse dry straw tufts
	# in loose groups, sand grains kicked up while walking and a burst on
	# landing.
	"desert":{"layer":true,"base_metres":0.05,"hill_metres":0.12,"hill_scale":4.0,"drift_seconds":30.0,"print_depth":0.9,
		"layer_shader":{"dent_metres":0.03,"edge_metres":0.01,"edge_fray":0.005,"dent_tint":Vector3(0.9,0.84,0.78)},
		"cell":Vector2i(18,16),"spacing":0.33,"tall_share":0.3,"clearing":0.6,"density":0.3,
		"short":{"painter":"tuft","px":[5,6,7,8]},"tall":{"painter":"tuft","px":[9,10,11,12]},
		"tones":{"outline":"6e5832","shade":"927a44","base":"ad9150","light":"c6a860","high":"dcc27e"},
		"grains":["f2cf93","c28a4a"],"burst":["f8e2b0","b77e40"],"particle_lift":0.08,
		"shader":{"dry_share":0.5,"root_px":1.0}},
	# Stone (user 2026-09-29, look A, "starr + Körnchen", grown naturally):
	# hard ground, no layer; low moss cushions on the tops' world moss
	# (TerrainMoss, not the tile's repeating stripes), gravel in the
	# flagstones' joints inside irregular scree patches, the odd larger
	# pebble on bare stone, all stiff (no bend, no sway); grey grains while
	# walking.
	"stone":{"cell":Vector2i(18,10),"spacing":0.33,"tall_share":0.0,"density":0.6,"stray":0.02,
		"short":{"painter":"gravel","stiff":true,"px":[2,2,3,4],"on_tones":["5f5d69"],"patch":[5.0,0.4]},
		"tall":{"painter":"moss","stiff":true,"px":[3,4,5,6],"on_moss":true,
			# The painted moss's own tones (cover in the ground's colour).
			"tones":{"outline":TerrainPresenter.STONE_MOSS[0],"shade":TerrainPresenter.STONE_MOSS[1],"base":TerrainPresenter.STONE_MOSS[2],"light":TerrainPresenter.STONE_MOSS[3],"high":TerrainPresenter.STONE_MOSS[4]}},
		"grains":["96949f","5f5d69"],
		"shader":{"dry_share":0.0,"root_px":0.0,"tip_light":Vector3(1.06,1.06,1.08)}},
	# Ash fields (user 2026-10-01, looks B + C mixed, with prints): a thin
	# soft ash layer with shallow prints that drift shut in 30 s, the
	# ground's glowing cracks cut out of it; stiff dark slag in the joints
	# and scree patches, charred scrub in loose patches, every fifth piece
	# glowing at its rim or tips; ash grains and rising sparks while
	# walking, an ash cloud on landing.
	"ash":{"tile":"stone","layer":true,"base_metres":0.04,"hill_metres":0.07,"hill_scale":3.0,"drift_seconds":30.0,"print_depth":0.9,"lava_clear_metres":1.0,
		"layer_shader":{"dent_metres":0.03,"edge_metres":0.01,"edge_fray":0.008,"dent_tint":Vector3(0.55,0.55,0.6),
			"light_steps":Vector4(1.3,1.0,0.72,0.5),"tint":Vector3(0.5,0.48,0.54),"grey":1.0,"crack_cut":true},
		"cell":Vector2i(18,16),"spacing":0.33,"tall_share":0.2,"density":0.7,"stray":0.1,
		"short":{"painter":"slag","stiff":true,"px":[3,4,5,6],"on_tones":["5f5d69"],"patch":[4.0,0.7],
			"tones":{"outline":"141418","shade":"222127","base":"302f38","light":"4a4a52","high":"62646a"}},
		"tall":{"painter":"tuft","px":[5,6,8,10],
			"tones":{"outline":"120e0c","shade":"1e1814","base":"2c231c","light":"332820","high":"3c2d20"}},
		"grains":["4a4852","2c2a32"],"sparks":["ff8a2a"],"burst":["5a5862","34323a"],"particle_lift":0.06,
		"shader":{"dry_share":0.0,"root_px":0.0,"tip_light":Vector3(1.0,1.0,1.0),"glow_share":0.2,"glow_strength":1.1,"tip_glow":Vector3(1.0,0.4,0.1)}},
}
