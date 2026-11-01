class_name OverheadBubbles
extends Node3D
## The bubble over an actor's head (Documentation/plan/speech-bubbles.md §4,
## §5): one bubble per head. A request replaces the bubble shown when its
## priority is at least that bubble's (the newest of equals wins), a lower one
## is dropped: a hint or tool message (HINT) over a player emote (EMOTE) over
## a creature's reaction (REACTION). A reaction starts only on screen. Without
## bubble art nothing shows and every request answers false, so a caller can
## keep its old way (the HUD keeps a message). An actor with a voice
## (VoiceSpeaker) reads its text aloud as it types and calls its emotes
## (Documentation/plan/voice-palette.md); the same text again within
## REPEAT_SECONDS is silent and shows whole (or keeps standing while it still
## shows). Presentation only: it is told what to show and reads nothing of
## the simulation.

const NODE_NAME := &"OverheadBubbles"
const REACTION := 1
const EMOTE := 2
const HINT := 3
## The player's head: where the stun stars circle (StatusFeedback), the
## tail's tip a little above it.
const PLAYER_HEAD := StatusFeedback.STAR_HEIGHT
## Metres between an actor's head and the tail's tip.
const HEAD_GAP := 0.12
## The head of an actor that names none (m).
const DEFAULT_HEAD := 1.0
## The night share (Clock.night_factor) from which a greeting shows its moon.
const NIGHT_FROM := 0.5
## The same text said again within this many seconds stays silent.
const REPEAT_SECONDS := 4.0

var bubble: WorldBubble
## The head height over the actor's origin (m).
var head := DEFAULT_HEAD
## The text said last and the beat it was said on.
var _said := ""
var _said_beat := 0

## The bubbles of `actor`, made on first use (`head`: its head height in
## metres; < 0 asks the actor's head_height(), else DEFAULT_HEAD). Null for no
## actor, or with `create` false when it has none yet.
static func of(actor: Node3D, head_height: float = -1.0, create: bool = true) -> OverheadBubbles:
	if actor==null or not is_instance_valid(actor): return null
	var found := actor.get_node_or_null(NodePath(NODE_NAME)) as OverheadBubbles
	if found!=null or not create:
		if found!=null and head_height>=0.0: found.set_head(head_height)
		return found
	var made := OverheadBubbles.new()
	made.name = NODE_NAME
	made.set_head(head_height if head_height>=0.0 else head_of(actor))
	actor.add_child(made)
	return made

## The head height an actor names (head_height()), else DEFAULT_HEAD.
static func head_of(actor: Node3D) -> float:
	if actor!=null and actor.has_method("head_height"):
		var value: Variant = actor.call("head_height")
		if (value is float or value is int) and is_finite(float(value)) and float(value)>0.0: return float(value)
	return DEFAULT_HEAD

func _init() -> void:
	# Animated each frame on its actor's drawn place: drawn as placed (PhysicsRate).
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	bubble = WorldBubble.new()
	bubble.name = "Bubble"
	bubble.art = BubbleArt.shared()
	add_child(bubble)

func set_head(height: float) -> void:
	head = height
	bubble.position = Vector3(0.0,head+HEAD_GAP,0.0)

## Shows emote `id` (EmoteTable) with `priority`; `night` picks its night
## glyph. False when it is unknown, outranked, off screen (a reaction) or
## there is no art.
func emote(id: String, priority: int, night: bool = false, beat: int = -1) -> bool:
	if not EmoteTable.has(id) or not _may(priority,beat): return false
	if priority==REACTION and not on_screen(): return false
	var at := _beat(beat)
	if not bubble.show_glyph(EmoteTable.glyph(id,night),EmoteTable.seconds(id),at,priority): return false
	var speaker := voice()
	# the call starts with the glyph's first grow step
	if speaker!=null: speaker.speak(speaker.call_for(id,EmoteTable.call_contour(id)),beat_ms(at+WorldBubble.POP_BEATS-1))
	return true

## Shows `text` with `priority`: typed (read aloud by a voice) and then
## standing `seconds`. False when outranked or there is no art (the caller
## then keeps its own way of showing it).
func say(text: String, priority: int, seconds: float, beat: int = -1) -> bool:
	if text.strip_edges().is_empty() or not _may(priority,beat): return false
	var at := _beat(beat)
	var again := text==_said and at-_said_beat<WorldBubble.beats(REPEAT_SECONDS)
	_said = text
	_said_beat = at
	if again and bubble.showing(at) and bubble.text==text:
		bubble.extend(seconds,at)
		return true
	var speaker := voice()
	var spoken := WorldBubble.spoken(text)
	var line: VoiceLine = null
	if not again: line = speaker.line_for(spoken) if speaker!=null else VoiceLine.read(spoken,0)
	if not bubble.show_text(text,seconds,at,priority,line): return false
	if speaker!=null:
		if again: speaker.stop()
		else: speaker.speak(line,beat_ms(at+WorldBubble.POP_BEATS))
	return true

## The voice of the actor, or null (it types silently).
func voice() -> VoiceSpeaker:
	return VoiceSpeaker.of(get_parent() as Node3D,false) if get_parent() is Node3D else null

## Time.get_ticks_msec() at the start of `beat` (InteractPrompt.beat_now()).
static func beat_ms(beat: int) -> float:
	return float(beat)*InteractPrompt.BEAT_MS

## Whether bubbles can show at all (the art is there).
func available() -> bool:
	return bubble.art!=null

## Whether a bubble shows on `beat` (now when < 0).
func showing(beat: int = -1) -> bool:
	return bubble.showing(_beat(beat))

## Clears the bubble shown when its priority is `priority` or lower.
func clear(priority: int = HINT) -> void:
	if bubble.level>priority: return
	bubble.clear()
	var speaker := voice()
	if speaker!=null: speaker.stop()

func _may(priority: int, beat: int) -> bool:
	return bubble.art!=null and (not bubble.showing(_beat(beat)) or priority>=bubble.level)

func _beat(beat: int) -> int:
	return beat if beat>=0 else InteractPrompt.beat_now()

## Whether the head is inside the game camera's view (true without a camera:
## a stage or a test decides nothing by it).
func on_screen() -> bool:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	return camera==null or camera.is_position_in_frustum(bubble.global_position)
