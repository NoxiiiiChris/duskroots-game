# Binding style references

`rifthollow_default_8view_v1/` is the binding identity set for
`duskroots_rifthollow_v2`. It contains byte-identical controlled copies of all
eight default Rifthollow rotations. Source paths and one SHA-256 hash per view
are recorded in `../provenance/rifthollow_default_8view_v1.json`.

`rifthollow_south_v1.png` remains immutable provenance for the superseded v1
single-view strategy. It may be selected only through the explicit CLI
`single-south` compatibility mode; the Asset Lab does not expose that mode.
Runtime code must not load files from this directory.

Replacing a reference requires a new filename, provenance record, style-profile
version and candidate version. Never overwrite a reference already used by a
generation request.
