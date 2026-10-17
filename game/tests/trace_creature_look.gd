extends SceneTree
## Golden trace of the look switch (Documentation/plan/creature-architecture.md
## section 4; the look part's package 1): every fragment kind and the things
## they fling run the same scenarios twice in one process, first with their
## old look (CreatureLook.legacy), then with CreatureLook, and every tick of
## both runs must be the same.
##
## A tick records each creature's body (position, velocity, state and its
## time, the clip, the sprite's animation, frame, progress, playing and
## speed, the facing, the random state, health, altitude, the contact's air
## and lift, the walker's clip), what is drawn (the sprite's lift, offset,
## size, scale and visibility, the shadow twin's frame and transform, the
## contact shadow's transform), the look's values (glow colour and strength,
## tint, key ramp, depth radius, halo) and, in order, every event: blows
## dealt (TraceImpacts), signals, things flung and where they fly and break.
## A uniform never set counts as the shader's default; the crack pass's texel
## size only with its ground depth on (an FX layer's), the only use it has.
## The frame a material is handed is not compared: the old look handed it in
## the owner's _process, a render frame after the sprite's own clock moved on
## (the sprite is the owner's child); CreatureLook hands it on the sprite's
## signal. Instead each tick checks that CreatureLook's body pass holds the
## frame the sprite shows, and counts the ticks the old look lagged.
##
## Scenarios (a fixed seed each, scripted player positions): a calm spell, a
## fight with the player circling close, a player's blow that interrupts, a
## blow from another creature (a flinch), death and the corpse; two of a kind
## near each other (a group); the Glimmfalter as a swarm of six; each thing
## flung, one of them launched again mid-flight (pooling).
## Not covered here: lava and falls (no world), a rock splinter's ground ramp
## (no Footfalls), the loader's threaded life (test_creature_frame_loader);
## both looks build their library with the one builder (its equality with the
## old recipe is test_creature_look_contract's).
## Headless, at a fixed step (the sprites' clocks run on the process delta):
## Godot --headless --fixed-fps 60 --path game --script res://tests/trace_creature_look.gd [-- --kind=<character>]
## `--dump=<folder>` writes both runs of each kind there (<kind>_old.txt, <kind>_look.txt).
## Exits 1 on a difference or without --fixed-fps.

## Blows are recorded, not dealt (no world): the same for both looks.
class TraceImpacts extends WorldImpacts:
	var log: Array[String] = []
	func strike(blow: Dictionary) -> Dictionary:
		log.append("blow %s %s dmg=%s el=%s push=%s player=%s reach=%s" % [str(blow.get("name","")),str(blow.get("at",Vector3.ZERO)),str(blow.get("damage",0.0)),
			str(blow.get("element","")),str(blow.get("push",0.0)),str(blow.get("player",false)),str(blow.get("reach",0.0))])
		return {}

const SECONDS := 9.0
const HIT_AT := 2.0
const FLINCH_AT := 3.0
const DEATH_AT := 6.0
const HIT_DAMAGE := 6.0
const HIT_PUSH := 2.0
## The player circles this close round the first creature (m) at this speed (rad/s).
const CIRCLE_M := 1.6
const CIRCLE_RATE := 0.9
const SWARM := 6
## The tick a flung shard is launched again mid-flight (pooling).
const RELAUNCH_TICK := 12

var impacts: TraceImpacts
var foe: CharacterBody3D
var other: Node3D
var failures: PackedStringArray = []
var lagged := 0
var unhanded := 0
var relaunched: MobProjectile

func _initialize() -> void:
	call_deferred("run")

func _ground(x: float, z: float, _from_y: float = 0.0) -> Dictionary:
	return {"position":Vector3(x,0.0,z),"normal":Vector3.UP}

## The kinds traced with two individuals each (the Glimmfalter as a swarm, the things flung on their own).
const KINDS: Array[String] = ["glutkaefer","kieselmolch","eisschnepfe","erzknacker","hohlspinne"]

