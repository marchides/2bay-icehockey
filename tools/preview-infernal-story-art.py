#!/usr/bin/env python3
"""Review contact sheets made directly from the authored story asset PNGs."""
from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
import json,sys
root=Path(__file__).resolve().parent.parent
story=json.loads((root/'data/infernal_story.json').read_text())
out=Path(sys.argv[1] if len(sys.argv)>1 else root/'infernal-story-preview')
out.mkdir(parents=True,exist_ok=True)
font=ImageFont.truetype('DejaVuSans.ttf', 12)
title=ImageFont.truetype('DejaVuSans-Bold.ttf',20)
keys=list(story['scenes'])
for batch in range(2):
  part=keys[batch*21:(batch+1)*21]
  im=Image.new('RGB',(782,1177),'#0a1424')
  d=ImageDraw.Draw(im)
  d.text((12,12),f'THE INFERNAL CUP — STORY ART {batch+1}/2',font=title,fill='#eaf4f8')
  for i,key in enumerate(part):
    s=story['scenes'][key]
    x=12+(i%3)*256;y=46+(i//3)*160
    p=Image.open(root/s['art'].replace('res://','')).convert('RGB')
    im.paste(p.resize((240,135),Image.Resampling.NEAREST),(x,y+19))
    label=f'{key}. {s["title"]}'
    f=font
    for size in range(12,7,-1):
      f=ImageFont.truetype('DejaVuSans.ttf',size)
      if d.textlength(label,font=f)<=240: break
    d.text((x,y),label,font=f,fill='#cbd9e6')
  im.save(out/f'infernal-story-{batch+1}.png')
