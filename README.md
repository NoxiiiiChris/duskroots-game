# Coordination store (duskroot-coord)

This branch is the shared state of every Claude Code session that works on
the Duskroots repository, on any machine (Mac, Linux home server, Windows):
who holds which branch and files, the locks on shared resources (a measuring
window on a machine, a merge into main) and messages between sessions.

It is written only by the duskroot-coord mod (repository
duskroots-claude-mods), one small commit per change, always as a
fast-forward. Never edit it by hand, never merge it into main or any other
branch, and never force-push it. It shares no history with main.