## An individual of `kind` for a scenario.
func _make(kind: String, index: int) -> FragmentMob:
	match kind:
		"glutkaefer": return _mob(Glutkaefer.new(),kind,"flame",Glutkaefer.MAX_HEALTH,"hostile",index)
		"kieselmolch": return _mob(Kieselmolch.new(),kind,"earth",Kieselmolch.MAX_HEALTH,"wild",index)
		"eisschnepfe": return _mob(Eisschnepfe.new(),kind,"frost",Eisschnepfe.MAX_HEALTH,"hostile",index)
		"erzknacker":
			var beetle := Erzknacker.new()
			beetle.ore = CaveFinds.SILVER
			return _mob(beetle,kind,Erzknacker.ELEMENT,Erzknacker.MAX_HEALTH,"wild",index)
		"hohlspinne":
			var spider := Hohlspinne.new()
			spider.lurk = Hohlspinne.LURK_WALL if index==0 else ""
			return _mob(spider,kind,"moon",Hohlspinne.MAX_HEALTH,"hostile",index)
	return null

func _mob(mob: FragmentMob, kind: String, element: String, health: float, faction: String, index: int) -> FragmentMob:
	var at := Vector3(float(index)*1.2,0.0,float(index)*0.7)
	mob.configure(Entity.create("trace@%s%d" % [kind,index],kind,1,element,faction,health),foe,_ground,7+index*7919,at,1.0+0.1*index)
	mob.position = at
	root.add_child(mob)
	return mob

## The Glimmfalter swarm (its moths need their swarm before they enter).
func _swarm() -> Array[FragmentMob]:
	var data: Dictionary = FragmentMob._library(Glimmfalter.DATA_ROOT).data
	var swarm := GlimmfalterSwarm.new([Vector3.ZERO,Vector3(3.0,0.0,0.0)],3,float(data.runtime.pace_mps[Glimmfalter.FLUTTER]))
	var moths: Array[FragmentMob] = []
	for index in range(SWARM):
		var moth := Glimmfalter.new()
		moth.swarm = swarm
		moth.index = index
		moth.configure(Entity.create("trace@falter%d" % index,"glimmfalter",1,"moon","wild",Glimmfalter.MAX_HEALTH),foe,_ground,13+index*7919,swarm.place(index,SWARM),1.0)
		moth.position = moth.home
		root.add_child(moth)
		swarm.join(moth)
		moths.append(moth)
	swarm.timer = 1.0
	return moths

## What it flings is made as FragmentSpawner makes it (to its target on the flat ground).
func _makers(mob: FragmentMob, log: Array[String]) -> void:
	if mob is Eisschnepfe: (mob as Eisschnepfe).shards_flung.connect(_shards.bind(log))
	if mob is Erzknacker: (mob as Erzknacker).splinters_flung.connect(_splinters.bind(log))
	if mob is Hohlspinne: (mob as Hohlspinne).lump_thrown.connect(_lump.bind(log))
	if mob is Glutkaefer: (mob as Glutkaefer).spat.connect(_spat.bind(log))
	mob.defeated.connect(_defeated.bind(log))

func _shards(by: Eisschnepfe, from: Vector3, targets: Array[Vector3], log: Array[String]) -> void:
	log.append("flung shards %s %s" % [str(from),str(targets)])
	for target: Vector3 in targets:
		var shard := IceShard.new()
		root.add_child(shard)
		shard.launch(by,from,target,Eisschnepfe.SHARD_DAMAGE*by.size_factor,[],str(by.entity.archetype_id),by.size_factor)

func _splinters(by: Erzknacker, from: Vector3, targets: Array[Vector3], log: Array[String]) -> void:
	log.append("flung splinters %s %s" % [str(from),str(targets)])
	for index in range(targets.size()):
		var splinter := RockSplinter.new()
		splinter.form(index)
		root.add_child(splinter)
		splinter.launch(by,from,targets[index],Erzknacker.SPLINTER_DAMAGE*by.size_factor,[],str(by.entity.archetype_id),by.size_factor)

