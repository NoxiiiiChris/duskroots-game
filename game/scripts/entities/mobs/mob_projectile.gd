class_name MobProjectile
extends Node3D
## A thing a creature flings at the player (the Eisschnepfe's ice shard, the
## Slime's gel lump): it flies from where it was flung to the spot on the
## ground it was aimed at, straight or in a throw's arc, hits only the player
## (other creatures do not stop it) and breaks where it strikes. The blow and
## the ground's answer go through WorldImpacts; its look is a small figure of
## the Blender pipeline (CreatureLook), its trail and its break particles of
## the one particle engine. Each kind of thing flung is data, a
## ProjectileSpec (game/data/projectiles; user 2026-10-17): `made` takes one,
## and the one throw path (Flinging) makes and launches it. A spell's bolt
## is a spec too: it flies level along its heading (`fly`) and goes back to
## its caster's pool when it breaks (`retired`).

const CLIP := "fly"
const PlayerScript := preload("res://scripts/gameplay/player.gd")
## The frame pixel of its middle (the profile's frame anchor).
const ANCHOR := Vector2(48.0,64.0)
## One that never arrives (no ground under it) is gone after this long (s).
const MAX_SECONDS := 3.0
## What stops a projectile on the creatures' side (a bolt, a parried one):
## the ground, props, cliffs and pieces.
const SOLID_MASK := PhysicsLayers.GROUND|PhysicsLayers.SOLID_PROPS|PhysicsLayers.CLIFFS|PhysicsLayers.PIECES
## A throw's height over the share of its way made: PARABOLA*share*(1-share) is 1 at the middle.
const PARABOLA := 4.0
## What ends a ground flight at its height: props, cliffs and pieces (it
## follows the ground below).
const SKIM_SOLID_MASK := PhysicsLayers.SOLID_PROPS|PhysicsLayers.CLIFFS|PhysicsLayers.PIECES
## A ground flight's picture faces its first heading from here (OctantFacing).
const SKIM_FACING := "south"
## What it sheds in flight: the particle preset's own count and strength.
const TRAIL_AMOUNT := 1.0
const TRAIL_STRENGTH := 1.0

## Its runtime export and the world metres a texel of it shows (times its size).
var data_root := ""
var pixel_size := 0.01
## The clip of its export it shows in flight.
var clip := CLIP
## Its pace (m/s) and the apex of its throw above the straight way (m; 0: it flies straight).
var speed := 9.0
var arc := 0.0
## It strikes a player this close to it (m, on the ground plane) while it is
## no higher than this above the player's feet.
var hit_reach := 0.35
var hit_height := 1.5
## How the ground answers where it breaks (Footfalls weight, m).
var break_weight := 0.4
var break_reach := 0.3
## What it sheds in flight every so many seconds and where it breaks
## (PixelParticles preset, colours, the break's scale and strength).
var particle := ""
var particle_colours: Array[Color] = []
var trail_every := 0.05
var break_scale := 4.0
var break_strength := 3.0
var break_sound := &""
## The element of its blow ("": none).
var element := ""
## Whom it can hit (spells v1, Documentation/plan/spells.md §7.1): the player
## (every mob's projectile, unchanged) or creatures (a spell's bolt; a
## parried projectile later). One side only: a creature's projectile never
## strikes creatures, a spell never strikes its caster.
enum Hits {PLAYER, CREATURES}
var hits := Hits.PLAYER
## The push of its blow on what it hits (m/s; 0: its blow carries none).
var push := 0.0
## A pooled one went back to its pool (its spec's `pooled`).
signal retired(thing: MobProjectile)
## A flight under gravity struck `body` on its way and flies on (it
## pierces; the presentation sets its spark there).
signal pierced(thing: MobProjectile, body: Node3D)

