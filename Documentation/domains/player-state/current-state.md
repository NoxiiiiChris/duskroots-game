# Current state

Entity rebaseline: `Planned`. The active player node is not backed by a
`PlayerEntity`; level, XP, faction and persistent element are absent. Current
accent/glow tuning is presentation-only and must not be reported as element
state. Existing movement, quality_v5 animation, black body, body-rift shader and
HUD remain preserved foundations.

Status: `Planned`

`PlayerVitalsState` is specified for health, rift energy and stamina, but no
runtime instance, save-schema fields or authoritative transition service exists.
Current running is a direct input-to-speed choice and spends no stamina. The
HQ-v3 HUD framework is `Implemented` as presentation, but its three resource
values are static placeholders rather than projections of domain state.

The existing sit, jump, run and sleep character states are `Implemented`; that
animation state machine is evidence of character behavior, not of vitals or
stamina rules.

The current player record's `inventory` field is `Deprecated` and is not part
of `PlayerVitalsState` or the target `PrivatePlayerState`. R2 removes it before
the vitals implementation begins.
