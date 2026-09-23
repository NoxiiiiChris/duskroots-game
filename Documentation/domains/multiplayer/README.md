# Multiplayer

## Purpose

Own transport binding, sender identity, authority, replication, contention,
reconnect and host-exit behavior for the shared world.

## Boundaries

Networking transports intents and snapshots. Domain systems own validation and
mutation rules; private player state is never trusted from clients.

## Current paths

`game/scripts/networking/duskroot_transport.gd` contains groundwork using ENet and
SceneMultiplayer. It is not accepted multiplayer gameplay.
