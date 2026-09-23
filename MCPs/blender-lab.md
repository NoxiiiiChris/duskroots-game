# Official Blender Lab MCP

Status: **installed, configured and accepted with real structured MCP tools on
2026-09-08**.

## Pinned components

- Blender: 5.1.1.
- Official extension: `mcp` 1.0.0, Blender minimum 5.1.0, installed at
  `/Users/christiandreger/Library/Application Support/Blender/5.1/extensions/lab_blender_org/mcp`.
- External server: `blender-mcp` 1.0.2 from official tag `v1.0.2`, commit
  `5181fa06d5c601e910eb680a0012d20d1203b8d5`.
- Client transport: stdio. The external MCP process bridges to Blender over the
  extension's local TCP listener at `127.0.0.1:9876`.
- The previously configured HTTP URL `http://127.0.0.1:9191/` was unreachable
  and was replaced. The pre-change file is retained as
  `/Users/christiandreger/.codex/config.toml.backup-20260908-blender-mcp`.

`/Users/christiandreger/.codex/config.toml`:

```toml
[mcp_servers.blender]
command = "/Users/christiandreger/.local/bin/blender-mcp"
args = ["--transport", "stdio"]

[mcp_servers.blender.env]
BLENDER_MCP_HOST = "127.0.0.1"
BLENDER_MCP_PORT = "9876"
BLENDER_PATH = "/Applications/Blender.app/Contents/MacOS/Blender"
```

The 1.0.2 CLI exposes only transport/host/port flags and no telemetry switch;
no telemetry option was guessed or added. The older community add-on was
disabled in Blender so the official `MCP` extension is the only bridge owner.

## Tool and acceptance evidence

Fresh Codex processes exposed and successfully used these official tools:

- `get_blendfile_summary_path_info`, `get_blendfile_summary_datablocks`
- `get_objects_summary`, `get_object_detail_summary`
- `jump_to_view3d_object_by_name`
- `get_screenshot_of_area_as_image`, `get_screenshot_of_window_as_json`
- `render_viewport_to_path`
- `execute_blender_code`

Acceptance covered read-only scene/datablock/object inspection, a temporary
collection and cube created/changed/re-inspected/removed through MCP, and a
viewport PNG. The default screenshot payload exceeded the bridge response
limit; `size_limit_in_bytes=100000` is the verified workaround.

The Duskroot correction pass subsequently opened `DR_Props.blend` and
`DR_Farm.blend` through MCP, inspected Bucket, LanternPost, Cart, Wagon,
Wheelbarrow, MilkChurn, Grindstone, Shovel and WateringCan by exact object name,
and rendered Bucket, LanternPost, Cart, Wheelbarrow and Grindstone. Persistent
evidence is under `artifacts/blender-mcp-acceptance/`; no source blend was saved
by the inspection process.

## Safety boundary

- Listener is loopback-only; do not expose port 9876 publicly.
- Treat `execute_blender_code` as arbitrary local code execution. Use it only
  for reviewed, task-scoped operations and prefer structured read tools.
- Open generated sources read-only for acceptance; generator scripts remain the
  source of truth for asset changes.
- Never claim MCP acceptance from CLI builds alone or when only
  `execute_blender_code` is visible.
- Codex tool catalogs are session-scoped. Start a fresh Codex process after MCP
  config changes; the already-running desktop task does not hot-reload tools.
