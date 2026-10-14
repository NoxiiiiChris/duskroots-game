# Setting up a new machine

Steps to bring a machine to a working clone of `duskroots-game`. The daily
rules are in [git-workflow.md](git-workflow.md). The repository is
`git@github.com:NoxiiiiChris/duskroots-game.git` (private).

Rules for every machine:

- Each machine has its **own SSH key**. A private key is never copied to
  another machine and never committed.
- Git LFS is installed **before** the clone, so `.blend` and `.glb` arrive as
  files, not as pointers.
- Existing SSH configuration is extended, never replaced (other repositories
  use it too).

## macOS

```bash
xcode-select --install            # git, if missing
brew install git-lfs gh
git lfs install
ssh-keygen -t ed25519 -C "duskroots-mac"
ssh-add --apple-use-keychain ~/.ssh/id_ed25519
gh auth login                     # interactive, by the user
gh ssh-key add ~/.ssh/id_ed25519.pub --title "duskroots-mac"
ssh -T git@github.com             # "Hi NoxiiiiChris! You've successfully authenticated"
git clone git@github.com:NoxiiiiChris/duskroots-game.git Farming
```

The main Mac already holds the repository; it only gets `origin`
(`git remote add origin git@github.com:NoxiiiiChris/duskroots-game.git`).

Engine: `python3 tools/perf/build_patched_godot.py` builds the patched Godot
4.6 into `.tools/Godot.app` (source in `~/godot-build`, see
`Documentation/plan/performance.md`, package 6e). Export templates for macOS
come from the same build.

## Linux home server (Debian VM on Proxmox/Unraid)

```bash
sudo apt update
sudo apt install -y git git-lfs openssh-client python3
git lfs install
ssh-keygen -t ed25519 -C "duskroots-homeserver"
cat ~/.ssh/id_ed25519.pub         # add on github.com: Settings > SSH and GPG keys
ssh -T git@github.com
git clone git@github.com:NoxiiiiChris/duskroots-game.git Farming
```

Engine: **open.** The decision is the patched Godot 4.6 on every machine
(user 2026-10-14); `tools/perf/build_patched_godot.py` has no Linux target
yet. Until that package is done, the home server runs no Godot, so no
headless import and no tests.

## Windows (documented, not tested yet)

Install Git for Windows (it brings Git LFS and OpenSSH), then in Git Bash:

```bash
git config --global core.autocrlf false   # .gitattributes sets the line endings
git config --global core.longpaths true
git lfs install
ssh-keygen -t ed25519 -C "duskroots-windows"
cat ~/.ssh/id_ed25519.pub                 # add on github.com: Settings > SSH and GPG keys
ssh -T git@github.com
git clone git@github.com:NoxiiiiChris/duskroots-game.git Farming
```

- Symlinks: three are tracked (`promo/tiktok/public/game_audio`, and
  `game/.agents` and `game/scripts/.agents`, which point at a missing
  `.agents`). Without Windows developer mode and `core.symlinks true` they
  arrive as small text files; the game does not need them.
- Engine: `build_patched_godot.py --windows` builds a Windows editor with the
  same patches; Windows export templates are part of the open engine package.

## After the clone (every machine with the engine)

```bash
.tools/Godot.app/Contents/MacOS/Godot --path game --headless --editor --import --quit
.tools/Godot.app/Contents/MacOS/Godot --path game --headless --script res://tests/<test>.gd
```

On Linux and Windows the binary path differs; `tools/check.py` reads it from
the `GODOT_BIN` environment variable. The full suite runs only on the user's
word (CLAUDE.md).

## Claude Code

Install Claude Code by Anthropic's official setup instructions and start it
in the repository root. The repository brings `CLAUDE.md`, the agents, rules
and skills in `.claude/` and the session-start hook of the code graph (needs
`uv`, see `tools/code_graph/README.md`). It does **not** bring the
user-level setup listed in [git-workflow.md](git-workflow.md#what-stays-outside-git):
the project memory, the `~/mods` (guard hook, model map), the GodotPrompter
and Codex plugins. The mods are their own private repository,
`git@github.com:NoxiiiiChris/duskroots-claude-mods.git`, cloned to `~/mods`;
its README lists the marketplaces and plugins to enable. The memory stays
per machine. A machine without the mods works without those guards.
