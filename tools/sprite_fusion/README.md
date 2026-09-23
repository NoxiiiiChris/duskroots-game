# Sprite Fusion adapter — migration item 8

`adapter.py` is the single development-time HTTP path for Sprite Fusion. Its
default invocation is an offline dry run that validates a request and prints
provenance without reading a key, writing files, or contacting the provider.
`--execute` is an explicit, potentially credit-consuming operation; item 8 did
not run it. Item 9 owns process-only key configuration and a non-generating
credits preflight. The adapter does not expose a credits command.

```sh
python3 tools/sprite_fusion/adapter.py sample-edit --operation edit \
  --input game/art/references/character/Idle/rotations/south.png \
  --size 64 --facing north \
  --prompt 'Turn this complete character to face north, preserving its design'

# One native eight-view provider batch; this command remains offline by default.
python3 tools/sprite_fusion/adapter.py sample-directions --operation direction-set \
  --input game/art/references/character/Idle/rotations/south.png --size 64
```

Official contract checked 2026-09-23:

- [API reference](https://www.spritefusion.com/docs/pixel-art-generator/api/api-reference):
  `POST https://www.spritefusion.com/api/v1/generate` accepts `generate`,
  `edit`, `style-reference`, `direction-set`, and `animate`; accepted calls
  stream SSE. `GET /credits` and `POST /uploads` are separate documented routes.
- [Operations](https://www.spritefusion.com/docs/pixel-art-generator/api/generate-and-transform-images):
  `direction-set` accepts exactly one image, has no prompt field and returns
  eight views. The provider batch is staged in full; the project later selects
  only N/S/E/W for integration. Animation supports even frame counts 2–16.
- [Inputs](https://www.spritefusion.com/docs/pixel-art-generator/api/input-images-and-temporary-uploads):
  this small adapter accepts only local PNGs within the documented 1 MB inline
  limit. Larger temporary uploads are documented by the provider but are not
  implemented here. Each dry run records exact input SHA-256 hashes.
- [SSE and errors](https://www.spritefusion.com/docs/pixel-art-generator/api/streaming-errors-and-credits):
  EOF before `completed` is indeterminate; never auto-retry a possibly charged
  request. An explicit live run writes a local request record before submission
  and retains output IDs, URLs, downloaded bytes and hashes when available.

The adapter stages live results only in `artifacts/sprite-fusion/candidates/`.
For `direction-set`, it expects all eight outputs, keeps their provider IDs,
URLs, files and hashes, and marks every output direction `UNVERIFIED`.
[The official guide](https://www.spritefusion.com/docs/pixel-art-generator/generate-8-directions-for-your-pixel-art)
names the eight directions but the API reference does not promise that SSE
index order identifies them. A reviewer must assign and verify directions from
the actual images before selecting North, South, East and West. Diagonal raw
outputs remain provenance in isolated staging; they are not runtime clips and
must not be silently discarded or promoted.
It reuses the existing provider-independent safe-ID, atomic JSON and PNG
validation helpers in `tools/pixellab/`. The legacy eight-direction character
importer, candidate validator, registry writer and promotion module cannot
accept four-view assets unchanged, so this adapter does not call them or write
`game/assets/`. Technical validation of a downloaded PNG is evidence only;
visual review, human approval, exact hashes, external backup, authorized
promotion and rollback remain separate gates. No dry run advances those gates.

`SPRITE_FUSION_API_KEY` is read only by an explicit `--execute` invocation and
is never included in output records or the Godot client. Live requests are
development-time tooling, not runtime integration.
