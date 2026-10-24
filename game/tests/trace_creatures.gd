extends SceneTree
## Golden trace of the creatures across commits (Documentation/plan/
## creature-architecture.md section 4 and 7.3): a refactor without a runtime
## switch (package 2: the thin Creature base, data-driven projectiles) is
## proven by recording the same scenarios on the commit before and the one
## after and comparing the two recordings line by line.
##
## It runs the real paths where they need no world: each fragment kind is
## made, connected and placed in the order FragmentSpawner._spawn does it
## (its health bar left out), its throws go through FragmentSpawner's own
## handlers and the Slime's spit through MobDirector's, on a stub world whose
## ground queries are recorded (TraceWorld); blows are recorded, not dealt
## (TraceImpacts); at each scenario's end MobDirector.clear() runs and what is
## left is recorded.
##
## A tick records each creature's body (position, velocity, state and its
## time, clip, animation, frame, progress, playing, speed, facing, random
## state, health, altitude, the contact's air and lift, the walker's clip),
## what is drawn (lift, offset, size, scale, visibility, the shadows), its
## look's values, and in order every ground query, blow, signal, thing flung
## and where it flies and breaks.
##
## Scenarios: per fragment kind two individuals with the player circling,
## a player's blow, a blow from another creature (a flinch), death and the
## corpse; the Glimmfalter as a swarm of six; one frost Slime; and provoked,
## the throws drawn out: the Eisschnepfe's salvo, the Erzknacker's slam at its
## mined vein, the Slime's spit. The Slime's forms and sizes (package 4,
## SLIME_CASES): a magma Slime in a fight (its embers), a puddle Slime
## ducking the player's blows, a leaf Slime asleep at night and woken by a
## noise, a sun Slime and a large star Slime with their light, a small moon
## Slime, an earth Slime killed in the air; a Slime's line holds its mind,
## its body and what it shows (passes, twin, contact shadow, light).
## Not covered: lava and falls (no world), a rock splinter's ground colour
## (no Footfalls), the loader's threaded life (test_creature_frame_loader).
##
## Usage (headless, fixed step; the sprites' clocks run on the process delta):
## Godot --headless --fixed-fps 60 --path game --script res://tests/trace_creatures.gd -- --record=<file>
## Godot --headless --fixed-fps 60 --path game --script res://tests/trace_creatures.gd -- --compare=<file>
## Record twice on one commit first (A/A) to see that a recording repeats.
## Exits 1 on the first difference, or without the fixed step.
## The Elementals' cases (package 6) live in tests/trace_elementals.gd, the
## Ancients' (package 7) in tests/trace_ancients.gd.

const ElementalTrace := preload("res://tests/trace_elementals.gd")
const GroundTrace := preload("res://tests/trace_ground_effects.gd")
const AncientTrace := preload("res://tests/trace_ancients.gd")

## Blows are recorded, not dealt (no world). An Elemental's blow is answered
## as WorldImpacts answers it for the player (its reach rule; nobody else is
## hit), so its rams, volleys and splinters meet the player; an Ancient's
## blow (named by its id) is answered by the same rule.
## Each blow's other fields follow on a line of their own ("+ blow", package
## 6b). The ground effects' cases name creatures an Elemental's blow meets
## (flat, within its reach, not spared; none elsewhere).
class TraceImpacts extends WorldImpacts:
	var log: Array[String] = []
	var creatures: Array[Node3D] = []
	func strike(blow: Dictionary) -> Dictionary:
		log.append("blow %s %s dmg=%s el=%s push=%s player=%s reach=%s" % [str(blow.get("name","")),str(blow.get("at",Vector3.ZERO)),str(blow.get("damage",0.0)),
			str(blow.get("element","")),str(blow.get("push",0.0)),str(blow.get("player",false)),str(blow.get("reach",0.0))])
		log.append("+ blow src=%s attack=%s weight=%s ground=%s mobs=%s shake=%s probe=%s spare=[%s] effects=%s" % [GroundTrace.body_id(blow.get("source"),player),
			str(blow.get("attack","")),str(blow.get("weight",0.0)),str(blow.get("ground",false)),str(blow.get("mobs",true)),str(blow.get("shake",0.0)),
			str(blow.get("probe",false)),GroundTrace.ids_of(blow.get("spare",[]),player),str(blow.get("effects",[]))])
		if not str(blow.get("name","")).begins_with(ElementalTrace.BLOW_PREFIX) and not AncientTrace.CASES.has(str(blow.get("name",""))): return {}
		var hit: Array = []
		var spare: Array = blow.get("spare",[])
		var at: Vector3 = blow.get("at",Vector3.ZERO)
		for body: Node3D in creatures:
			if bool(blow.get("mobs",true)) and is_instance_valid(body) and not spare.has(body) and Vector2(body.global_position.x-at.x,body.global_position.z-at.z).length()<=float(blow.get("reach",0.0)):
				hit.append(body)
		return {"hit":hit,"player":bool(blow.get("player",true)) and is_instance_valid(player) and _reaches(blow,player,Player.BODY_RADIUS)}

## Flat ground at height 0; every query is recorded with where it started.
class TraceWorld extends GeneratedWorld:
	var log: Array[String] = []
	func terrain_ray(x: float, z: float, _actor: RID = RID(), from: float = RAY_TOP) -> Dictionary:
		log.append("ray %s %s from %s" % [str(x),str(z),str(from)])
		return {"position":Vector3(x,0.0,z),"normal":Vector3.UP}

## The player: it can sprint (a hectic player for the Moosling and the fox).
class TraceFoe extends CharacterBody3D:
	var sprint := false
	## The id the authority knows it by (the ground effects' status effects).
	var actor_id := "trace@foe"
	func sprinting() -> bool:
		return sprint

