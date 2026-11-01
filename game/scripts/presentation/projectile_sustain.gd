class_name ProjectileSustain
extends Node3D
## What a flying projectile carries with it beside its trail and light
## (ProjectileSustainSpec; bolt v2 sustain, user 2026-10-21, looks
## 2026-10-25), a part of its MobProjectile:
##   * its wisp: puffs of its element's smoke, steam or dust shed where it
##     flies (PixelParticles), in the elements that have one;
##   * its motes: texel quads of the particles' look orbiting its core level
##     with the ground (the near half before it, the far half behind), their
##     turn set by the flight's age (the same in every co-op view), each
##     twinkling between its two sizes on the beat;
##   * its contact shadow on the ground under it, shrinking and fading with
##     its height (ContactShadow), gone past the spec's reach (over a gorge);
##     in standing cover the cover darkens under it as under a creature's
##     (GroundCoverField.SHADOW_GROUP, user 2026-10-25).
## The projectile starts it when it flies and stops it when it retires.

## What its shadow lies on (the surfaces a spell's impact ring lies on).
const GROUND_MASK := PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES|PhysicsLayers.CLIFFS|PhysicsLayers.PIECES

var spec: ProjectileSustainSpec
var motes: MultiMeshInstance3D
## Its contact shadow (also shading the cover: GroundCoverField.SHADOW_GROUP).
var contact_shadow: ContactShadow
## The ground under it (NAN: none within the shadow's reach).
var ground := NAN
var _wisp: Array[Color] = []
var _mote_colours: Array[Color] = []
var _wisp_in := 0.0
var _age := 0.0
var _last := Vector3.ZERO

## Shows `sustain` in `element_id`, its motes in `colours` (in turn) from
## where its projectile is now. Add it to the projectile first.
func start(sustain: ProjectileSustainSpec, element_id: String, colours: Array[Color]) -> void:
	spec = sustain
	_wisp = sustain.wisp_for(element_id)
	_mote_colours = colours
	_wisp_in = 0.0
	_age = 0.0
	_last = global_position
	ground = NAN
	_build_motes()
	if sustain.shadow_size!=Vector2.ZERO and contact_shadow==null:
		contact_shadow = ContactShadow.create(sustain.shadow_size)
		contact_shadow.top_level = true
		add_child(contact_shadow)
	if contact_shadow!=null:
		contact_shadow.visible = false
		add_to_group(GroundCoverField.SHADOW_GROUP)
	visible = true
	set_process(true)
	set_physics_process(true)

## Hides it until its projectile flies again (a pooled one).
func stop() -> void:
	remove_from_group(GroundCoverField.SHADOW_GROUP)
	visible = false
	set_process(false)
	set_physics_process(false)

## The ground under it within the shadow's reach, and its wisp where it flew.
func _physics_process(delta: float) -> void:
	if spec==null: return
	var at := global_position
	var below := Vector3.DOWN*maxf(spec.shadow_reach_m,0.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at,at+below,GROUND_MASK)) if below.y<0.0 else {}
	ground = float((hit.position as Vector3).y) if not hit.is_empty() else NAN
	_wisp_in -= delta
	if _wisp_in<=0.0 and not _wisp.is_empty():
		_wisp_in = spec.wisp_every
		var footfalls := Footfalls.of(self)
		if footfalls!=null and footfalls.particles!=null:
			var back := _last-at
			footfalls.particles.emit(spec.wisp_particle,at,_wisp,1.0,back.normalized() if back.length_squared()>0.000001 else Vector3.ZERO)
	_last = at

## Its motes round the core and its shadow under it.
func _process(delta: float) -> void:
	if spec==null: return
	_age += 0.0 if PictureHold.held(self) else delta
	var foot := ground if not is_nan(ground) else global_position.y
	if motes!=null: _place_motes(foot)
	if contact_shadow!=null:
		contact_shadow.visible = not is_nan(ground)
		if contact_shadow.visible:
			contact_shadow.global_position = Vector3(global_position.x,ground+ContactShadow.GROUND_LIFT,global_position.z)
			contact_shadow.follow(global_position.y-ground)

## Mote `index` of `count` at `age` (s): its offset from the core, level
## with the ground (m), snapped to the particles' texels.
static func mote_offset(index: int, count: int, age: float, radius: float, turn_s: float) -> Vector3:
	var angle := TAU*(age/turn_s+float(index)/float(count))
	return (Vector3(cos(angle),0.0,sin(angle))*radius/PixelParticles.TEXEL).floor()*PixelParticles.TEXEL

## Mote `index`'s size at `age` (texels): one of `texels` on each beat in turn.
static func mote_texels(index: int, age: float, texels: Array[int]) -> int:
	return texels[posmod(floori(age/PixelParticles.BEAT_S)+index,texels.size())]

func _place_motes(foot: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var facing := global_basis.inverse()*(camera.global_basis if camera!=null else Basis.IDENTITY)
	var multimesh := motes.multimesh
	for index in range(multimesh.instance_count):
		var size := float(mote_texels(index,_age,spec.mote_texels))*PixelParticles.TEXEL
		var offset := global_basis.inverse()*mote_offset(index,multimesh.instance_count,_age,spec.mote_radius_m,spec.mote_turn_s)
		multimesh.set_instance_transform(index,Transform3D(facing.scaled(Vector3.ONE*size),offset))
		multimesh.set_instance_color(index,_mote_colours[index%_mote_colours.size()] if not _mote_colours.is_empty() else Color.WHITE)
		multimesh.set_instance_custom_data(index,Color(foot,0.0,0.0,0.0))

## Its motes' one MultiMesh (the particles' look), made once, sized to the spec.
func _build_motes() -> void:
	if spec.mote_count<=0:
		if motes!=null: motes.visible = false
		return
	if motes==null:
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.use_custom_data = true
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		var look := ShaderMaterial.new()
		look.shader = PixelParticles.SHADER
		quad.material = look
		multimesh.mesh = quad
		motes = MultiMeshInstance3D.new()
		motes.name = "Motes"
		motes.multimesh = multimesh
		motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(motes)
	motes.multimesh.instance_count = spec.mote_count
	motes.visible = true
