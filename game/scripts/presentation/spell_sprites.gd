class_name SpellSprites
extends Node3D
## The spells' effect clips in the world (spells v1, package 3:
## Documentation/plan/spells.md §5, docs/pipeline/README.md "Spell effects"):
## a bolt's launch burst at the hand, the puffs of its trail set down along
## its way, its half-transparent aura just behind the core, its impact and
## ground mark where it breaks, and Erdstoß's spike clusters. Each is a clip
## of a creature-format library (FragmentMob's frames, asked for ahead
## through CreatureFrameLoader by the spell's kind) played once on a pooled
## sprite; a library that is not loaded shows nothing (presentation only,
## never a stall, never a hit decided here). One per world (`of`): it
## processes on its own, so a panel or a mode change does not freeze a bolt's
## aura, and it goes with its world.
##
## Pattern (GodotPrompter particles-vfx): pooled AnimatedSprite3D flipbooks.
## Rejected: GPUParticles flipbooks (the game's one particle engine is
## PixelParticles; GPU particles need their own warm-up in the Compatibility
## renderer). The frames carry their own tones and light, so they are drawn
## unshaded like the bolt's core (dr_fx_spell_sprite, with the sprite depth
## rule); a library with fire_heats (the flame's) wears the flame elemental's
## fire pair instead: unlit heats that flicker, see-through rims (user
## 2026-10-17: the flame's mark burns like the elemental's ground fire).
## Every sprite goes with the cave and home cuts and the Riss-Sog as a
## whole by the ground under it (CutawayPieces; user 2026-10-16: everything
## drawn in the world goes with the views).
##
## Each pooled sprite has a FrameReader (the creatures' one texel reader):
## every pass it wears (plain, fire pair, aura) is handed the frame shown,
## a single frame or a cell of a released library's sheet pages alike. A
## library read from its sheets plays only on a chain whose every pass reads
## through it (LookContract.chain_errors; fails closed, noted once).

## How a clip takes its depth (dr_fx_spell_sprite's depth_mode): standing in
## the air, rising from the ground (sorts at its base), lying on the ground.
enum Depth {UPRIGHT, GROUNDED, FLAT}

const SHADER := preload("res://art/shaders/fx/dr_fx_spell_sprite.gdshader")
## A bolt's aura: the same clip shader, blended at its sprite's modulate alpha.
const AURA_SHADER := preload("res://art/shaders/fx/dr_fx_spell_aura.gdshader")
const NODE_NAME := "SpellSprites"
## At most this many sprites at once. A puff that finds none is left out;
## an impact, a mark or a spike takes the oldest puff's sprite.
const MAX_SPRITES := 96
## Every pooled sprite's own scale (upright rows, CardinalFacing); a sprite
## comes back to it whatever its borrower made of it.
const REST_SCALE := CardinalFacing.UPRIGHT_SCALE
## The effects stand on their anchor with no body round it (dr_sprite_depth).
const DEPTH_RADIUS := 0.0
## What the ground is for an impact, a mark or a spike, and how far above
## the point asked the probe starts (a break right on the ground).
const GROUND_MASK := SpellQueries.SOLID_MASK
const GROUND_LIFT_M := 0.05
## A flung clip (Glutatem's balls) hops up FLING_LIFT_MPS (m/s) and falls by
## FLING_GRAVITY (m/s²) to the ground under its way, then rolls on it, up and
## down its slope, the ground looked for from FLING_PROBE_ABOVE_M over it
## (user 2026-10-24: they fall and roll).
const FLING_GRAVITY := 9.0
const FLING_LIFT_MPS := 0.6
const FLING_PROBE_ABOVE_M := 0.6
## How far under a clip in the air (a puff, a fire ball, the tongue) its
## ground is looked for (m); none that near, it goes with its own place.
const FOOT_BELOW_M := 3.0
## The world's beat (ms): a burning mark burns over its leading poses of one
## beat each, before its first held pose.
const BEAT_MS := 100
## The light of a burning mark (range m, energy, height; what glows gives
## real light).
const BURN_LIGHT_RANGE := 2.0
const BURN_LIGHT_ENERGY := 0.8
const BURN_LIGHT_HEIGHT := 0.3
## Meta keys of a pooled sprite: its plain material, its fire pair, its aura
## material, its light, its frame reader.
const PLAIN_META := &"spell_plain"
const FIRE_META := &"spell_fire"
const AURA_META := &"spell_aura"
const LIGHT_META := &"spell_light"
const READER_META := &"spell_reader"

