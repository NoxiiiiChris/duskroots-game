class_name PictureHold
extends Node
## A strong hit's picture holding still where the world may not slow
## (spells improvement plan, package 5; user 2026-10-21/24): alone a hit stop
## slows the world (UltTempo); in co-op the simulation runs on and only the
## picture of the effects holds for the stop's real seconds. One per scene
## tree (made under its root on first use, as UltTempo and the FlashLimiter
## are); the presenters ask `held` each frame and hold their picture
## meanwhile (SpellSprites, SpellLightning, PixelParticles, SpellFx). A hold
## ends by real time, at most MAX_HOLD_S after it was asked. Presentation
## only: nothing reads it to decide an outcome.

const NODE_NAME := "PictureHold"
## The longest hold (real s) whatever is asked.
const MAX_HOLD_S := 0.5

## When the hold in force ends (Time.get_ticks_msec).
var _until_ms := 0

## The hold of `node`'s tree (made under its root on first use).
static func of(node: Node) -> PictureHold:
	if node==null or not node.is_inside_tree(): return null
	var root := node.get_tree().root
	var found := root.get_node_or_null(NODE_NAME) as PictureHold
	if found==null:
		found = PictureHold.new()
		found.name = NODE_NAME
		root.add_child(found)
	return found

## Whether the picture of `node`'s tree holds now (never outside a tree or
## before anything was held).
static func held(node: Node) -> bool:
	if node==null or not node.is_inside_tree(): return false
	var found := node.get_tree().root.get_node_or_null(NODE_NAME) as PictureHold
	return found!=null and found.holding()

## The picture holds for `seconds` of real time (MAX_HOLD_S at most); a longer
## hold already in force stays.
func hold(seconds: float) -> void:
	_until_ms = maxi(_until_ms,Time.get_ticks_msec()+int(clampf(seconds,0.0,MAX_HOLD_S)*1000.0))

## Whether the hold is in force now.
func holding() -> bool:
	return Time.get_ticks_msec()<_until_ms
