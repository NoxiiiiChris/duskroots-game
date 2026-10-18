class_name SpellFx
extends RefCounted
## What casting shows beside the body (spells v1, Documentation/plan/spells.md
## §5; the user's looks of 2026-10-17/18):
##   * a charge: lightning crackling at the hand and five rune segments at the
##     feet lighting up in turn (the first stands for the least share a
##     release gives), all flashing once it is full;
##   * the discharge: real rift lightning (SpellLightning);
##   * the Rissschild: a bubble round the whole figure floating just above the
##     ground, lightning veins on it and arcs crackling out of it, the air
##     behind the figure shimmering; it bursts from its hit;
##   * Bruchwelle: a bolt from above into its target with its ring running out
##     to the rim, a pressure wave opening over the circle and a hail of
##     bolts striking inside it (its rim's dust is RingSpell's flipbook);
##   * Glutatem (feel pass 2's flipbooks, user 2026-10-18): flame tongues
##     licking at the hands and fire balls rolling out along the aim that
##     cool to smoke, a few every beat, fanned out in a fixed spread.
## Rift energy is geometry with pixel-quantised shaders; what glows gives real
## light through EffectLights (the many small bolts give none: the light
## budget). Each sounds as it shows (Documentation/audio/sfx-master-plan.md
## §4.13; loops keyed per caster). Presentation only: nothing here decides a
## hit. One per caster (RiftToolMagic).