var loader: CreatureFrameLoader
var _free: Array[AnimatedSprite3D] = []
var _made := 0
## Puffs playing, oldest first (the first given up when the pool is full).
var _puffs: Array[AnimatedSprite3D] = []
## Clips that start later: {in, root, clip, at, toward, depth, essential}.
var _waiting: Array[Dictionary] = []
var _bolt_trail: BoltTrailFx
## Read-through view of follows for presentation tests.
var _bolts: Array[Dictionary]:
	get: return _bolt_trail._bolts if _bolt_trail!=null else []
## Burning marks' lights: {light, left}.
var _burns: Array[Dictionary] = []
## Clips moving along the ground (Glutatem's fire balls, feel pass 2): {sprite,
## from, heading, start, reach, travel, power, age}.
var _flung: Array[Dictionary] = []
## Whether its clips held their picture last frame (PictureHold).
var _held := false
## Libraries noted as not showable from their sheets (one warning each).
var _refused := {}

## The one of `world` (made on first use), reading libraries through
## `frame_loader`; null without a world.
static func of(world: Node3D, frame_loader: CreatureFrameLoader) -> SpellSprites:
	if world==null: return null
	var found := world.get_node_or_null(NODE_NAME) as SpellSprites
	if found==null:
		found = SpellSprites.new()
		found.name = NODE_NAME
		world.add_child(found)
	found.loader = frame_loader
	return found

## Plays `clip` of the library `root` once with its pivot at `at`, facing
## `toward`, with `depth`; `delay` seconds later when given. A clip that is
## not `essential` (a puff) is left out when the pool is full. False when it
## cannot play (its library not loaded, the clip missing, no sprite).
func play(root: String, clip: String, at: Vector3, toward: Vector3, depth: Depth, essential: bool = true, delay: float = 0.0) -> bool:
	if delay>0.0:
		if not _ready_clip(root,clip,toward): return false
		_waiting.append({"in":delay,"root":root,"clip":clip,"at":at,"toward":toward,"depth":depth,"essential":essential})
		return true
	return start_clip(root,clip,at,toward,depth,essential,false)!=null

## Sends `bolt` off (just fired along `heading`, its look the library
## `root`) and follows it until it breaks: its launch burst where it leaves
## the hand, its aura just behind the core, a puff of its trail every
## trail_step_m of its way, the forms in turn (user 2026-10-17), and where it
## breaks the impact and mark of the library `impact_root` on the ground
## below, when the ground lies near (over a gorge only its particles show).
func follow(bolt: MobProjectile, root: String, impact_root: String, heading: Vector3) -> void:
	_trails().follow(bolt,root,impact_root,heading)

## The ground's height under `at` between `above` over it and `below` under
## it (m), or NAN where there is none.
func ground_at(at: Vector3, above: float, below: float) -> float:
	if not is_inside_tree(): return NAN
	return SpellQueries.new(get_world_3d()).ground_under(at,above,below)

## Sprites playing now (tests, the count run).
func playing() -> int:
	return _made-_free.size()

## Its world goes: every follow lets go of its bolt and handler (an entry
## and its handler hold each other), nothing waits any more.
func _exit_tree() -> void:
	if _bolt_trail!=null: _bolt_trail.clear()
	_waiting.clear()
	_flung.clear()
	for burn: Dictionary in _burns.duplicate(): _end_burn(burn)

func _process(delta: float) -> void:
	# A strong hit's picture holds in co-op (PictureHold): the clips stand on
	# their frames and what waits, burns or falls stands still; the bolts it
	# follows fly on (the game runs on).
	var step := 0.0 if _hold_picture() else delta
	for wait: Dictionary in _waiting.duplicate():
		wait.in = float(wait.in)-step
		if float(wait.in)>0.0: continue
		_waiting.erase(wait)
		start_clip(str(wait.root),str(wait.clip),wait.at,wait.toward,wait.depth,bool(wait.essential),false)
	if _bolt_trail!=null: _bolt_trail.tick()
	for burn: Dictionary in _burns.duplicate():
		burn.left = float(burn.left)-step
		if float(burn.left)<=0.0 or not is_instance_valid(burn.light): _end_burn(burn)
	_move_flung(step)

