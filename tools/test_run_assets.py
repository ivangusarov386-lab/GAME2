#!/usr/bin/env python3
"""Check shipped animation assets for clipping, fragments and scale drift."""
import hashlib
import json
from pathlib import Path
from PIL import Image
from prepare_run_frames import components

ROOT = Path(__file__).resolve().parents[1]
frames = sorted((ROOT / 'game-source/assets/game/characters/run').glob('*.png'))
assert [p.name for p in frames] == [f'{i:02}.png' for i in range(1, 9)]
records = json.loads((ROOT / 'art-source/run/normalization.json').read_text())
assert len({row['scale'] for row in records}) == 1
assert len({hashlib.sha256(p.read_bytes()).hexdigest() for p in frames}) == 8
bottoms = []
for path, record in zip(frames, records):
    image = Image.open(path)
    assert image.mode == 'RGBA' and image.size == (512, 512), path
    alpha = image.getchannel('A')
    bounds = alpha.point(lambda value: 255 if value > 8 else 0).getbbox()
    assert bounds and bounds[0] > 0 and bounds[1] > 0 and bounds[2] < 512 and bounds[3] <= 496, (path, bounds)
    _, figures = components(alpha.tobytes(), 512, 512, 8)
    assert len(figures) == 1, (path, len(figures))
    assert abs(record['offset'][0] + record['waist_x'] * record['scale'] - 256) <= 0.5
    bottoms.append(bounds[3])
assert max(bottoms) == 496
assert min(bottoms) < 480  # Preserve the airborne poses instead of dragging them down.
print('PASS: 8 complete, distinct transparent frames; no clipping or extra body fragments; shared scale, waist anchor and source ground plane')