const SHIELD_SHADER := preload("res://art/shaders/fx/dr_fx_rift_shield.gdshader")
const SHIELD_NEAR_SHADER := preload("res://art/shaders/fx/dr_fx_rift_shield_near.gdshader")
const DOME_SHADER := preload("res://art/shaders/fx/dr_fx_rift_dome.gdshader")
const RUNES_SHADER := preload("res://art/shaders/fx/dr_fx_charge_runes.gdshader")
## The sounds and the loops (their keys get this caster's id).
const SOUND_CHARGE := &"sfx_spl_discharge_charge"
const SOUND_RUNE := &"sfx_spl_discharge_rune"
const SOUND_FULL := &"sfx_spl_discharge_full"
const SOUND_RELEASE := &"sfx_spl_discharge_release"
const SOUND_SHIELD_RAISE := &"sfx_spl_shield_raise"
const SOUND_SHIELD_LOOP := &"sfx_spl_shield_loop"
const SOUND_SHIELD_PARRY := &"sfx_spl_shield_parry"
const SOUND_SHIELD_BLOCK := &"sfx_spl_shield_block"
const SOUND_SHIELD_BREAK := &"sfx_spl_shield_break"
const SOUND_WAVE_STRIKE := &"sfx_spl_wave_strike"
const SOUND_WAVE_HAIL := &"sfx_spl_wave_hail"
const SOUND_BREATH_START := &"sfx_spl_breath_start"
const SOUND_BREATH_LOOP := &"sfx_spl_breath_loop"
const SOUND_BREATH_END := &"sfx_spl_breath_end"
const SOUND_RISER := &"sfx_spl_discharge_riser"
const LOOP_CHARGE := "spell_charge_%d"
const LOOP_RISER := "spell_riser_%d"
const LOOP_SHIELD := "spell_shield_%d"
const LOOP_BREATH := "spell_breath_%d"
## The loops follow what they sound for (user 2026-10-18: "not dynamic
## enough"): they come in at once (SOUND_FADE_IN_S); a charge's loop rises
## from CHARGE_VOLUME_DB.x and CHARGE_PITCH.x to .y with its share, its riser
## beside it, and trembles once it is full (FULL_TREMOLO_DB deep at
## FULL_TREMOLO_HZ); the shield's and the breath's swell by SWELL_DB and
## SWELL_PITCH with every bright beat of the arcs and every beat of fire
## balls, settling over SWELL_S.
const SOUND_FADE_IN_S := 0.05
const CHARGE_VOLUME_DB := Vector2(-8.0,0.0)
const CHARGE_PITCH := Vector2(0.85,1.2)
const FULL_TREMOLO_DB := 4.0
const FULL_TREMOLO_HZ := 6.0
const SWELL_DB := 4.0
const SWELL_PITCH := 0.06
const SWELL_S := 0.15
## Where the breath's loop starts in its take (s): the take
## sfx_spl_breath_loop_01 is quiet for its first 2.5 s (measured 2026-10-18:
## -28 to -41 dB RMS, -22 dB from 2.75 s on), longer than a breath lasts.
const BREATH_LOOP_FROM_S := 2.75
## The bubble: its radius (m; the figure reads 1.75 m and its head stands
## about 2.1 m up in the world), how far its bottom floats over the ground,
## the texel it is drawn in (the spell clips' texel: 2 x 0.0079 m), its
## mesh's segments and how much larger the mesh is than the bubble (its
## polygon must cover the round outline the shader draws), its light.
const SHIELD_RADIUS := 1.15
const SHIELD_LIFT := 0.1
const SHIELD_TEXEL := 0.0158
const SHIELD_SEGMENTS := 24
const SHIELD_RINGS := 12
const SHIELD_MESH_MARGIN := 1.04
const SHIELD_LIGHT_RANGE := 2.6
const SHIELD_LIGHT_ENERGY := 0.8
## The arcs crackling out of the bubble: how strong (a crackle's share).
const SHIELD_ARCS_SHARE := 0.45
## A break: the whole bubble flashes for the first share, then it bursts
## away from the hit over BREAK_SECONDS.
const BREAK_SECONDS := 0.3
const BREAK_FLASH := 0.25
## Splinters where it breaks (PixelParticles preset, scale, strength).
const SPLINTERS := "chunks"
const SPLINTER_SCALE := 2.5
const SPLINTER_STRENGTH := 2.0
## A charge's runes: how many, the ring they lie on (m, inner and outer), the
## quad that holds them (m), how far over the ground (m).
const RUNES := 5
const RUNES_INNER := 0.5
const RUNES_OUTER := 0.72
const RUNES_QUAD := 1.6
const RUNES_LIFT := 0.04
## The breath's flipbooks: their library (its runtime holds the clips and the
## stream: balls_per_beat, travel_s, start_m, reach_m, spread_deg), a beat
## (s), the power of the balls' easing (the library's `ease`), the step and
## start of the fixed spread of their headings (shares of a turn), its light
## and how far ahead of the hands it stands (m).
const BREATH_ROOT := "res://assets/runtime/spells/glutatem/v1/"
const BREATH_BEAT_S := 0.1
const BREATH_EASE := 1.6
const BREATH_SPREAD_STEP := 0.618
const BREATH_SPREAD_FROM := 0.3
const BREATH_LIGHT := Color8(255,196,72)
const BREATH_LIGHT_RANGE := 4.0
const BREATH_LIGHT_ENERGY := 1.3
const BREATH_LIGHT_AHEAD_M := 1.0
## Bruchwelle: how high over its target the bolts start (m); its pressure
## wave opens from WAVE_FROM of its radius to the whole over WAVE_OPEN_S and
## is gone after WAVE_SECONDS; WAVE_BOLTS bolts strike inside the circle (out
## to WAVE_BOLTS_OUT of its radius) one every WAVE_BOLT_EVERY_S, each with a
## small ring of WAVE_BOLT_RING m.
const WAVE_SKY_M := 7.0
const WAVE_FROM := 0.15
const WAVE_OPEN_S := 0.25
const WAVE_SECONDS := 0.35
const WAVE_BOLTS := 5
const WAVE_BOLTS_OUT := 0.8
const WAVE_BOLT_EVERY_S := 0.06
const WAVE_BOLT_RING := 0.5

var world: Node3D
var _crackle: SpellLightning
var _runes: MeshInstance3D
var _runes_lit := 0
var _breath_at := Vector3.ZERO
var _shell: MeshInstance3D
var _shell_light: OmniLight3D
var _shell_arcs: SpellLightning
var _breaking := 0.0
var _tongue: AnimatedSprite3D
var _tongue_sprites: SpellSprites
var _breath_light: OmniLight3D
var _breath_left := 0.0
var _balls := 0
var _shield_flashes := 0
## When each loop last swelled (ms, by its key).
var _swells := {}
## Bruchwelle's waves on show: {dome, age, radius, element, bolts: [{at,
## ground, time}] still to strike}.
var _waves: Array[Dictionary] = []
## The strikes on show (the discharge's, Bruchwelle's), so clear() takes them.
var _strikes: Array[SpellLightning] = []
var _seed := RandomNumberGenerator.new()

## How many of a charge's runes glow at `share` (0..1) when a release gives
## `least` at least: the first from `least` on, the last at a full charge.
static func runes_lit(share: float, least: float) -> int:
	var lit := 0
	for rune in range(RUNES):
		if share>=lerpf(least,1.0,float(rune)/float(RUNES-1))-0.0001: lit += 1
	return lit