const SECONDS := 9.0
const HIT_AT := 2.0
const FLINCH_AT := 3.0
const DEATH_AT := 6.0
const HIT_DAMAGE := 6.0
const HIT_PUSH := 2.0
const CIRCLE_M := 1.6
const CIRCLE_RATE := 0.9
const SWARM := 6
const SLIME_SECONDS := 12.0
## The Slime's forms and sizes (package 4): element, size class, the clock
## (minute of the day; -1: none), the player's blows (s), a player far away
## and a noise at `noise` (s), the player's blows whenever it stands on the
## ground free to duck (`duck_hits` of them, DUCK_GAP apart, from HIT_AT), a
## camera beside it (its form's light shines only near one), a deadly blow
## the first time it is in the air after `air_death` (s).
const NIGHT_MINUTE := 0
const SLIME_CASES := {
	"slime_magma":{"element":"flame","hits":[2.0],"expect":["embers"]},
	"slime_puddle":{"element":"water","far":true,"duck_hits":8,"expect":["duck"]},
	"slime_sleep":{"element":"nature","clock":NIGHT_MINUTE,"far":true,"noise":6.0,"expect":["sleep","wake"]},
	"slime_sun":{"element":"sun","clock":SlimeHabitat.DAY_FROM+30,"camera":true,"hits":[3.0],"death":9.0,"expect":["light","lit_death"]},
	"slime_small":{"element":"moon","size":"small","hits":[2.0]},
	"slime_large":{"element":"star","size":"large","camera":true,"camera_away":8.0,"expect":["light","light_off"]},
	"slime_air_death":{"element":"earth","air_death":3.0,"expect":["air_death"]},
}
## Where the camera goes at `camera_away` (s): beyond its form light's sight.
const CAMERA_AWAY := Vector3(0.0,6.0,60.0)
const FAR_FOE := Vector3(-20.0,0.0,0.0)
const DUCK_GAP := 0.5
const CAMERA_AT := Vector3(0.0,6.0,8.0)
## The provoked scenarios (a kind's id with this suffix): how long, when the
## Erzknacker's vein is mined and the Slime chases, where the player stands.
const PROVOKED := "_provoked"
const PROVOKED_SECONDS := 14.0
const DISTURB_AT := 2.0
const FOE_SALVO := 7.5
const FOE_NEAR := 1.6
const VEIN_M := 1.2
const SPIT_SHARE := 0.4
## The bolt scenario: the old bolt's class (before it became a spec), where it
## leaves the hand, the creature it is fired at, and its shots by tick:
## [heading, element].
const OLD_BOLT := "res://scripts/entities/spells/element_bolt.gd"
const BOLT_FROM := Vector3(0.0,0.55,0.0)
const BOLT_TARGET_M := 5.0
const BOLT_SECONDS := 3.0
const BOLT_SHOTS := {5:[Vector3(1.0,0.0,0.0),"flame"],60:[Vector3(0.0,0.0,1.0),"frost"],120:[Vector3(-1.0,0.0,0.0),"water"]}
## The Moosling's and the fox's scenarios (creature-architecture.md 8.2.5):
## calm (a player who comes near and stays: trust, taming and following; the
## fox's own rests, pounces and wanders with the player far off, then near),
## provoked (a sprinting player and two blows), the juvenile fox calm. The
## fox's ground drops by STEP_DROP beyond STEP_X (its air and landing frames).
const BEASTS: Array[String] = ["moosling","moosling"+PROVOKED,"fadenfuchs","fadenfuchs"+PROVOKED,"fadenfuchs_juvenile","fadenfuchs_step"]
const BEAST_SECONDS := {"moosling":18.0,"moosling"+PROVOKED:10.0,"fadenfuchs":30.0,"fadenfuchs"+PROVOKED:20.0,"fadenfuchs_juvenile":24.0,"fadenfuchs_step":20.0}
## The step scenario's fox starts below the step, its home above it (it hops up).
const HOP_RISE := 0.5
const FOX_BELOW := Vector3(4.0,-HOP_RISE,0.0)
## The juvenile foxes' seed, and how long the second one sleeps.
const JUVENILE_SEED := 59
const FOX_SLEEP_S := 6.0
const STEP_X := 2.5
const STEP_DROP := 0.9
const MOOSLING_TAME_AT := 13.0
const FOX_FAR_M := 15.0
const FOX_NEAR_AT := 20.0
const BEAST_HITS := [2.0,4.0]
## When the sprinting player leaves the provoked fox (it comes home over the step: a hop).
const FOX_CALM_AT := 8.0
## The passes' values a beast's line records.
const BEAST_KEYS: Array[String] = ["crack_colour","crack_glow","crack_white","element_tint","depth_radius","texel_size","halo_radius","halo_strength","halo_steps"]
## The kinds traced with two individuals each.
const KINDS: Array[String] = ["glutkaefer","kieselmolch","eisschnepfe","erzknacker","hohlspinne"]

var impacts: TraceImpacts
var world: TraceWorld
var director: MobDirector
var foe: CharacterBody3D
var other: Node3D
var log: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func _ground(x: float, z: float, _from_y: float = 0.0) -> Dictionary:
	return {"position":Vector3(x,0.0,z),"normal":Vector3.UP}

## A fragment kind's individual, made and placed as FragmentSpawner._spawn does.
func _spawn(kind: String, index: int) -> FragmentMob:
	var spawner := director.fragments
	var mob: FragmentMob
	match kind:
		"glutkaefer":
			mob = Glutkaefer.new()
			(mob as Glutkaefer).spat.connect(spawner._on_spat)
		"eisschnepfe":
			mob = Eisschnepfe.new()
			mob.flung.connect(spawner._on_flung)
		"erzknacker":
			var beetle := Erzknacker.new()
			beetle.ore = CaveFinds.SILVER
			beetle.flung.connect(spawner._on_flung)
			mob = beetle
		"hohlspinne":
			var spider := Hohlspinne.new()
			spider.lurk = Hohlspinne.LURK_WALL if index==0 else ""
			spider.flung.connect(spawner._on_flung)
			mob = spider
		_: mob = Kieselmolch.new()
	var rule: Dictionary = FragmentSpawner.KINDS[kind]
	var entity_id := "trace@%s%d#0" % [kind,index]
	var size := FragmentMob.individual_size(entity_id)
	var element: String = str({"erzknacker":Erzknacker.ELEMENT,"hohlspinne":"moon"}.get(kind,AncientRegistry.fragment_element(kind)))
	var record := Entity.create(entity_id,kind,1,str(element),str(rule.faction),float(rule.health)*pow(size,FragmentMob.HEALTH_EXPONENT))
	var at := Vector3(float(index)*1.2,0.0,float(index)*0.7)
	mob.configure(record,foe,_ground,7+index*FragmentSpawner.RNG_STEP,at,size)
	ActorContact.enter(spawner,mob,at)
	mob.defeated.connect(func(_by: FragmentMob) -> void: log.append("defeated %s" % entity_id))
	spawner.mobs[entity_id] = mob
	return mob

