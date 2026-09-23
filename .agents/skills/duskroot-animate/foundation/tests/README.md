# Tests

Run from the skill root:

```bash
python3 tests/smoke_test.py
```

The smoke test proves that the raster measurement utility:

- recognizes an exact 8× nearest-neighbor logical sprite,
- reports block purity 1.0,
- rejects a deliberately inserted semi-transparent pixel.

The real Duskroot migration must add regression fixtures from the existing `duskroot animate` skill and representative accepted project sprites.