func _lump(by: Hohlspinne, from: Vector3, target: Vector3, log: Array[String]) -> void:
	log.append("flung lump %s %s" % [str(from),str(target)])
	var lump := WebLump.new()
	root.add_child(lump)
	lump.launch(by,from,target,WebLump.DAMAGE*by.size_factor,WebLump.caught(),str(by.entity.archetype_id),by.size_factor)

func _spat(_by: Glutkaefer, at: Vector3, log: Array[String]) -> void:
	log.append("spat %s" % str(at))

func _defeated(by: FragmentMob, log: Array[String]) -> void:
	log.append("defeated %s" % by.entity.entity_id)

## One GelLump flung by nobody (the Slime's maker, MobDirector._on_slime_spat): its look and flight.
func _gel_lump() -> MobProjectile:
	var lump := GelLump.new()
	lump.tint = Entity.ELEMENT_TINTS.get("frost",Color.WHITE)
	lump.element = "frost"
	root.add_child(lump)
	lump.launch(null,Vector3(0.0,0.6,0.0),Vector3(3.0,0.0,1.0),4.0,[],"slime",1.2)
	return lump

func _material_line(material: ShaderMaterial) -> String:
	if material==null: return "none"
	var keys := ["crack_colour","crack_glow","element_tint","depth_radius","swap_count","swap_glow","swap_from","swap_to","halo_radius","texel_size","ramp_lo","ramp_hi"]
	var values := PackedStringArray()
	for key: String in keys:
		if not FrameReader.takes(material.shader,key): continue
		# The crack pass reads its texel size only for an FX layer's ground depth.
		if key=="texel_size" and FrameReader.takes(material.shader,"ground_depth") and material.get_shader_parameter("ground_depth")!=true: continue
		# A value never set is the shader's default.
		var value: Variant = material.get_shader_parameter(key)
		if value==null: value = RenderingServer.shader_get_parameter_default(material.shader.get_rid(),key)
		values.append("%s=%s" % [key,str(value)])
	return " ".join(values)

## The body pass of a creature's sprite and its halo, whichever look it wears.
static func _passes(sprite: AnimatedSprite3D) -> Array[ShaderMaterial]:
	var passes: Array[ShaderMaterial] = []
	var material := sprite.material_override as ShaderMaterial if sprite!=null else null
	while material!=null:
		passes.append(material)
		material = material.next_pass as ShaderMaterial
	return passes

## The frame a pass is handed is the one the sprite shows (CreatureLook), or
## the old look lags a frame.
func _handed(sprite: AnimatedSprite3D, on_look: bool) -> void:
	var shown := FrameReader.shown_by(sprite)
	if shown==null: return
	for material: ShaderMaterial in _passes(sprite):
		var handed: Variant = material.get_shader_parameter("frame_texture")
		if handed==shown: continue
		if on_look: unhanded += 1
		else: lagged += 1

func _sprite_line(sprite: AnimatedSprite3D) -> String:
	if sprite==null: return "no sprite"
	return "anim=%s frame=%d progress=%s playing=%s speed=%s pos=%s offset=%s px=%s scale=%s visible=%s look=[%s]" % [sprite.animation,sprite.frame,str(sprite.frame_progress),
		str(sprite.is_playing()),str(sprite.speed_scale),str(sprite.position),str(sprite.offset),str(sprite.pixel_size),str(sprite.scale),str(sprite.visible),
		" | ".join(PackedStringArray(_passes(sprite).map(_material_line)))]