## The spec it was made from.
var spec: ProjectileSpec
## A flight's heading on the ground, its range and, along the ground, the
## way flown so far (`fly`, `skim`).
var heading := Vector3.ZERO
var range_m := 0.0
var flown := 0.0
## A flight under gravity (`fly`): its arc, its pierced creatures, its range.
var arc_flight: BallisticFlight
## A ground flight's height above the ground (m), the height its picture
## shows (m) and the way it settles over (m); its export's library.json.
var height := 0.0
var picture := 0.0
var settle_m := 0.0
var _data: Dictionary = {}
var _skim_state: CreatureLookState
## A ground flight's lift over its place (m), worked out as it flies: its
## look shows it, a parry takes it into its place.
var skim_lift := 0.0
## Its light while it flies (its spec's; EffectLights).
var light: OmniLight3D
## What it carries while it flies (its spec's sustain; made at its first flight).
var sustain: ProjectileSustain
## The tint it wears where its spec takes its thrower's colour.
var tint := Color.WHITE
## The key ramp it wears round the ground's colour (from, to; empty: as
## rendered), kept until its look is bound.
var worn: Array = []

var source: Node3D
var damage := 0.0
var effects: Array = []
var blow_name := ""
var origin := Vector3.ZERO
var target := Vector3.ZERO
var velocity := Vector3.ZERO
var age := 0.0
var trail_in := 0.0
var visual: AnimatedSprite3D
## Its look part (CreatureLook; a kind's profile and style through the
## _look_* hooks).
var creature_look: CreatureLook

## A thing flung made from `from_spec`: its form `form_index`, and where its
## spec takes them from its thrower, the element of its blow and its tint.
static func made(from_spec: ProjectileSpec, form_index: int = 0, thrower_element: String = "", thrower_tint: Color = Color.WHITE) -> MobProjectile:
	var thing := MobProjectile.new()
	PhysicsRate.actor(thing)
	thing.spec = from_spec
	thing.data_root = from_spec.root_for(thrower_element) if from_spec.per_element() else from_spec.root
	thing.pixel_size = from_spec.pixel_size
	thing.clip = from_spec.form(form_index)
	thing.speed = from_spec.speed
	thing.arc = from_spec.arc
	thing.hit_reach = from_spec.hit_reach
	thing.hit_height = from_spec.hit_height
	thing.break_weight = from_spec.break_weight
	thing.break_reach = from_spec.break_reach
	thing.particle = from_spec.trail_particle
	thing.particle_colours.assign(from_spec.trail_colours)
	thing.trail_every = from_spec.trail_every
	thing.break_scale = from_spec.break_scale
	thing.break_strength = from_spec.break_strength
	thing.break_sound = from_spec.break_sound
	if from_spec.element=="thrower": thing.element = thrower_element
	thing.tint = thrower_tint
	if from_spec.hits=="creatures": thing.hits = Hits.CREATURES
	return thing

## Sends a flight under gravity (a spell's bolt) of `shot`: from its `from`
## on the low arc that meets its aim (BallisticFlight), with the shot's
## speed, gravity, range, reach, height, blow, push and pierce falloff, in
## its element's core, trail, light and what it carries (ProjectileSustain).
## A pooled one flies again from the start. Add it to the tree first.
func fly(shot: ProjectileLaunch) -> void:
	hits = Hits.CREATURES if spec.hits=="creatures" else Hits.PLAYER
	element = shot.element
	data_root = spec.root_for(shot.element)
	pixel_size = spec.pixel_size
	speed = shot.speed
	range_m = shot.range_m
	hit_reach = shot.hit_reach
	hit_height = shot.hit_height
	push = shot.push
	break_weight = spec.break_weight
	break_reach = spec.break_reach
	trail_every = spec.trail_every
	break_scale = spec.break_scale
	break_strength = spec.break_strength
	particle = spec.trail_for(shot.element)
	particle_colours.assign(spec.colours_for(shot.element))
	heading = BallisticPath.ground_way(shot.aim-shot.from if not shot.aim.is_equal_approx(shot.from) else shot.heading)
	flown = 0.0
	# Over an edge its flat arc would graze, the lowest arc that clears (as its preview: SpellQueries.bolt_way).
	arc_flight = BallisticFlight.cleared(get_world_3d().direct_space_state if is_inside_tree() else null,1.0/float(Engine.physics_ticks_per_second),SOLID_MASK,
		shot.from,shot.aim,shot.speed,shot.gravity,shot.range_m,shot.pierce_falloff,heading,shot.bounces,shot.roll_m)
	visible = true
	set_physics_process(true)
	launch(shot.thrower,shot.from,arc_flight.aim,shot.amount,shot.status,shot.blow_name,shot.size)
	velocity = arc_flight.launch
	if spec.light_range>0.0 and particle_colours.size()>1: _glow(particle_colours[1],spec.light_range,spec.light_energy)
	if spec.sustain!=null and is_physics_processing():
		if sustain==null:
			sustain = ProjectileSustain.new()
			add_child(sustain)
		sustain.start(spec.sustain,shot.element,particle_colours)

