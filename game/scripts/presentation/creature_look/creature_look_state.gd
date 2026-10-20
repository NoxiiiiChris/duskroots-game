class_name CreatureLookState
extends RefCounted
## What a kind tells its look to show on one channel this frame
## (CreatureLook.present): no clock, no events, no playback; the kind keeps
## its sprite's clips, speed and signals and reads its events where it reads
## them today. One per channel, held and reused by its owner.

var channel := LookContract.BODY
## The sprite's lift above its body (m): the frame's height, a flier's
## altitude, the contact's lift, as the kind computes them.
var lift := 0.0
## The element tint (Entity.ELEMENT_TINTS); null: unchanged.
var tint: Variant = null
## The ground set the channel should show (LookContract.OWN_GROUND: its own
## frames); swapped here only, never while loading or building.
var ground := LookContract.OWN_GROUND
## Uniforms this present sets per pass, head first (name -> value; a layered
## figure's glow and halo strength of its pose); set at every present.
var pass_values: Array[Dictionary] = []
