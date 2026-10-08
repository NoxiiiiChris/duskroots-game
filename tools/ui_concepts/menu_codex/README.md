# Menu codex mockup (A4.95)

The clickable mockup the user approved in three rounds on 2026-10-07 and the
integration plan that followed. Kept as the visual reference for the build:
screen layouts on the 960 x 540 menu canvas, colours, the medallion orbit,
the load bar and the settings pages in the open codex.

- `mockup_template.html`: the mockup's source (layout, styles and scripts).
  It is a template: `build_mockup.py` embeds the codex review frames and a
  few HUD images into it. The frames came from a review build of the
  Dämmerkodex (`build/codex`, git-ignored), so the page does not run from
  this folder alone; read it as the specification it is.
- `build_mockup.py`: the script that built the published page (its paths
  point at the machine it ran on).
- `menu_kodex_plan.html`: the integration plan (German), version 3.

Later user decisions win over the mockup; they are listed in the roadmap
entry A4.95 (`Documentation/roadmap/roadmap.json`).
