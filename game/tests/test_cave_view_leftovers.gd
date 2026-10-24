extends SceneTree
## Everything drawn in the world goes with the cave view and the Riss-Sog
## (A4.8, user 2026-10-16). Guards:
##   * the world pieces' shaders cut by piece_discards; a remnant's shards and
##     rune, a cave find's shards and a prop's decal, nest and lying quad draw
##     with them, and nothing they show is a generated look the catalogue
##     lacks; the Hohlspinne's thread draws with them on the Riss-Sog only;
##   * the PixelParticles pool cuts each particle by the height it rose from,
##     and the warm-up draws its shader instanced;
##   * every creature shader thins on the Riss-Sog (sog_discards), the
##     player's own and the shadow-only ones aside;
##   * CutawayPieces hides a creature whole while its ground is cut away (its
##     sun shadow too), holds its sun shadow back beyond the raster's middle,
##     hides followed pieces (a find's sign, a damage number; one whose own
##     shaders thin it on the Riss-Sog by the cut only) and gives every
##     layer back once the views are off; its rule is the shaders' one (the
##     depth view's band and the tunnel window hide whole);
##   * no see-through raster is left (user 2026-10-21): the home's cut, the
##     depth view and the tunnel window hide with a hard edge, only the
##     Riss-Sog thins, and a cut keeps the views and the Riss-Sog on; props,
##     water plants and contact shadows go with every cut by their foot;
##   * an interact prompt draws over a rift gate's see-through overlay.

const LookWatch := preload("res://tests/look_watch.gd")
## Creature shaders that do not thin on the Riss-Sog themselves: the
## player's figure (RiftPassage draws it in before the raster runs).
const PLAYER_SHADERS: Array[String] = ["dr_character_sprite.gdshader","dr_character_occluded.gdshader","dr_character_white_glow.gdshader","dr_character_glow.gdshader"]
## Shadow-only shaders: CreatureLook's sun-shadow twin (SpriteSunShadow)
## draws no picture; CutawayPieces holds it back through its layers.
const SHADOW_ONLY: Array[String] = ["dr_sprite_shadow_twin.gdshader"]
const SOG_LINE := "sog_discards(NODE_POSITION_WORLD, FRAGCOORD.xy)"
const CHARACTER_SHADERS := "res://art/shaders/character"
const FIND_FOOT := Vector3(4.0,2.0,4.0)
const CUT_BELOW := 1.0
const CUT_ABOVE := 3.5

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func _put(name: StringName, value: Variant) -> void:
	CutawayGlobals.put(name,value)
	CutawayPieces.tick()

func _all_off() -> void:
	for rect: StringName in CutawayGlobals.RECTS: CutawayGlobals.put(rect,Vector4.ZERO)
	CutawayGlobals.put(CutawayGlobals.CAVE_CUT,DepthCutaway.CAVE_OFF)
	CutawayGlobals.put(CutawayGlobals.VIEW_BAND,Vector4.ZERO)
	CutawayGlobals.put(CutawayGlobals.RIFT_SOG,Vector4.ZERO)
	CutawayPieces.tick()

