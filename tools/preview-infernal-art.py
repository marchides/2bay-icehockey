#!/usr/bin/env python3
"""Build reproducible contact sheets from actual game-coordinate sprite and rink art."""
import json, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
DATA = json.loads((ROOT / 'data/infernal_campaign_art.json').read_text())
ART = ROOT / 'art/infernal'
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / 'infernal-previews'
OUT.mkdir(parents=True, exist_ok=True)
NEAREST = Image.Resampling.NEAREST
kits = Image.open(ART / 'kits.png').convert('RGBA')
crests = Image.open(ART / 'crests.png').convert('RGBA')
fans = Image.open(ART / 'fans.png').convert('RGBA')
strips = Image.open(ART / 'strips.png').convert('RGBA')
regular = Image.open(ROOT / 'art/kits.png').convert('RGBA')
def font(size, bold=False):
    return ImageFont.truetype('DejaVuSans-Bold.ttf' if bold else 'DejaVuSans.ttf', size)
def clip(atlas, col, row, size=32):
    return atlas.crop((col*size,row*size,col*size+size,row*size+size))
def sprite(image, atlas, col, row, xy, scale=1):
    im=clip(atlas,col,row)
    im=im.resize((32*scale,32*scale),NEAREST)
    image.alpha_composite(im,xy)
    return im
def team_card(image,t,xy):
    x,y=xy
    dr=ImageDraw.Draw(image)
    base,trim,acc=t['colors']
    dr.rectangle((x,y,x+318,y+157),fill='#19273a',outline='#647892')
    dr.rectangle((x,y,x+318,y+3),fill=trim)
    dr.text((x+10,y+9),t['full_name'],font=font(15,True),fill='#f4faff')
    dr.text((x+10,y+30),('SECRET' if t.get('secret') else f"{t['order']:02d}")+' · '+t['faction'],font=font(12),fill=trim)
    sprite(image,crests,t['id']%8,t['id']//8,(x+2,y+49),3)
    sprite(image,kits,1,t['id']*2,(x+80,y+49),3)
    sprite(image,kits,10,t['id']*2+1,(x+158,y+49),3)
    sprite(image,kits,7,t['id']*2,(x+246,y+47),2)
    for i,c in enumerate((base,trim,acc)):dr.rectangle((x+241+i*19,y+123,x+257+i*19,y+137),fill=c)
    dr.text((x+13,y+143),'CREST',font=font(10),fill='#adbed3')
    dr.text((x+100,y+143),'HOME',font=font(10),fill='#adbed3')
    dr.text((x+188,y+143),'AWAY',font=font(10),fill='#adbed3')
    dr.text((x+265,y+113),'GK',font=font(10),fill='#adbed3')

board=Image.new('RGBA',(1350,1050),'#0a1527'); dr=ImageDraw.Draw(board)
dr.text((22,12),'THE INFERNAL CUP  /  16 CHALLENGERS + SECRET TEAM',font=font(24,True),fill='#f4faff')
dr.text((22,47),'Pixel art from game atlas: 32px crests and skaters, shown nearest-neighbour enlarged.',font=font(14),fill='#a3b6cc')
for i,arena in enumerate(DATA['arenas']):
    yy=78+190*i
    dr.text((22,yy),arena['name'].upper(),font=font(17,True),fill=arena['palette'][1])
    for j,t in enumerate(a for a in DATA['teams'] if a['arena']==arena['id']):team_card(board,t,(22+j*329,yy+24))
board.convert('RGB').save(OUT/'infernal-team-designs.png')
# Render at the normal rink coordinates to review marker visibility and scale.
# This is a deterministic art-only fixture, not an actual simulation/session.
def arena_fixture(a):
    i=a['index']; im=Image.open(ROOT/a['asset']).convert('RGBA')
    im.alpha_composite(fans.crop((0,i*96,672,i*96+24)),(0,19))
    im.alpha_composite(fans.crop((0,i*96+13,672,i*96+17)),(0,250))
    im.alpha_composite(strips.crop((0,i*22,592,i*22+11)),(40,43))
    im.alpha_composite(strips.crop((0,i*22+11,592,i*22+22)),(40,238))
    t=[q for q in DATA['teams'] if q['arena']==a['id']][0]
    d=ImageDraw.Draw(im)
    for team,xs,ys,atlas,row in [
      ('local',[55,144,242,294,194,228],[146,93,145,179,201,108],regular,0),
      ('rival',[617,527,428,379,478,461],[146,93,145,179,201,108],kits,t['id']*2)]:
        for j,(x,y) in enumerate(zip(xs,ys)):
            c=clip(atlas,7 if j==0 else [0,1,2,5][j%4],row)
            if team=='rival':c=c.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            d.ellipse((x-9,y-2,x+9,y+2),fill='#91b9ce')
            im.alpha_composite(c,(x-16,y-27))
    d.ellipse((331,142,338,146),fill='#10192d',outline='#385274')
    d.point((333,143),fill='#b0cbd6')
    return im
arenas=Image.new('RGBA',(1408,965),'#0a1527'); dr=ImageDraw.Draw(arenas)
dr.text((20,10),'INFERNAL CUP  /  FIVE RINK DESIGNS',font=font(23,True),fill='#f4faff')
dr.text((20,44),'Art fixture at game scale. Real match integration is not included.',font=font(14),fill='#a3b6cc')
for a in DATA['arenas']:
    i=a['index'];x=20+(i%2)*692;y=74+(i//2)*292
    dr.text((x,y),a['name'],font=font(17,True),fill=a['palette'][1])
    im=arena_fixture(a)
    arenas.alpha_composite(im,(x,y+23))
    im.crop((96,0,576,270)).resize((960,540),NEAREST).convert('RGB').save(OUT/f"rink-{a['id']}.png")
arenas.convert('RGB').save(OUT/'infernal-arena-designs.png')
