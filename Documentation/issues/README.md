# Issue management

Issues are recorded by domain and use stable IDs such as `DOC-001`, `M1-001`
or `NET-001`. Do not hide a failed check in a progress note.

Each issue must contain:

- ID and date;
- affected domain and milestone;
- status and severity;
- reproducible steps;
- expected and actual behavior;
- cause or current knowledge;
- workaround;
- fix or next action;
- regression test;
- remaining risk.

Severity levels are `P0` release blocker, `P1` milestone blocker, `P2` major
functional defect and `P3` minor or cosmetic defect.

Status fields use only `Implemented`, `Partially Implemented`, `Planned`,
`Blocked`, `Unknown` and `Deprecated`. An unresolved issue normally uses
`Planned`, `Partially Implemented`, `Blocked` or `Unknown`; a validated
resolution uses `Implemented` and moves to `resolved-issues.md`.