## Whether a strong hit's picture holds now (PictureHold): every clip stands
## on its frame meanwhile (its sprite does not process) and plays on after.
func _hold_picture() -> bool:
	var held := PictureHold.held(self)
	if held or _held:
		var mode := Node.PROCESS_MODE_DISABLED if held else Node.PROCESS_MODE_INHERIT
		for child: Node in get_children():
			if child is AnimatedSprite3D: child.process_mode = mode
	_held = held
	return held

## The `runtime` table of the loaded library `root` ({} while it is not loaded).
func runtime_of(root: String) -> Dictionary:
	var library := library_of(root)
	return library.data.get("runtime",{}) if not library.is_empty() else {}

## Plays `clip` of `root` once from `from` along `heading` (on the ground
## plane): it stands `start` m out at first and eases out to `reach` m over
## `travel` s (the share of its way 1 - (1 - t)^`power`), drawn in the octant
## of its own heading; from `from`'s height it falls to the ground under its
## way and rolls on it, its pivot `rest` m over the ground; a puff (left out
## when the pool is full). False when it cannot play.
func fling(root: String, clip: String, from: Vector3, heading: Vector3, start: float, reach: float, travel: float, power: float, rest: float = 0.0) -> bool:
	var flat := Vector3(heading.x,0.0,heading.z)
	if flat.length_squared()<0.000001: return false
	flat = flat.normalized()
	var sprite := start_clip(root,clip,from+flat*start,flat,Depth.UPRIGHT,false,false)
	if sprite==null: return false
	_flung.append({"sprite":sprite,"from":from,"heading":flat,"start":start,"reach":reach,"travel":maxf(travel,0.001),"power":power,"age":0.0,
		"rest":rest,"y":from.y,"rise":FLING_LIFT_MPS})
	return true

## Starts the looping `clip` of `root` at `at` facing `toward` and hands its
## sprite over (null when it cannot play): `steer` moves and turns it,
## `let_go` gives it back.
func loop(root: String, clip: String, at: Vector3, toward: Vector3) -> AnimatedSprite3D:
	return start_clip(root,clip,at,toward,Depth.UPRIGHT,true,false)

## A looping `sprite` playing `clip` stands at `at`, facing `toward` (its
## octant's animation, its frame kept).
func steer(sprite: AnimatedSprite3D, clip: String, at: Vector3, toward: Vector3) -> void:
	if not is_instance_valid(sprite) or not sprite.visible: return
	sprite.global_position = at
	stand(sprite,at,Depth.UPRIGHT)
	var animation := _animation(clip,toward)
	if sprite.animation==animation or sprite.sprite_frames==null or not sprite.sprite_frames.has_animation(animation): return
	var frame := sprite.frame
	sprite.play(animation)
	sprite.frame = mini(frame,sprite.sprite_frames.get_frame_count(animation)-1)

## A looping sprite goes back to the pool.
func let_go(sprite: AnimatedSprite3D) -> void:
	_give_back(sprite)

func _move_flung(delta: float) -> void:
	for entry: Dictionary in _flung.duplicate():
		var sprite: AnimatedSprite3D = entry.sprite
		if not is_instance_valid(sprite) or not sprite.visible:
			_flung.erase(entry)
			continue
		entry.age = float(entry.age)+delta
		var share := 1.0-pow(1.0-minf(float(entry.age)/float(entry.travel),1.0),float(entry.power))
		var way := (entry.from as Vector3)+(entry.heading as Vector3)*lerpf(float(entry.start),float(entry.reach),share)
		# It falls, and on the ground it rolls up and down the slope under it.
		entry.rise = float(entry.rise)-FLING_GRAVITY*delta
		var height := float(entry.y)+float(entry.rise)*delta
		var ground := ground_at(Vector3(way.x,maxf(height,float(entry.y)),way.z),FLING_PROBE_ABOVE_M,FOOT_BELOW_M)
		if not is_nan(ground) and height<=ground+float(entry.rest):
			height = ground+float(entry.rest)
			entry.rise = 0.0
		entry.y = height
		sprite.global_position = Vector3(way.x,height,way.z)
		stand(sprite,sprite.global_position,Depth.UPRIGHT)

