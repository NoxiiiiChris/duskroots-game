# Magic and combat

## Purpose

Own real-time use of offensive, defensive and environmental rift tools,
cooldowns, targeting, damage/protection rules and action feedback.

## Boundaries

Energy unlock/cost belongs to `rift-energy`; health and stamina belong to
`player-state`; world mutations belong to the target domain; networking
validates intents but does not define combat rules.

## Current state

Single-click alternating left/right punches with start/end hooks are
`Implemented` in the existing player state machine. Damage, hit testing and
RPG combat rules remain `Planned`. See the
[attack contract](../characters/animation-integration.md#one-click-one-anatomical-hand).