## The Glimmfalter swarm, as FragmentSpawner._spawn_swarm places its moths.
func _swarm() -> Array[FragmentMob]:
	var data: Dictionary = Creature.library_of(Glimmfalter.DATA_ROOT).data
	var swarm := GlimmfalterSwarm.new([Vector3.ZERO,Vector3(3.0,0.0,0.0)],3,float(data.runtime.pace_mps[Glimmfalter.FLUTTER]))
	var moths: Array[FragmentMob] = []
	for index in range(SWARM):
		var moth := Glimmfalter.new()
		moth.swarm = swarm
		moth.index = index
		var entity_id := "trace@falter%d#0" % index
		moth.configure(Entity.create(entity_id,"glimmfalter",1,"moon","wild",Glimmfalter.MAX_HEALTH),foe,_ground,13+index*FragmentSpawner.RNG_STEP,swarm.place(index,SWARM),1.0)
		ActorContact.enter(director.fragments,moth,moth.home)
		moth.defeated.connect(func(_by: FragmentMob) -> void: log.append("defeated %s" % entity_id))
		swarm.join(moth)
		director.fragments.mobs[entity_id] = moth
		moths.append(moth)
	swarm.timer = 1.0
	return moths

## One Slime (frost unless named), made as MobDirector._spawn_slime does
## (its spit and its landing's embers through MobDirector's own handlers).
func _slime(element: String = "frost", size: String = "normal", seed_value: int = 31, clock: int = -1) -> SlimeBrain:
	var entity := Entity.create("trace@slime#0","slime",2,element,"hostile",SlimeBrain.BASE_HEALTH*float(SlimeBrain.SIZES[size].health)*1.1)
	var slime := SlimeMotion.new()
	slime.collision_layer = PhysicsLayers.MOBS
	slime.collision_mask = PhysicsLayers.MOB_MASK
	ActorContact.enter(director,slime,Vector3(1.0,0.0,-1.0))
	var brain := SlimeBrain.new()
	brain.name = "Brain"
	slime.add_child(brain)
	brain.configure(slime,entity,size,foe,_ground,seed_value)
	if clock>=0: brain.clock = func() -> int: return clock
	# Gone from the director's brains as MobDirector._on_defeated / _on_faded take it.
	brain.defeated.connect(func(_by: SlimeBrain) -> void:
		log.append("slime defeated")
		director.brains.erase("trace@slime"))
	brain.faded.connect(func(_by: SlimeBrain) -> void:
		log.append("slime faded")
		director.brains.erase("trace@slime"))
	slime.flung.connect(director._on_slime_flung)
	slime.marker_reached.connect(director._on_slime_marker.bind(brain))
	slime.contact_hit.connect(director._on_slime_contact.bind(brain))
	slime.marker_reached.connect(func(label: String) -> void: log.append("slime marker %s" % label))
	director.brains["trace@slime"] = brain
	return brain

## A case never showed what it is for (the run fails).
var coverage_failed := false

## Notes what a Slime shows this tick for its case's expectations.
func _see(slime: SlimeMotion, seen: Dictionary, died_in_air: bool) -> void:
	if slime.ducking: seen["duck"] = true
	if slime.asleep: seen["sleep"] = true
	elif seen.has("sleep") and not slime.dead: seen["wake"] = true
	if died_in_air: seen["air_death"] = true
	var light := slime.form.light
	var lit := light!=null and is_instance_valid(light) and light.visible
	if lit and not slime.dead: seen["light"] = true
	if seen.has("light") and not lit and not slime.dead: seen["light_off"] = true
	if seen.has("light") and slime.dead and not lit: seen["lit_death"] = true

func _material_line(material: ShaderMaterial) -> String:
	if material==null: return "none"
	var values := PackedStringArray()
	for key: String in ["crack_colour","crack_glow","element_tint","depth_radius","swap_count","swap_glow","swap_from","swap_to","halo_radius","ramp_lo","ramp_hi"]:
		if FrameReader.takes(material.shader,key): values.append("%s=%s" % [key,str(material.get_shader_parameter(key))])
	return " ".join(values)

static func _passes(sprite: AnimatedSprite3D) -> Array[ShaderMaterial]:
	var passes: Array[ShaderMaterial] = []
	var material := sprite.material_override as ShaderMaterial if sprite!=null else null
	while material!=null:
		passes.append(material)
		material = material.next_pass as ShaderMaterial
	return passes

func _sprite_line(sprite: AnimatedSprite3D) -> String:
	if sprite==null: return "no sprite"
	return "anim=%s frame=%d progress=%s playing=%s speed=%s pos=%s offset=%s px=%s scale=%s visible=%s look=[%s]" % [sprite.animation,sprite.frame,str(sprite.frame_progress),
		str(sprite.is_playing()),str(sprite.speed_scale),str(sprite.position),str(sprite.offset),str(sprite.pixel_size),str(sprite.scale),str(sprite.visible),
		" | ".join(PackedStringArray(_passes(sprite).map(_material_line)))]

func _mob_line(mob: FragmentMob) -> String:
	return "%s p=%s v=%s state=%s t=%s clip=%s facing=%s rng=%d hp=%s alt=%s air=%d lift=%s walk=%s %s" % [mob.entity.entity_id,str(mob.global_position),str(mob.velocity),mob.state,
		str(mob.state_time),mob.shown_clip(),mob.facing,mob.rng_state,str(mob.entity.health),str(mob.altitude),mob.contact.air if mob.contact!=null else -1,
		str(mob.contact.lift()) if mob.contact!=null else "-",mob.walker.clip if mob.walker!=null else "-",_sprite_line(mob.visual)]