## A charge of `share` (0..1; a release gives `least` at least): lightning
## crackles round the hand at `hand`, the runes glow at the feet at `feet`.
func charge(hand: Vector3, feet: Vector3, share: float, least: float, element: String) -> void:
	if world==null: return
	if not is_instance_valid(_runes): _runes = _rune_quad(RiftFx.style(element))
	_runes.global_position = feet+Vector3.UP*RUNES_LIFT
	if not is_instance_valid(_crackle):
		_crackle = SpellLightning.crackling(world,hand,element)
		# Its sounds stand with the runes at the caster's feet (the crackle's
		# node stays at the origin: its vertices are world points).
		var audio := _audio()
		if audio!=null:
			audio.start_loop(_loop(LOOP_CHARGE),SOUND_CHARGE,_runes,0.0,SOUND_FADE_IN_S)
			audio.start_loop(_loop(LOOP_RISER),SOUND_RISER,_runes,0.0,0.0)
	_crackle.hold(hand,share)
	_crackle.foot = feet
	var lit := runes_lit(share,least)
	if lit>_runes_lit: _sound(SOUND_FULL if lit>=RUNES else SOUND_RUNE,feet)
	_runes_lit = lit
	_shape_charge(share,lit>=RUNES)
	var material := _runes.material_override as ShaderMaterial
	material.set_shader_parameter("lit",float(lit))
	material.set_shader_parameter("full",1.0 if lit>=RUNES else 0.0)

## The charge's loop rises with its `share` and trembles once it is `full`.
func _shape_charge(share: float, full: bool) -> void:
	var audio := _audio()
	if audio==null: return
	var volume := lerpf(CHARGE_VOLUME_DB.x,CHARGE_VOLUME_DB.y,share)
	if full: volume -= FULL_TREMOLO_DB*(0.5+0.5*sin(Time.get_ticks_msec()/1000.0*TAU*FULL_TREMOLO_HZ))
	audio.shape_loop(_loop(LOOP_CHARGE),volume,lerpf(CHARGE_PITCH.x,CHARGE_PITCH.y,share))

func end_charge() -> void:
	_stop_loop(LOOP_CHARGE)
	_stop_loop(LOOP_RISER)
	_runes_lit = 0
	if is_instance_valid(_crackle): _crackle.stop()
	_crackle = null
	if is_instance_valid(_runes): _runes.queue_free()
	_runes = null

## The discharge strikes from `from` to `to` as rift lightning, its ring on
## the `ground` height under `to` (NAN: none).
func lightning(from: Vector3, to: Vector3, element: String, ground: float = NAN) -> void:
	if world==null: return
	_keep(SpellLightning.strike(world,from,to,element,ground))
	_sound(SOUND_RELEASE,from)

## The bubble round the figure standing at `at`, facing `heading` (its break
## comes from there), in `element`'s colours while raised.
func shield(at: Vector3, element: String, heading: Vector3 = Vector3.FORWARD) -> void:
	if world==null or _breaking>0.0: return
	var centre := at+Vector3.UP*(SHIELD_RADIUS+SHIELD_LIFT)
	if not is_instance_valid(_shell):
		var look := RiftFx.style(element)
		_shell = _bubble(SHIELD_RADIUS,look,SHIELD_SHADER,SHIELD_NEAR_SHADER)
		# It goes with the views by the figure's feet under it.
		_paint(_shell,"foot_below",SHIELD_RADIUS+SHIELD_LIFT)
		_shell_light = OmniLight3D.new()
		_shell_light.omni_range = SHIELD_LIGHT_RANGE
		_shell_light.light_color = look.mid
		_shell_light.shadow_enabled = false
		_shell.add_child(_shell_light)
		EffectLights.want(_shell_light,SHIELD_LIGHT_ENERGY)
		_shell_arcs = SpellLightning.crackling(world,centre,element,SHIELD_RADIUS,false)
		_sound(SOUND_SHIELD_RAISE,centre)
		var audio := _audio()
		if audio!=null: audio.start_loop(_loop(LOOP_SHIELD),SOUND_SHIELD_LOOP,_shell,0.0,SOUND_FADE_IN_S)
		_shield_flashes = _shell_arcs.flashes
	_shell.global_position = centre
	if is_instance_valid(_shell_arcs):
		_shell_arcs.hold(centre,SHIELD_ARCS_SHARE)
		_shell_arcs.foot = at
		_swell(LOOP_SHIELD,_shell_arcs.flashes!=_shield_flashes)
		_shield_flashes = _shell_arcs.flashes
	if heading.length_squared()>0.0001: _paint(_shell,"hit_dir",Vector3(heading.x,0.3,heading.z).normalized())