func start_clip(root: String, clip: String, at: Vector3, toward: Vector3, depth: Depth, essential: bool, see_through: bool) -> AnimatedSprite3D:
	if not _ready_clip(root,clip,toward): return null
	var library := library_of(root)
	var data: Dictionary = library.data
	var sprite := _take(essential)
	if sprite==null: return null
	var runtime: Dictionary = data.get("runtime",{})
	var head: ShaderMaterial
	if see_through:
		head = _aura_material(sprite,float(data.pixel_size))
	elif runtime.has(CreatureLookProfile.FIRE_HEATS_KEY):
		head = _fire_material(sprite,runtime,depth,float(data.pixel_size))
	else:
		head = _plain_material(sprite,depth,float(data.pixel_size))
	if not shows(root,library,head):
		_free.append(sprite)
		return null
	var frame_size: Array = data.frame_size
	var pivot: Array = data.pivot
	sprite.sprite_frames = library.frames
	sprite.pixel_size = float(data.pixel_size)
	sprite.offset = Vector2(-float(pivot[0]),-(float(frame_size[1])-float(pivot[1])))
	sprite.global_position = at
	sprite.modulate = Color.WHITE
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED if see_through else SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.material_override = head
	_read_with(sprite,head)
	stand(sprite,at,depth)
	sprite.visible = true
	sprite.play(_animation(clip,toward))
	_reader(sprite).refresh()
	if not essential: _puffs.append(sprite)
	if clip==str(runtime.get("mark_clip","")) and runtime.has(CreatureLookProfile.FIRE_HEATS_KEY): _burn(sprite,data,clip)
	return sprite

## The ground `sprite` at `at` goes with in the views: a clip on the ground
## its own place, one in the air the ground under it. CutawayPieces hides it
## whole by that ground (also the aura and the fire pair, which have no cut of
## their own); a plain clip's shader also thins it on the views' rasters.
func stand(sprite: AnimatedSprite3D, at: Vector3, depth: Depth) -> void:
	var foot := at
	if depth==Depth.UPRIGHT:
		var ground := ground_at(at,GROUND_LIFT_M,FOOT_BELOW_M)
		if not is_nan(ground): foot.y = ground
	CutawayPieces.follow(sprite)
	CutawayPieces.place(sprite,foot)
	var material := sprite.material_override as ShaderMaterial
	if material!=null and material.shader in [SHADER,AURA_SHADER]: material.set_shader_parameter("piece_foot",foot)

## Whether `clip` of `root` can play facing `toward` now.
func _ready_clip(root: String, clip: String, toward: Vector3) -> bool:
	var library := library_of(root)
	if library.is_empty(): return false
	var data: Dictionary = library.data
	if not (data.get("frame_size") is Array and data.get("pivot") is Array and data.has("pixel_size")): return false
	return (library.frames as SpriteFrames).has_animation(_animation(clip,toward))

func _animation(clip: String, toward: Vector3) -> String:
	return clip+"_"+OctantFacing.from_world(Vector3(toward.x,0.0,toward.z),"south")

## The loaded library of `root` ({frames, data}), or {} while it is not
## loaded (never built here on the main thread ahead of its request).
func library_of(root: String) -> Dictionary:
	if root.is_empty() or loader==null or not loader.loaded(root) or loader.failed(root): return {}
	var library: Dictionary = Creature.library_of(root)
	return library if library.get("frames") is SpriteFrames and library.get("data") is Dictionary else {}

## A free sprite, a new one while the pool is below its size, or for an
## `essential` clip the oldest puff's; null when there is none.
func _take(essential: bool) -> AnimatedSprite3D:
	if not _free.is_empty(): return _free.pop_back()
	if _made<MAX_SPRITES: return _make()
	if essential and not _puffs.is_empty():
		_give_back(_puffs.front())
		return _free.pop_back()
	return null

