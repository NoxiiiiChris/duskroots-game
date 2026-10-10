class_name PlayerPhases
extends RefCounted
## The phases of a player's body that exclude each other, one value per
## group (Documentation/plan/player-simulation.md, P5). The three groups are
## separate on purpose: a jump started in a fall's landing or on a step
## holds two of them until the same tick's fall update clears the fall.
## Conditions that combine (sitting, scripted, the showcase, the action
## lock, a strike, wedged, stagger and shove, fate, tumble) stay flags with
## their owners and are no phase.

## A jump: the crouch on the ground (only clips with a "ground" phase), the
## time in the air, the landing pose.
enum Jump {NONE, WINDUP, AIR, LANDING}
## A ledge fall (walked off an edge, no jump): falling, the landing pose.
enum Fall {NONE, FALLING, LANDING}
## The hop onto a step: the hop, its short settle.
enum Step {NONE, HOP, LAND}
