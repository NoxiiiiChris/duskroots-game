class_name SlimeForm
extends RefCounted
## The form a Slime wears by its element (user 2026-10-09: a silhouette per
## element, so the element reads without the colour). The forms, how each is
## built and what the game shows of it are one table,
## tools/blender_pixel/characters/slime/character.json "forms", exported
## with the plain Slime (library.json "forms"). A form is the same rig and
## the same clips with its own body, material or attachment, exported beside
## the plain Slime, or the plain frames dressed here: a glow band that flows
## (the magma form's cracks), a ring of light as a shader pass, a real
## light. An element without a form, or a form whose export is missing, is
## the plain Slime (fail closed).

## What a halo surrounds: the table's name and dr_creature_crack_halo's halo_source.
const HALO_SOURCES := {"silhouette":1,"band":2}
## What a form adds to the sound of its lunge's landing (by its id): the
## sprout's leaves shake, the magma crust sizzles.
const LAND_SOUNDS := {"sprout":&"sfx_cr_slime_leaf","magma":&"sfx_cr_slime_sizzle"}
## The glow band's bounds with which nothing glows (the ramp shader's defaults).
const NO_GLOW := Vector2(256.0,-1.0)
## A form's light sits at this share of the body's height and falls off so.
const LIGHT_HEIGHT_SHARE := 0.5
const LIGHT_ATTENUATION := 1.6
## It shines only this near the point the camera looks at (m; many slimes,
## few lights; CreatureLook.from_view), through the one budget of every
## creature's effect lights (EffectLights), looked at every so many seconds.
const LIGHT_SIGHT := 24.0
const LIGHT_LOOK_S := 0.5

var element := ""
## The form's row of the table ({}: the plain Slime). `id`; `plain`: it wears
## the plain frames; `radius`: its body's width against the plain body's;
## `glow`, `ember`: the colours its glow band runs between, `flow`: the
## glow's waves a second; `halo`: a ring of light (`source`, `radius` in
## texels, `strength`), in the glow colour or the element's; `light`: a real
## light (`energy`, `range_m` at the normal size class).
var spec: Dictionary = {}
var halo_material: ShaderMaterial
var light: OmniLight3D
var _look_in := 0.0

## The form of `of_element` by the table of the plain Slime's export.
func _init(of_element: String = "", plain_data: Dictionary = {}) -> void:
	element = of_element
	spec = row(plain_data,of_element)

## The table's row for an element ({}: none).
static func row(plain_data: Dictionary, of_element: String) -> Dictionary:
	var forms: Dictionary = plain_data.get("forms",{})
	for form_id: String in forms:
		if str(forms[form_id].get("element",""))==of_element and not of_element.is_empty():
			var found: Dictionary = (forms[form_id] as Dictionary).duplicate()
			found["id"] = form_id
			return found
	return {}

## The form's id ("": the plain Slime).
func id() -> String:
	return str(spec.get("id",""))

## The sound its lunge's landing adds (&"": none).
func land_sound() -> StringName:
	return LAND_SOUNDS.get(id(),&"")

## Its body's width against the plain body's.
func radius() -> float:
	return float(spec.get("radius",1.0))

## The runtime export an element's Slime shows: its form's own folder beside
## the plain one (`plain_root`), or the plain one.
static func root(plain_root: String, of_element: String) -> String:
	var form := row(Creature.library_of(plain_root).data,of_element)
	if form.is_empty() or bool(form.get("plain",false)): return plain_root
	var own := plain_root.trim_suffix("/")+"_"+str(form.id)+"/"
	return own if Creature.library_exists(own) else plain_root

static func _colour(rgb: Variant, fallback: Color) -> Color:
	return Color8(int(rgb[0]),int(rgb[1]),int(rgb[2])) if rgb is Array and (rgb as Array).size()==3 else fallback

