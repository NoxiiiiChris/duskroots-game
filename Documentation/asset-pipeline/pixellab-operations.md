# PixelLab operations

Status: retained pre-migration implementation reference. The binding
2026-09-21 target uses only North, South, East and West through Sprite Fusion;
the eight-view commands and review counts below document existing PixelLab
behavior only and are not future production requirements or execution
authorization. Active quality_v5 remains unchanged.

Vendor reference: [PixelLab LLM documentation](https://api.pixellab.ai/v2/llms.txt)
and [OpenAPI specification](https://api.pixellab.ai/v2/openapi.json).

The integration is a local development tool. It has no gameplay dependency and
uses Python's standard library only.

## Safety defaults

- Dry-run is the default; network generation requires `--live`.
- The only credential source is `PIXELLAB_API_TOKEN`.
- A live generation checks `GET /balance` before creating a character.
- Tokens are never written to request, job, validation or log files.
- API errors expose status and sanitized detail, not authorization headers.
- Polling has a bounded timeout. Failed and timed-out jobs stop the pipeline.
- Generated output always remains in staging after technical validation.

## Asset Lab generator UI

Open the development-only scene and select `Generate`:

```sh
tools/godot.sh res://scenes/asset_lab.tscn
```

The form accepts a stable asset ID, focused identity/clothing/role instructions,
a binding body preset, an eight-view/default or from-scratch reference strategy,
standard/Pro mode, frame size, an optional seed and a PixelLab API key. The
staging `duskroots_rifthollow_v2` style/anatomy prompt and all eight default
Rifthollow references are added by the same CLI used below; user instructions
cannot bypass that profile. The single-south migration mode is intentionally
not exposed in the UI because it cannot perform a reliable multi-view body edit.
Instructions are capped at 280 normalized characters so both the complete
generation prompt and PixelLab's shorter state-edit contract remain in bounds.

The API-key field starts empty, is masked and is never persisted. For a
confirmed live run, the Asset Lab exposes it as `PIXELLAB_API_TOKEN` only while
spawning the local CLI child, immediately restores the parent environment and
clears the field. The value is never a command argument. `Generate live` also
requires the cost acknowledgement and a confirmation dialog, then runs
asynchronously so the review scene remains responsive. `Save dry run` performs
no HTTP request and needs no key.

## Dry-run request

```sh
python3 tools/pixellab/cli.py generate character \
  --id rifthollow-player-female-v2 \
  --description 'quiet field keeper with a crescent-shaped moon-white rift' \
  --body-preset feminine-slender \
  --reference-strategy default-8-view \
  --seed 8157
```

This validates the style/reference/prompt contract and writes a request record.
It spends no balance and performs no HTTP call.

## Live Standard eight-view variant

```sh
export PIXELLAB_API_TOKEN='set-this-only-in-your-shell'
python3 tools/pixellab/cli.py generate character \
  --id rifthollow-player-female-v2 \
  --description 'quiet field keeper with a crescent-shaped moon-white rift' \
  --body-preset feminine-slender \
  --reference-strategy default-8-view \
  --seed 8157 \
  --live
```

The default flow calls `create-character-state` with the registered default
Rifthollow character ID. PixelLab therefore edits a character that already owns
all eight rotations. It then polls background jobs, requests walk/run/action
through `/characters/animations`, downloads the character ZIP and normalizes
all 200 expected frames. Standard animation mode is v3. Use
`--reference-strategy from-scratch` to call `create-character-v3` without an
identity reference; this is not the default variant workflow.

## Explicit Pro comparison

```sh
python3 tools/pixellab/cli.py generate character \
  --id rifthollow-player-pro-v1 \
  --description 'quiet field keeper with a crescent-shaped moon-white rift' \
  --body-preset feminine-slender \
  --reference-strategy default-8-view \
  --mode pro \
  --animation-mode pro \
  --size 168 \
  --live
```

Pro is slower and more expensive. In the default strategy it passes the
registered default Rifthollow as `style_character_id`, whose eight directional
sprites guide the new character. The API allows character Pro output only from
32 through 168 pixels. The CLI rejects larger Pro requests before any job.

## Job and candidate commands

```sh
python3 tools/pixellab/cli.py jobs status <job-id>
python3 tools/pixellab/cli.py candidate validate <candidate-id>
python3 tools/pixellab/cli.py candidate preview <candidate-id>
python3 tools/pixellab/cli.py candidate promote <candidate-id> --approved-by <reviewer> \
  --rear-head-reviewed --body-preset-reviewed
python3 tools/pixellab/cli.py candidate promote <candidate-id> --approved-by <reviewer> \
  --rear-head-reviewed --body-preset-reviewed --activate
python3 tools/pixellab/cli.py candidate reject <candidate-id> --reason '<reason>' --reviewed-by <reviewer>
python3 tools/pixellab/cli.py registry import-legacy
```

Preview prints the exact standalone Asset Lab command. Promotion is allowed only
after the validator passes. Review all eight directions and four clips at day
and night before promotion. In the Asset Lab, explicitly acknowledge the smooth
rear-head gate and the all-view body-preset gate; Promote remains disabled until
both are checked. Use `--activate` only when the candidate should replace the
current player.

Interrupted promotion must be resumed with that same command and arguments;
do not retry with `--activate` added or another reviewer. The pending journal
blocks other cooperating asset writers. Changes to bound bytes require manual
review, not journal deletion. See [recovery and evidence](promotion-recovery.md).
This protocol is separate from the still-open named-reviewer UI improvement.

## Current operational boundary

The adapter and offline payload tests match the API specification checked on
2026-09-08. One authenticated v1 run exercised balance, asynchronous creation,
all animation jobs and ZIP download. PixelLab returned all 200 PNGs, but the
candidate was visually rejected and exposed a parent-folder direction parsing
bug in the importer. The importer is fixed and regression-tested. The corrected
v2 state/style path has not had a post-fix paid run, so its next live result is
still integration validation rather than an approved production asset.