func _make() -> AnimatedSprite3D:
	var sprite := AnimatedSprite3D.new()
	sprite.top_level = true
	sprite.centered = false
	sprite.scale = REST_SCALE
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.shaded = false
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.visible = false
	add_child(sprite)
	sprite.set_meta(READER_META,FrameReader.attach(sprite))
	sprite.animation_finished.connect(_give_back.bind(sprite))
	_made += 1
	return sprite

func _give_back(sprite: AnimatedSprite3D) -> void:
	if not is_instance_valid(sprite) or not sprite.visible: return
	sprite.stop()
	sprite.visible = false
	sprite.scale = REST_SCALE
	# A resting sprite keeps no library alive (CreatureLibraries may let it go).
	sprite.sprite_frames = null
	for material: ShaderMaterial in _passes_of(sprite):
		material.set_shader_parameter("frame_texture",null)
		material.set_shader_parameter("frame_reader",false)
	_puffs.erase(sprite)
	for entry: Dictionary in _flung.duplicate():
		if entry.sprite==sprite: _flung.erase(entry)
	for burn: Dictionary in _burns.duplicate():
		if burn.light==_meta(sprite,LIGHT_META): _end_burn(burn)
	_free.append(sprite)

## A pooled sprite's material or light kept under `key`, or null (get_meta
## with a null default reports a missing key as an error).
func _meta(sprite: AnimatedSprite3D, key: StringName) -> Variant:
	return sprite.get_meta(key) if sprite.has_meta(key) else null

## Whether `library` (of `root`) can be shown on the chain from `head`: a
## library read from its sheet pages only on a chain whose every pass reads
## through dr_frame_texel (fails closed, noted once per library).
func shows(root: String, library: Dictionary, head: Material) -> bool:
	if int(library.get("backend",LookContract.Backend.FRAMES))!=LookContract.Backend.SHEETS: return true
	var errors := LookContract.chain_errors(head)
	if errors.is_empty(): return true
	if not _refused.has(root):
		_refused[root] = true
		push_warning("SpellSprites: %s cannot show its sheets (%s)" % [root,", ".join(errors)])
	return false

## The frame reader of a pooled sprite.
func _reader(sprite: AnimatedSprite3D) -> FrameReader:
	return _meta(sprite,READER_META)

## `sprite`'s reader hands the frame shown to the passes from `head` only
## (each at once with the frame shown now); a pass it wore before is no
## longer handed frames.
func _read_with(sprite: AnimatedSprite3D, head: ShaderMaterial) -> void:
	var reader := _reader(sprite)
	var chain: Array[ShaderMaterial] = []
	var material := head
	while material!=null:
		chain.append(material)
		material = material.next_pass as ShaderMaterial
	for owned: ShaderMaterial in _passes_of(sprite):
		if not owned in chain: reader.remove(owned)
	for pass_material: ShaderMaterial in chain: reader.add(pass_material)

## Every pass `sprite` owns: its plain material, its fire pair, its aura.
func _passes_of(sprite: AnimatedSprite3D) -> Array[ShaderMaterial]:
	var passes: Array[ShaderMaterial] = []
	for key: StringName in [PLAIN_META,FIRE_META,AURA_META]:
		var material: ShaderMaterial = _meta(sprite,key)
		while material!=null:
			passes.append(material)
			material = material.next_pass as ShaderMaterial
	return passes

func _plain_material(sprite: AnimatedSprite3D, depth: Depth, pixel_size: float) -> ShaderMaterial:
	var material: ShaderMaterial = _meta(sprite,PLAIN_META)
	if material==null:
		material = ShaderMaterial.new()
		material.shader = SHADER
		sprite.set_meta(PLAIN_META,material)
	_set_depth(material,depth,pixel_size)
	material.set_shader_parameter("depth_mode",int(depth))
	return material