## Sends a ground flight of `shot` toward `to` (its spec's speed, range,
## reach and settling; the shot's ground point, the height it is let go at,
## its blow, status and element): along the ground, its picture lifted as
## its height settles to its picture's. Add it to the tree first.
func skim(shot: ProjectileLaunch, to: Vector3) -> void:
	hits = Hits.PLAYER
	element = shot.element
	speed = spec.speed
	range_m = spec.range_m
	hit_reach = spec.hit_reach
	hit_height = spec.hit_height
	settle_m = spec.settle_m
	push = spec.push
	heading = Vector3(to.x-shot.from.x,0.0,to.z-shot.from.z).normalized()
	flown = 0.0
	height = shot.height
	launch(shot.thrower,shot.from,shot.from+heading*range_m,shot.amount,shot.status,shot.blow_name,shot.size)
	if not is_physics_processing(): return
	picture = float((_data.get("runtime",{}) as Dictionary).get(spec.settle_to,height))
	if spec.light_from_export>0.0:
		var runtime: Dictionary = _data.runtime
		_glow(_band(),float(runtime.light_range_m),float(runtime.light_energy)*spec.light_from_export)
	_settle_lift()
	_show_skim()

## Sets it flying from `from` to `to` (world points; add it to the tree
## first). `by` deals the blow of `amount` with `status` (StatusEffects
## entries) under the name `as_name`; `size` scales its look.
func launch(by: Node3D, from: Vector3, to: Vector3, amount: float, status: Array, as_name: String, size: float = 1.0) -> void:
	source = by
	damage = amount
	effects = status
	blow_name = as_name
	origin = from
	target = to
	global_position = from
	velocity = (to-from).normalized()*speed
	# A pooled one flies again from the start, drawn there at once (PhysicsRate).
	reset_physics_interpolation()
	age = 0.0
	trail_in = 0.0
	var library: Dictionary = Creature.library_of(data_root)
	if visual==null:
		visual = AnimatedSprite3D.new()
		add_child(visual)
	# Fails closed: one that cannot be shown neither flies nor strikes, unless
	# nothing is drawn here and its pictures alone are missing: then it flies
	# unseen from its export's whole data (A4.8 boss rooms BR5).
	var framed := library.get("frames") is SpriteFrames
	var shown := framed and _look(library,size)
	var unseen := not framed and not LookContract.draws() and LookContract.pictures_missing(data_root,library) and spec!=null and spec.flies_from(library.data)
	if unseen: _data = library.data
	visual.visible = shown
	set_physics_process(shown or unseen)

## Its look part (creature look package 1): bound once, a pooled relaunch
## shows the library again on the same sprite in this individual's style.
## False when it cannot be shown (a look that failed to bind is bound
## afresh at the next launch).
func _look(library: Dictionary, size: float) -> bool:
	_data = library.data
	if creature_look==null:
		creature_look = CreatureLook.new(_look_profile())
		if spec!=null: creature_look.channel = spec.channel
		_look_style(creature_look.style)
		if not creature_look.bind(self,visual,library,pixel_size*size,_look_depth()):
			creature_look.release()
			creature_look = null
			return false
	else:
		if not creature_look.rebind(library): return false
		visual.pixel_size = pixel_size*size
		_look_style(creature_look.style)
		creature_look.restyle()
	# A clip its export does not have fails closed (a spec's form named wrong).
	var animation := clip+"_"+OctantFacing.from_world(Vector3(velocity.x,0.0,velocity.z),SKIM_FACING)
	if not visual.sprite_frames.has_animation(animation): return false
	# An export's own look stands on its channel's pivot in its figure's glow;
	# a spec's look at its export's pivot as well (after every pooled rebind:
	# another element's export may have another canvas).
	if spec!=null and (spec.export_look or spec.anchor_pivot): creature_look.pivot(SKIM_FACING)
	visual.play(animation)
	_looked(library.data)
	return true

