class_name WorldGlows
extends Node3D
## Lights of what the player does (global light rules, user 2026-10-09):
##   * the build cursor glows lightly while the rift tool builds (its focus
##     crystal carries a small light in the tool's element);
##   * every attack emits light: each blow WorldImpacts resolves flashes in
##     its element where it lands, a beat per FLASH_ENERGY step; every
##     blow's flash asks the shared FlashLimiter, past its budget it glows at
##     FlashLimiter.DIMMED (user 2026-10-24: spells, melee and creatures alike).
## They replace the flashlight cone, which is gone; the figure's own night
## glow (Player) is its light in the dark, also underground. One per world,
## presentation only.

## The cursor's light: range (m), energy in full dark and its share by day.
const CURSOR_RANGE := 3.2
const CURSOR_ENERGY := 0.9
const CURSOR_DAY_SHARE := 0.25
## Tool modes that build.
const BUILD_MODES := [ModeWheel.BUILD,ModeWheel.DIG]
## A blow's flash: lights kept ready, range (m) beyond the blow's reach,
## height over where it lands (m), energy per beat left, a beat (s).
const FLASHES := 4
const FLASH_RANGE := 3.0
const FLASH_HEIGHT := 0.7
const FLASH_ENERGY := [0.9,1.8]
const BEAT_SECONDS := 0.1

var app: Node3D
var world: GeneratedWorld
var _cursor: OmniLight3D
## [{light, left (s), dim (the share of its energy it shows)}]
var _flashes: Array[Dictionary] = []
var _next := 0

static func create(owner_app: Node3D, owner_world: GeneratedWorld) -> WorldGlows:
	var result := WorldGlows.new()
	result.name = "WorldGlows"
	result.app = owner_app
	result.world = owner_world
	return result

func _ready() -> void:
	_cursor = _light(CURSOR_RANGE)
	for index in range(FLASHES): _flashes.append({"light":_light(FLASH_RANGE),"left":0.0,"dim":1.0})
	for child: Node in world.get_children():
		if child is WorldImpacts: (child as WorldImpacts).landed.connect(_on_blow)

func _light(reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.omni_range = reach
	light.shadow_enabled = false
	light.light_specular = 0.0
	light.visible = false
	add_child(light)
	return light

## How dark the world is round the player (0 day .. 1 night or a cave).
func dark() -> float:
	return 1.0 if world.cave!=null else world.night_factor

func _process(delta: float) -> void:
	var tool: RiftTool = app.tool
	var building := tool!=null and is_instance_valid(tool) and tool.world==world and tool.focus!=null and tool.focus.is_visible_in_tree() and tool.current_mode() in BUILD_MODES
	_cursor.visible = building
	if building:
		_cursor.global_position = tool.focus.global_position
		_cursor.light_color = RiftFx.style(tool.element).mid
		_cursor.light_energy = CURSOR_ENERGY*lerpf(CURSOR_DAY_SHARE,1.0,dark())
	for flash: Dictionary in _flashes:
		if float(flash.left)<=0.0: continue
		flash.left = float(flash.left)-delta
		var light: OmniLight3D = flash.light
		var beats := ceili(float(flash.left)/BEAT_SECONDS)
		light.visible = beats>0
		if beats>0: light.light_energy = float(FLASH_ENERGY[mini(beats,FLASH_ENERGY.size())-1])*float(flash.dim)

func _on_blow(blow: Dictionary, _report: Dictionary) -> void:
	# A blow may keep the flash dark (an ult's many blows: one flash, its burst's).
	if not bool(blow.get("glow",true)): return
	var flash: Dictionary = _flashes[_next]
	_next = (_next+1)%FLASHES
	var light: OmniLight3D = flash.light
	light.global_position = (blow.at as Vector3)+Vector3.UP*FLASH_HEIGHT
	light.light_color = RiftFx.style(str(blow.get("element",""))).mid
	light.omni_range = FLASH_RANGE+float(blow.get("reach",0.0))
	var limiter := FlashLimiter.of(self)
	flash.dim = 1.0 if limiter==null or limiter.flash() else FlashLimiter.DIMMED
	flash.left = BEAT_SECONDS*FLASH_ENERGY.size()
