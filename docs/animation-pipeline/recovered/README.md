# Historical reference code

These sources were recovered from the recorded 9–10 September body-part session, not from a currently executable production package. See [provenance.json](provenance.json) and the [session audit](../session-audit.md).

- `build_breathing.historical.py`: final candidate-05 code after the known literal revisions. Original hardcoded project/Desktop/tmp paths are intentionally preserved for forensic comparison.
- `recover_south_alignment.historical.py`: the R:411 preparation code, including its historical diagnostic image output.

Do not invoke these files directly against the user's project or Desktop. Use a current reviewed adapter with isolated input/output paths, dependency checks, no-overwrite policy and current QA. The historical blanket enclosed-seam fill and global component assumptions need current visual review; they are not a universal repair standard. Historical export success does not grant runtime promotion.