func _slime_line(brain: SlimeBrain) -> String:
	var slime := brain.motion
	var line := "slime p=%s v=%s brain=%d motion=%s t=%s facing=%s hp=%s" % [str(slime.global_position),str(slime.velocity),brain.state,slime.state,str(slime.time_ms),
		slime.facing,str(brain.entity.health)]
	var walker := slime.walker
	line += " mind=[timer=%s cd=%s spit=%s rng=%d variant=%s/%s flash=%s abroad=%s awake=%s gave_up=%s]" % [str(brain.timer),str(brain.cooldown),str(brain.spit_cooldown),
		brain.rng_state,str(brain.variant_in),brain.variant,str(brain.flash),str(brain.abroad),str(brain.awake),str(brain.gave_up)]
	line += " body=[pending=%s aim=%s asleep=%s duck=%s dead=%s fall=%s/%s h=%s lift=%s pace=%s radius=%s scale=%s form=%s walker=%s/%d/%s air=%d clift=%s capsule=%s/%s/%s metas=%s/%s/%s]" % [
		slime.pending,str(slime.aim),str(slime.asleep),str(slime.ducking),str(slime.dead),str(slime.falling_after_death),str(slime.fall_speed),str(slime.height_px),
		str(slime.ground_lift),str(slime.pace),str(slime.body_radius),str(slime.body_scale),slime.form.id(),walker.clip if walker!=null else "-",walker.pose if walker!=null else -1,
		walker.gait if walker!=null else "-",brain.contact.air,str(brain.contact.lift()),str(slime.capsule.radius),str(slime.capsule.height),str(slime.body_shape.position),
		str(slime.get_meta(GroundCoverField.DEPTH_RADIUS_META,null)),str(slime.get_meta(GroundCoverField.PUSH_RADIUS_META,null)),str(slime.get_meta(GroundCoverField.SINK_META,null))]
	line += " " + _slime_look_line(slime)
	return line

## Its keys on a Slime's passes (the ramp, the form's glow band and halo).
const SLIME_KEYS: Array[String] = ["element_tint","flash","eye_glow","ramp_lo","ramp_hi","ramp_dark","ramp_mid","ramp_white","outline_max","eye_min","glow_lo","glow_hi",
	"glow_colour","glow_ember","glow_flow","glow_wave_texels","glow_steps","depth_radius","halo_source","band_lo","band_hi","texel_size","halo_radius","halo_strength","halo_steps",
	"crack_colour","crack_glow"]

## What a Slime shows: its sprite (the rectangle it draws, not how it gets
## it), every pass's effective values and whether it reads the frame shown,
## the sun shadow twin, the contact shadow and the form's light.
func _slime_look_line(slime: SlimeMotion) -> String:
	var sprite := slime.visual
	var shown: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation,sprite.frame) if sprite.sprite_frames!=null and sprite.sprite_frames.has_animation(sprite.animation) else null
	var passes := PackedStringArray()
	for material: ShaderMaterial in _passes(sprite):
		var values := PackedStringArray()
		for key: String in SLIME_KEYS:
			if FrameReader.takes(material.shader,key): values.append("%s=%s" % [key,str(_effective(material,key))])
		values.append("reads=%s" % str(_reads_shown(material,shown)))
		passes.append(" ".join(PackedStringArray([material.shader.resource_path])+values))
	var twin: SpriteSunShadow = slime.get("sun_shadow")
	var twin_line := "-"
	if twin!=null:
		var twin_material := twin.material_override as ShaderMaterial
		twin_line = "anim=%s frame=%d xf=%s rect=%s visible=%s cast=%d reads=%s" % [twin.animation,twin.frame,str(twin.transform),str(twin.get_item_rect()),
			str(twin.visible),twin.cast_shadow,str(_reads_shown(twin_material,shown)) if twin_material!=null else "-"]
	var shadow: ContactShadow = slime.get("contact_shadow")
	var light := slime.form.light
	return "sprite=[anim=%s frame=%d progress=%s playing=%s pos=%s rect=%s px=%s scale=%s visible=%s billboard=%d filter=%d shaded=%s depth_test=%s alpha_cut=%d cast=%d] look=[%s] twin=[%s] shadow=[%s] light=[%s]" % [
		sprite.animation,sprite.frame,str(sprite.frame_progress),str(sprite.is_playing()),str(sprite.position),str(sprite.get_item_rect()),str(sprite.pixel_size),str(sprite.scale),
		str(sprite.visible),sprite.billboard,sprite.texture_filter,str(sprite.shaded),str(sprite.no_depth_test),sprite.alpha_cut,sprite.cast_shadow," | ".join(passes),twin_line,
		("%s %s %s visible=%s strong=%s fade=%d" % [str(shadow.position),str(shadow.scale),str(shadow.base_size),str(shadow.visible),str(shadow.strong),_shadow_fade(shadow)]) if shadow!=null else "-",
		("%s %s %s %s %s att=%s shadow=%s" % [str(light.visible),str(light.light_energy),str(light.omni_range),str(light.position),str(light.light_color),str(light.omni_attenuation),
			str(light.shadow_enabled)]) if light!=null and is_instance_valid(light) else "-"]

## Whether `material` reads the frame shown (a sheet's frame: its page).
static func _reads_shown(material: ShaderMaterial, shown: Texture2D) -> bool:
	var expected: Texture2D = (shown as SheetFrame).page if shown is SheetFrame else shown
	return material.get_shader_parameter("frame_texture")==expected

## Which of ContactShadow's fades the contact shadow wears (-1: none of them).
static func _shadow_fade(shadow: ContactShadow) -> int:
	for fade in range(3):
		if shadow.material_override==ContactShadow.material(shadow.strong,fade): return fade
	return -1

## The ember puddles a flame Slime left under the director, in tree order.
func _embers_line() -> String:
	var found := PackedStringArray()
	for child: Node in director.get_children():
		if GroundTrace.label_of(child)=="slag" and not child.is_queued_for_deletion(): found.append(str((child as Node3D).global_position))
	return "embers n=%d at=[%s]" % [found.size(),", ".join(found)]

## The spec a thing flung was made from (the classes before the specs by their id).
const SPEC_OF_CLASS := {"IceShard":"ice_shard","RockSplinter":"rock_splinter","WebLump":"web_lump","GelLump":"gel_lump","ElementBolt":"element_bolt"}

static func _kind_of(node: Node) -> String:
	# A slag puddle by its old class's name (a ground effect's spec since package 6b).
	if GroundTrace.label_of(node)=="slag": return "SlagPuddle"
	var spec: Variant = node.get("spec")
	if spec is ProjectileSpec: return (spec as ProjectileSpec).id
	var name := str(node.get_script().get_global_name()) if node.get_script()!=null else node.get_class()
	return str(SPEC_OF_CLASS.get(name,name))

