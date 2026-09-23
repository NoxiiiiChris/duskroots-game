# Current state

Status: `Deprecated` for the legacy local implementation; `Planned` for the new
rift/grid design.

Local tilling, planting, watering, harvesting, growth and the inventory-coupled
domain are now removed in R2, not hidden behind a runtime flag. Their source
and historical tests are preserved by R0/R1 external snapshots; replacement
tests cover minimal state, absence and save safety. Clock/weather remain
independent. Farming is unavailable until M3 defines a new resource ownership
ADR and addressed surface contracts; no compatibility resource alias remains.