## The bubble goes: at once when lowered; broken by a hit, it flashes and
## bursts away from the hit's side, splinters flying, sounding as it answered
## the hit (`answer`: SpellAuthority.GUARD_PARRY or GUARD_BLOCK; none when
## the pool ran dry). Its arcs stop either way.
func end_shield(broken: bool, answer: String = "") -> void:
	if not is_instance_valid(_shell): return
	_stop_arcs()
	_stop_loop(LOOP_SHIELD)
	if broken and _breaking<=0.0:
		if answer==SpellAuthority.GUARD_PARRY: _sound(SOUND_SHIELD_PARRY,_shell.global_position)
		elif answer==SpellAuthority.GUARD_BLOCK: _sound(SOUND_SHIELD_BLOCK,_shell.global_position)
		_sound(SOUND_SHIELD_BREAK,_shell.global_position)
		_breaking = BREAK_SECONDS
		var material := _shell.material_override as ShaderMaterial
		_paint(_shell,"flash",1.0)
		var footfalls := Footfalls.of(_shell)
		if footfalls!=null and footfalls.particles!=null:
			var look := {"core":material.get_shader_parameter("core"),"mid":material.get_shader_parameter("mid"),"edge":material.get_shader_parameter("edge")}
			var hit: Vector3 = material.get_shader_parameter("hit_dir")
			footfalls.particles.emit(SPLINTERS,_shell.global_position+hit*SHIELD_RADIUS,[look.core,look.mid,look.edge],SPLINTER_SCALE,hit,SPLINTER_STRENGTH)
		return
	if not broken: _drop_shell()

## Bruchwelle strikes `target` (on the ground) over a circle of `radius` m;
## `ground_at` (a point -> the ground's height under it, NAN over a gorge)
## sets its hail of bolts down on the ground inside the circle.
func break_wave(target: Vector3, radius: float, element: String, ground_at: Callable = Callable()) -> void:
	if world==null: return
	_keep(SpellLightning.strike(world,target+Vector3.UP*WAVE_SKY_M,target,element,target.y,radius))
	_sound(SOUND_WAVE_STRIKE,target)
	var look := RiftFx.style(element)
	var dome := _bubble(radius,look,DOME_SHADER)
	dome.global_position = target
	_open(dome,radius,WAVE_FROM)
	var bolts: Array[Dictionary] = []
	for index in range(WAVE_BOLTS):
		# Spread round the circle (each in its own sector), at a random reach.
		var turn := TAU*(float(index)+_seed.randf())/float(WAVE_BOLTS)
		var at := target+Vector3.RIGHT.rotated(Vector3.UP,turn)*radius*WAVE_BOLTS_OUT*sqrt(_seed.randf())
		var ground: float = ground_at.call(at) if ground_at.is_valid() else target.y
		bolts.append({"at":at,"ground":ground,"time":WAVE_BOLT_EVERY_S*float(index+1)})
	_waves.append({"dome":dome,"age":0.0,"radius":radius,"element":element,"bolts":bolts})