## A bolt's aura: the clip shader blended at the sprite's modulate alpha
## (its sprite's own material cannot draw a sheet's frame, which has no
## texture of its own), upright.
func _aura_material(sprite: AnimatedSprite3D, pixel_size: float) -> ShaderMaterial:
	var material: ShaderMaterial = _meta(sprite,AURA_META)
	if material==null:
		material = ShaderMaterial.new()
		material.shader = AURA_SHADER
		sprite.set_meta(AURA_META,material)
	_set_depth(material,Depth.UPRIGHT,pixel_size)
	material.set_shader_parameter("depth_mode",int(Depth.UPRIGHT))
	return material

## The flame elemental's fire pair (CreatureLookProfile: the lit pass with its
## see-through rims in a blended pass after it) in the library's heats.
func _fire_material(sprite: AnimatedSprite3D, runtime: Dictionary, depth: Depth, pixel_size: float) -> ShaderMaterial:
	var lit: ShaderMaterial = _meta(sprite,FIRE_META)
	if lit==null:
		lit = ShaderMaterial.new()
		lit.shader = CreatureLookProfile.FIRE_SHADER
		var fringe := ShaderMaterial.new()
		fringe.shader = CreatureLookProfile.FIRE_FRINGE_SHADER
		lit.next_pass = fringe
		sprite.set_meta(FIRE_META,lit)
	var heats := PackedVector3Array()
	for heat: Variant in runtime[CreatureLookProfile.FIRE_HEATS_KEY]:
		if heat is Array and (heat as Array).size()>=3: heats.append(Vector3(heat[0],heat[1],heat[2]))
	var count := mini(heats.size(),CreatureLookProfile.FIRE_SHADER_HEATS)
	var hottest := heats[count-1] if count>0 else Vector3.ZERO
	heats.resize(CreatureLookProfile.FIRE_SHADER_HEATS)
	for material: ShaderMaterial in [lit,lit.next_pass]:
		material.set_shader_parameter("fire_count",count)
		material.set_shader_parameter("fire_heats",heats)
		material.set_shader_parameter("fire_glow",float(runtime.get("fire_glow",1.0)))
		material.set_shader_parameter("fire_fringe",true)
		# The hottest heat is the glowing heart (dr_creature_fire_glow).
		material.set_shader_parameter("crack_colour",hottest)
		material.set_shader_parameter("ground_depth",depth==Depth.GROUNDED)
		material.set_shader_parameter("flat_depth",depth==Depth.FLAT)
		_set_depth(material,depth,pixel_size)
	return lit

func _set_depth(material: ShaderMaterial, depth: Depth, pixel_size: float) -> void:
	material.set_shader_parameter("depth_radius",DEPTH_RADIUS)
	material.set_shader_parameter("depth_bias",CreatureLookProfile.LAYERED_FX_BIAS if depth!=Depth.UPRIGHT else 0.0)
	material.set_shader_parameter("column_scan",CreatureLookProfile.LAYERED_FX_SCAN if depth==Depth.GROUNDED else 0)
	material.set_shader_parameter("texel_world",CardinalFacing.upright_metres(1.0,pixel_size))

## A burning mark gives light while it burns: its leading poses of one beat.
func _burn(sprite: AnimatedSprite3D, data: Dictionary, clip: String) -> void:
	var timing: Array = data.get("timing_ms",{}).get(clip,[])
	var beats := 0
	while beats<timing.size() and int(timing[beats])==BEAT_MS: beats += 1
	if beats==0: return
	var light: OmniLight3D = _meta(sprite,LIGHT_META)
	if light==null:
		light = OmniLight3D.new()
		light.omni_range = BURN_LIGHT_RANGE
		light.shadow_enabled = false
		light.position = Vector3.UP*BURN_LIGHT_HEIGHT
		sprite.add_child(light)
		sprite.set_meta(LIGHT_META,light)
	light.light_color = RiftFx.style(str(data.get("element",""))).mid
	EffectLights.want(light,BURN_LIGHT_ENERGY)
	_burns.append({"light":light,"left":beats*BEAT_MS/1000.0})

func _end_burn(burn: Dictionary) -> void:
	_burns.erase(burn)
	if is_instance_valid(burn.light): EffectLights.want(burn.light,0.0)

## The world keeps one bolt follower beside its existing sprite pool.
func _trails() -> BoltTrailFx:
	if _bolt_trail==null: _bolt_trail = BoltTrailFx.new(self)
	return _bolt_trail
