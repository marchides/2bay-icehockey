#!/usr/bin/env python3
"""Verify the exact approved production story, corrections and pixel-art coverage."""
import json,re,hashlib,subprocess
from pathlib import Path
from PIL import Image
root=Path(__file__).resolve().parent.parent
data=json.loads((root/'data/infernal_story.json').read_text())
scenes=data['scenes']
keys=[str(i) for i in range(1,40)]+['A1','A2','A3']
counts=0
def check(test,label):
    global counts
    if not test:raise AssertionError(label)
    counts+=1
check(list(scenes)==keys,'39 numbered scenes and 3 secret scenes')
check(data['local_clubs']==55,'55 clubs')
check(data['alien_unlock']=={'state':'locked','automatic':False},'indefinite secret hold')
# Canonical JSON hash of the user's second approved script after the requested
# rink-attendant, ice resurfacer, goalkeeper and indefinite secret corrections.
check(scenes['1']['lines'][0]['text']=='Your scoreboard’s having a moment.','natural scene-one speech correction')
approved=json.loads(json.dumps(data,ensure_ascii=False))
approved['scenes']['1']['lines'][0]['text']='Rink attendant, your scoreboard’s having a moment.'
canonical=json.dumps(approved,ensure_ascii=False,sort_keys=True,separators=(',',':')).encode()
check(hashlib.sha256(canonical).hexdigest()=='08e6e494c79b14647d36efd9f4d99c065ea89c8ee8c286bbe2b31ab9fdda00a7','exact prior approved script except final authorised scene-one correction')
serialized=json.dumps(data,ensure_ascii=False)
check(not re.search(r'\b(?:wozza|zamboni)\b',serialized,re.I),'removed prohibited names and vehicle trademark')
check(set(re.findall(r'\{[A-Z_]+\}',serialized))=={'{CLUB_NAME}','{CLUB_NICKNAME}'},'approved substitution placeholders')
check(sum(len(v['lines']) for v in scenes.values())==104,'104 primary dialogue lines')
check(len(scenes['3']['optional'])==1 and scenes['3']['optional'][0]['club']=='The Pines Punishers','Pines only optional line')
check(len(scenes['3']['optional'][0]['lines'])==2,'Pines pair preserved')
check(len(data['retry'])==5 and [v['realm'] for v in data['retry']]==[0,1,2,3,'any'],'five retry options')
check(sum(len(v['lines']) for v in data['retry'])==9,'retry lines preserved')
check(len(scenes['39']['beats'])==5 and scenes['39']['beats'][3]['visual'].startswith('RINK ATTENDANT'),'scene 39 visual break preserved')
known={'PLAYER','CAPTAIN','GOALKEEPER','RINK ATTENDANT','MALPHAR','GOBLIN','ORC CAPTAIN','OGRE','WEREWOLF CAPTAIN','REVENANT','SERGEANT','SKELETON','DEMON CAPTAIN','COMMANDER','IMP','HELL KNIGHT','WRAITH','STONE DEMON','BERSERKER','ASSAULT CAPTAIN','ELDER GUARD','ALIEN'}
hashes=set()
for k,v in scenes.items():
    check(v['title'] and v['visual'] and v['next'],k+' title visual and next')
    check(v['art']==f'res://art/infernal/story/{k}.png',k+' art asset path')
    for line in v['lines']:
        check(line['speaker'] in known and line['text'].strip(),k+' speaker and dialogue')
    for beat in v['beats']:
        check('visual' in beat or 0<=beat['line']<len(v['lines']),k+' beat sequence')
    path=root/v['art'].replace('res://','')
    with Image.open(path) as im:
        im.verify()
    im=Image.open(path).convert('RGB')
    check(im.size==(480,270),k+' exact viewport')
    h=hashlib.sha256(im.tobytes()).hexdigest()
    check(h not in hashes,k+' unique visual');hashes.add(h)
    check(len(im.getcolors(999999))>25,k+' meaningful textured artwork')
    check(im.resize((240,135),Image.Resampling.NEAREST).resize((480,270),Image.Resampling.NEAREST).tobytes()==im.tobytes(),k+' integer authored pixels')
# Integrated story retains all previous fantasy art and local catalogues; game routing is covered by the runtime regressions.
base='de397813bab32daeb26418f20c14ae68df4cc0e3'
for p in ['data/teams.json','data/players.json','data/league.json','data/infernal_campaign_art.json','src/autoload/season_manager.gd','art/infernal/kits.png','art/infernal/crests.png']:
    check((root/p).read_bytes()==subprocess.check_output(['git','show',f'{base}:{p}'],cwd=root),'previous asset unchanged '+p)
print(f'{counts} story/art checks passed — {len(hashes)} unique scenes, 104 main lines, 2 optional, 9 retry.')