## Glutatem breathed from `hands` along `heading` for `delta` s more, drawn
## by `sprites`: the tongue licks at the hands, and on every beat the balls
## of the beat roll out, the clips in turn. Nothing shows while its library
## is not loaded.
func breath(sprites: SpellSprites, hands: Vector3, heading: Vector3, delta: float) -> void:
	if world==null or sprites==null: return
	var runtime := sprites.runtime_of(BREATH_ROOT)
	var flat := Vector3(heading.x,0.0,heading.z)
	if runtime.is_empty() or flat.length_squared()<0.000001: return
	flat = flat.normalized()
	var tongue := str(runtime.get("tongue_clip",""))
	if is_instance_valid(_tongue) and _tongue.visible: sprites.steer(_tongue,tongue,hands,flat)
	else:
		_tongue = sprites.loop(BREATH_ROOT,tongue,hands,flat)
		_tongue_sprites = sprites
	if not is_instance_valid(_breath_light):
		_breath_light = OmniLight3D.new()
		_breath_light.omni_range = BREATH_LIGHT_RANGE
		_breath_light.light_color = BREATH_LIGHT
		_breath_light.shadow_enabled = false
		world.add_child(_breath_light)
		_sound(SOUND_BREATH_START,hands)
		var audio := _audio()
		if audio!=null: audio.start_loop(_loop(LOOP_BREATH),SOUND_BREATH_LOOP,_breath_light,0.0,SOUND_FADE_IN_S,BREATH_LOOP_FROM_S)
	_breath_at = hands
	_breath_light.global_position = hands+flat*BREATH_LIGHT_AHEAD_M
	EffectLights.want(_breath_light,BREATH_LIGHT_ENERGY)
	var clips: Array = runtime.get("ball_clips",[])
	if clips.is_empty(): return
	_breath_left -= delta
	_swell(LOOP_BREATH,_breath_left<=0.0)
	while _breath_left<=0.0:
		_breath_left += BREATH_BEAT_S
		for ball in range(int(runtime.get("balls_per_beat",0))):
			var turn := (fmod(float(_balls)*BREATH_SPREAD_STEP+BREATH_SPREAD_FROM,1.0)*2.0-1.0)*deg_to_rad(float(runtime.get("spread_deg",0.0)))
			sprites.fling(BREATH_ROOT,str(clips[_balls%clips.size()]),hands,flat.rotated(Vector3.UP,turn),float(runtime.get("start_m",0.0)),
				float(runtime.get("reach_m",0.0)),float(runtime.get("travel_s",0.0)),BREATH_EASE)
			_balls += 1

## The breath stops: the tongue goes, its light too; the balls already rolling
## play out.
func end_breath() -> void:
	if is_instance_valid(_breath_light):
		_stop_loop(LOOP_BREATH)
		_sound(SOUND_BREATH_END,_breath_at)
	if is_instance_valid(_tongue) and is_instance_valid(_tongue_sprites): _tongue_sprites.let_go(_tongue)
	_tongue = null
	_tongue_sprites = null
	if is_instance_valid(_breath_light):
		EffectLights.want(_breath_light,0.0)
		_breath_light.queue_free()
	_breath_light = null
	_breath_left = 0.0
	_balls = 0

## One frame: a breaking bubble bursts away and goes; Bruchwelle's waves open,
## their bolts strike, and they go.
func tick(delta: float) -> void:
	_tick_waves(delta)
	if _breaking<=0.0: return
	_breaking -= delta
	if is_instance_valid(_shell):
		var done := 1.0-clampf(_breaking/BREAK_SECONDS,0.0,1.0)
		_paint(_shell,"flash",1.0 if done<BREAK_FLASH else 0.0)
		_paint(_shell,"break_t",clampf((done-BREAK_FLASH)/(1.0-BREAK_FLASH),0.0,1.0))
	if _breaking<=0.0: _drop_shell()

## Everything shown goes at once (the world closes, the tool rests).
func clear() -> void:
	end_charge()
	end_breath()
	_drop_shell()
	for wave: Dictionary in _waves:
		if is_instance_valid(wave.dome): (wave.dome as Node).queue_free()
	_waves.clear()
	for strike: SpellLightning in _strikes:
		if is_instance_valid(strike) and not strike.is_queued_for_deletion(): strike.stop()
	_strikes.clear()

## A bubble of rift energy (dr_fx_rift_bubble, drawn by `shader`, then by
## `near_shader` when given: the Rissschild's far side, then its near side) of
## `radius` m in `look`'s tones, in the world: the Rissschild and Bruchwelle's
## wave.
func _bubble(radius: float, look: Dictionary, shader: Shader, near_shader: Shader = null) -> MeshInstance3D:
	var bubble := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius*SHIELD_MESH_MARGIN
	sphere.height = radius*SHIELD_MESH_MARGIN*2.0
	sphere.radial_segments = SHIELD_SEGMENTS
	sphere.rings = SHIELD_RINGS
	bubble.mesh = sphere
	var material := ShaderMaterial.new()
	material.shader = shader
	for key: String in ["core","mid","edge"]: material.set_shader_parameter(key,look[key])
	material.set_shader_parameter("radius",radius)
	material.set_shader_parameter("texel",SHIELD_TEXEL)
	if near_shader!=null:
		var near := material.duplicate() as ShaderMaterial
		near.shader = near_shader
		near.render_priority = material.render_priority+1
		material.next_pass = near
	bubble.material_override = material
	bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bubble.top_level = true
	world.add_child(bubble)
	return bubble