func run() -> void:
	var looks := LookWatch.new(self)
	_shaders()
	await _pieces()
	await _particles()
	await _watcher()
	await process_frame
	await process_frame
	check(looks.missing.is_empty(),"no generated look the catalogue lacks: "+looks.named())
	_all_off()
	print("CAVE VIEW LEFTOVERS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _shaders() -> void:
	var include := FileAccess.get_file_as_string("res://art/shaders/world/cutaway.gdshaderinc")
	check(include.contains("bool piece_discards(vec3 foot, vec2 frag, bool shadow)"),"the include holds the pieces' rule")
	for raster: String in ["cutaway_fade","cutaway_dither(","cutaway_view_dither(","tunnel_view_beyond("]:
		check(not include.contains(raster),"no see-through raster is left in the include: %s" % raster)
	check(include.contains("return cutaway_hides(p) || cutaway_view_discards(p, frag);"),"a cut keeps the views and the Riss-Sog on")
	check(include.contains("return depth_view_hides(p) || tunnel_view_hides(p) || sog_discards(p, frag);"),"the views hide, only the Riss-Sog thins")
	# Props, water plants and contact shadows go whole with their foot's
	# ground, the home's cut included (a cellar's reaches over the land).
	for path: String in ["res://scripts/world/props/world_prop_wind.gdshader","res://scripts/world/props/world_prop_afloat.gdshader","res://art/shaders/world/dr_world_contact_shadow.gdshader"]:
		check(FileAccess.get_file_as_string(path).contains("piece_discards("),"%s goes with every cut by its foot" % path)
	var piece := FileAccess.get_file_as_string("res://art/shaders/world/dr_world_piece.gdshaderinc")
	check(piece.contains("piece_discards(at, frag, shadow)") and piece.contains("MAIN_CAM_INV_VIEW_MATRIX"),"a world piece cuts as one and faces the main camera in the shadow passes")
	for path: String in [WorldPieces.UNSHADED.resource_path,WorldPieces.LIT.resource_path]:
		check(FileAccess.get_file_as_string(path).contains("world_piece(NODE_POSITION_WORLD, FRAGCOORD.xy, IN_SHADOW_PASS"),"%s cuts at its node's place" % path)
	var particles := FileAccess.get_file_as_string(PixelParticles.SHADER.resource_path)
	check(particles.contains("piece_discards(foot, FRAGCOORD.xy, IN_SHADOW_PASS)") and particles.contains("INSTANCE_CUSTOM.r"),"a particle cuts at the height it rose from")
	check(PixelParticles.SHADER.resource_path in RenderWarmup.INSTANCED,"the warm-up draws the particles' shader instanced")
	var dir := DirAccess.open(CHARACTER_SHADERS)
	for file: String in dir.get_files():
		if not file.ends_with(".gdshader") or file in PLAYER_SHADERS or file in SHADOW_ONLY: continue
		var code := FileAccess.get_file_as_string(CHARACTER_SHADERS+"/"+file)
		check(code.contains(SOG_LINE),"%s thins on the Riss-Sog (or is named as the player's or shadow-only)" % file)
	for file: String in ["res://art/shaders/fx/dr_fire_fx.gdshader","res://art/shaders/fx/dr_fire_fx_fringe.gdshader"]:
		check(FileAccess.get_file_as_string(file).contains(SOG_LINE),"%s thins on the Riss-Sog" % file)

func _is_piece(material: Material, lit: bool) -> bool:
	var shaded := material as ShaderMaterial
	return shaded!=null and shaded.shader==(WorldPieces.LIT if lit else WorldPieces.UNSHADED)

func _pieces() -> void:
	var remnant := RiftFx.make_remnant("cache",7,"earth")
	root.add_child(remnant)
	var shards := remnant.get_node("Shards") as Sprite3D
	var rune := remnant.get_node("RuneShard") as MeshInstance3D
	check(_is_piece(shards.material_override,false),"a remnant's shards draw as an unshaded world piece")
	check((shards.material_override as ShaderMaterial).get_shader_parameter(&"texture_albedo")==shards.texture,"its shards' texture is handed to the piece")
	check(bool((shards.material_override as ShaderMaterial).get_shader_parameter(&"billboard")),"its shards face the camera")
	check(_is_piece(rune.material_override,false),"a remnant's rune draws as an unshaded world piece")
	for lit: float in [0.0,4.0]:
		var find := {"key":"find:copper:1,1","kind":CaveFinds.ORE,"ore":CaveFinds.COPPER,"element":"earth","x":FIND_FOOT.x,"z":FIND_FOOT.z,"light":lit,"seed":11}
		var built := CaveFindLook.build(find)
		root.add_child(built)
		built.global_position = FIND_FOOT
		var sprite: Sprite3D = null
		for child: Node in built.get_children():
			if child is Sprite3D: sprite = child
		check(sprite!=null and _is_piece(sprite.material_override,lit<=0.0),"a find's shards draw as a world piece, lit where it does not glow (light %s)" % lit)
		var sign := built.get_node("Sign") as Label3D
		_put(CutawayGlobals.CAVE_CUT,FIND_FOOT.y+CUT_ABOVE)
		check(sign.layers!=0,"a find's sign shows while its ground is below the cave's cut")
		_put(CutawayGlobals.CAVE_CUT,FIND_FOOT.y-CUT_BELOW)
		check(sign.layers==0,"a find's sign goes whole while its ground is above the cave's cut")
		_all_off()
		check(sign.layers==1,"a find's sign comes back with its own layers")
		built.queue_free()
	var decal_material := WorldPieces.ground(null,Color.WHITE,Rect2(0.25,0.5,0.25,0.5))
	check(_is_piece(decal_material,true) and decal_material.get_shader_parameter(&"specular")==WorldPieces.GROUND_SPECULAR,"a prop's ground piece is lit like the ground")
	check(decal_material.get_shader_parameter(&"uv1_offset")==Vector2(0.25,0.5) and decal_material.get_shader_parameter(&"uv1_scale")==Vector2(0.25,0.5),"a ground piece shows its atlas region")
	# The Hohlspinne's thread: its cave cut is the spider's (CutawayPieces), the Riss-Sog its own.
	var thread := Hohlspinne.thread_look()
	check(_is_piece(thread,false) and bool(thread.get_shader_parameter(&"sog_only")) and thread.get_shader_parameter(&"albedo")==Hohlspinne.THREAD_COLOUR,
		"the Hohlspinne's thread is an unshaded world piece in its silk colour that goes with the Riss-Sog only")
	# An interact prompt draws over a rift gate's overlay (user 2026-10-17).
	var prompt := InteractPrompt.new()
	check(prompt.icon.render_priority==Material.RENDER_PRIORITY_MAX and prompt.label.render_priority==Material.RENDER_PRIORITY_MAX,
		"an interact prompt is drawn after the world's see-through layers (a rift gate's tear)")
	check(prompt.label.outline_render_priority<prompt.label.render_priority,"its label's outline lies under its letters")
	prompt.free()
	await process_frame
	remnant.queue_free()

func _particles() -> void:
	var pool := PixelParticles.new()
	root.add_child(pool)
	var quad := pool.multimesh.mesh as QuadMesh
	check((quad.material as ShaderMaterial).shader==PixelParticles.SHADER,"the particle pool draws with its own shader")
	check(pool.multimesh.use_custom_data,"the pool carries each particle's ground in its custom data")
	var at := Vector3(1.0,3.25,-2.0)
	pool.emit("chunks",at,[Color.WHITE])
	await process_frame
	# The dummy renderer keeps no instance data: the pool's own record is read.
	var all_at := pool.active>0
	for k in range(pool.active): all_at = all_at and is_equal_approx(pool._ground[k],at.y)
	check(all_at,"each particle's ground is the height it rose from")
	pool.queue_free()

func _creature() -> Node3D:
	var body := Node3D.new()
	body.add_to_group(ActorContact.GROUP)
	var sprite := AnimatedSprite3D.new()
	# Its own shader, as every creature's (no generated look).
	sprite.material_override = WorldPieces.material(null,false)
	sprite.position.y = 2.0
	body.add_child(sprite)
	root.add_child(body)
	SpriteSunShadow.attach(sprite)
	return body

func _watcher() -> void:
	_all_off()
	var body := _creature()
	body.global_position = Vector3(10.0,5.0,10.0)
	var sprite := body.get_child(0) as AnimatedSprite3D
	var twin: SpriteSunShadow = null
	for child: Node in body.get_children():
		if child is SpriteSunShadow: twin = child
	check(twin!=null,"the test creature casts through a sun shadow twin")
	# The cave's cut: by the creature's ground, never its lifted sprite.
	_put(CutawayGlobals.CAVE_CUT,body.global_position.y+1.5)
	check(sprite.layers==1 and twin.layers==1,"a creature whose ground is below the cut shows, its sprite lifted above it")
	_put(CutawayGlobals.CAVE_CUT,body.global_position.y-CUT_BELOW)
	check(sprite.layers==0 and twin.layers==0,"a creature whose ground is above the cut goes whole, its shadow too")
	var star := Sprite3D.new()
	star.material_override = WorldPieces.material(null,false)
	sprite.add_child(star)
	check(star.layers==0,"what a hidden creature gains meanwhile goes with it, deep below it too")
	var moved := Sprite3D.new()
	moved.material_override = WorldPieces.material(null,false)
	body.add_child(moved)
	check(moved.layers==0,"a sprite added to a hidden creature is hidden")
	body.remove_child(moved)
	root.add_child(moved)
	check(moved.layers==1,"moved out from under it, it shows again")
	moved.queue_free()
	_all_off()
	check(sprite.layers==1 and twin.layers==1 and star.layers==1,"with the views off everything comes back")
	# The Riss-Sog: its shaders thin the creature, its shadow goes at the middle.
	var foot := Vector2(body.global_position.x,body.global_position.z)
	_put(CutawayGlobals.RIFT_SOG,Vector4(foot.x-10.0,foot.y,10.0-1.0,4.0))
	check(twin.layers==1 and sprite.layers==1,"before the band's middle the creature's shadow still casts")
	_put(CutawayGlobals.RIFT_SOG,Vector4(foot.x-10.0,foot.y,10.0-3.0,4.0))
	check(twin.layers==0 and sprite.layers==1,"beyond the middle its shadow is held back, its sprite left to its shader")
	_put(CutawayGlobals.CAVE_CUT,body.global_position.y-CUT_BELOW)
	_put(CutawayGlobals.CAVE_CUT,DepthCutaway.CAVE_OFF)
	check(twin.layers==0 and sprite.layers==1,"a shown creature's shadow stays held while the raster runs")
	_all_off()
	check(twin.layers==1,"the raster off gives the shadow back")
	# A sun shadow under a look node (an Ancient's) is held too.
	var figure := Node3D.new()
	figure.add_to_group(ActorContact.GROUP)
	var look := Node3D.new()
	figure.add_child(look)
	var drawn := AnimatedSprite3D.new()
	drawn.material_override = WorldPieces.material(null,false)
	look.add_child(drawn)
	root.add_child(figure)
	figure.global_position = body.global_position
	var deep := SpriteSunShadow.attach(drawn)
	_put(CutawayGlobals.RIFT_SOG,Vector4(foot.x-10.0,foot.y,10.0-3.0,4.0))
	check(deep.layers==0,"a sun shadow under a look node is held beyond the middle")
	_all_off()
	check(deep.layers==1,"and given back with the raster off")
	figure.queue_free()
	# The rule is the shaders' one.
	_put(CutawayGlobals.VIEW_BAND,Vector4(0.0,0.0,DepthCutaway.TUNNEL_METRES,DepthCutaway.TUNNEL_BAND))
	_put(&"cutaway_view_floor",0.0)
	check(not CutawayPieces.cut(Vector3(0.0,0.5,0.0)),"below the tunnel's cut nothing is in the window")
	check(CutawayPieces.cut(Vector3(0.0,DepthCutaway.CAVE_CUT_METRES+0.5,0.0)),"over the feet above the cut it is hidden")
	check(not CutawayPieces.cut(Vector3(20.0,DepthCutaway.CAVE_CUT_METRES+0.5,20.0)),"far off it is outside the window")
	# A creature standing in the depth view's band in front of the feet goes
	# whole (user 2026-10-21: no raster in front of the player).
	var toward := Vector2(DepthCutaway.TOWARD).normalized()*CUT_ABOVE
	_put(CutawayGlobals.VIEW_BAND,Vector4(0.0,0.0,DepthCutaway.SIDE_METRES,DepthCutaway.MAX_RISE/DepthCutaway.VIEW_RISE))
	check(CutawayPieces.cut(Vector3(toward.x,CUT_ABOVE,toward.y)),"in the depth view's band a creature's ground is hidden")
	check(not CutawayPieces.cut(Vector3(-toward.x,CUT_ABOVE,-toward.y)),"behind the feet it is not")
	_all_off()
	_put(&"cutaway_floor",2.0)
	_put(&"cutaway_rect",Vector4(0.0,0.0,4.0,4.0))
	check(CutawayPieces.cut(Vector3(1.0,2.0+StructureCutaway.CUT_STEPS*StructureCutaway.STEP+0.5,1.0)),"a home's cut hides what stands above its floor's cut")
	check(not CutawayPieces.cut(Vector3(1.0,2.0,1.0)),"and keeps what stands on its floor")
	_all_off()
	# A damage number goes with its target's ground.
	var numbers := DamageNumbers.new()
	root.add_child(numbers)
	var target := Node3D.new()
	root.add_child(target)
	target.global_position = Vector3(-6.0,8.0,3.0)
	numbers.hurt(target,1.2,5.0)
	var number: Sprite3D = null
	for child: Node in numbers.get_children():
		if child is Sprite3D and child.visible: number = child
	check(number!=null,"a damage number is shown")
	if number!=null:
		_put(CutawayGlobals.CAVE_CUT,target.global_position.y+0.5)
		check(number.layers!=0,"a number over a target below the cut shows, though it rises above it")
		_put(CutawayGlobals.CAVE_CUT,target.global_position.y-CUT_BELOW)
		check(number.layers==0,"a number over a target above the cut goes")
	_all_off()
	check(number==null or number.layers==1,"the number comes back with the views off")
	if number!=null:
		var before := CutawayPieces._followed.size()
		CutawayPieces.follow(number,target)
		check(CutawayPieces._followed.size()==before,"a node followed again (a pooled projectile) is not listed twice")
	# A followed piece whose own shaders thin it on the Riss-Sog (an
	# Elemental's ground effect, user 2026-10-23) goes whole by the cut only.
	var own := Sprite3D.new()
	own.material_override = WorldPieces.material(null,false)
	root.add_child(own)
	own.global_position = Vector3(-20.0,2.0,-20.0)
	CutawayPieces.follow(own,null,true)
	var own_sog := Vector4(own.global_position.x-10.0,own.global_position.z,10.0-3.0,4.0)
	_put(CutawayGlobals.RIFT_SOG,own_sog)
	check(own.layers==1,"a followed piece with its own Riss-Sog raster stays beyond the band's middle")
	_put(CutawayGlobals.CAVE_CUT,own.global_position.y-CUT_BELOW)
	check(own.layers==0,"and goes whole with the cave's cut")
	_all_off()
	CutawayPieces.follow(own)
	_put(CutawayGlobals.RIFT_SOG,own_sog)
	check(own.layers==0,"followed again without its raster, it goes whole beyond the middle")
	_all_off()
	own.queue_free()
	# A thrower freed in flight leaves its ground behind; a creature that left
	# the group (dying) is still cut.
	var thrower := Node3D.new()
	root.add_child(thrower)
	thrower.global_position = Vector3(30.0,2.0,30.0)
	var shot := Sprite3D.new()
	shot.material_override = WorldPieces.material(null,false)
	root.add_child(shot)
	shot.global_position = Vector3(31.0,6.0,31.0)
	CutawayPieces.follow(shot,thrower)
	thrower.free()
	_put(CutawayGlobals.CAVE_CUT,4.0)
	check(shot.layers==1,"a projectile whose freed thrower stood below the cut stays while it flies above it")
	_all_off()
	body.remove_from_group(ActorContact.GROUP)
	_put(CutawayGlobals.CAVE_CUT,body.global_position.y-CUT_BELOW)
	check(sprite.layers==0,"a creature that left the group is still cut by its ground")
	_all_off()
	check(sprite.layers==1,"and comes back with the views off")
	shot.queue_free()
	body.queue_free()
	numbers.queue_free()
	target.queue_free()
	await process_frame
