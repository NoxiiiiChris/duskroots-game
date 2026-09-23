# Character animation references

`Walk/` is the canonical complete walk reference: eight directional folders,
each with `frame_000.png` through `frame_008.png`.

`The_character_performs_a_rhythmic_walking_cycle_sh/south/` is the immutable
external South source. Do not rename, move or alter it. `Walk/south/` is a
byte-identical copy so the complete canonical walk clip stays together.

`Walk/north/` is the active North source and is copied byte-for-byte to the
runtime variant. The seven GIFs under `new generated/` are the active source for
the other walk directions and are extracted into PNG frames. These source files
are never loaded directly; runtime frames and their manifest metadata belong
under [`../../../../2d/`](../../../../2d/).
