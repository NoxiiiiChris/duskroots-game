# Alpha plan — Co-op and servers

Decisions and specifications of §10 of the former single-file alpha
plan (split on 2026-09-30; section numbers kept, so references such as
"alpha-plan §10.x" still resolve here). Order, status and open questions:
the [roadmap](../alpha-plan.md). Every decision here was given by the user;
open details are asked, not decided.

## 10. Co-op and servers

Host-authoritative: one server core runs as the dedicated headless server
with IP/port and as the listen server of Steam-invite co-op; the dedicated
server with ENet comes first (user 2026-10-14, §10.2). Edits, deltas and
catches replicate by revision; join-in-progress receives chunk deltas on
demand. The existing ENet transport is the starting point; it has no tests
yet and is not wired into the game.

### 10.1 Co-op and dedicated server decisions (user, 2026-09-28)

Asked during the A4.5 planning (co-op timing in §7.2, phase split in §11).
Starting point in the code: `scripts/networking/duskroot_transport.gd`
(ENet, JSON packets, intent whitelist, per-peer rate windows) and a Linux
export preset.

| Topic | Decision |
|---|---|
| Server basis | **Godot headless, same code**: the dedicated server is the same project exported for Linux and run with `--headless` (no rendering, no meshing). All authorities already run without scenes; the world generator stays identical by construction (no seed desync); qualified in §10.2: identical across CPUs only once generation is integer-deterministic, and persistence still depends on the scene layer (`player-simulation.md`). The listen server of the co-op core is the **same server code inside the game process**. Hot paths move into a GDExtension only when profiling shows a bottleneck |
| Transport | **Steam relay + ENet/UDP behind one transport interface**: Steam networking (relay, no port forwarding) for invites; ENet/UDP for the dedicated server with IP:port; the existing ENet transport is the start; the dedicated server needs no Steam client |
| Setup | **All four**: an official **Docker image** with one commented **`server.toml`** (name, port, password, seed, max players, whitelist, autosave, backups; worlds in a volume, updates per image tag); a **native Linux binary + install script with a systemd unit** (same `server.toml`); **console + admin commands** (also RCON); a small **web admin panel** (status, players, config, backups) |
| PufferPanel (user requirement) | **Own official PufferPanel template** (JSON): installs the Linux release or uses the Docker image, maps every `server.toml` value to a panel variable (a form instead of file editing), commands via stdin, log/chat via stdout into the panel console, `stop` saves and then exits cleanly |
| Scale | **One world per process**, several worlds as several processes/containers; Alpha target 2–4 players, **designed and measured up to 16** (per-player chunk interest, delta replication); a documented RAM/CPU budget per player for VPS plans |
| Resources (user requirement) | Adjustable by the operator in `server.toml` (panel variables): **view/simulation distance** (chunk radius per player), **worker threads and tick rate**, **memory budget** for the chunk cache (far chunks unload before it is reached; Docker/PufferPanel add hard CPU/RAM limits) and an **idle pause** (no players → time, mobs and echo decay pause, CPU near 0) |
| Identity | **Steam ID + auth ticket**, checked on the server (Steam Web API key in `server.toml`, no steamclient needed; open again for community servers, §10.2); optional password and whitelist; bans and admin rights bind to the Steam ID |
| Player data | **Per world on the server** (Minecraft style): the server stores and owns every player's personal progress (level, matter, recipes, …) per world; another server starts fresh |
| Movement | **Client + server plausibility**: the client moves immediately (movement/physics unchanged), the server checks speed, jumps, collision and teleports and resets violations; building, dissolving, combat and matter stay fully server-authoritative |
| Versions | **Same protocol version**: client and server carry a protocol version; a mismatch shows a clear message ("Server v0.5.2, you v0.5.1") instead of failing; old worlds migrate **only on command** (user 2026-10-14, §10.2) |
| Chat (user requirement) | **Artefact chat bottom left**: a slim rune band in HUD style, new messages show briefly and fade (subtle, stepped); **Enter / T** opens, **/** opens with a command; pad: chat entry in the Start menu + Steam on-screen keyboard; system messages (join, death, server) coloured apart. Mockup before building |
| Console log (user requirement) | Console (and PufferPanel): readable lines `[14:03:12] [CHAT] Name: text`, plus `[JOIN]`, `[LEAVE]`, `[CMD]`, `[WARN]` …; in parallel a **rotating JSON-lines log file** (date, Steam ID, category) for tools and the web panel |
| Permissions (user) | **Three levels: console > admin > player** (no moderator level). The console and RCON may do everything; admins everything except stopping the server and granting admin; players `/help`, `/list`, `/msg`. Levels bind to Steam IDs in `server.toml` or by command; in Steam-invite co-op the **host is admin** |
| Commands (user requirement) | The **same commands in chat (admins) and console**. First version, all four groups: **moderation** (kick, ban, unban, tempban, mute, whitelist add/remove, list, msg, say), **administration** (save, backup, stop with countdown, reload config, op/deop, plot trust, seed, help), **world** (time set/add, weather, tp to player/coordinates, set spawn), **cheats/debug** (give matter, heal, xp, fly/noclip; every use logged, switchable off in `server.toml`) |
| Operations | **Automatic rotating backups** (interval/count in `server.toml`, also before every update/migration, `backup`/`restore`); **world upload/download** (single-player/co-op world to the server and back, same format, player data mapped per Steam ID); **scheduled restarts** (optional daily, chat warnings 10/5/1 min; after a crash Docker/systemd/PufferPanel restart it, the server writes a crash log); **status/metrics** (tick time, RAM, players, chunks via `status` and the web panel, overload warning; the metrics themselves are built in A5, §10.2, A9 adds the panel view) |
| Connecting | **Direct + favourites**: a server list in the world menu (new menu style): enter IP:port, save as favourite, live ping/players/version; Steam invites stay for listen co-op; no public server list |
| Phase split (user) | **A5 co-op core** builds the foundations every later piece relies on: transport interface (Steam relay + ENet), server core shared by listen and headless mode, Steam-ID identity + auth, protocol version, player data per world, movement plausibility, **chat + command system** (console/stdin and chat, permissions, log format), `server.toml` reader. **A9** packages and hardens: Docker image, native binary + systemd, PufferPanel template, RCON, web panel, backups/restore, scheduled restarts, metrics, world upload/download, reconnect polish, full adversarial suite |
| Movement and respawn in co-op (user 2026-10-01) | The **movement package** (swimming, ledge pull-up, glide; §3.2) is done **before A5**, so the movement plausibility and the player replication know every mode from the start. The **host owns the respawn wait** and the timing of defeat, echo and respawn; the **respawn screen with a timer** is built in A5 (open: timer length, bed or core choice, what it shows, watching or reviving in co-op). The wave emote's gamepad binding with an **emote wheel** and the **sleep clip** for the co-op sleep rule come in A5 too |

### 10.2 Decisions from the multiplayer prompt review (user, 2026-10-14)

Asked while comparing an external plan (Git across machines, an
authoritative Linux dedicated server) with this file. Everything in §10.1
not named here stands.

| Topic | Decision |
|---|---|
| Timing | Only the Git setup across machines starts now, beside the performance work ([git-workflow](../development/git-workflow.md)). The multiplayer work stays A5 in roadmap order |
| Order in the server core | **Dedicated server + ENet first**, testable on the Linux home server without the Steam SDK; the Steam-invite listen server follows on the same core. Changes the order of §10.1, not its goal |
| Movement | **Kept as in §10.1**: the client moves at once, the server checks plausibility. No server-simulated input with prediction and reconciliation |
| Identity | **Steam only**, as in §10.1. A development login exists only in development builds; no standalone client and no own account system |
| World migration | **Only on command**: after an update the server reports an old world and does not start it; an admin command migrates it after a verified backup; single player asks in the menu. Replaces "worlds migrate automatically" of §10.1 and keeps CLAUDE.md's rule against silent migration |
| Engine | The patched Godot 4.6 on every machine and for every export (Linux server, Windows and macOS clients); `tools/perf/build_patched_godot.py` gains a Linux target in its own package |
| Conventions | Project style: `feature/` branches, `Area: description` commits, documents in `Documentation/`, no move of the scripts into client/server/shared folders |
| Server collision | The headless server builds **collision shapes without graphics** for the chunks around players (no render meshes); it checks movement against them. §10.1's "no meshing" means no render meshing. Today the first chunk build and every edit rebuild create the render mesh first (`terrain_presenter.gd`, `chunk_runtime_coordinator.gd`); A5 separates both |
| Same world on every CPU | The terrain generator becomes **integer-deterministic** (integer or fixed-point noise and hashes, no `sin`/`cos`/`pow`/`exp` and no float comparison deciding topology), so an arm64 Mac, an Intel Mac and the x86_64 server build the same world from one seed. §10.1's "identical by construction" holds only after it. The performance work owns the generator and makes generation code compatible now; the steps are split between the sessions by message. A headless test compares chunk hashes across machines. Scope (review 2026-10-15): every authoritative generation decision, not only the height noise: terrain heights, caves, rivers, landmarks, ruins and collidable props; cosmetic ground cover need not be bit-identical. The cross-machine test hashes chunk data together with props and collision geometry (`WorldChunkState.base_hash` covers neither) |
| Worlds of the old generator | After the switch, worlds of the float generator are **only listed** as not loadable and left untouched; no existing world's topology is rerolled |
| Steam authentication on servers | **Open until the Steam app exists**: ticket checks through the Web API need a publisher key, which operators of community servers cannot hold; the key-free route (`BeginAuthSession`) needs the steamclient libraries on the server, against §10.1's "no steamclient". A5 builds authentication behind an interface |
| Closed Playtest identity | **A9 runs through Steam** (keys or a private branch of the Steam app), so Steam authentication works from A9; the app ID and Steamworks access are needed by then |
| Server metrics | Tick time, overruns, players and chunks are a **server feature** (status command, log), not performance work. One load measurement with bots at the end of A5; optimisation stays with the single measuring date before the release |
| Reconnect | **The base in A5**: a reconnect never creates a second player state (the Steam ID binds the session, the old session is replaced). Automatic reconnect and holding the player for a grace time stay A9. Today every connection becomes a new `guest_N`, offline records keep one of the 4 slots and the session epoch is per world, not per connection (`duskroot_transport.gd`, `duskroot_world.gd`); A5 binds the session to the Steam ID |
| Placing bodies | Server and clients place every body the same way, through the shared entry the performance work built (`ActorContact.enter` before `add_child`, `ActorContact.hold_body`, `PlayerPlacement`; `Documentation/plan/performance.md` §8, on `feature/perf-streaming` as of 2026-10-14) |
| Client platforms | **Windows and macOS only**; Linux is the server platform (no Linux client, no Steam Deck target) |
| Claude Code on the home server | The user-level mods (`~/mods`) go into a second private GitHub repository cloned on every machine; the project memory stays per machine (the home server gets one copy, then works from briefings per package) |

### 10.3 Player names (user, 2026-10-15)

| Topic | Decision |
|---|---|
| Where a name lives | **Per character**, given when a character is made for a world or a server (like Terraria); no global "player name" setting |
| Protection | The server keeps a name for the player who holds it, so nobody else can play under it on that server; names are validated (length, allowed characters) and anything unclear is refused |
| Until A5 | The HUD's name line shows the fixed placeholder `HUD_PLAYER_PLACEHOLDER` ("Wanderer"); `HudVitalsArt.player_name` is the hook the character fills later. No OS user name (it would show in clips and screenshots) |
| Open for A5 | Which characters and lengths are allowed, how look-alike names count, whether a name is reserved per server or per world, renaming, and what single player and listen co-op show |

### 10.4 Server tick rate and simulation tiers (user, 2026-10-26; documented only, built in A5)

| Topic | Decision |
|---|---|
| Two rates | The **server's authority tick** (for example 20 Hz, set in `server.toml` with the other resource values of §10.1) is separate from the **client's physics** (30 Hz with Godot's physics interpolation since 2026-10-27, user decision after 3 fps near fish, `PhysicsRate`, `performance.md` §10; 60 Hz before): each client predicts its own figure at its physics rate, the server simulates the world and checks movement at its own rate |
| Simulation distance per player | The **simulation tiers** built 2026-10-26 (`SimTiers`, `Documentation/plan/performance.md` §10) are its foundation: a creature's tier comes from its distance to the **nearest player** (`SimTiers.viewers`, a host's every player), near at full rate, the middle every third tick, frozen beyond; `server.toml`'s view/simulation distance sets the radii per server in A5 |
| Headless today | A headless run simulates every creature at full rate (`SimTiers.enabled`); A5 turns the tiers on for the dedicated server with the players' positions as viewers and without the on-screen rule (a server has no screen) |
