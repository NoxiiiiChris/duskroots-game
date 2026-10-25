class_name UltMeter
extends RefCounted
## The ult meter (ults, Documentation/plan/ults.md; user 2026-10-18): it
## fills in a fight through the damage an actor deals to creatures, more in a
## streak of hits (each within STREAK_WINDOW_S of the last raises the share
## a hit gives by STREAK_STEP, up to STREAK_MAX); when it is full the actor's
## ult may be cast, which empties it. It stays until it is used (no drain),
## empties with a death, a respawn or a load, and is never saved. Kept by
## the world authority's spells part (SpellAuthority.meter); nothing here
## reads the scene. Later combo bonuses (a chain's finisher, a spell
## sequence) come in through `credit` too.

## The damage that fills it (start value, user 2026-10-18).
const FULL := 500.0
## The streak: the longest gap between two hits (s), what each hit in it adds
## to the multiplier, its highest multiplier.
const STREAK_WINDOW_S := 2.0
const STREAK_STEP := 0.1
const STREAK_MAX := 2.0

## actor -> {charge, mult, streak_left}
var _actors: Dictionary = {}

## `actor` dealt `dealt` damage to creatures with one blow: the meter gains
## it at the streak's multiplier, which a hit inside the window raises.
func credit(actor: String, dealt: float) -> void:
	if actor.is_empty() or not is_finite(dealt) or dealt<=0.0: return
	var state := _state(actor)
	state.mult = minf(float(state.mult)+STREAK_STEP,STREAK_MAX) if float(state.streak_left)>0.0 else 1.0
	state.charge = minf(float(state.charge)+dealt*float(state.mult),FULL)
	state.streak_left = STREAK_WINDOW_S

## One authority tick of `actor`: the streak's window runs off.
func tick(actor: String, delta: float) -> void:
	var state: Dictionary = _actors.get(actor,{})
	if state.is_empty() or float(state.streak_left)<=0.0: return
	state.streak_left = maxf(0.0,float(state.streak_left)-delta)
	if float(state.streak_left)<=0.0: state.mult = 1.0

## How full `actor`'s meter is (0..1; the HUD's vial).
func share(actor: String) -> float:
	return float(_actors.get(actor,{}).get("charge",0.0))/FULL

## Whether `actor`'s meter is full.
func full(actor: String) -> bool:
	return share(actor)>=1.0

## The streak's multiplier `actor` has now (1 outside a streak).
func multiplier(actor: String) -> float:
	return float(_actors.get(actor,{}).get("mult",1.0))

## `actor`'s ult was cast: the meter empties (its streak goes on).
func spend(actor: String) -> void:
	if _actors.has(actor): _actors[actor].charge = 0.0

## Empties `actor`'s meter (a death, a respawn, leaving).
func forget(actor: String) -> void:
	_actors.erase(actor)

## Empties every meter (the authority's runtime was reset: a load).
func clear() -> void:
	_actors.clear()

func _state(actor: String) -> Dictionary:
	if not _actors.has(actor): _actors[actor] = {"charge":0.0,"mult":1.0,"streak_left":0.0}
	return _actors[actor]