## Its look profile (CreatureLook): its spec's, else unlit, the frame's own
## colours as the sprite's built-in look showed them, at its anchor.
func _look_profile() -> CreatureLookProfile:
	if spec!=null: return spec.profile(ANCHOR,_data)
	return CreatureLookProfile.flung(CreatureLookProfile.Shading.UNLIT,ANCHOR)

## The depth radius its look's shaders sort by (m).
func _look_depth() -> float:
	if spec!=null and spec.export_look: return float((_data.get("runtime",{}) as Dictionary).get("body_radius_m",0.0))
	return spec.depth_radius if spec!=null else 0.0

## Its own values for its look, set before it is bound or shown again: its
## thrower's tint, the ground's ramp it wears.
func _look_style(style: CreatureLookStyle) -> void:
	if spec==null: return
	if spec.export_look: style.tint = _band()
	if spec.colouring=="thrower_element": style.tint = tint
	if not worn.is_empty(): style.key_swap(worn[0],worn[1])

## What it does once its look is shown: its drops in its tint's shades, or
## its dust and ramp in the colour of the ground it left. `data` is its
## library.json.
func _looked(_data: Dictionary) -> void:
	if spec==null: return
	match spec.colouring:
		"thrower_element":
			particle_colours.assign(spec.drop_shades.map(func(shade: float) -> Color: return Color(tint.r*shade,tint.g*shade,tint.b*shade).clamp()))
		"ground_at_start":
			var footfalls := Footfalls.of(self)
			if footfalls==null: return
			var colours := footfalls.ground_colours(origin)
			if colours.is_empty(): return
			particle_colours.assign(colours)
			wear(colours[0])

## Recolours its spec's key ramp round `ground` as its lit face (its spec's
## face tone, one light step a tone).
func wear(ground: Color) -> void:
	if spec==null: return
	var entry: Dictionary = KeyRamp.table().get(spec.ramp_creature,{})
	if entry.is_empty(): return
	var from: Array = entry.ramp
	worn = [from,KeyRamp.around(ground,spec.ramp_face_tone,from.size(),float(entry.light_step))]
	if creature_look==null: return
	creature_look.style.key_swap(worn[0],worn[1])
	creature_look.restyle()

func _physics_process(delta: float) -> void:
	# A parried ground flight flies back straight, on the creatures' side (below).
	if spec!=null and spec.flight=="level_ground" and hits==Hits.PLAYER:
		_skim(delta)
		return
	if spec!=null and spec.flight=="ballistic":
		_arc(delta)
		return
	age += delta
	var seconds := origin.distance_to(target)/maxf(speed,0.001)
	var share := age/seconds if seconds>0.0 else 1.0
	var arrives := share>=1.0 or age>=MAX_SECONDS
	share = minf(share,1.0)
	var before := global_position
	global_position = origin.lerp(target,share)+Vector3.UP*arc*PARABOLA*share*(1.0-share)
	_trail(delta)
	if hits==Hits.CREATURES:
		# Sent back by a parry: what is solid ends its way first, then the
		# first creature in it.
		var solid := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(before,global_position,SOLID_MASK))
		var stop: Vector3 = solid.position if not solid.is_empty() else global_position
		var body := _first_creature(before,stop)
		if body!=null: _break_on_body(body)
		elif not solid.is_empty():
			global_position = stop
			_break(false)
		elif arrives: _break(false)
	elif _meets_player():
		_meet_player()
	elif arrives:
		_break(false)

## It reached the player: a raised Rissschild answers once (spells.md §7.1)
## and catches it (it breaks without a hit) or, parried, sends it back; else
## it strikes the player.
func _meet_player() -> void:
	var impacts := WorldImpacts.of(self)
	var answer := SpellAuthority.GUARD_NONE
	if impacts!=null and impacts.authority!=null and is_instance_valid(impacts.player):
		answer = impacts.authority.spells.guard(impacts.player.actor_id)
	match answer:
		SpellAuthority.GUARD_PARRY: reflect(impacts.player)
		SpellAuthority.GUARD_BLOCK: _finish_break()
		_: _break(true)

