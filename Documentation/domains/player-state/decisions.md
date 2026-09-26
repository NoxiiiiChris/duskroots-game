# Decisions

- The player is a `PlayerEntity` specialization of the common Entity domain.
- New characters choose one of five base elements (nature, earth, water,
  flame, frost; palette v2, user decision 2026-09-26: light and shadow
  removed, storm became water, earth added). Sun, Moon and Star unlock later
  through versioned evolution recipes and are extremely rare.
- The black Rifthollow body remains fixed. Primary element owns the rift/accent
  palette; cosmetic nuance is constrained within that palette.
- Gameplay/save state drives shader parameters, never the inverse.

- `PlayerVitalsState` contains finite bounded health, rift-energy and stamina
  current/maximum pairs, a stamina recovery gate and an atomic revision.
- Stamina and rift energy are separate resources. Running and designated
  strenuous actions consume stamina; ordinary walking does not.
- Zero stamina cannot become negative and cannot authorize a new consuming
  action. The fallback is a documented non-consuming action such as walking.
- Recovery begins only after its configured authority-owned delay. Sleep/rest
  restores stamina through the same validated transition boundary.
- The authority computes costs, recovery and damage. Clients submit intents,
  never trusted resource results.
- The authoritative vitals snapshot belongs to private player persistence so a
  load or reconnect cannot reset exertion for advantage.
- HUD bars are projections only and never mutate player resources.
- `PrivatePlayerState` does not contain the removed legacy inventory. A future
  resource record is separate from vitals and requires an explicit contract.