func _flung_line(thing: MobProjectile) -> String:
	return "%s p=%s v=%s age=%s clip=%s dmg=%s status=%s el=%s particle=%s %s %s %s every=%s sound=%s reach=%s/%s %s" % [_kind_of(thing),str(thing.global_position),
		str(thing.velocity),str(thing.age),thing.clip,str(thing.damage),str(thing.effects),thing.element,thing.particle,str(thing.particle_colours),str(thing.break_scale),
		str(thing.break_strength),str(thing.trail_every),str(thing.break_sound),str(thing.hit_reach),str(thing.break_reach),_sprite_line(thing.visual)]

## The things flung under the spawner and the director, in tree order.
func _flung() -> Array[MobProjectile]:
	var found: Array[MobProjectile] = []
	for parent: Node in [director,director.fragments]:
		for child: Node in parent.get_children():
			if child is MobProjectile and not child.is_queued_for_deletion(): found.append(child)
	return found

## A spell's bolt, the old class or the spec (whichever this commit has),
## fired by the player along `heading` in `element`, pooled: one bolt flies
## three times.
## The bolt scenario found neither the spec nor the old class (the run fails).
var bolt_refused := false

func _bolt() -> Node3D:
	var spec := ProjectileSpec.of("element_bolt")
	if spec==null and not ResourceLoader.exists(OLD_BOLT): return null
	var bolt: Node3D = load(OLD_BOLT).new() if spec==null else MobProjectile.made(spec)
	root.add_child(bolt)
	bolt.visible = false
	bolt.set_physics_process(false)
	return bolt

func _fire(bolt: Node3D, heading: Vector3, element: String) -> void:
	var spell := SpellBook.spec("element_bolt")
	if ProjectileSpec.of("element_bolt")==null: bolt.call("fire",foe,BOLT_FROM,heading,spell,element)
	else: bolt.call("fly",Callable(BoltSpell,"launch_for").call(spell,foe,BOLT_FROM,heading,element))
	log.append("fired %s %s" % [element,str(heading)])

## Before its first shot only the pool's state: a resting bolt's values are
## the old class's defaults or its spec's, both overwritten when it flies.
## (A recording made before this rule is compared after its resting lines
## are cut to "bolt visible=false physics=false resting".)
func _bolt_line(bolt: Node3D, fired: bool) -> String:
	if not fired: return "bolt visible=%s physics=%s resting" % [str(bolt.visible),str(bolt.is_physics_processing())]
	return "bolt visible=%s physics=%s flown=%s lights=%d %s" % [str(bolt.visible),str(bolt.is_physics_processing()),str(bolt.get("flown")),EffectLights.shown(),
		_flung_line(bolt as MobProjectile)]

