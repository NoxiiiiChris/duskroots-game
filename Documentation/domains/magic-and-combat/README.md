# Magic and combat

## Purpose

Own real-time use of offensive, defensive and environmental rift tools,
cooldowns, targeting, damage/protection rules and action feedback.

## Boundaries

Energy unlock/cost belongs to `rift-energy`; health and stamina belong to
`player-state`; world mutations belong to the target domain; networking
validates intents but does not define combat rules.

## Current state

The rift tool's fight mode strikes with the Rifthollow's two-hit combo
(`PlayerStrike`; the slash and hit leave the hand in the contact frame) and is
`Implemented` since 2026-09-30; the old punch path was removed. Damage, hit
testing and RPG combat rules remain `Planned`. See the
[strike combo](../characters/animation-integration.md#strike-combo-playerclips-and-playerseat-2026-09-30).
