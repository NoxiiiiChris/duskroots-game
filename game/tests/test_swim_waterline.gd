extends SceneTree
## The floating figure's waterline (W0, user 2026-10-24), without a world or
## a window: the player's sprite shader compiles with the swim clips'
## waterline (the headless renderer parses it: its uniform list holds the
## new uniforms), and the underwater tint it finds the waterline by is the
## one the pipeline bakes into every swim clip (character.json "submerged");
## on the real frames' stored sRGB values (what the Compatibility renderer
## samples), the shader's test finds the swim clips' waterline in every
## direction, undoes the tint to the dry palette (Codex 2026-10-24:
## [35,75,84] is [5,3,3] under water) and finds nothing in other clips.

const SPRITE_SHADER := "res://art/shaders/character/dr_character_sprite.gdshader"
const UNIFORMS := ["afloat","submerged_tint","submerged_mix","lap_texels"]
## The player's pipeline settings (outside the game folder).
const CHARACTER_JSON := "res://../tools/blender_pixel/characters/rifthollow/character.json"
const CLIPS := "res://assets/runtime/characters/rifthollow/v7/animations/"
const SWIM_CLIPS: Array[String] = ["swim","swim_idle"]
const DRY_CLIPS: Array[String] = ["idle","walk","wade","run"]
const DIRECTIONS: Array[String] = ["north","north-east","east","south-east","south","south-west","west","north-west"]
## Codex's example: a stored underwater colour and the dry one it covers.
const UNDER := Color8(35,75,84)
const DRY := Color8(5,3,3)
## One 8-bit step (the tint's rounding, twice over after undoing it).
const STEP := 2.0/255.0
## The share of tinted texels that must undo to a colour of the dry body.
const DRY_SHARE := 0.95

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_compiles()
	_swim_tint()
	_baked_colours()
	print("SWIM WATERLINE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _compiles() -> void:
	var shader := load(SPRITE_SHADER) as Shader
	var names := []
	if shader!=null:
		for uniform: Dictionary in shader.get_shader_uniform_list(): names.append(str(uniform.name))
	for wanted: String in UNIFORMS:
		check(names.has(wanted),"the sprite shader compiles with its uniform %s" % wanted)

## Every swim clip's baked underwater look is the tint the player's sprite
## finds its waterline by (the shader's defaults).
func _swim_tint() -> void:
	var code := (load(SPRITE_SHADER) as Shader).code
	var tint := RegEx.create_from_string("uniform vec3 submerged_tint = vec3\\(([^)]*)\\)").search(code)
	var mix := RegEx.create_from_string("uniform float submerged_mix = ([0-9.]+)").search(code)
	check(tint!=null and mix!=null,"the sprite shader states its underwater tint")
	if tint==null or mix==null: return
	var parts := tint.get_string(1).split(",")
	var shader_tint := Color(float(parts[0].strip_edges()),float(parts[1].strip_edges()),float(parts[2].strip_edges()))
	var text := FileAccess.get_file_as_string(ProjectSettings.globalize_path(CHARACTER_JSON))
	var animations: Dictionary = (JSON.parse_string(text) as Dictionary).get("animations",{}) if not text.is_empty() else {}
	var looks := 0
	for clip: String in animations:
		var look: Dictionary = (animations[clip] as Dictionary).get("submerged",{})
		if look.is_empty(): continue
		looks += 1
		var colour: Array = look.get("colour",[0,0,0])
		check(str(look.get("mode",""))=="tint","%s: its underwater look is a tint" % clip)
		check(Color8(int(colour[0]),int(colour[1]),int(colour[2])).is_equal_approx(shader_tint) and is_equal_approx(float(look.get("mix",0.0)),float(mix.get_string(1))),"%s: its tint is the sprite shader's" % clip)
	check(looks>0,"the swim clips have an underwater look")

## The shader's waterline test on the real frames: its tint, mix and
## tolerance read from the shader, its formula mirrored (swim_untinted,
## swim_tinted) on the stored sRGB values.
func _baked_colours() -> void:
	var code := (load(SPRITE_SHADER) as Shader).code
	var tint := _vec3(code,"submerged_tint")
	var mix := _float(code,"submerged_mix")
	var tolerance := _float(code,"submerged_tolerance")
	check(_near(_untinted(UNDER,tint,mix),DRY),"[35,75,84] under water is [5,3,3]")
	check(_tinted(UNDER,tint,mix,tolerance),"[35,75,84] reads as under water")
	check(not _tinted(DRY,tint,mix,tolerance),"[5,3,3] reads as dry")
	for clip: String in SWIM_CLIPS:
		var dry := {}
		var frames: Array[Image] = []
		for direction: String in DIRECTIONS:
			var image := Image.load_from_file(ProjectSettings.globalize_path(CLIPS+clip+"/"+direction+"/frame_00.png"))
			check(image!=null,"%s %s: its frame loads" % [clip,direction])
			if image==null: continue
			frames.append(image)
			var lines := 0
			for y in range(1,image.get_height()):
				for x in image.get_width():
					var c := image.get_pixel(x,y)
					if c.a<=0.5: continue
					if not _tinted(c,tint,mix,tolerance):
						dry[c.to_rgba32()] = c
						continue
					var above := image.get_pixel(x,y-1)
					if above.a>0.5 and not _tinted(above,tint,mix,tolerance): lines += 1
			check(lines>0,"%s %s: the waterline is found" % [clip,direction])
		var tinted := 0
		var undone := 0
		for image: Image in frames:
			for y in image.get_height():
				for x in image.get_width():
					var c := image.get_pixel(x,y)
					if c.a<=0.5 or not _tinted(c,tint,mix,tolerance): continue
					tinted += 1
					var u := _untinted(c,tint,mix)
					for known: Color in dry.values():
						if _near(u,known):
							undone += 1
							break
		check(tinted>0 and float(undone)>=DRY_SHARE*float(tinted),"%s: its tinted texels undo to the dry body (%d of %d)" % [clip,undone,tinted])
	for clip: String in DRY_CLIPS:
		var found := 0
		for direction: String in DIRECTIONS:
			var image := Image.load_from_file(ProjectSettings.globalize_path(CLIPS+clip+"/"+direction+"/frame_00.png"))
			if image==null: continue
			for y in image.get_height():
				for x in image.get_width():
					var c := image.get_pixel(x,y)
					if c.a>0.5 and _tinted(c,tint,mix,tolerance): found += 1
		check(found==0,"%s: no texel reads as under water (%d)" % [clip,found])

func _untinted(stored: Color, tint: Vector3, mix: float) -> Color:
	return Color((stored.r-tint.x*mix)/(1.0-mix),(stored.g-tint.y*mix)/(1.0-mix),(stored.b-tint.z*mix)/(1.0-mix))

func _tinted(c: Color, tint: Vector3, mix: float, tolerance: float) -> bool:
	var u := _untinted(c,tint,mix)
	var low := minf(u.r,minf(u.g,u.b))
	var high := maxf(u.r,maxf(u.g,u.b))
	return c.a>0.5 and low>-tolerance and high<1.0+tolerance and high-low<tolerance

func _near(a: Color, b: Color) -> bool:
	return absf(a.r-b.r)<=STEP and absf(a.g-b.g)<=STEP and absf(a.b-b.b)<=STEP

func _vec3(code: String, uniform: String) -> Vector3:
	var found := RegEx.create_from_string("uniform vec3 %s = vec3\\(([^)]*)\\)" % uniform).search(code)
	if found==null: return Vector3.ZERO
	var parts := found.get_string(1).split(",")
	return Vector3(float(parts[0].strip_edges()),float(parts[1].strip_edges()),float(parts[2].strip_edges()))

func _float(code: String, uniform: String) -> float:
	var found := RegEx.create_from_string("uniform float %s = ([0-9.]+)" % uniform).search(code)
	return float(found.get_string(1)) if found!=null else 0.0