## A parry sends it back (spells.md §7.1): as `by`'s now, on the creatures'
## side, straight toward whoever threw it (where it was thrown from when that
## one is gone), from where it is; it flies the way anew.
func reflect(by: Node3D) -> void:
	var thrower := source
	var back := origin
	# A ground flight flies back from where it is seen: its picture's lift goes into its place.
	if spec!=null and spec.flight=="level_ground":
		global_position.y += skim_lift
		if light!=null: light.position.y -= skim_lift
		if visual!=null: visual.position.y = 0.0
		skim_lift = 0.0
	if is_instance_valid(thrower):
		var lifted: Variant = thrower.get("altitude")
		back = thrower.global_position+Vector3.UP*(float(lifted) if lifted is float else 0.0)
	hits = Hits.CREATURES
	source = by
	origin = global_position
	target = back
	arc = 0.0
	age = 0.0
	velocity = (target-origin).normalized()*speed
	if visual!=null and visual.sprite_frames!=null:
		var turned := clip+"_"+OctantFacing.from_world(Vector3(velocity.x,0.0,velocity.z),"south")
		if visual.sprite_frames.has_animation(turned): visual.play(turned)

## The player stands in its way: close on the ground plane, and it is down
## at the player's height.
func _meets_player() -> bool:
	var impacts := WorldImpacts.of(self)
	if impacts==null or not is_instance_valid(impacts.player): return false
	var to: Vector3 = impacts.player.global_position-global_position
	return Vector2(to.x,to.z).length()<=hit_reach and -to.y>=0.0 and -to.y<=hit_height

## It breaks: on the player (the blow) or on the ground (the ground answers).
func _break(on_player: bool) -> void:
	var impacts := WorldImpacts.of(self)
	if impacts!=null:
		var at := impacts.player.global_position if on_player else global_position
		var blow := {"at":at,"reach":hit_reach if on_player else break_reach,"source":source if is_instance_valid(source) else null,
			"name":blow_name,"mobs":false,"player":on_player,"weight":break_weight,"ground":not on_player}
		if not element.is_empty(): blow["element"] = element
		if on_player:
			blow["damage"] = damage
			blow["effects"] = effects
			# A ground flight pushes the player along its way.
			if push>0.0:
				blow["push"] = push
				blow["forward"] = heading
		impacts.strike(blow)
		# Its thrower is heard where it met the player (an Elemental's voice).
		if on_player and spec!=null and not spec.hit_voice.is_empty() and is_instance_valid(source) and source.has_method("sound"): source.call("sound",spec.hit_voice,at)
	_finish_break()

## It breaks on the creature `body` (the creatures' side): the blow lands on
## that body only, whatever stands beside it.
func _break_on_body(body: Node3D) -> void:
	_strike_body(body,1.0)
	_finish_break()

## Its blow on the creature `body` alone, `share` of its damage, where it is
## now (the push leads away from there), not on whoever stands beside it.
func _strike_body(body: Node3D, share: float) -> void:
	var impacts := WorldImpacts.of(self)
	if impacts==null: return
	var blow := {"at":global_position,"reach":hit_reach,"source":source if is_instance_valid(source) else null,"name":blow_name,
		"mobs":true,"player":false,"sure":[body],"only":[body],"weight":break_weight,"ground":false,"damage":damage*share,"effects":effects,"status_mobs":true}
	if push>0.0: blow["push"] = push
	if not element.is_empty(): blow["element"] = element
	impacts.strike(blow)

## The first creature its way from `from` to `to` meets (the creatures'
## side), or null: the body whose edge comes within `hit_reach` of the
## swept segment on the ground plane at a height it can strike, nearest to
## `from`. A swept segment, so it cannot pass a body between two ticks.
func _first_creature(from: Vector3, to: Vector3) -> Node3D:
	return first_creature_in(get_tree(),source,from,to,hit_reach,hit_height)

