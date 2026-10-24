class_name WorldLightDip
extends Node
## The world's light dimmed for a moment by its source (ults, Documentation/
## plan/ults.md; user 2026-10-20: the Dragon-Storm darkens the world to about
## 55 % of its light from its forming to its impact; visual-finish §16.5 W2,
## agreed with the look probe session 2026-10-18). App.apply_atmosphere stays
## the one writer of the sun's and the ambient's energy and colour: it hands
## them here at its end and this multiplies them by every source's dip and
## shifts their colours toward slate. The world never goes black (the
## ambient keeps AMBIENT_FLOOR, as at night). Each dip glides in and out in
## real time (an ult's slow motion does not slow it); a dip whose source never
## lifts it goes after MAX_S; a world that closes clears them all. This
## device's picture only, presentation only.

const NODE_NAME := "WorldLightDip"
## How fast a dip comes and goes (share of the way a second, real time), the
## least ambient energy it leaves, how far its colours go toward slate at
## its deepest (share), the slate itself, the longest a dip stays (real s).
const IN_RATE := 3.0
const OUT_RATE := 1.4
const AMBIENT_FLOOR := 0.3
const TINT_SHARE := 0.6
const SLATE_AMBIENT := Color("5d6b7a")
const SLATE_SUN := Color("c9d4e8")
const MAX_S := 12.0

## source -> {kept: the light it keeps now (1 none taken), goal, until_ms}.
var _dips: Dictionary = {}
var _last_ms := 0

## The dip of `node`'s tree (made under its root when `make`).
static func of(node: Node, make: bool = true) -> WorldLightDip:
	if node==null or not node.is_inside_tree(): return null
	var root := node.get_tree().root
	var found := root.get_node_or_null(NODE_NAME) as WorldLightDip
	if found==null and make:
		found = WorldLightDip.new()
		found.name = NODE_NAME
		root.add_child(found)
	return found

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

## `source` dims the world to `kept` (0..1) of its light, gliding there.
func want(source: StringName, kept: float) -> void:
	var dip: Dictionary = _dips.get(source,{"kept":1.0})
	dip.goal = clampf(kept,0.0,1.0)
	dip.until_ms = Time.get_ticks_msec()+int(MAX_S*1000.0)
	_dips[source] = dip

## `source`'s dip glides out.
func lift(source: StringName) -> void:
	if _dips.has(source): _dips[source].goal = 1.0

## Every dip goes at once (the world closed).
func clear() -> void:
	_dips.clear()

## The light the dips keep now together (1: none).
func kept() -> float:
	var result := 1.0
	for dip: Dictionary in _dips.values(): result *= float(dip.kept)
	return result

## The atmosphere's values for this frame dimmed by the dips (App.apply_atmosphere).
func apply(environment: Environment, sun: DirectionalLight3D) -> void:
	var share := kept()
	if share>=1.0 or environment==null or sun==null: return
	var deep := (1.0-share)*TINT_SHARE
	sun.light_energy *= share
	sun.light_color = sun.light_color.lerp(SLATE_SUN,deep)
	var ambient := environment.ambient_light_energy
	environment.ambient_light_energy = maxf(ambient*share,minf(ambient,AMBIENT_FLOOR))
	environment.ambient_light_color = environment.ambient_light_color.lerp(SLATE_AMBIENT,deep)
	var back := environment.background_color
	environment.background_color = Color(back.r*share,back.g*share,back.b*share,back.a)

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var step := float(now-_last_ms)/1000.0 if _last_ms>0 else 0.0
	_last_ms = now
	for source: StringName in _dips.keys():
		var dip: Dictionary = _dips[source]
		if now>=int(dip.until_ms): dip.goal = 1.0
		var goal := float(dip.goal)
		dip.kept = move_toward(float(dip.kept),goal,(IN_RATE if goal<float(dip.kept) else OUT_RATE)*step)
		if goal>=1.0 and float(dip.kept)>=1.0: _dips.erase(source)
