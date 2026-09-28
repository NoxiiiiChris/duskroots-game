# A4 UI art (Bauten icons, rift artefacts)

From the user's two GPT Image 2.5 sheets (2026-09-27, prompts
`~/Desktop/Duskroot_GPT_UI_Assets/A4/PROMPTS_gpt-image-2.5_A4-bauten-artefakte.md`, sources archived
with SHA256SUMS in `~/Desktop/Duskroot_Archive/source_models/2026-09-27_a4_ui_sheets/`), sliced by
`tools/slice_a4_ui.py` (baked checkerboard freed, native art pixels at ~5.8 image px each).
`manifest.json` lists sizes and hashes.

- Icons (`bld_*`, `roof_*`, `act_*`, `stage_*`, `trust_*`, `plot`, `home`, `echo`, `ring_bauten`,
  `mat_essence`): 24 px pixel icon plus `_hd` (40 px) and `_sm` (24 px) like every rift-tool icon.
- Artefacts (`core_tablet`, `casket_*`, `fusion_altar`, `channel_*`, `core_crystal_*`,
  `core_ring_*`, `button_*`, `segment_*`, `mote_*`): native size plus `_hd` at 2x (user
  2026-09-27: "higher scaling"); the panels draw the `_hd` versions one texel per native unit.

Every icon gets the rift-teal glow outline at draw time (`RiftUiArt.glowing`). Candidates on the
A4 branch; the user reviews them in the game captures before the merge.
