#!/usr/bin/env python3
"""Independent integer/SHA256 reference for the bounded visible R4 slice."""
import hashlib
import json
from pathlib import Path

CONFIG = dict(version=1, chunk_cells=8, cell_metres=2.0, max_surfaces=1,
              active_radius=1, unload_radius=2, max_live_chunks=9,
              jobs_per_frame=1, local_cell_limit=256)


def encoded(value):
    # Godot JSON.stringify defaults to sort_keys=true, including nested rows.
    return json.dumps(value, separators=(',', ':'), ensure_ascii=False, sort_keys=True)


def digest(value):
    return hashlib.sha256(value.encode()).hexdigest()


def chunk(seed, world, cx, cy):
    config_id = digest(encoded(list(CONFIG.values())))
    generation = digest(f'{seed}|generator|r4-hierarchy-v1|{world}|{config_id}')

    def value(domain, x, y, count):
        return int(digest(f'{seed}|{domain}|r4-hierarchy-v1|{world}|{x},{y}')[:7], 16) % count

    def blend(a, b, c, d, x, y, size):
        return (a*(size-x)*(size-y)+b*x*(size-y)+c*(size-x)*y+d*x*y)//(size*size)

    def macro(x, y):
        return value('terrain-macro', x, y, 17)*250-2000

    def region(x, y):
        gx, gy = x*64, y*64
        mx, my = gx//256, gy//256
        return blend(macro(mx, my), macro(mx+1, my), macro(mx, my+1),
                     macro(mx+1, my+1), gx % 256, gy % 256, 256)+value('terrain-region', x, y, 9)*25-100

    def sample(x, y):
        rx, ry = x//64, y//64
        height = blend(region(rx, ry), region(rx+1, ry), region(rx, ry+1),
                       region(rx+1, ry+1), x % 64, y % 64, 64)
        return dict(x=str(x), y=str(y), macro=f'{x//256},{y//256}',
                    region=f'{rx},{ry}', height_mm=height,
                    terrain='lowland' if height < 0 else 'upland')

    surfaces, tiles = [], []
    for y in range(8):
        for x in range(8):
            address = dict(world_id=world, chunk_x=str(cx), chunk_y=str(cy),
                           cell_x=x, cell_y=y, surface_id='ground')
            p = sample(cx*8+x, cy*8+y)
            surfaces.append(dict(address=address, width=1, depth=1, elevation_mm=p['height_mm'],
                                 clearance_mm=3000, traversable=False, material_id='earth', owner_id='base'))
            tiles.append(dict(address=address, terrain_id=p['terrain'], contour_id='heightfield', material_id='earth', variant=0))
    snapshot = dict(world_id=world, coord=dict(x=str(cx), y=str(cy)), generator_version=1,
                    generation_identity=generation, surfaces=surfaces, tiles=tiles, connectors=[])
    canonical = dict(world_id=world, coord=f'{cx},{cy}', version=1,
                     surfaces=sorted(map(encoded, surfaces)), connectors=[], tiles=sorted(map(encoded, tiles)),
                     generation_identity=generation)
    borders = {side: [sample(cx*8+(8 if side == 'east' else 0 if side == 'west' else i),
                            cy*8+(8 if side == 'south' else 0 if side == 'north' else i))
                      for i in range(9)] for side in ('west', 'east', 'north', 'south')}
    return dict(seed=seed, world=world, coord=[cx, cy], chunk=snapshot,
                canonical=canonical, chunk_hash=digest(encoded(canonical)), borders=borders)


if __name__ == '__main__':
    cases = [chunk('1', 'overworld', x, y) for x in range(-1, 2) for y in range(-1, 2)]
    cases += [chunk(seed, world, x, y) for seed, world, x, y in
              [('0', 'overworld', -1, -1), ('18446744073709551615', '1', 1, -1)]]
    target = Path(__file__).resolve().parents[2]/'game/tests/fixtures/generated_world_v1.json'
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(json.dumps(dict(config=CONFIG, cases=cases), indent=2)+'\n')
    print(f'Independent full-data fixtures: {len(cases)} chunks, {len(cases)*64} surfaces and tiles')