func _scenario(kind: String) -> void:
	log.append("scenario %s" % kind)
	impacts.log = log
	world.log = log
	foe.global_position = Vector3(6.0,0.0,0.0)
	var mobs: Array[FragmentMob] = []
	var brain: SlimeBrain = null
	# A provoked scenario holds the player where its throw is drawn out and
	# deals no blows (the throws' own paths: salvo, slam, spit).
	var provoked := kind.ends_with(PROVOKED)
	var east := CardinalFacing.screen_to_world(OctantFacing.screen_vector("east")).normalized()
	var slime_case: Dictionary = SLIME_CASES.get(kind,{})
	var camera: Camera3D = null
	var died_in_air := false
	var duck_hits := int(slime_case.get("duck_hits",0))
	var duck_last := -INF
	# What the case is for, seen happen (SLIME_CASES expect).
	var seen := {}
	var from_line := log.size()
	if not slime_case.is_empty():
		brain = _slime(str(slime_case.element),str(slime_case.get("size","normal")),31,int(slime_case.get("clock",-1)))
		if bool(slime_case.get("camera",false)):
			camera = Camera3D.new()
			root.add_child(camera)
			camera.global_position = brain.motion.global_position+CAMERA_AT
			camera.current = true
	match kind:
		"glimmfalter": mobs = _swarm()
		"slime": brain = _slime()
		"eisschnepfe"+PROVOKED:
			var bird := _spawn("eisschnepfe",0) as Eisschnepfe
			mobs.append(bird)
			foe.global_position = bird.global_position+east*FOE_SALVO
			bird.salvo_cooldown = 0.0
			bird.attacks_left = Eisschnepfe.MAX_ATTACKS
			bird.set_state("stalk")
		"erzknacker"+PROVOKED:
			var beetle := _spawn("erzknacker",0) as Erzknacker
			mobs.append(beetle)
			beetle.vein = "vein"
			beetle.vein_at = beetle.global_position+east*VEIN_M
			foe.global_position = beetle.global_position+Vector3(0.0,0.0,FOE_NEAR)
			beetle.set_state("feed")
		"slime"+PROVOKED:
			brain = _slime()
		"bolt":
			mobs.append(_spawn("glutkaefer",0))
			mobs[0].global_position = Vector3(BOLT_TARGET_M,0.0,0.0)
		_:
			if slime_case.is_empty():
				mobs.append(_spawn(kind,0))
				mobs.append(_spawn(kind,1))
	var seconds_total := SLIME_SECONDS if brain!=null else (PROVOKED_SECONDS if provoked else SECONDS)
	var bolt: Node3D = _bolt() if kind=="bolt" else null
	if kind=="bolt" and bolt==null:
		log.append("bolt refused: neither the spec element_bolt nor %s" % OLD_BOLT)
		push_error("TRACE_CREATURES: the bolt scenario has neither the spec element_bolt nor the old class")
		bolt_refused = true
		seconds_total = 0.0
	var bolt_fired := false
	if bolt!=null: seconds_total = BOLT_SECONDS
	for tick in range(int(seconds_total*Engine.physics_ticks_per_second)):
		var seconds := float(tick)/float(Engine.physics_ticks_per_second)
		if bolt!=null:
			foe.global_position = Vector3.ZERO
			var heading: Variant = BOLT_SHOTS.get(tick)
			if heading!=null:
				_fire(bolt,heading[0],heading[1])
				bolt_fired = true
		elif provoked:
			if kind=="erzknacker"+PROVOKED and tick==int(DISTURB_AT*Engine.physics_ticks_per_second): (mobs[0] as Erzknacker).disturb((mobs[0] as Erzknacker).vein_at)
			if brain!=null and tick==int(DISTURB_AT*Engine.physics_ticks_per_second):
				foe.global_position = brain.motion.global_position-east*lerpf(SlimeBrain.SPIT_NEAR,SlimeBrain.SPIT_FAR,SPIT_SHARE)*brain.reach()
				brain.home = brain.motion.global_position
				brain.state = SlimeBrain.State.CHASE
				brain.spit_cooldown = 0.0
		elif bool(slime_case.get("far",false)):
			foe.global_position = FAR_FOE
			if slime_case.has("noise") and tick==int(float(slime_case.noise)*Engine.physics_ticks_per_second) and is_instance_valid(brain):
				log.append("noise")
				brain.hear(brain.motion.global_position)
		else:
			var centre: Vector3 = mobs[0].home if not mobs.is_empty() and is_instance_valid(mobs[0]) else (brain.motion.global_position if brain!=null and is_instance_valid(brain.motion) else Vector3.ZERO)
			foe.global_position = centre+Vector3(cos(seconds*CIRCLE_RATE),0.0,sin(seconds*CIRCLE_RATE))*(CIRCLE_M+maxf(0.0,4.0-seconds))
		if bolt==null and not provoked and not mobs.is_empty() and is_instance_valid(mobs[0]) and mobs[0].alive():
			if tick==int(HIT_AT*Engine.physics_ticks_per_second): log.append("hit %s" % str(mobs[0].take_hit(HIT_DAMAGE,foe.global_position,"",HIT_PUSH,foe)))
			if tick==int(FLINCH_AT*Engine.physics_ticks_per_second): log.append("flinch %s" % str(mobs[0].take_hit(HIT_DAMAGE,other.global_position,"",HIT_PUSH,other)))
			if tick==int(DEATH_AT*Engine.physics_ticks_per_second): log.append("death %s" % str(mobs[0].take_hit(1.0e6,foe.global_position,"",HIT_PUSH,foe)))
		if not slime_case.is_empty() and is_instance_valid(brain) and brain.state!=SlimeBrain.State.DEAD:
			for at: float in slime_case.get("hits",[]):
				if tick==int(at*Engine.physics_ticks_per_second): log.append("slime hit %s" % str(brain.motion.take_hit(HIT_DAMAGE,foe.global_position,"",HIT_PUSH,foe)))
			var motion := brain.motion
			if duck_hits>0 and seconds>=HIT_AT and seconds-duck_last>=DUCK_GAP and motion.height_px<=SlimeMotion.GROUND_PX and not motion.acting() and not motion.busy():
				duck_hits -= 1
				duck_last = seconds
				log.append("slime duck hit %s" % str(motion.take_hit(HIT_DAMAGE,foe.global_position,"",HIT_PUSH,foe)))
			if slime_case.has("death") and tick==int(float(slime_case.death)*Engine.physics_ticks_per_second):
				log.append("slime death %s" % str(motion.take_hit(1.0e6,foe.global_position,"",HIT_PUSH,foe)))
			if slime_case.has("air_death") and not died_in_air and seconds>=float(slime_case.air_death) and brain.motion.height_px>SlimeMotion.GROUND_PX:
				died_in_air = true
				log.append("slime air death %s" % str(brain.motion.take_hit(1.0e6,foe.global_position,"",HIT_PUSH,foe)))
		await physics_frame
		await process_frame
		log.append("tick %d foe=%s" % [tick,str(foe.global_position)])
		for mob: FragmentMob in mobs:
			if is_instance_valid(mob): log.append(_mob_line(mob))
		if camera!=null and slime_case.has("camera_away") and tick==int(float(slime_case.camera_away)*Engine.physics_ticks_per_second):
			camera.global_position = brain.motion.global_position+CAMERA_AWAY
		if brain!=null and is_instance_valid(brain) and is_instance_valid(brain.motion):
			log.append(_slime_line(brain))
			if not slime_case.is_empty(): _see(brain.motion,seen,died_in_air)
		if not slime_case.is_empty(): log.append(_embers_line())
		for parent: Node in [director,director.fragments]:
			for puddle: Node3D in GroundTrace.slag_under(parent): log.append("+ "+GroundTrace.slag_line(puddle))
		for thing: MobProjectile in _flung(): log.append(_flung_line(thing))
		if bolt!=null: log.append(_bolt_line(bolt,bolt_fired))
	if bolt!=null: bolt.free()
	if camera!=null: camera.free()
	if not slime_case.is_empty():
		for at in range(from_line,log.size()):
			if log[at].begins_with("embers n=") and not log[at].begins_with("embers n=0"): seen["embers"] = true
		for wanted: String in slime_case.get("expect",[]):
			if seen.has(wanted): continue
			log.append("MISSING %s" % wanted)
			push_error("TRACE_CREATURES: %s never showed %s" % [kind,wanted])
			coverage_failed = true
	# The clean-up a world left or a director cleared runs.
	director.clear()
	await process_frame
	await process_frame
	var left := PackedStringArray()
	for parent: Node in [director,director.fragments]:
		for child: Node in parent.get_children():
			if child!=director.fragments: left.append(_kind_of(child))
	log.append("left after clear: %s" % ", ".join(left))

## The fox's ground: flat, a step down beyond STEP_X.
func _step_ground(x: float, z: float, _from_y: float = 0.0) -> Dictionary:
	return {"position":Vector3(x,-STEP_DROP if x>STEP_X else 0.0,z),"normal":Vector3.UP}

## The step scenario's ground: a rise of HOP_RISE (hopped, not climbed) at STEP_X.
func _hop_ground(x: float, z: float, _from_y: float = 0.0) -> Dictionary:
	return {"position":Vector3(x,-HOP_RISE if x>STEP_X else 0.0,z),"normal":Vector3.UP}