func _mob_line(mob: FragmentMob) -> String:
	var line := "%s p=%s v=%s state=%s t=%s clip=%s facing=%s rng=%d hp=%s alt=%s air=%d lift=%s walk=%s %s" % [mob.entity.entity_id,str(mob.global_position),str(mob.velocity),mob.state,
		str(mob.state_time),mob.shown_clip(),mob.facing,mob.rng_state,str(mob.entity.health),str(mob.altitude),mob.contact.air if mob.contact!=null else -1,
		str(mob.contact.lift()) if mob.contact!=null else "-",mob.walker.clip if mob.walker!=null else "-",_sprite_line(mob.visual)]
	if is_instance_valid(mob.sun_shadow): line += " twin=%s/%d %s %s" % [mob.sun_shadow.animation,mob.sun_shadow.frame,str(mob.sun_shadow.transform),str(mob.sun_shadow.visible)]
	if is_instance_valid(mob.contact_shadow): line += " contact=%s %s" % [str(mob.contact_shadow.transform),str(mob.contact_shadow.visible)]
	return line

func _flung_line(thing: MobProjectile) -> String:
	return "%s p=%s age=%s clip=%s %s" % [thing.get_script().get_global_name(),str(thing.global_position),str(thing.age),thing.clip,_sprite_line(thing.visual)]

## One scenario with one look: every tick's lines.
func _scenario(kind: String, legacy: bool) -> Array[String]:
	CreatureLook.legacy = legacy
	var log: Array[String] = []
	impacts.log = log
	relaunched = null
	foe.global_position = Vector3(6.0,0.0,0.0)
	var mobs: Array[FragmentMob] = []
	if kind=="glimmfalter": mobs = _swarm()
	elif kind=="projectiles": pass
	else:
		mobs.append(_make(kind,0))
		mobs.append(_make(kind,1))
	for mob: FragmentMob in mobs: _makers(mob,log)
	var flung: Array[MobProjectile] = []
	var watch := func(node: Node) -> void: if node is MobProjectile: flung.append(node)
	node_added.connect(watch)
	if kind=="projectiles":
		flung.append(_gel_lump())
		var target := Vector3(2.0,0.0,2.0)
		var shard := IceShard.new()
		root.add_child(shard)
		shard.launch(null,Vector3(0.0,1.0,0.0),target,3.0,[],"eisschnepfe",1.1)
		relaunched = shard
		var splinter := RockSplinter.new()
		splinter.form(2)
		root.add_child(splinter)
		splinter.launch(null,Vector3(0.0,0.4,0.0),target,3.0,[],"erzknacker",0.9)
		var lump := WebLump.new()
		root.add_child(lump)
		lump.launch(null,Vector3(0.0,0.5,0.0),target,3.0,[],"hohlspinne",1.0)
	var ticks := int(SECONDS*Engine.physics_ticks_per_second)
	for tick in range(ticks):
		# A pooled one flies again on the same sprite (MobProjectile.launch reuses it).
		if tick==RELAUNCH_TICK and is_instance_valid(relaunched):
			relaunched.launch(null,Vector3(1.0,1.2,-1.0),Vector3(-2.0,0.0,1.0),3.0,[],"eisschnepfe",0.9)
			log.append("relaunched")
		var seconds := float(tick)/float(Engine.physics_ticks_per_second)
		# The player circles the first creature, closer as the fight goes on.
		if not mobs.is_empty() and is_instance_valid(mobs[0]):
			var angle := seconds*CIRCLE_RATE
			foe.global_position = mobs[0].home+Vector3(cos(angle),0.0,sin(angle))*(CIRCLE_M+maxf(0.0,4.0-seconds))
		if not mobs.is_empty() and is_instance_valid(mobs[0]) and mobs[0].alive():
			if tick==int(HIT_AT*Engine.physics_ticks_per_second): log.append("hit %s" % str(mobs[0].take_hit(HIT_DAMAGE,foe.global_position,"",HIT_PUSH,foe)))
			if tick==int(FLINCH_AT*Engine.physics_ticks_per_second): log.append("flinch %s" % str(mobs[0].take_hit(HIT_DAMAGE,other.global_position,"",HIT_PUSH,other)))
			if tick==int(DEATH_AT*Engine.physics_ticks_per_second): log.append("death %s" % str(mobs[0].take_hit(1.0e6,foe.global_position,"",HIT_PUSH,foe)))
		await physics_frame
		await process_frame
		log.append("tick %d foe=%s" % [tick,str(foe.global_position)])
		for mob: FragmentMob in mobs:
			if not is_instance_valid(mob): continue
			log.append(_mob_line(mob))
			_handed(mob.visual,mob.creature_look!=null)
		for thing: MobProjectile in flung:
			if not is_instance_valid(thing): continue
			log.append(_flung_line(thing))
			_handed(thing.visual,thing.creature_look!=null)
	node_added.disconnect(watch)
	for mob: FragmentMob in mobs:
		if is_instance_valid(mob): mob.queue_free()
	for thing: MobProjectile in flung:
		if is_instance_valid(thing): thing.queue_free()
	await process_frame
	await process_frame
	return log

