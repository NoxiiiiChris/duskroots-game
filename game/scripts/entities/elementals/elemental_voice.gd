class_name ElementalVoice
extends RefCounted
## How an elemental is heard (presentation only): its sound events by name
## (`sfx_cr_elem_<element>_<event>`, played where they happen when the
## catalogue has them) and the loop of its whirl while it is up. Each event
## carries its own gain: the generated takes differ widely in loudness at the
## same peak (measured 2026-10-10: mean levels from -14 to -30 dB), and a mini
## boss must be heard over the steps round it (user 2026-10-10).

const SOUND_ID := "sfx_cr_elem_%s_%s"
const LOOP_EVENT := "whirl_loop"
## Gain per event over the creature mix (dB): what brings its takes' mean
## level to about that of the Ancients' blows, plus 4.
const GAIN_DB := {"assemble":13.0,"fall_apart":14.0,"whirl_loop":10.0,"hurt":10.0,"phase_change":6.0,"death":9.0,
	"blow_throw":6.0,"blow_hit":10.0,"fist_pull":14.0,"blow_catch":14.0,"slam_hit":5.0,"rush_start":11.0,"rush_hit":4.0,
	"throw":9.0,"splinter_hit":14.0,"columns_start":8.0,"column_hit":14.0,"shell_start":14.0,"shell_hit":14.0}
const DEFAULT_GAIN_DB := 8.0

static func id(element: String, event: String) -> StringName:
	return StringName(SOUND_ID % [element,event])

## Plays an event of `actor`'s element at `at`; returns its id (for cues).
static func play(actor: ElementalActor, event: String, at: Vector3) -> StringName:
	var sound := id(actor.element,event)
	var audio := AudioDirector.of(actor)
	if audio!=null and audio.catalogue.has(sound): audio.play(sound,at,float(GAIN_DB.get(event,DEFAULT_GAIN_DB)))
	return sound

## The whirl's loop at the figure: on while it is `up`.
static func loop(actor: ElementalActor, up: bool) -> void:
	var audio := AudioDirector.of(actor)
	if audio==null: return
	var key := StringName("elemental_%d" % actor.get_instance_id())
	var sound := id(actor.element,LOOP_EVENT)
	if not up: audio.stop_loop(key)
	elif audio.catalogue.has(sound): audio.start_loop(key,sound,actor,float(GAIN_DB[LOOP_EVENT]))
