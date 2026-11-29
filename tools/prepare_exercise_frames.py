#!/usr/bin/env python3
"""Normalize four whole-character exercise poses with a shared prop baseline."""
from pathlib import Path
from PIL import Image
import argparse,json
from prepare_run_frames import components

def prepare(source, destination, metadata):
    image=Image.open(source).convert('RGBA')
    width,height=image.size
    labels,found=components(image.getchannel('A').tobytes(),width,height,8)
    groups=[[] for _ in range(4)]
    for label,box,area in found:
        center=(box[0]+box[2])/2
        groups[min(3,int(center*4/width))].append((label,box,area))
    if any(not group for group in groups): raise ValueError('Four complete exercise cells required')
    boxes=[(min(b[0] for _,b,_ in g),min(b[1] for _,b,_ in g),max(b[2] for _,b,_ in g),max(b[3] for _,b,_ in g)) for g in groups]
    baseline=max(b[3] for b in boxes)
    scale=min(560/max(b[2]-b[0] for b in boxes),560/(baseline-min(b[1] for b in boxes)))
    destination.mkdir(parents=True,exist_ok=True)
    records=[]
    for i,(group,box) in enumerate(zip(groups,boxes),1):
        ids={v[0] for v in group};left,top,right,bottom=box
        crop=image.crop(box);pixels=crop.load()
        for y in range(crop.height):
            for x in range(crop.width):
                if labels[(top+y)*width+left+x] not in ids:pixels[x,y]=(0,0,0,0)
        size=(round(crop.width*scale),round(crop.height*scale))
        offset=(round((640-size[0])/2),616-round((baseline-top)*scale))
        frame=Image.new('RGBA',(640,640));frame.alpha_composite(crop.resize(size,Image.Resampling.LANCZOS),offset)
        frame.save(destination/f'{i:02}.png')
        records.append({'frame':i,'source_bbox':box,'scale':scale,'offset':offset,'baseline':616,'canvas':[640,640]})
    metadata.parent.mkdir(parents=True,exist_ok=True);metadata.write_text(json.dumps(records,indent=2)+'\n')
    print('Prepared',destination, 'scale',round(scale,4))

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--input',type=Path,required=True);p.add_argument('--out-dir',type=Path,required=True);p.add_argument('--metadata',type=Path,required=True);a=p.parse_args();prepare(a.input,a.out_dir,a.metadata)