## A wild Moosling, made as MobDirector._spawn_moosling does (it enters the
## tree, then it is configured).
func _moosling(index: int, at: Vector3) -> Moosling:
	var spawn_id := "trace@moosling%d" % index
	var moosling := Moosling.new()
	moosling.name = "Moosling_trace%d" % index
	ActorContact.enter(director,moosling,at)
	moosling.configure(Entity.create(spawn_id,"moosling",1,["nature","water"][index%2],"wild",40.0),foe,_ground,41+index*FragmentSpawner.RNG_STEP)
	moosling.tamed.connect(director._on_moosling_tamed.bind(spawn_id))
	moosling.tamed.connect(func(_by: Moosling) -> void: log.append("tamed %s" % spawn_id))
	director.mooslings[spawn_id] = moosling
	return moosling

## A wild fox, made as MobDirector._spawn_fadenfuchs does (configured, then
## it enters the tree and takes its home).
func _fox(index: int, at: Vector3, juvenile: bool, ground: Callable = _step_ground) -> Fadenfuchs:
	var spawn_id := "trace@fox%d" % index
	var fox := Fadenfuchs.new()
	fox.name = "Fadenfuchs_trace%d" % index
	fox.configure(Entity.create(spawn_id,"fadenfuchs",1,["frost","flame"][index%2],"wild",40.0),foe,ground,(JUVENILE_SEED if juvenile else 53)+index*FragmentSpawner.RNG_STEP,juvenile)
	ActorContact.enter(director,fox,at)
	fox.home = at
	director.foxes[spawn_id] = fox
	return fox

## The passes' effective values (an unset one is its shader's default). The
## body pass's texel size is left out: the crack shader reads it only for a
## ground-depth column scan (column_scan), which these kinds never set.
func _pass_values(sprite: AnimatedSprite3D) -> String:
	var values := PackedStringArray()
	var passes := _passes(sprite)
	for index in range(passes.size()):
		var material := passes[index]
		var pass_values := PackedStringArray()
		for key: String in BEAST_KEYS:
			if index==0 and key=="texel_size" and str(_effective(material,"column_scan")) in ["0","<null>"]: continue
			if FrameReader.takes(material.shader,key): pass_values.append("%s=%s" % [key,str(_effective(material,key))])
		values.append(" ".join(pass_values))
	return " | ".join(values)

## Its value, or the default its shader's own code gives it (as written
## there; a headless run has no renderer to ask).
static func _effective(material: ShaderMaterial, key: String) -> Variant:
	var value: Variant = material.get_shader_parameter(key)
	if value!=null: return value
	var found := RegEx.create_from_string("uniform\\s+\\w+\\s+"+key+"\\s*(?::[^=;]*)?=\\s*([^;]+);").search(material.shader.code)
	return found.get_string(1).strip_edges() if found!=null else null

func _feet_line(feet: ActorFeet) -> String:
	if feet==null: return "-"
	return ",".join(PackedStringArray(feet.feet.map(func(foot: ActorFeet.Foot) -> String: return "%s%s" % [str(foot.global_position),"P" if foot.planted else ""])))

## What a beast is, does and shows this tick.
func _beast_line(body: CharacterBody3D) -> String:
	var walker: GaitWalker = body.get("walker")
	var sprite: AnimatedSprite3D = body.get("visual")
	var shadow: Node3D = body.get("contact_shadow")
	var line := "%s p=%s v=%s state=%d t=%s rng=%d hp=%s facing=%s shown=%s walker=%s/%d/%d/%s air=%d lift=%s feet=[%s] shadow=%s pspeed=%s %s [%s]" % [
		(body.get("entity") as Entity).entity_id,str(body.global_position),str(body.velocity),int(body.get("state")),str(body.get("timer")),int(body.get("rng_state")),
		str((body.get("entity") as Entity).health),str(body.get("facing")),str(body.get("shown_clip")),walker.clip,walker.pose,int(walker.phase),walker.gait,
		(body.get("contact") as ActorContact).air,str((body.get("contact") as ActorContact).lift()),_feet_line(body.get("feet")),
		str(shadow.position) if shadow!=null else "-",str(sprite.get_playing_speed()),_sprite_line(sprite),_pass_values(sprite)]
	if body is Moosling:
		var moosling := body as Moosling
		line += " trust=%s tame=%s faction=%s rev=%d" % [str(moosling.trust),str(moosling.tame_playing),moosling.entity.faction_id,moosling.entity.entity_revision]
	if body is Fadenfuchs:
		var fox := body as Fadenfuchs
		line += " rest=%s/%s pounce=%d land=%s/%s/%s source=%d size=%s radius=%s" % [fox.rest_kind,fox.rest_phase,fox.pounce_frame,fox.landing,str(fox.land_frames),
			str(fox.land_elapsed),fox._source_frame(),str(fox.size),str(fox.body_radius)]
	return line

