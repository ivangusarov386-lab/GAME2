#!/usr/bin/env python3
"""Normalize one generated run strip using shared scale, waist anchor and baseline.

Components are isolated before resizing so a foot crossing a nominal strip slot
never becomes an extra foot in the neighboring frame. Only placement, masking
of transparent background noise and uniform scaling are applied to the artwork.
Requires Pillow; no image-generation or network calls are made here.
"""
from array import array
from collections import deque
from pathlib import Path
from statistics import median
import argparse
import json
from PIL import Image

FRAME_SIZE = 512
BODY_HEIGHT = 480
ANCHOR_X = 256
BASELINE = 496

def components(alpha, width, height, threshold):
    labels = array('I', [0]) * len(alpha)
    found = []
    label = 0
    for start, value in enumerate(alpha):
        if value <= threshold or labels[start]:
            continue
        label += 1
        labels[start] = label
        queue = deque([start])
        count = 0
        left, top, right, bottom = width, height, 0, 0
        while queue:
            position = queue.popleft()
            y, x = divmod(position, width)
            count += 1
            left, top = min(left, x), min(top, y)
            right, bottom = max(right, x + 1), max(bottom, y + 1)
            neighbors = []
            if x: neighbors.append(position - 1)
            if x + 1 < width: neighbors.append(position + 1)
            if y: neighbors.append(position - width)
            if y + 1 < height: neighbors.append(position + width)
            for neighbor in neighbors:
                if alpha[neighbor] > threshold and not labels[neighbor]:
                    labels[neighbor] = label
                    queue.append(neighbor)
        if count >= 1000:
            found.append((label, (left, top, right, bottom), count))
    return labels, sorted(found, key=lambda item: item[1][0])

def prepare(source, output, metadata_path, threshold=8):
    raw = Image.open(source).convert('RGBA')
    width, height = raw.size
    labels, figures = components(raw.getchannel('A').tobytes(), width, height, threshold)
    if len(figures) != 8:
        raise ValueError(f'Expected 8 separate whole characters, found {len(figures)}')
    scale = BODY_HEIGHT / max(box[3] - box[1] for _, box, _ in figures)
    source_baseline = max(box[3] for _, box, _ in figures)
    output.mkdir(parents=True, exist_ok=True)
    metadata = []
    for index, (label, box, area) in enumerate(figures, 1):
        left, top, right, bottom = box
        crop = raw.crop(box)
        pixels = crop.load()
        blue_points = []
        blue_rows = {}
        for y in range(crop.height):
            for x in range(crop.width):
                if labels[(top + y) * width + left + x] != label:
                    pixels[x, y] = (0, 0, 0, 0)
                    continue
                r, g, b, _ = pixels[x, y]
                if b > 90 and b > r * 1.6 and b > g * 1.25:
                    blue_points.append((x, y))
                    blue_rows[y] = blue_rows.get(y, 0) + 1
        rows = [y for y, count in blue_rows.items() if count >= 6]
        if not rows:
            raise ValueError(f'Blue jersey waist not detected in frame {index}')
        waist_y = max(rows)
        waist_x = float(median(x for x, y in blue_points if y >= waist_y - 10))
        size = round(crop.width * scale), round(crop.height * scale)
        # Preserve the shared source ground plane, including airborne poses.
        # Bottom-aligning every cropped pose would pull the flight frames down.
        offset = (round(ANCHOR_X - waist_x * scale),
                  BASELINE - round((source_baseline - top) * scale))
        if offset[0] < 0 or offset[0] + size[0] > FRAME_SIZE:
            raise ValueError(f'Frame {index} would clip; review the generated artwork')
        crop = crop.resize(size, Image.Resampling.LANCZOS)
        frame = Image.new('RGBA', (FRAME_SIZE, FRAME_SIZE))
        frame.alpha_composite(crop, offset)
        frame.save(output / f'{index:02}.png')
        metadata.append({'frame': index, 'raw_bbox': box, 'waist_x': waist_x,
                         'waist_y': waist_y, 'offset': offset, 'scale': scale, 'size': size})
    metadata_path.parent.mkdir(parents=True, exist_ok=True)
    metadata_path.write_text(json.dumps(metadata, indent=2) + '\n')
    return metadata

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--input', type=Path, required=True)
    parser.add_argument('--out-dir', type=Path, required=True)
    parser.add_argument('--metadata', type=Path, required=True)
    args = parser.parse_args()
    records = prepare(args.input, args.out_dir, args.metadata)
    print(f'Prepared {len(records)} frames at one scale; fixed waist and ground anchors')

if __name__ == '__main__':
    main()
