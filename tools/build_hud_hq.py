"""Slice the reviewed generated source; never paint replacement artwork.

The user-authorized slice pipeline preserves nearest pixel clusters, converts
alpha to binary coverage and constructs a bar clip mask inside its empty hole.
Runtime promotion is a separate explicit copy after contact-sheet review.
"""
from pathlib import Path
import hashlib
import json
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'artifacts/ui-quality-v3/source.png'
OUT = ROOT / 'artifacts/ui-quality-v3/candidate'
REGIONS = {
    'portrait': ((24, 24, 596, 600), (64, 64)),
    'bar_frame': ((600, 96, 1236, 232), (124, 12)),
    'corner_tl': ((628, 272, 744, 392), (16, 16)),
    'corner_tr': ((776, 272, 896, 392), (16, 16)),
    'corner_bl': ((920, 272, 1048, 392), (16, 16)),
    'corner_br': ((1092, 272, 1224, 392), (16, 16)),
    'cap_left': ((716, 444, 812, 584), (12, 16)),
    'cap_right': ((960, 444, 1072, 584), (12, 16)),
    'heart': ((64, 644, 368, 920), (16, 16)),
    'lightning': ((520, 632, 740, 924), (16, 16)),
    'moon': ((908, 640, 1184, 920), (16, 16)),
    'compass': ((64, 932, 368, 1224), (16, 16)),
    'clock': ((476, 928, 784, 1224), (16, 16)),
    'location': ((940, 940, 1152, 1224), (16, 16)),
}

def main():
    source = Image.open(SOURCE)
    assert source.mode == 'RGBA' and source.size == (1254, 1254)
    assert source.getpixel((0, 0))[3] == 0
    OUT.mkdir(parents=True, exist_ok=True)
    preview = Image.new('RGBA', (640, 560), '#10182A')
    pen = ImageDraw.Draw(preview)
    manifest = {'source_sha256': hashlib.sha256(SOURCE.read_bytes()).hexdigest(), 'assets': {}}
    for index, (name, (region, size)) in enumerate(REGIONS.items()):
        crop = source.crop(region).resize(size, Image.Resampling.NEAREST)
        crop.putalpha(crop.getchannel('A').point(lambda a: 255 if a >= 128 else 0))
        if name == 'bar_frame':
            # Clip lies strictly inside the measured transparent frame window.
            mask = Image.new('RGBA', size)
            for y in range(4, 9):
                for x in range(19, 104):
                    assert crop.getpixel((x, y))[3] == 0, (x, y)
                    mask.putpixel((x, y), (255, 255, 255, 255))
            mask.save(OUT / 'bar_mask.png')
        assert crop.getextrema()[3] == (0, 255)
        crop.save(OUT / f'{name}.png')
        manifest['assets'][name] = {'region_xyxy': region, 'native_size': size,
            'sha256': hashlib.sha256((OUT / f'{name}.png').read_bytes()).hexdigest()}
        px, py = (index % 2)*320, (index//2)*76
        pen.text((px+4, py+2), name, fill='white')
        factor = 1 if name == 'portrait' else 2
        preview.alpha_composite(crop.resize((size[0]*factor,size[1]*factor),Image.Resampling.NEAREST),(px+4,py+14))
    preview.save(OUT.parent / 'contact-sheet.png')
    (OUT / 'manifest.json').write_text(json.dumps(manifest, indent=2)+'\n')
    print('HQ slices: 14 RGBA assets, exact dimensions and inner mask checked')

if __name__ == '__main__':
    main()
