#!/usr/bin/env python3
"""Check all three exercise strips for shared scale, intact margins and usable alpha."""
from pathlib import Path
import json
from PIL import Image
ROOT=Path(__file__).resolve().parents[1]
for exercise in ['press','pushup','flex']:
    paths=sorted((ROOT/'game-source/assets/game/characters'/exercise).glob('*.png'))
    assert [p.name for p in paths]==['01.png','02.png','03.png','04.png']
    records=json.loads((ROOT/'art-source/exercises'/f'{exercise}.json').read_text())
    assert len({r['scale'] for r in records})==1
    for path in paths:
        image=Image.open(path)
        assert image.size==(640,640) and image.mode=='RGBA'
        alpha=image.getchannel('A')
        bounds=alpha.point(lambda a:255 if a>8 else 0).getbbox()
        assert bounds and 0<bounds[0]<bounds[2]<640 and 0<bounds[1]<bounds[3]<=617,(path,bounds)
        assert alpha.getextrema()==(0,255) or alpha.getextrema()[0]==0
print('PASS: 12 transparent exercise frames; complete margins and one scale per exercise')