func _beast_scenario(kind: String) -> void:
	log.append("scenario %s" % kind)
	impacts.log = log
	world.log = log
	var provoked := kind.ends_with(PROVOKED)
	var beasts: Array[CharacterBody3D] = []
	if kind.begins_with("moosling"): beasts.append(_moosling(0,Vector3.ZERO))
	elif kind=="fadenfuchs_step":
		var fox := _fox(2,FOX_BELOW,false,_hop_ground)
		fox.home = Vector3.ZERO
		# It trots home at once, over the rise.
		fox.state = Fadenfuchs.State.WANDER
		fox.wander_to = Vector3(-1.0,0.0,0.0)
		fox.wander_gait = Fadenfuchs.GAIT_TROT
		fox.timer = 6.0
		beasts.append(fox)
	else:
		beasts.append(_fox(0,Vector3.ZERO,kind=="fadenfuchs_juvenile"))
		if not provoked: beasts.append(_fox(1,Vector3(0.0,0.0,-4.0),kind=="fadenfuchs_juvenile"))
		# The juvenile's second fox lies down to sleep at once (enter, loop, its exit).
		if kind=="fadenfuchs_juvenile": (beasts[1] as Fadenfuchs)._start_rest("sleep",FOX_SLEEP_S)
	var ticks := int(float(BEAST_SECONDS[kind])*Engine.physics_ticks_per_second)
	for tick in range(ticks):
		var seconds := float(tick)/float(Engine.physics_ticks_per_second)
		var first: CharacterBody3D = beasts[0] if is_instance_valid(beasts[0]) else null
		var foe_was := foe.global_position
		(foe as TraceFoe).sprint = provoked and not (kind.begins_with("fadenfuchs") and seconds>=FOX_CALM_AT)
		if provoked and not (foe as TraceFoe).sprint:
			foe.global_position = Vector3(-FOX_FAR_M,0.0,-2.0)
		elif provoked:
			foe.global_position = Vector3(-3.0,0.0,0.0)+Vector3(cos(seconds*CIRCLE_RATE),0.0,sin(seconds*CIRCLE_RATE))*1.0
			for at: float in BEAST_HITS:
				if tick==int(at*Engine.physics_ticks_per_second) and first!=null:
					var by: Node3D = foe if at==BEAST_HITS[0] else other
					log.append("hit %s" % str(first.call("take_hit",HIT_DAMAGE,by.global_position,"",HIT_PUSH,by)))
		elif kind=="moosling":
			if seconds<4.0: foe.global_position = Vector3(lerpf(8.0,2.2,seconds/4.0),0.0,0.3)
			elif seconds<MOOSLING_TAME_AT: foe.global_position = Vector3(2.2,0.0,0.3)
			else: foe.global_position = Vector3(2.2+(seconds-MOOSLING_TAME_AT)*1.0,0.0,0.3)
			if tick==int(MOOSLING_TAME_AT*Engine.physics_ticks_per_second) and first!=null: log.append("tame %s" % str((first as Moosling).tame()))
		else:
			var near := clampf((seconds-FOX_NEAR_AT)/3.0,0.0,1.0)
			foe.global_position = Vector3(-lerpf(FOX_FAR_M,2.0,near),0.0,-2.0)
		foe.velocity = (foe.global_position-foe_was)*float(Engine.physics_ticks_per_second)
		await physics_frame
		await process_frame
		log.append("tick %d foe=%s" % [tick,str(foe.global_position)])
		for beast: CharacterBody3D in beasts:
			if is_instance_valid(beast): log.append(_beast_line(beast))
	var companion: Moosling = director.companion
	log.append("companion %s" % (companion.entity.entity_id if companion!=null and is_instance_valid(companion) else "none"))
	if companion!=null and is_instance_valid(companion): companion.queue_free()
	director.companion = null
	director.clear()
	await process_frame
	await process_frame
	var left := PackedStringArray()
	for child: Node in director.get_children():
		if child!=director.fragments: left.append(_kind_of(child))
	log.append("left after clear: %s" % ", ".join(left))

func run() -> void:
	# At a fixed step every process frame takes one physics tick's time.
	await process_frame
	await process_frame
	if not is_equal_approx(root.get_process_delta_time(),1.0/float(Engine.physics_ticks_per_second)):
		print("TRACE: run with --fixed-fps 60 (the sprites' clocks run on the process delta)")
		quit(1)
		return
	var record := ""
	var compare := ""
	var only := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--record="): record = argument.trim_prefix("--record=")
		if argument.begins_with("--compare="): compare = argument.trim_prefix("--compare=")
		if argument.begins_with("--kind="): only = argument.trim_prefix("--kind=")
	impacts = TraceImpacts.new()
	impacts.add_to_group(WorldImpacts.GROUP)
	root.add_child(impacts)
	foe = TraceFoe.new()
	root.add_child(foe)
	impacts.player = foe
	other = Node3D.new()
	root.add_child(other)
	other.position = Vector3(-3.0,0.0,1.0)
	world = TraceWorld.new()
	director = MobDirector.new()
	director.world = world
	director.player = foe
	root.add_child(director)
	director.add_child(director.fragments)
	director.fragments.configure(director)
	var traced := 0
	for kind: String in KINDS+["glimmfalter","slime","eisschnepfe"+PROVOKED,"erzknacker"+PROVOKED,"slime"+PROVOKED,"bolt"]+SLIME_CASES.keys():
		if not only.is_empty() and kind!=only: continue
		traced += 1
		await _scenario(kind)
	for kind: String in BEASTS:
		if not only.is_empty() and kind!=only: continue
		traced += 1
		await _beast_scenario(kind)
	# The Elementals last (package 6), so every older case keeps its lines.
	var elementals := ElementalTrace.new(self,log,foe)
	for kind: String in ElementalTrace.CASES:
		if not only.is_empty() and kind!=only: continue
		traced += 1
		impacts.log = log
		await elementals.run(kind)
	if elementals.failed: coverage_failed = true
	# The ground effects' own cases after them (package 6b), so every older case keeps its lines.
	var grounds := GroundTrace.new(self,log,foe)
	for kind: String in GroundTrace.CASES:
		if not only.is_empty() and kind!=only: continue
		traced += 1
		impacts.log = log
		await grounds.run(kind)
	if grounds.failed: coverage_failed = true
	# The Ancients after them (package 7), so every older case keeps its lines.
	var ancients := AncientTrace.new(self,log,foe)
	for kind: String in AncientTrace.CASES:
		if not only.is_empty() and kind!=only: continue
		traced += 1
		impacts.log = log
		await ancients.run(kind)
	if ancients.failed: coverage_failed = true
	if traced==0:
		print("TRACE_CREATURES FAIL: no kind named %s" % only)
		quit(1)
		return
	print("TRACE: %d lines" % log.size())
	if not record.is_empty():
		FileAccess.open(record,FileAccess.WRITE).store_string("\n".join(PackedStringArray(log)))
		print("TRACE_CREATURES RECORDED %s" % record)
	var failed := false
	if not compare.is_empty():
		var before := FileAccess.get_file_as_string(compare).split("\n")
		var at := -1
		for index in range(mini(before.size(),log.size())):
			if before[index]!=log[index]:
				at = index
				break
		if at<0 and before.size()!=log.size(): at = mini(before.size(),log.size())
		if at>=0:
			failed = true
			print("TRACE DIFFERS at line %d of %d/%d" % [at,before.size(),log.size()])
			print("  before: %s" % (before[at] if at<before.size() else "<end>"))
			print("  now:    %s" % (log[at] if at<log.size() else "<end>"))
		print("TRACE_CREATURES %s" % ("FAIL" if failed else "PASS: identical to "+compare))
	world.free()
	if coverage_failed: print("TRACE_CREATURES FAIL: a case never showed what it is for (MISSING in the log)")
	quit(1 if failed or bolt_refused or coverage_failed else 0)