## The swept creature rule without launching a projectile or changing a
## body: the first creature on the way.
static func first_creature_in(tree: SceneTree, by: Node3D, from: Vector3, to: Vector3, reach_m: float, height_m: float) -> Node3D:
	var met := creatures_in(tree,by,from,to,reach_m,height_m)
	return met[0] if not met.is_empty() else null

## Every creature its way from `from` to `to` meets, in the order met along
## its way (by the unclamped share, so two met past the segment's end keep
## their order; Codex 2026-10-24): each body whose edge comes within
## `reach_m` of the swept segment on the ground plane at a height it can
## strike (up to `height_m` above it), not `by` nor one that spares it.
static func creatures_in(tree: SceneTree, by: Node3D, from: Vector3, to: Vector3, reach_m: float, height_m: float) -> Array[Node3D]:
	var met: Array[Node3D] = []
	if tree==null: return met
	var way := Vector2(to.x-from.x,to.z-from.z)
	var length_sq := way.length_squared()
	var shares := {}
	for body: Object in WorldImpacts.targets(tree):
		if body==null or body==by or body.is_queued_for_deletion() or not body.is_visible_in_tree(): continue
		if body.has_method("spared_by") and body.spared_by(by): continue
		var offset := Vector2(body.global_position.x-from.x,body.global_position.z-from.z)
		var share := clampf(offset.dot(way)/length_sq,0.0,1.0) if length_sq>0.0 else 0.0
		var reach := reach_m+float(body.get_meta(ActorContact.RADIUS_META,0.0))
		if (offset-way*share).length()>reach: continue
		# A flier's body stands on the ground under its picture (FragmentMob.altitude).
		var lifted: Variant = body.get("altitude")
		var above: float = lerpf(from.y,to.y,share)-body.global_position.y-(float(lifted) if lifted is float else 0.0)
		if above<-reach_m or above>height_m: continue
		var node := WorldImpacts.found(body)
		shares[node] = offset.dot(way)/length_sq if length_sq>0.0 else 0.0
		met.append(node)
	met.sort_custom(func(a: Node3D, b: Node3D) -> bool: return float(shares[a])<float(shares[b]))
	return met

## What every break does after its blow: the particles, the sound, and it is gone.
func _finish_break() -> void:
	_shed(break_scale,break_strength)
	var audio := AudioDirector.of(self)
	if audio!=null and break_sound!=&"": audio.play(break_sound,global_position)
	_retire()

## A flight under gravity's step (BallisticFlight): every creature it met
## on the way is struck once with its share of the blow and flies on; what
## is solid, or its range, ends it with its full break.
func _arc(delta: float) -> void:
	age += delta
	var step := arc_flight.advance(get_world_3d().direct_space_state,delta,SOLID_MASK,
		func(from: Vector3, to: Vector3) -> Array[Node3D]: return creatures_in(get_tree(),source,from,to,hit_reach,hit_height))
	for met: Dictionary in step.struck:
		if not is_instance_valid(met.body): continue
		global_position = met.at
		_strike_body(met.body,float(met.share))
		pierced.emit(self,met.body)
	global_position = step.at
	velocity = arc_flight.velocity()
	flown = Vector2(global_position.x-origin.x,global_position.z-origin.z).length()
	_trail(delta)
	if step.ended: _break(false)

## Its trail sheds its particles every trail_every seconds of its flight.
func _trail(delta: float) -> void:
	trail_in -= delta
	if trail_in<=0.0:
		trail_in = trail_every
		_shed(TRAIL_AMOUNT,TRAIL_STRENGTH)

## How far along from `from` to `next` it meets `body` (0..1).
func _share_to(from: Vector3, next: Vector3, body: Node3D) -> float:
	return share_to(from,next,body)

## Shared with a flight under gravity (BallisticFlight): the very same
## share, without a projectile.
static func share_to(from: Vector3, next: Vector3, body: Node3D) -> float:
	var way := Vector2(next.x-from.x,next.z-from.z)
	if way.length_squared()<=0.0: return 0.0
	return clampf(Vector2(body.global_position.x-from.x,body.global_position.z-from.z).dot(way)/way.length_squared(),0.0,1.0)

