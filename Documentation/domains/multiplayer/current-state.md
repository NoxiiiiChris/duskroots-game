# Current state

Status: `Partially Implemented` groundwork; new co-op acceptance is `Planned`.

Entity network authority is `Planned` for M7. This does not block local M4
Moosling or M6 Slime implementation; stable IDs/revisions and authority seams
must nevertheless exist before those local slices are accepted.

Bounded transport and authority-oriented foundations exist. Host/join session
integration, shared rift/dungeon state, reconnect and complete-day acceptance
remain `Planned`. No `PlayerVitalsState` or stamina snapshot is replicated.
R2 uses protocol 2 with exactly id/epoch/verb/world-revision/player-revision;
strict schema-3 snapshots include only recipient private records. Legacy fields
and verbs are absent. The custom SceneMultiplayer root is initialized explicitly,
fixing an old unexercised packet-processing error. A real loopback ENet host plus
three clients within one process passes 32 checks: snapshots/clock, sender
binding, duplicate denial replay, stale epoch, forged actor/state, legacy-field
rejection, disconnect and host close. This is not separate-process 2/3/4-player
gameplay or reconnect acceptance. No gameplay verbs are available yet.

The future world-selection multiplayer tab is `Planned` only. Before M7 it may
show an explicit empty/planned server-catalogue state, but cannot host, join,
discover or represent a network session as available.