## Its look (CreatureLookProfile), made at each dress from its row and the
## export's data (`data`; never cached, never changed once bound): the
## palette ramp with the form's glow band on the body, its ring of light as
## a second pass of the halo shader, the sprite's alpha cut as the Slime
## always drew.
func look_profile(data: Dictionary) -> CreatureLookProfile:
	var profile := CreatureLookProfile.new()
	profile.shading = CreatureLookProfile.Shading.RAMP
	profile.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	profile.body_setup = _setup_body
	var source := int(HALO_SOURCES.get(str(spec.get("halo",{}).get("source","")),0))
	if source==HALO_SOURCES.silhouette or (source==HALO_SOURCES.band and _glows(data)): profile.halo_setup = _setup_halo
	return profile

## Whether its glow band shows: the form has a glow and the export the band.
func _glows(data: Dictionary) -> bool:
	return spec.has("glow") and (data.get("palette_ramp",{}) as Dictionary).has("glow_lo")

## The colour of its glow and its ring: the form's, else its element's tint.
func _glow_colour() -> Color:
	return _colour(spec.get("glow"),Entity.ELEMENT_TINTS.get(element,Color.WHITE))

## The body pass: the export's palette ramp and the form's glow band (set
## either way: no glow of another form stays behind).
func _setup_body(material: ShaderMaterial, data: Dictionary) -> void:
	SlimeMotion.set_ramp(material,data)
	var ramp: Dictionary = data.get("palette_ramp",{})
	var glows := _glows(data)
	var glow := _glow_colour()
	material.set_shader_parameter("glow_lo",float(ramp.glow_lo) if glows else NO_GLOW.x)
	material.set_shader_parameter("glow_hi",float(ramp.glow_hi) if glows else NO_GLOW.y)
	if glows:
		material.set_shader_parameter("glow_colour",glow)
		material.set_shader_parameter("glow_ember",_colour(spec.get("ember"),glow))
		material.set_shader_parameter("glow_flow",float(spec.get("flow",0.0)))

## The ring of light: what it surrounds, its radius and strength, the band,
## in the glow colour (the frame reader hands it the frame and its texel).
func _setup_halo(material: ShaderMaterial, data: Dictionary) -> void:
	var ramp: Dictionary = data.get("palette_ramp",{})
	material.set_shader_parameter("element_tint",_glow_colour())
	material.set_shader_parameter("halo_source",int(HALO_SOURCES.get(str(spec.halo.source),0)))
	material.set_shader_parameter("halo_radius",float(spec.halo.radius))
	material.set_shader_parameter("halo_strength",float(spec.halo.strength))
	material.set_shader_parameter("band_lo",float(ramp.get("glow_lo",NO_GLOW.x)))
	material.set_shader_parameter("band_hi",float(ramp.get("glow_hi",NO_GLOW.y)))

## Dresses `slime` (its look bound in this form's profile): notes its ring's
## pass and lights its real light.
func dress(slime: SlimeMotion) -> void:
	var passes := slime.creature_look.passes
	halo_material = passes[1] if passes.size()>1 else null
	if spec.has("light"):
		light = OmniLight3D.new()
		light.name = "FormLight"
		light.light_color = _glow_colour()
		light.light_energy = float(spec.light.energy)
		light.omni_attenuation = LIGHT_ATTENUATION
		light.shadow_enabled = false
		light.visible = false
		slime.add_child(light)
	fit(slime)

## Its light at the slime's size (SlimeMotion._apply_body; the passes' depth
## follows through the look's style).
func fit(slime: SlimeMotion) -> void:
	if light!=null:
		light.omni_range = float(spec.light.range_m)*slime.body_scale
		light.position = Vector3(0.0,SlimeMotion.BODY_HEIGHT*slime.body_scale*LIGHT_HEIGHT_SHARE,0.0)

## Its light goes out at once (the slime died; look() would only see it within LIGHT_LOOK_S).
func darken() -> void:
	if light!=null: EffectLights.want(light,0.0)


## One physics step: its light shines while it lives, near the camera.
func look(slime: SlimeMotion, delta: float) -> void:
	if light==null: return
	_look_in -= delta
	if _look_in>0.0: return
	_look_in = LIGHT_LOOK_S
	var camera := slime.get_viewport().get_camera_3d() if slime.is_inside_tree() else null
	var seen := not slime.dead and camera!=null and CreatureLook.from_view(camera,slime.global_position)<=LIGHT_SIGHT
	EffectLights.want(light,float(spec.light.energy) if seen else 0.0)