## Sets the shader parameter `key` of `bubble` on every pass it is drawn in.
func _paint(bubble: MeshInstance3D, key: StringName, value: Variant) -> void:
	var material := bubble.material_override as ShaderMaterial
	while material!=null:
		material.set_shader_parameter(key,value)
		material = material.next_pass as ShaderMaterial

## A wave of full `radius` m open to the share `open` of it: the shader's
## round and the mesh scaled alike, so its depth stays its own.
func _open(dome: MeshInstance3D, radius: float, open: float) -> void:
	_paint(dome,"radius",radius*open)
	dome.scale = Vector3.ONE*open

## The flat quad a charge's runes are drawn on, in `look`'s tones.
func _rune_quad(look: Dictionary) -> MeshInstance3D:
	var runes := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(RUNES_QUAD,RUNES_QUAD)
	runes.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = RUNES_SHADER
	for key: String in ["core","mid","edge"]: material.set_shader_parameter(key,look[key])
	material.set_shader_parameter("size",RUNES_QUAD)
	material.set_shader_parameter("inner",RUNES_INNER)
	material.set_shader_parameter("outer",RUNES_OUTER)
	material.set_shader_parameter("texel",SHIELD_TEXEL)
	runes.material_override = material
	runes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	runes.top_level = true
	world.add_child(runes)
	return runes

func _tick_waves(delta: float) -> void:
	for wave: Dictionary in _waves.duplicate():
		wave.age = float(wave.age)+delta
		var dome: MeshInstance3D = wave.dome
		var bolts: Array[Dictionary] = wave.bolts
		while not bolts.is_empty() and float(wave.age)>=float(bolts[0].time):
			var bolt: Dictionary = bolts.pop_front()
			var at: Vector3 = bolt.at
			var ground: float = bolt.ground
			var down := Vector3(at.x,ground if not is_nan(ground) else (dome.global_position.y if is_instance_valid(dome) else at.y),at.z)
			if world==null: continue
			_keep(SpellLightning.strike(world,down+Vector3.UP*WAVE_SKY_M,down,str(wave.element),ground,WAVE_BOLT_RING,false))
			_sound(SOUND_WAVE_HAIL,down)
		if float(wave.age)>=WAVE_SECONDS or not is_instance_valid(dome):
			if is_instance_valid(dome): dome.queue_free()
			if bolts.is_empty(): _waves.erase(wave)
			continue
		_open(dome,float(wave.radius),lerpf(WAVE_FROM,1.0,clampf(float(wave.age)/WAVE_OPEN_S,0.0,1.0)))

## Keeps `strike` until it goes by itself (the ones gone are dropped here).
func _keep(strike: SpellLightning) -> void:
	for index in range(_strikes.size()-1,-1,-1):
		if not is_instance_valid(_strikes[index]) or _strikes[index].is_queued_for_deletion(): _strikes.remove_at(index)
	_strikes.append(strike)

## The director of the caster's world (null without one: tests, tools).
func _audio() -> AudioDirector:
	return AudioDirector.of(world) if world!=null else null

func _sound(id: StringName, at: Vector3) -> void:
	var audio := _audio()
	if audio!=null: audio.play(id,at)

## This caster's key of the loop `key` (another caster's loops are its own).
func _loop(key: String) -> StringName:
	return StringName(key % get_instance_id())

func _stop_loop(key: String) -> void:
	_swells.erase(key)
	var audio := _audio()
	if audio!=null: audio.stop_loop(_loop(key))

## The loop `key` swells now when `kick`, and settles over SWELL_S.
func _swell(key: String, kick: bool) -> void:
	var now := Time.get_ticks_msec()
	if kick: _swells[key] = now
	var audio := _audio()
	if audio==null or not _swells.has(key): return
	var left := clampf(1.0-(now-int(_swells[key]))/1000.0/SWELL_S,0.0,1.0)
	audio.shape_loop(_loop(key),SWELL_DB*left,1.0+SWELL_PITCH*left)

func _stop_arcs() -> void:
	if is_instance_valid(_shell_arcs): _shell_arcs.stop()
	_shell_arcs = null

func _drop_shell() -> void:
	_stop_arcs()
	_stop_loop(LOOP_SHIELD)
	if is_instance_valid(_shell_light): EffectLights.want(_shell_light,0.0)
	if is_instance_valid(_shell): _shell.queue_free()
	_shell = null
	_breaking = 0.0
