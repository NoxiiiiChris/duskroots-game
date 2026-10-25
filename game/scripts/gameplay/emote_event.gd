class_name EmoteEvent
extends RefCounted
## A player's emote as an event (Documentation/plan/speech-bubbles.md §4):
## who, which emote (EmoteTable) and the sender's physics tick. Plain data:
## the session applies it locally today and sends it to the others in A5
## (a reliable message, never a synchronised property). Anything malformed
## or unknown is refused whole (fails closed), and one actor's emotes are
## REPEAT_SECONDS apart at least (a held key or a flood shows once).

## The longest actor id taken (the session's ids are far shorter).
const MAX_ACTOR_LENGTH := 64
## Seconds of ticks between two emotes of one actor.
const REPEAT_SECONDS := 1.0

var actor_id := ""
var emote_id := ""
var tick := 0

static func make(actor: String, emote: String, at_tick: int) -> EmoteEvent:
	var event := EmoteEvent.new()
	event.actor_id = actor
	event.emote_id = emote
	event.tick = at_tick
	return event

func to_dict() -> Dictionary:
	return {"actor_id":actor_id,"emote_id":emote_id,"tick":tick}

## The event of `data`, or null when it is not a well-formed known emote.
static func from_dict(data: Variant) -> EmoteEvent:
	if not (data is Dictionary) or data.size()!=3: return null
	var actor: Variant = data.get("actor_id")
	var emote: Variant = data.get("emote_id")
	var at: Variant = data.get("tick")
	if not (actor is String) or (actor as String).is_empty() or (actor as String).length()>MAX_ACTOR_LENGTH: return null
	if not (emote is String) or not EmoteTable.has(emote): return null
	if not (at is int or (at is float and is_finite(at) and float(at)==floorf(at))) or int(at)<0: return null
	return make(actor,emote,int(at))

## Ticks of REPEAT_SECONDS at the physics rate.
static func repeat_ticks() -> int:
	return ceili(REPEAT_SECONDS*Engine.physics_ticks_per_second)

## Whether `event` may show after the last accepted ticks per actor in
## `last` (actor -> tick); notes it there when it may. An event older than
## the last one of its actor is refused too (late or replayed).
static func accept(event: EmoteEvent, last: Dictionary) -> bool:
	if event==null: return false
	if last.has(event.actor_id) and event.tick<int(last[event.actor_id])+repeat_ticks(): return false
	last[event.actor_id] = event.tick
	return true
