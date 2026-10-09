#!/usr/bin/env python3
"""Join review frames into a GIF (review tool): frames <prefix>1..n.png in order,
cropped round the image centre and kept at whole pixels.
Usage: review_gif.py <out.gif> <prefix> [--crop=<w>x<h>] [--shift=<dx>,<dy>] [--ms=<per frame>] [--scale=<divisor>] [--zoom=<factor>] [--track=<json of the kept point per frame>]"""
import glob
import json
import re
import sys

from PIL import Image


def main() -> int:
    out, prefix = sys.argv[1], sys.argv[2]
    options = dict(arg[2:].split('=', 1) for arg in sys.argv[3:])
    width, height = (int(v) for v in options.get('crop', '960x600').split('x'))
    dx, dy = (int(v) for v in options.get('shift', '0,0').split(','))
    paths = sorted(glob.glob(prefix + '*.png'), key=lambda p: int(re.findall(r'(\d+)\.png$', p)[0]))
    if not paths:
        print('no frames for', prefix)
        return 1
    track = json.load(open(options['track'])) if 'track' in options else None
    zoom = int(options.get('zoom', '1'))
    frames = []
    for index, path in enumerate(paths):
        image = Image.open(path).convert('RGB')
        left = (image.width - width) // 2 + dx
        top = (image.height - height) // 2 + dy
        if track:
            left = track[min(index, len(track) - 1)][0] - width // 2 + dx
            top = track[min(index, len(track) - 1)][1] - height // 2 + dy
        image = image.crop((left, top, left + width, top + height))
        divisor = int(options.get('scale', '1'))
        if divisor > 1:
            image = image.resize((width // divisor, height // divisor), Image.NEAREST)
        if zoom > 1:
            image = image.resize((width * zoom, height * zoom), Image.NEAREST)
        frames.append(image)
    frames[0].save(out, save_all=True, append_images=frames[1:], duration=int(options.get('ms', '80')), loop=0)
    print(out, len(frames), 'frames')
    return 0


if __name__ == '__main__':
    sys.exit(main())
