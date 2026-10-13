# Riftweave screen: export tools

The tools that turn reviewed pictures into what the game's Riftweave screen
draws (`Documentation/plan/progression.md` §6.2). The look mockups and the
Codex prompts stay in `tools/ui_concepts/riftweave/`. Nothing here writes into
`game/` yet: the versioned export follows once the parts are approved.

## The root layer and its vein mask

```
python3 tools/ui_concepts/riftweave/root_guide.py . <unused> <guide.png>
python3 tools/ui_concepts/riftweave/codex_image.py codex_tree_roots_R2_r1 3:2 \
    tools/ui_concepts/riftweave/prompts/roots_R2.md <guide.png> <parts sheet T1>
python3 tools/riftweave/root_mask.py <root drawing> <guide.json> <out dir>
python3 tools/riftweave/root_preview.py <out dir> <review dir> [node to grow]
```

The approved drawing is `2026-10-13_codex_tree_roots_R2_r1.png` in the user's
inspiration folder (`~/Downloads/Inspo/skill_tree/`, user 2026-10-13: "R2
passt so"; the vein a texel wide with a texel of glowing wood beside it:
"passt so").

`root_mask.py` reads everything from the drawing (Codex moves the guide's
places): the sockets, and every root's vein, which it traces anew as a path
one texel wide and paints in place of the drawn channel. It fails when a root
of the guide is not drawn unbroken, or when the veins of roots from different
sockets share a texel.

The mask is made for ONE canvas shader over the whole layer:

| Channel | Meaning |
|---|---|
| R | segment id, 1 and up (0: no vein) |
| G | progress along the segment, 0 at its start |
| B | 255 the vein, 128 the wood beside it that glows with the vein |
| A | 255 on both |

A segment is a piece of vein with one set of roots running over it: a root's
own piece, or a piece several roots share (the trunk at the core, the stem
above a fork). The game keeps one fill of 0..1 per segment; a texel is lit
when its progress is not beyond its segment's fill. `roots.json` lists per
root its segments in growing order with their lengths, so a root grows at one
speed, and a shared segment takes the largest fill any of its roots gives it.
`root_preview.py` fills by the same rule on the CPU for review pictures.