## Its light in `colour` reaching `reach` m at `energy` (what glows gives
## real light; EffectLights).
func _glow(colour: Color, reach: float, energy: float) -> void:
	if light==null:
		light = OmniLight3D.new()
		light.omni_range = reach
		light.shadow_enabled = false
		add_child(light)
	light.light_color = colour
	EffectLights.want(light,energy)

## The band colour of its export's glow (library.json glow_colour).
func _band() -> Color:
	var colour: Array = _data.get("glow_colour",[255,255,255])
	return Color8(int(colour[0]),int(colour[1]),int(colour[2]))

## A ground flight's step (the Elemental's splinter): along its heading, its
## height settling to its picture's as it goes, the ground below followed;
## what is solid at its height breaks it, the player on its level within its
## reach meets it (`_meet_player`: the Rissschild's answer, else its blow),
## at its range it breaks.
func _skim(delta: float) -> void:
	age += delta
	var step := speed*delta
	var from := global_position
	var next := from+heading*step
	var at_height := Vector3.UP*height
	var exclude: Array[RID] = []
	if is_instance_valid(source) and source is CollisionObject3D: exclude.append((source as CollisionObject3D).get_rid())
	var solid := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from+at_height,next+at_height,SKIM_SOLID_MASK,exclude))
	# What is solid in its way ends it there, before anyone behind it.
	if not solid.is_empty():
		var wall: Vector3 = solid.position
		global_position = Vector3(wall.x,from.y,wall.z)
		_break(false)
		return
	flown += step
	height = lerpf(height,picture,clampf(step/settle_m,0.0,1.0))
	var ground := MobFooting.probe(get_world_3d().direct_space_state,next.x,next.z,from.y)
	global_position = Vector3(next.x,float(ground.position.y) if ground.has("position") else from.y,next.z)
	if _skims_player():
		_meet_player()
		return
	if flown>=range_m:
		_break(false)
		return
	trail_in -= delta
	if trail_in<=0.0:
		trail_in = trail_every
		_shed(TRAIL_AMOUNT,TRAIL_STRENGTH)
	_settle_lift()
	_show_skim()

## The player stands in a ground flight's way: within its reach of the
## player's edge on the ground plane, on its level.
func _skims_player() -> bool:
	var impacts := WorldImpacts.of(self)
	if impacts==null or not is_instance_valid(impacts.player): return false
	var to: Vector3 = impacts.player.global_position-global_position
	return absf(to.y)<=MobFooting.CLIMB and Vector2(to.x,to.z).length()<=hit_reach+PlayerScript.BODY_RADIUS

## A ground flight's lift: its height over its picture's.
func _settle_lift() -> void:
	skim_lift = CreatureLook.picture_rise(_data,height-picture)

## A ground flight's picture: lifted as far as its height stands above its
## picture's, its light at its picture's height over that, its glow whole.
func _show_skim() -> void:
	if creature_look==null: return
	var lift := skim_lift
	if _skim_state==null:
		_skim_state = CreatureLookState.new()
		_skim_state.channel = spec.channel
		var runtime: Dictionary = _data.get("runtime",{})
		var share := float(spec.glow) if spec.glow!=null else 1.0
		_skim_state.pass_values = [{"crack_glow":float(runtime.get("glow_strength",1.0))*share},{"halo_strength":float(runtime.get("halo_strength",0.0))*share}]
	_skim_state.lift = lift
	creature_look.present(_skim_state)
	if light!=null: light.position = Vector3(0.0,lift+picture,0.0)

## It leaves the world, or a pooled one goes back to its pool: hidden, still, dark.
func _retire() -> void:
	if spec==null or not spec.pooled:
		queue_free()
		return
	if light!=null: EffectLights.want(light,0.0)
	if sustain!=null: sustain.stop()
	visible = false
	set_physics_process(false)
	retired.emit(self)

func _shed(amount: float, strength: float) -> void:
	var footfalls := Footfalls.of(self)
	if particle.is_empty() or footfalls==null or footfalls.particles==null: return
	footfalls.particles.emit(particle,global_position,particle_colours,amount,-velocity.normalized(),strength)