func _compare(kind: String, old: Array[String], new: Array[String]) -> bool:
	var at := -1
	for index in range(mini(old.size(),new.size())):
		if old[index]!=new[index]:
			at = index
			break
	if at<0 and old.size()==new.size():
		print("TRACE %s: identical, %d lines" % [kind,old.size()])
		return true
	if at<0: at = mini(old.size(),new.size())
	print("TRACE %s: DIFFERS at line %d of %d/%d" % [kind,at,old.size(),new.size()])
	print("  old: %s" % (old[at] if at<old.size() else "<end>"))
	print("  new: %s" % (new[at] if at<new.size() else "<end>"))
	return false

func run() -> void:
	# At a fixed step every process frame takes one physics tick's time.
	await process_frame
	await process_frame
	if not is_equal_approx(root.get_process_delta_time(),1.0/float(Engine.physics_ticks_per_second)):
		print("TRACE: run with --fixed-fps 60 (the sprites' clocks run on the process delta)")
		quit(1)
		return
	impacts = TraceImpacts.new()
	impacts.add_to_group(WorldImpacts.GROUP)
	root.add_child(impacts)
	foe = CharacterBody3D.new()
	root.add_child(foe)
	impacts.player = foe
	other = Node3D.new()
	root.add_child(other)
	other.position = Vector3(-3.0,0.0,1.0)
	var only := ""
	var dump := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--kind="): only = argument.trim_prefix("--kind=")
		if argument.begins_with("--dump="): dump = argument.trim_prefix("--dump=")
	var was := CreatureLook.legacy
	var traced := 0
	for kind: String in KINDS+["glimmfalter","projectiles"]:
		if not only.is_empty() and kind!=only: continue
		traced += 1
		# Old look, CreatureLook, old look again: the third run shows what two
		# runs of one look differ by (it must be nothing).
		var old := await _scenario(kind,true)
		var new := await _scenario(kind,false)
		var again := await _scenario(kind,true)
		for pair: Array in [["old",old],["look",new]]:
			if dump.is_empty(): break
			DirAccess.make_dir_recursive_absolute(dump)
			FileAccess.open("%s/%s_%s.txt" % [dump,kind,pair[0]],FileAccess.WRITE).store_string("\n".join(PackedStringArray(pair[1])))
		if not _compare(kind+" (old look twice)",old,again): failures.append(kind+" is not deterministic")
		elif not _compare(kind,old,new): failures.append(kind)
	CreatureLook.legacy = was
	if traced==0: failures.append("no kind named %s" % only)
	print("TRACE: passes behind the sprite's frame: %d with the old look, %d with CreatureLook" % [lagged,unhanded])
	if unhanded>0: failures.append("frames not handed")
	print("TRACE_CREATURE_LOOK %s" % ("PASS" if failures.is_empty() else "FAIL: "+", ".join(failures)))
	quit(0 if failures.is_empty() else 1)
