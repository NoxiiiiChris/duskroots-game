extends SceneTree
## Dark lights stay hidden (2026-10-21, found by the look probe's cave scene,
## visual-finish.md 16.11): the Compatibility renderer pairs every visible
## omni light whose box reaches a mesh with it, energy or not, up to 8 a mesh,
## so a visible light with no energy can push a real one off a terrain chunk.
## Headless, no world:
##   * the farmer's CharacterLight (energy 0) is hidden, an actor's shines
##     with its energy unchanged, and a light configured dark again hides;
##   * the figure's rift light is hidden by day and with its light power at 0
##     and shines at night;
##   * an Ancient's chest light (Sylvaroth's export) is hidden while the
##     figure is hidden between pulses and with no glow, and shines with the
##     energy it had while it is shown or pulses;
##   * the sun (App.apply_atmosphere) is hidden in a cave, where its energy is
##     0 (a visible sun draws its shadow map and a light pass anyway), and
##     shines by day and by night outside.

const CharacterLight := preload("res://scripts/presentation/character_light.gd")
const App := preload("res://scripts/presentation/app.gd")
const HEIGHT := 1.9
## An actor's light (SpriteActor's for animals).
const ACTOR_ENERGY := 0.40
## Night factors: noon and full night.
const NOON := 0.0
const NIGHT := 1.0
const ANCIENT_ID := "sylvaroth"
const CLIP := "emerge"
const FACING := "south"
const POSE := 4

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
	_character_light()
	_rift_light()
	_ancient_light()
	_sun()
	print("DARK LIGHT TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _character_light() -> void:
	var farmer := CharacterLight.new()
	farmer.configure(HEIGHT,0.0,false)
	root.add_child(farmer)
	var omni := farmer.omni
	check(not omni.visible and omni.light_energy==0.0,"the farmer's CharacterLight with no energy is hidden")
	farmer.configure(HEIGHT,ACTOR_ENERGY,false)
	check(omni.visible and is_equal_approx(omni.light_energy,ACTOR_ENERGY),"a CharacterLight with energy shines with it (%.2f)" % omni.light_energy)
	farmer.configure(HEIGHT,0.0,false)
	check(not omni.visible,"a CharacterLight configured dark again hides")
	var actor := CharacterLight.new()
	actor.configure(HEIGHT,ACTOR_ENERGY)
	root.add_child(actor)
	check(actor.omni.visible and is_equal_approx(actor.omni.light_energy,ACTOR_ENERGY),"an actor's CharacterLight shines from the start")
	farmer.free()
	actor.free()

func _rift_light() -> void:
	var body := CharacterBody3D.new()
	root.add_child(body)
	var glow := PlayerGlow.new(body)
	glow.build_light()
	glow.night_factor = 0.0
	glow.update_light()
	check(not glow.light.visible,"the rift light is hidden by day")
	glow.night_factor = 1.0
	glow.update_light()
	check(glow.light.visible and glow.light.light_energy>0.0,"the rift light shines at night (%.2f)" % glow.light.light_energy)
	glow.tuning.light_power = 0.0
	glow.update_light()
	check(not glow.light.visible and glow.light.light_energy==0.0,"a rift light tuned to no power is hidden at night")
	body.free()

func _ancient_light() -> void:
	var library_root := AncientActor.data_root(ANCIENT_ID)
	if not FileAccess.file_exists(library_root+"library.json"):
		print("DARK LIGHTS: no export of %s, its chest light not checked" % ANCIENT_ID)
		return
	CreatureLibraries.clear()
	AncientLook.adopt_library(library_root,AncientLook.build_library(library_root,AncientActor.SCHEMA,true))
	var look := AncientLook.new()
	root.add_child(look)
	look.configure(library_root,AncientLook._libraries[library_root])
	var energy := float(look.runtime.light_energy)
	look.present(CLIP,FACING,POSE,false,1.0,0.0)
	check(not look.light.visible and look.light.light_energy==0.0,"a hidden Ancient's chest light is hidden between pulses")
	look.present(CLIP,FACING,POSE,false,1.0,1.0)
	check(look.light.visible and look.light.light_energy>0.0,"a hidden Ancient's chest light shines with a pulse")
	look.present(CLIP,FACING,POSE,true,1.0,0.0)
	check(look.light.visible and is_equal_approx(look.light.light_energy,energy),"a shown Ancient's chest light shines with its energy (%.2f)" % look.light.light_energy)
	look.present(CLIP,FACING,POSE,true,0.0,0.0)
	check(not look.light.visible,"a shown Ancient with no glow hides its chest light")
	look.free()
	CreatureLibraries.clear()

func _sun() -> void:
	var app := App.new()
	app.environment_settings = Environment.new()
	app.sun = DirectionalLight3D.new()
	app.spaces = WorldSpaces.new()
	app.apply_atmosphere(NOON)
	check(app.sun.visible and app.sun.light_energy>0.0,"the sun shines by day (%.2f)" % app.sun.light_energy)
	app.spaces.rift = {"id":"probe"}
	app.apply_atmosphere(NOON)
	check(not app.sun.visible and app.sun.light_energy==0.0,"the sun is hidden in a cave")
	app.spaces.rift = {}
	app.apply_atmosphere(NIGHT)
	check(app.sun.visible and app.sun.light_energy>0.0,"the moon shines out of the cave at night (%.2f)" % app.sun.light_energy)
	app.sun.free()
	app.spaces.free()
	app.free()
