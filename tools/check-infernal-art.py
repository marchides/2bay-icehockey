#!/usr/bin/env python3
"""Deterministic art/package regression checks (no campaign simulation)."""
from pathlib import Path
from PIL import Image
import hashlib, json, re, subprocess
root=Path(__file__).resolve().parent.parent
data=json.loads((root/'data/infernal_campaign_art.json').read_text())
teams=data['teams']; arenas=data['arenas']; geometry=data['geometry']
counts=0
def check(test,label):
    global counts
    if not test: raise AssertionError(label)
    counts+=1
def load(rel):
    return Image.open(root/rel).convert('RGBA')
def bytes_hash(im):
    return hashlib.sha256(im.tobytes()).hexdigest()
names=['Goblin Geargrinders','Orc Iron Outlaws','Ogre Overkill','Feral Fangpack','Revenant Reckoning','Bonebreak Battalion','Ice Demon Impalers','Death Knight Doombringers','Imp Inferno','Hell Knight Hellfire','Void Wraiths','Stone Demon Smashers','Bloodwing Berserkers','Abyssal Assault','The Eternal Guard','The Infernal Kings','Alien Abductors']
check([t['full_name'] for t in teams]==names,'all 17 names/order')
check([t['order'] for t in teams]==list(range(1,17))+[None],'fixed ladder and secret separate')
check([t['id'] for t in teams]==list(range(17)),'contiguous art slots')
check(sum(bool(t.get('secret')) for t in teams)==1 and teams[-1]['secret'],'secret Alien Abductors only')
check(len(set(t['key'] for t in teams))==17,'stable keys unique')
check(len(set(t['monogram'] for t in teams))==17,'monograms unique')
check(len(set(tuple(t['colors']) for t in teams))==17,'team palettes unique')
check(len(arenas)==5 and [a['index'] for a in arenas]==list(range(5)),'five arenas')
for a,n in zip(arenas,[4,4,4,4,1]):
    check(sum(t['arena']==a['id'] for t in teams)==n,'arena team count '+a['id'])
    check(a['palette'] and a['ice'] and a['asset'],'arena metadata '+a['id'])
for t in teams:
    for color in t['colors']+t['skin']+[t['eye']]:
        check(re.fullmatch(r'#[a-fA-F0-9]{6}',color),'valid colour '+t['key'])
kits=load(data['assets']['kits']); crests=load(data['assets']['crests'])
fans=load(data['assets']['fans']); strips=load(data['assets']['strips'])
check(kits.size==(640,1088),'all 680 frame atlas dimensions')
check(crests.size==(256,96),'17 crest atlas dimensions')
check(fans.size==(672,480),'5x4 fan frames')
check(strips.size==(700,110),'5x2 boards')
frame_hashes=set(); crest_hashes=set()
for t in teams:
    idx=t['id']
    crest=crests.crop(((idx%8)*32,(idx//8)*32,(idx%8+1)*32,(idx//8+1)*32))
    check(crest.getchannel('A').getbbox() is not None,'nonempty crest')
    check(crest.getpixel((0,0))[3]==0 and crest.getpixel((31,31))[3]==0,'transparent crest margin')
    ch=bytes_hash(crest)
    check(ch not in crest_hashes,'distinct crest'); crest_hashes.add(ch)
    for variant in range(2):
        row=idx*2+variant
        row_hashes=set()
        for f in range(20):
            cell=kits.crop((f*32,row*32,(f+1)*32,(row+1)*32))
            alpha=cell.getchannel('A')
            pixels=alpha.histogram()[255]
            check(80<pixels<900,'readable sprite footprint '+str((idx,variant,f)))
            check(alpha.histogram()[0]>60,'transparent background '+str((idx,variant,f)))
            h=bytes_hash(cell)
            check(h not in row_hashes,'distinct pose '+str((idx,variant,f)))
            check(h not in frame_hashes,'globally distinct pose '+str((idx,variant,f)))
            row_hashes.add(h);frame_hashes.add(h)
# Geometry/legibility matches real rink coordinates; don't change collision boundaries.
width=int(re.search(r'const WIDTH = (\d+)',(root/'src/scenes/ice.gd').read_text())[1])
check(width==geometry['rink_width']==672,'actual Ice.WIDTH')
arena_hashes=set()
for a in arenas:
    im=load(a['asset'])
    check(im.size==(width,270),'rink dimensions')
    h=bytes_hash(im);check(h not in arena_hashes,'distinct arena');arena_hashes.add(h)
    for x,y in [(42,65),(630,65),(134,103),(538,189),(42,146),(630,146)]:
        r,g,b,alpha=im.getpixel((x,y));check(r>g+30 and r>b+25 and alpha==255,'red goal/faceoff '+a['id'])
    for x,y in [(235,80),(437,80),(235,150),(437,150)]:
        r,g,b,alpha=im.getpixel((x,y));check(b>r+20 and b>g+8 and alpha==255,'blue line '+a['id'])
    for x,y in [(300,120),(400,170),(205,146)]:
        r,g,b,alpha=im.getpixel((x,y));check(.2126*r+.7152*g+.0722*b>180 and alpha==255,'bright ice '+a['id'])
    frame_hashes_local=set()
    for f in range(4):
        i=a['index']*96+f*24
        img=fans.crop((0,i,width,i+24))
        hh=bytes_hash(img);check(hh not in frame_hashes_local,'animated fans '+a['id']);frame_hashes_local.add(hh)
    for r in range(2):
        i=a['index']*22+r*11
        strip=strips.crop((0,i,700,i+11))
        check(strip.crop((0,0,100,11)).tobytes()==strip.crop((600,0,700,11)).tobytes(),'seamless board period '+a['id'])
# Integrated campaign: preserve the original local data/physics and the separately
# verified visual-polish assets. Routing changes are covered by test_runner.gd.
original='b58ffeb3c6a9257fe8a194e0d75f254781c0eda4'
for path in ['data/teams.json','data/players.json','data/league.json','data/music.json','src/autoload/season_manager.gd','src/scenes/player.gd','src/scenes/puck.gd','src/scenes/ice.gd']:
    b=subprocess.check_output(['git','show',f'{original}:{path}'],cwd=root)
    check((root/path).read_bytes()==b,'regular asset/data unchanged '+path)
# All existing match data parsing/persistence and lineup methods are preserved byte-for-byte.
baseline_game_data=subprocess.check_output(['git','show',f'{original}:src/autoload/game_data.gd'],cwd=root)
check((root/'src/autoload/game_data.gd').read_bytes().startswith(baseline_game_data),'local catalogue and save implementation unchanged; campaign helpers appended')
visual='210c93dbcd3590a544a3caf65e3e72bf4b588f14'
for path in ['art/arena0.png','art/arena1.png','art/arena2.png','art/kits.png','art/crests.png','art/fans.png','art/strips.png','art/cover.png','art/fx.png','art/badge.png','art/type.png']:
    check((root/path).read_bytes()==subprocess.check_output(['git','show',f'{visual}:{path}'],cwd=root),'regular visual-polish asset unchanged '+path)
check(len(json.loads((root/'data/teams.json').read_text()))==55,'regular local catalogue 55')
print(f'{counts} art/package checks passed — {len(frame_hashes)} distinct poses, {len(crest_hashes)} crests, {len(arena_hashes)} arenas.')
