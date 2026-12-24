#!/usr/bin/env python3
"""Original procedural 16-bit-style illustrations for the approved Infernal Cup scenes.

These are authored pixel-art tableaux, not extra playable maps. A 240 x 135 composition
is rendered nearest-neighbour to the game's 480 x 270 canvas. Keep the lower quarter
available for the story renderer's dialogue panel. Existing team and rink art is
not modified. No soundtrack or audio is generated.
"""
from pathlib import Path
import json, math, random
from PIL import Image, ImageDraw

ROOT=Path(__file__).resolve().parent.parent
OUT=ROOT/'art/infernal/story'; OUT.mkdir(parents=True,exist_ok=True)
DATA=json.loads((ROOT/'data/infernal_campaign_art.json').read_text())
STORY=json.loads((ROOT/'data/infernal_story.json').read_text())
KIT=Image.open(ROOT/'art/infernal/kits.png').convert('RGBA')
W,H=240,135
INK='#091324'; NIGHT='#111c30'; PALE='#e4eff2'; STEEL='#8195aa'
ICE='#cfe8ee'; GOLD='#e7b65b'
THEMES={
 'local':('#16263b','#29475d','#839ba9','#e6e7d5'),
 'wild':('#101f2b','#2a4036','#799073','#e0b26b'),
 'frozen':('#14253f','#2a496e','#7db1d0','#e0f3f9'),
 'abyss':('#2c172c','#69343d','#b56e53','#ffd197'),
 'void':('#0f142d','#27274d','#7778a6','#a8c5ee'),
 'throne':('#291b32','#623c59','#b09469','#f8e1b0'),
 'space':('#11192c','#334669','#6ca0bb','#a6edd9')
}

def rgb(c): return tuple(int(c.lstrip('#')[i:i+2],16) for i in (0,2,4)) if isinstance(c,str) else c
def mix(a,b,k):
    return tuple(round(x+(y-x)*k) for x,y in zip(rgb(a)[:3],rgb(b)[:3]))
def scale_art(im,w,h): return im.resize((round(w),round(h)),Image.Resampling.NEAREST)

class Art:
    def __init__(self,key,theme):
        self.key=key; self.r=random.Random('infernal-story-'+key); self.theme=theme
        self.dark,self.mid,self.accent,self.light=THEMES[theme]
        self.im=Image.new('RGB',(W,H),self.dark); self.d=ImageDraw.Draw(self.im)
    def rect(self,x,y,w,h,c):
        if w>0 and h>0:self.d.rectangle((int(x),int(y),int(x+w-1),int(y+h-1)),fill=c)
    def line(self,pts,c,w=1): self.d.line([(int(x),int(y)) for x,y in pts],fill=c,width=w)
    def poly(self,pts,c): self.d.polygon([(int(x),int(y)) for x,y in pts],fill=c)
    def ellipse(self,x,y,rx,ry,c):
        self.d.ellipse((int(x-rx),int(y-ry),int(x+rx),int(y+ry)),fill=c)
    def arc(self,x,y,rx,ry,start,end,c,w=1):
        self.d.arc((int(x-rx),int(y-ry),int(x+rx),int(y+ry)),start,end,fill=c,width=w)
    def pixel(self,x,y,c): self.d.point((int(x),int(y)),fill=c)
    def paste(self,sprite,x,y):
        self.im.paste(sprite,(round(x),round(y)),sprite if sprite.mode=='RGBA' else None)
    def gradient(self,top,bottom,y0=0,y1=H):
        for y in range(y0,y1):
            k=math.floor((y-y0)*18/max(1,y1-y0))/18
            self.rect(0,y,W,1,mix(top,bottom,k))
    def grit(self,n,area,c1,c2):
        x,y,w,h=area
        for i in range(n):
            u=x+self.r.randrange(w);v=y+self.r.randrange(h)
            self.pixel(u,v,c1 if i%3 else c2)
    def glow(self,x,y,r,c):
        for rr in range(r,2,-3):
            k=(r-rr)/max(1,r)
            self.ellipse(x,y,rr,max(1,rr//2),mix(self.dark,c,k*.6+.08))
    def stars(self,n=95,ymax=60):
        for i in range(n):
            x=self.r.randrange(W);y=self.r.randrange(ymax)
            self.pixel(x,y,self.r.choice([self.accent,self.mid,STEEL,'#e0d4dc']))
            if i%17==0:self.pixel(x+1,y,self.light)
    def pine(self,x,y,h,c,highlight=None):
        self.rect(x-1,y-h+6,3,h-4,mix(c,INK,.48))
        for i in range(5):
            z=y-h+i*h*.15;ww=h*(.12+i*.04)
            self.poly([(x,z),(x-ww,z+h*.32),(x+ww,z+h*.32)],c)
            if highlight:self.line([(x,z),(x+ww,z+h*.32)],highlight)
    def mountain(self,x,y,w,h,c):
        self.poly([(x-w,y),(x-w*.43,y-h*.68),(x-w*.20,y-h*.53),(x+w*.05,y-h),
                   (x+w*.31,y-h*.57),(x+w*.44,y-h*.63),(x+w,y)],c)
        self.poly([(x+w*.05,y-h),(x+w*.31,y-h*.57),(x+w*.44,y-h*.63),(x+w*.66,y-h*.23),
                   (x+w*.15,y-h*.43)],mix(c,self.accent,.45))
    def forest(self,moon=False,rock=False):
        self.gradient(self.dark,mix(self.mid,self.light,.12),0,104)
        self.stars(35,43)
        if moon:
            self.ellipse(164,30,25,25,'#6a7892');self.ellipse(161,28,23,23,'#dae2d2')
            for x,y,r in [(148,18,4),(171,35,5),(153,39,3),(173,14,3)]:
                self.ellipse(x,y,r,r,mix('#dae2d2','#829095',.22))
        self.mountain(48,75,75,47,mix(self.mid,INK,.12));self.mountain(190,75,69,51,self.mid)
        for i in range(22):
            x=i*12-4;h=self.r.randrange(21,46)
            self.pine(x,84,h,mix(self.mid,INK,.2))
        for i in range(11):
            x=i*25+5;h=self.r.randrange(30,59)
            self.pine(x,92,h,mix(self.dark,self.mid,.45),mix(self.dark,self.accent,.3))
        self.poly([(0,92),(80,79),(157,83),(239,95),(239,134),(0,134)],mix(self.dark,self.accent,.20))
        self.grit(180,(0,93,240,42),self.mid,self.accent)
        if rock:
            for x,h in [(9,32),(31,19),(198,25),(229,38)]: self.boulder(x,104,h,self.mid)
    def boulder(self,x,y,h,c):
        self.poly([(x-h*.53,y),(x-h*.55,y-h*.35),(x-h*.20,y-h*.91),(x+h*.20,y-h),
                   (x+h*.53,y-h*.48),(x+h*.64,y)],INK)
        self.poly([(x-h*.47,y-2),(x-h*.47,y-h*.35),(x-h*.18,y-h*.86),(x+h*.20,y-h*.92),
                   (x+h*.47,y-h*.48),(x+h*.56,y-2)],c)
        self.poly([(x-h*.16,y-h*.84),(x+h*.20,y-h*.92),(x+h*.47,y-h*.48),(x+h*.09,y-h*.45)],mix(c,self.accent,.7))
        self.line([(x-h*.22,y-1),(x-h*.06,y-h*.4),(x+h*.24,y-h*.49)],INK)
    def ice_surface(self,x0=10,y0=69,x1=230,y1=134,tint=None,boards=True,marks=True):
        tint=tint or mix(self.accent,self.light,.45)
        if boards:
            self.poly([(x0-4,y0-3),(x1+4,y0-3),(239,y1),(0,y1)],INK)
            self.poly([(x0-1,y0-1),(x1+1,y0-1),(239,y1),(0,y1)],self.light)
        self.poly([(x0,y0+1),(x1,y0+1),(239,y1),(0,y1)],tint)
        for y in range(y0+2,y1+1):
            c=mix(tint,self.light,(y-y0)/(y1-y0)*.55)
            l=round(x0*(1-(y-y0)/(y1-y0))); r=W-1-l
            self.line([(l+1,y),(r-1,y)],c)
        for i in range(90):
            y=self.r.randrange(y0+3,y1); x=self.r.randrange(4,230)
            self.line([(x,y),(x+self.r.randrange(2,14),y+self.r.choice([-1,0,1]))],mix(tint,self.light,.56) if i%2 else mix(tint,self.accent,.2))
        if marks:
            red='#bd6879';blue='#6689b1'
            self.line([(W//2,y0+1),(W//2,y1)],red)
            self.line([(x0+55,y0+1),(55,y1)],blue)
            self.line([(x1-55,y0+1),(185,y1)],blue)
            self.arc(120,95,37,12,0,359,red)
            self.ellipse(120,95,1,1,red)
        if boards:
            self.rect(x0-6,y0-4,x1-x0+12,4,INK);self.rect(x0-6,y0-4,x1-x0+12,1,self.light)
    def rink_net(self,x,y,s=1):
        self.ellipse(x,y,19*s,5*s,mix(self.accent,INK,.2))
        self.poly([(x-16*s,y-19*s),(x+16*s,y-19*s),(x+19*s,y),(x-19*s,y)],'#9eb6c4')
        for q in range(-16,18,4):
            self.line([(x+q*s,y-19*s),(x+(q-3)*s,y)],'#536c83')
        for q in range(4,19,4):self.line([(x-17*s,y-q*s),(x+17*s,y-q*s)],'#d1e1e4')
        self.line([(x-19*s,y),(x-16*s,y-19*s),(x+16*s,y-19*s),(x+19*s,y)],'#bd3848',2)
        self.line([(x-16*s,y-18*s),(x+15*s,y-18*s)],'#fa9b96')
    def local_rink(self,lights=True):
        self.gradient('#101b2d','#273b50',0,100)
        self.poly([(0,0),(239,0),(225,13),(15,13)],'#0b1828')
        for x in range(12,239,38):
            self.poly([(x,0),(x+6,0),(x+25,60),(x+22,60)],'#3b5163')
            if lights:
                self.rect(x+7,6,19,3,'#d1e4e6')
                self.poly([(x+7,10),(x+25,10),(x+35,57),(x-2,57)],'#344c61')
        for x in range(0,240,25):
            self.rect(x,30,23,26,'#182b40')
            self.rect(x+1,31,21,1,'#558296')
            self.rect(x+1,51,21,3,'#506b79')
        self.rect(0,56,W,6,'#a6bfc9')
        self.rect(0,60,W,6,'#263955')
        self.ice_surface(8,68,230,134,tint='#abc4ce')
    def ice_hall(self,crowd=False,throne=False,crypt=False):
        self.gradient(self.dark,self.mid,0,92)
        for x in range(-11,250,46):
            # Layered pointed arches, cut stone/crystal and lower buttresses.
            self.poly([(x,78),(x,23),(x+23,2),(x+46,23),(x+46,78)],INK)
            self.poly([(x+5,77),(x+5,25),(x+23,8),(x+41,25),(x+41,77)],self.mid)
            self.poly([(x+10,75),(x+10,26),(x+23,14),(x+36,26),(x+36,75)],mix(self.dark,self.mid,.35))
            self.line([(x+5,77),(x+5,25),(x+23,8),(x+41,25),(x+41,77)],self.accent,2)
            self.line([(x+9,76),(x+9,26),(x+23,13)],mix(self.accent,self.light,.6))
            self.rect(x-1,16,4,64,mix(self.mid,self.accent,.6))
            if throne:
                self.poly([(x+16,28),(x+30,28),(x+30,55),(x+23,64),(x+16,55)],'#6d3049')
                self.line([(x+16,28),(x+30,28),(x+30,55),(x+23,64),(x+16,55),(x+16,28)],GOLD)
            elif crypt:
                self.rect(x+20,32,7,23,'#1d304d')
                self.line([(x+23,33),(x+23,48)],self.accent,2)
                self.line([(x+18,38),(x+28,38)],self.accent,2)
            else:
                self.poly([(x+8,0),(x+13,0),(x+11,18)],self.light)
                self.poly([(x+34,1),(x+39,1),(x+36,22)],self.accent)
        if crowd:self.crowd(0,58,W,17)
        self.ice_surface(10,81,228,134,tint=mix(self.accent,self.light,.55))
    def crowd(self,x,y,w,h):
        for row in range(3):
            for u in range(x-2,w+x,5):
                yy=y+row*(h//3)+self.r.randrange(2)
                color=self.r.choice([self.accent,self.mid,self.light,'#8c6576'])
                self.rect(u,yy+2,5,4,INK)
                self.rect(u+1,yy+2,3,3,color)
                self.rect(u+1,yy,3,2,mix(self.accent,self.light,.22))
                if row==2 and (u+row)%5==1:self.pixel(u+4,yy+1,color)
    def furnace(self,dead=False):
        self.gradient('#1b1628','#7c4038',0,95)
        for x in range(-14,250,46):
            self.poly([(x,78),(x+9,11),(x+19,0),(x+27,7),(x+38,78)],'#291c35')
            self.line([(x+13,75),(x+19,7),(x+24,2)],'#8d5650',2)
            self.rect(x+14,23,11,18,'#19182b');self.rect(x+13,23,13,2,GOLD)
            if not dead:self.flame(x+20,64,13)
        self.crowd(0,58,W,17)
        self.ice_surface(8,80,231,134,tint='#d8b8b4')
    def flame(self,x,y,h=17):
        self.ellipse(x,y,9,3,'#61313a')
        self.poly([(x-6,y),(x-8,y-h*.35),(x-4,y-h*.8),(x,y-h*.52),(x+1,y-h),(x+6,y-h*.45),(x+7,y)],'#9a3f45')
        self.poly([(x-3,y),(x-5,y-h*.4),(x,y-h*.8),(x+4,y-h*.33),(x+3,y)],'#f18e49')
        self.poly([(x-1,y),(x,y-h*.48),(x+2,y)],'#ffe3a0')
        for i in range(3):
            self.pixel(x+self.r.randrange(-5,6),y-h-self.r.randrange(1,7),'#e8a96d')
    def torch(self,x,y,on=True):
        self.rect(x-1,y,3,15,'#51424a');self.rect(x-2,y,5,3,'#b78c58')
        if on:self.flame(x,y,12)
        else:self.rect(x-3,y-1,7,2,'#4c3940')
    def gate(self,x,y,w=48,h=59,opened=False,style='iron'):
        self.poly([(x-w//2,y),(x-w//2,y-h+14),(x,y-h),(x+w//2,y-h+14),(x+w//2,y)],INK)
        self.poly([(x-w//2+3,y),(x-w//2+3,y-h+16),(x,y-h+5),(x+w//2-3,y-h+16),(x+w//2-3,y)],self.accent)
        self.poly([(x-w//2+7,y),(x-w//2+7,y-h+19),(x,y-h+10),(x+w//2-7,y-h+19),(x+w//2-7,y)],'#1b2437')
        if opened:
            self.poly([(x-9,y),(x-9,y-h+21),(x,y-h+13),(x+9,y-h+21),(x+9,y)],self.light)
            for i in range(5):self.line([(x-8-i,y+1),(x+8+i,y+1)],mix(self.light,self.accent,i/6))
        else:
            for dx in range(-w//2+11,w//2-6,6):
                self.line([(x+dx,y-2),(x+dx,y-h+20)],self.mid,3)
                self.line([(x+dx,y-2),(x+dx,y-h+20)],self.accent,1)
            self.rect(x-w//2+6,y-h//2,w-12,3,self.accent)
            self.rect(x-2,y-h//2+3,4,6,GOLD)
        if style=='swords':
            for dx in [-12,12]:
                self.line([(x+dx,y-12),(x+dx,y-h+22)],self.light,2)
                self.line([(x+dx-4,y-h+29),(x+dx+4,y-h+29)],GOLD)
        self.line([(x-w//2,y),(x-w//2,y-h+14),(x,y-h),(x+w//2,y-h+14),(x+w//2,y)],self.accent,2)
    def scoreboard(self,x=120,y=4,count=0,w=94,symbols=False):
        self.rect(x-w//2-3,y,w+6,28,INK);self.rect(x-w//2,y+2,w,25,self.accent)
        self.rect(x-w//2+2,y+4,w-4,21,'#19212d')
        if symbols:
            for i in range(6):
                xx=x-26+i*9
                self.line([(xx,y+8),(xx+4,y+6),(xx+3,y+12),(xx+7,y+15),(xx+2,y+19)],'#b5f3ca')
        else:
            self.rect(x-22,y+6,44,2,mix(self.accent,self.light,.6))
            for i in range(16):
                xx=x-w//2+6+int(i*(w-12)/16)
                cc='#ffe3a2' if i<count else '#4b3a4b'
                self.rect(xx,y+15,4,6,INK)
                self.rect(xx+1,y+16,2,4,cc)
                if i<count:self.pixel(xx+1,y+16,'#fff9d2')
    def trophy(self,x,y,s=1,glow=False):
        if glow:
            self.glow(x,y-13,25,'#e7d1a0')
            for i in range(12):
                angle=i*math.pi/6
                self.line([(x+math.cos(angle)*13,y-12+math.sin(angle)*13),(x+math.cos(angle)*22,y-12+math.sin(angle)*20)],'#edd9a3')
        def Q(v):return int(v*s)
        self.ellipse(x,y+1,Q(10),Q(3),INK)
        self.rect(x-Q(9),y-Q(4),Q(18),Q(5),'#805947')
        self.rect(x-Q(7),y-Q(7),Q(14),Q(3),'#dfad59')
        self.rect(x-Q(3),y-Q(16),Q(6),Q(10),'#c29751')
        self.poly([(x-Q(12),y-Q(32)),(x+Q(12),y-Q(32)),(x+Q(9),y-Q(21)),(x+Q(3),y-Q(15)),(x-Q(3),y-Q(15)),(x-Q(9),y-Q(21))],'#a87340')
        self.poly([(x-Q(10),y-Q(30)),(x+Q(9),y-Q(30)),(x+Q(6),y-Q(22)),(x+Q(1),y-Q(17)),(x-Q(6),y-Q(23))],'#f4cf73')
        self.ellipse(x,y-Q(32),Q(12),Q(3),'#fff2b2');self.ellipse(x,y-Q(32),Q(9),Q(2),'#765748')
        for sign in [-1,1]:
            self.line([(x+sign*Q(10),y-Q(29)),(x+sign*Q(15),y-Q(27)),(x+sign*Q(15),y-Q(20)),(x+sign*Q(8),y-Q(20))],GOLD,max(1,Q(2)))
        self.rect(x-Q(8),y-Q(29),Q(2),Q(8),'#fff5bc')
    def puck(self,x,y,s=1,glow=False):
        if glow:self.ellipse(x,y,9*s,5*s,'#5fbcaa')
        self.ellipse(x,y+2*s,5*s,3*s,INK);self.ellipse(x,y,5*s,2*s,'#384e5b')
        self.line([(x-3*s,y-1*s),(x+3*s,y-1*s)],'#a5d5c7')
    def machine(self,x,y,s=1,alien=False):
        # Neutral ice resurfacer: boxed engine, seat, wheel-rubber and scraper.
        def Q(v):return round(v*s)
        self.ellipse(x,y+2,Q(26),Q(5),mix(self.mid,INK,.55))
        self.rect(x-Q(24),y-Q(11),Q(48),Q(10),'#52677a')
        self.rect(x-Q(20),y-Q(22),Q(30),Q(14),'#4a788c')
        self.rect(x-Q(19),y-Q(22),Q(28),Q(2),'#b7d2d5')
        self.rect(x-Q(18),y-Q(18),Q(15),Q(9),'#36506a')
        for j in range(3):self.rect(x-Q(17)+Q(j*4),y-Q(17),Q(2),Q(7),'#728f9f')
        self.rect(x+Q(10),y-Q(19),Q(8),Q(8),INK)
        self.rect(x+Q(11),y-Q(24),Q(7),Q(6),'#4c6278')
        self.rect(x-Q(28),y-Q(5),Q(12),Q(3),'#91b1bd')
        for q in [-15,16]:
            self.ellipse(x+Q(q),y-Q(2),Q(6),Q(5),INK)
            self.ellipse(x+Q(q),y-Q(2),Q(3),Q(3),STEEL)
        self.rect(x+Q(5),y-Q(16),Q(3),Q(3),'#d4f8ea' if alien else GOLD)
    def chain(self,x,y,n=7):
        for i in range(n):
            xx=x+i*4;yy=y+((i%2)*2)
            self.arc(xx,yy,3,2,0,359,'#6e7b8a');self.pixel(xx-1,yy-1,'#bdc9ca')
    def bench(self,x,y,w=70):
        self.rect(x,y-8,w,6,'#5b4e46');self.rect(x,y-8,w,1,'#b99f79')
        self.rect(x+3,y-2,5,8,INK);self.rect(x+w-8,y-2,5,8,INK)
    def bag(self,x,y,s=1):
        self.rect(x-8*s,y-5*s,16*s,6*s,INK);self.rect(x-7*s,y-5*s,14*s,4*s,'#4d596b')
        self.line([(x-7*s,y-5*s),(x+7*s,y-5*s)],STEEL)
        self.arc(x,y-6*s,4*s,3*s,180,360,'#a9bac4')
    def stick(self,x,y,tx,ty,c='#d0ab79',wide=2):
        self.line([(x+1,y+1),(tx+1,ty+1)],INK,wide+1)
        self.line([(x,y),(tx,ty)],c,wide)
        self.line([(tx,ty),(tx+6,ty-1)],'#bac7cd',wide)
    def banner(self,x,y,w=13,h=28,c='#7d3d50'):
        self.poly([(x,y),(x+w,y),(x+w,y+h-4),(x+w//2,y+h),(x,y+h-4)],c)
        self.line([(x,y),(x+w,y),(x+w,y+h-4),(x+w//2,y+h),(x,y+h-4),(x,y)],GOLD)
        self.line([(x+w//2,y+4),(x+w//2,y+h-8)],mix(c,GOLD,.7))
    def photo(self,x,y,w=34,h=22):
        self.rect(x,y,w,h,GOLD);self.rect(x+1,y+1,w-2,h-2,'#a3bdc4')
        for k in range(5):
            q=x+4+k*6
            self.ellipse(q,y+7,2,3,'#4c6177')
            self.rect(q-2,y+11,5,6,'#718a96')
        self.rect(x+15,y+3,5,9,'#d2dcdb')
    def art_character(self,kind='human',pose='stand',idx=None):
        # 36x50 base, original body shapes overlaid with the exact team crest head art.
        im=Image.new('RGBA',(36,50)); d=ImageDraw.Draw(im)
        def R(box,c):d.rectangle(box,fill=c)
        def P(points,c):d.polygon(points,fill=c)
        def L(points,c,width=1):d.line(points,fill=c,width=width)
        outline=INK
        if idx is not None:
            t=DATA['teams'][idx];body,trim,accent=t['colors']
        elif kind=='malphar':
            body,trim,accent='#1c283e','#edf0df','#bd9f70'
        elif kind=='kings':
            body,trim,accent=DATA['teams'][15]['colors']
        elif kind=='attendant':
            body,trim,accent='#697682','#a8b2b9','#c2a36f'
        else:
            body,trim,accent='#344d64','#a8bbca','#758c9e'
        dark=mix(body,INK,.45);bright=mix(body,trim,.4)
        # Body uses large pads, segmented sleeves, thick skates and profile/forward face.
        # Distinct pose endpoints preserve clear readable silhouettes.
        knee=pose=='kneel'; seated=pose=='sit'
        if knee or seated:
            P([(11,31),(19,31),(23,39),(18,45),(4,45),(4,39),(12,38)],outline)
            P([(12,32),(18,32),(21,39),(17,43),(6,43),(6,40)],dark)
            P([(22,31),(27,33),(28,44),(33,44),(33,48),(21,48),(20,41)],outline)
            R((23,36,26,45),bright)
        else:
            P([(10,29),(18,29),(17,40),(15,45),(19,46),(19,49),(5,49),(5,46),(9,43)],outline)
            P([(11,30),(16,30),(16,39),(12,44),(9,46),(7,46),(10,42)],dark)
            R((10,39,15,42),trim)
            P([(19,29),(26,29),(26,42),(30,46),(30,49),(18,49),(18,46),(20,42)],outline)
            P([(20,30),(24,30),(24,41),(27,45),(21,45),(21,42)],body)
            R((21,39,25,41),trim)
        # Shoulder pad silhouette and folded cloak/wing hints.
        if idx in [8,10,12] or kind=='malphar':
            P([(10,14),(2,8),(0,20),(3,28),(11,24)],outline)
            P([(8,15),(3,12),(2,20),(5,24),(10,21)],dark)
            P([(25,14),(33,8),(35,20),(32,28),(24,24)],outline)
            P([(26,15),(32,12),(33,20),(30,24),(25,21)],dark)
        if pose=='raise':
            arms=[([(9,14),(5,14),(3,5),(0,5),(0,12),(4,23),(10,23)],[(25,14),(29,14),(31,5),(35,5),(35,12),(31,23),(25,23)])]
        elif pose=='point':
            arms=[([(9,13),(4,18),(2,28),(6,31),(11,22)],[(24,13),(33,15),(35,19),(34,23),(23,21)])]
        else:
            arms=[([(9,13),(3,16),(3,24),(7,31),(11,25)],[(25,13),(31,16),(32,24),(29,31),(24,25)])]
        for arm in arms[0]:
            P(arm,outline)
            P([(int(18+(x-18)*.91),int(21+(y-21)*.87)) for x,y in arm],body)
            L([(arm[1][0],arm[1][1]),(arm[2][0],arm[2][1])],trim,2)
        P([(9,13),(14,10),(22,10),(28,13),(26,29),(23,34),(13,34),(9,28)],outline)
        P([(11,14),(15,12),(22,12),(25,14),(24,28),(22,32),(14,32),(11,28)],body)
        P([(11,15),(17,13),(17,28),(13,31),(11,27)],bright)
        R((12,28,24,30),trim);R((12,31,24,32),accent)
        if kind=='malphar':
            for x in (13,18,23):R((x,14,x+1,28),trim)
            L([(12,14),(17,25),(22,14)],accent)
            R((17,24,20,26),STEEL)
        elif kind=='kings':
            R((13,15,22,16),accent);P([(13,19),(17,16),(22,19),(22,23),(17,26),(13,23)],trim)
            R((16,19,19,22),body)
        elif idx is not None:
            P([(14,18),(18,16),(22,18),(22,23),(18,25),(14,23)],trim)
            R((16,19,19,21),accent)
        else:
            R((14,18,22,21),trim);R((14,22,22,23),accent)
        # Head and face: faction emblem provides a recognizable exact silhouette.
        if idx is not None:
            # Crest backgrounds are opaque. Remove the emblem's surrounding pixels
            # via the exact head-mask shapes from original sprite head.
            # A full distinct sprite head silhouette is available from front pose.
            source=KIT.crop((10*32+10,idx*64,10*32+23,idx*64+11))
            source=scale_art(source,22,19)
            im.alpha_composite(source,(7,0))
        elif kind in ('malphar','kings'):
            P([(7,4),(5,0),(10,2),(13,7),(22,7),(26,2),(31,0),(29,6),(27,12),(23,18),(13,18),(9,13)],outline)
            P([(7,2),(11,5),(12,9),(24,9),(28,3),(29,6),(26,11),(24,15),(20,17),(14,16),(11,12)],'#ad6670')
            P([(12,7),(24,7),(26,11),(21,15),(14,15),(10,11)],'#7a465b')
            R((13,10,16,11),'#ffe7a6');R((21,10,24,11),'#ffe7a6')
            R((17,12,19,13),'#d19489');R((15,15,22,15),'#57354d')
            if kind=='kings':P([(10,6),(12,1),(15,4),(18,0),(22,4),(25,1),(27,6)],GOLD)
        else:
            P([(11,2),(15,0),(22,0),(26,3),(28,9),(25,15),(21,18),(14,17),(10,12)],outline)
            P([(12,4),(15,2),(22,2),(25,4),(26,10),(23,12),(13,12)],'#728d9d')
            R((14,4,23,5),'#d7e1e2')
            R((13,9,25,13),'#c19b7c')
            R((14,10,16,11),'#3e4053');R((22,10,24,11),'#3e4053')
            R((15,14,22,15),'#bc8b70')
            if kind=='attendant':R((10,8,26,9),'#647887')
            else:L([(13,8),(25,8)],'#d6e5e7',1)
        # Black skate, bright blade, small shoulder rivets.
        R((8,47,18,48),'#16233a');R((21,47,30,48),'#16233a')
        R((7,49,19,49),'#b5ccd5');R((20,49,31,49),'#b5ccd5')
        return im
    def character(self,x,y,s=1,kind='human',idx=None,pose='stand',flip=False,stick=True):
        self.ellipse(x,y+1,15*s,3*s,mix(self.mid,INK,.4))
        im=self.art_character(kind,pose,idx)
        if flip:im=im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        im=scale_art(im,36*s,50*s)
        self.paste(im,x-im.width//2,y-im.height)
        if stick and pose not in ('sit','raise'):
            self.stick(x+11*s,y-22*s,x+20*s,y-3*s,wide=max(1,int(s)))
    def team(self,positions,idx=None,kind='human',pose='stand'):
        for x,y,s in sorted(positions,key=lambda t:t[1]):self.character(x,y,s,kind=kind,idx=idx,pose=pose)
    def finish(self):
        # Deliberate dark cinematic floor vignette; avoid text so the game owns dialogue.
        self.rect(0,0,W,2,INK);self.rect(0,H-2,W,2,INK)
        self.rect(0,0,2,H,INK);self.rect(W-2,0,2,H,INK)
        for yy in range(119,133):
            k=(yy-118)/15*.6
            for xx in range(2,W-2):
                self.pixel(xx,yy,mix(self.im.getpixel((xx,yy)),INK,k))
        self.im.resize((480,270),Image.Resampling.NEAREST).save(OUT/f'{self.key}.png')

# Realm-specific scene composition. Each illustration depicts a story beat, not
# another playable rink. The lower dialogue-safe area contains no essential detail.

def scene(key):
    n=int(key) if key.isdigit() else 40+int(key[1])
    theme='local' if n in (1,2,39) else 'wild' if n<=11 else 'frozen' if n<=19 else 'abyss' if n<=28 else 'throne' if n<=38 else 'space'
    if n in (25,26):theme='void'
    a=Art(key,theme)
    hero=lambda x,y,s=1,**kw:a.character(x,y,s,**kw)
    foe=lambda idx,x,y,s=1,**kw:a.character(x,y,s,idx=idx,**kw)
    mal=lambda x,y,s=1.15,**kw:a.character(x,y,s,kind='malphar',**kw)
    local=lambda positions:a.team(positions)
    wild=lambda moon=False,rock=False:a.forest(moon,rock)
    if n==1:
        a.local_rink()
        a.scoreboard(120,6,0,76,symbols=True)
        a.machine(52,94,.92);hero(58,74,.65,kind='attendant',pose='sit',stick=False)
        a.bag(176,104);a.bag(206,100);local([(160,102,.82),(195,99,.85),(222,105,.9)])
        a.rect(206,42,23,23,INK);a.rect(209,44,17,20,'#6a8590');a.rect(219,51,2,7,PALE)
    elif n==2:
        a.local_rink(False);a.scoreboard(120,5,0,76,symbols=True)
        a.gate(120,90,70,72,True)
        for x in [90,100,126,136,147]:a.pine(x,85,35,mix('#233d36','#a7bb93',.15))
        for x in (13,30,50,188,213,224):
            a.line([(x,34),(x+7,44),(x-2,52)],'#a9d3df')
        mal(121,106,1.45,stick=False);local([(38,105,.77),(64,110,.82),(186,106,.78),(210,111,.86)])
    elif n==3:
        wild(rock=True);a.ice_surface(14,76,226,133,tint='#b8d5ce')
        # Log walls and gear-studded skate sharpening machine.
        for x in range(6,235,7):
            a.rect(x,59,5,18,'#5b4b3d');a.ellipse(x+2,59,2,2,'#b19d70')
        a.rect(110,69,43,19,'#42575a');a.rect(111,68,41,2,GOLD)
        for x,y,r in [(118,64,8),(132,58,10),(147,68,7)]:
            a.ellipse(x,y,r,r,INK);a.ellipse(x,y,r-2,r-2,'#ac8c59');a.ellipse(x,y,2,2,'#344e50')
            for d in range(8):
                angle=d*math.pi/4;a.rect(x+int(math.cos(angle)*r)-1,y+int(math.sin(angle)*r)-1,3,3,'#ac8c59')
        local([(28,110,.95),(57,105,.8)])
        foe(0,170,107,1.03);foe(0,194,92,.72);foe(0,213,100,.78)
        mal(92,107,1.15,stick=False)
    elif n==4:
        wild(rock=True);a.gate(123,90,57,67,True);a.scoreboard(120,2,1,100)
        a.rect(63,90,35,8,'#625a45');a.ellipse(73,81,7,7,'#a88c59');a.ellipse(88,87,6,6,'#ad8753')
        a.line([(55,95),(80,88),(90,100)],'#728b92',3)
        foe(0,169,103,.96,pose='point');local([(35,103,.87),(208,106,.9)])
    elif n==5:
        wild();a.ice_surface(12,81,228,134,tint='#b2cec2')
        for x in (25,212):
            a.banner(x,24,25,39,'#665446');a.torch(x+12,64)
        for x in (67,172):a.flame(x,75,17)
        foe(1,144,109,1.25);foe(1,185,103,1.1);foe(1,211,101,.8)
        local([(29,109,.82),(55,104,.94)]);a.ellipse(120,91,9,5,'#344953');a.rect(115,85,10,5,'#758777')
    elif n==6:
        wild(rock=True);a.mountain(164,77,79,72,'#334143')
        for x,y in [(165,69),(153,59),(175,43),(166,33)]:
            a.ellipse(x,y,5,3,'#adab8e')
        foe(1,145,110,1.17,pose='point');foe(1,186,108,.85)
        local([(33,111,.86),(63,107,.88)]);a.scoreboard(120,2,2,96)
    elif n==7:
        wild(rock=True);a.ice_surface(7,81,232,134,tint='#d2ded0')
        a.rink_net(157,94,1.25)
        foe(2,158,110,1.67,pose='sit',stick=False);foe(2,208,102,1.08)
        local([(31,112,.87),(62,108,.8)])
    elif n==8:
        wild(rock=True);a.gate(186,90,45,61,True);a.boulder(199,92,38,'#6d7363')
        for x in [119,151]:foe(2,x,109,1.14,pose='sit',stick=False)
        foe(2,216,111,1.23,pose='point');local([(35,107,.84),(66,111,.9)])
        a.scoreboard(120,2,3,96)
    elif n==9:
        wild(True);a.ice_surface(15,81,226,134,tint='#83a0ab',boards=False,marks=False)
        for i in range(8):
            x=8+i*30;y=65+a.r.randrange(9)
            a.pixel(x,y,'#ffe47e');a.pixel(x+3,y,'#fff2ab')
        foe(3,153,107,1.16);foe(3,194,105,1.02);local([(30,109,.8),(61,108,.9)])
    elif n==10:
        wild(True);a.ice_surface(12,76,229,134,tint='#aacbd5',boards=False,marks=False)
        a.poly([(117,76),(125,76),(117,91),(131,103),(119,116),(122,134),(112,134),(110,118),(119,105),(106,92)],'#70e6e7')
        a.line([(120,76),(111,91),(125,104),(115,117),(118,134)],'#e7faff',2)
        foe(3,198,94,.67,pose='kneel',stick=False);foe(3,218,88,.58,pose='kneel',stick=False)
        mal(151,110,1.15,stick=False);local([(34,110,.88),(66,107,.79)])
    elif n==11:
        a.gradient('#0e213b','#355c83',0,H)
        a.poly([(0,0),(63,0),(90,87),(0,134)],'#203d61')
        a.poly([(239,0),(177,0),(151,87),(239,134)],'#254666')
        a.gate(120,85,43,51,True)
        for j in range(9):
            y=61+j*8;w=14+j*14
            a.poly([(120-w,y),(120+w,y),(120+w+4,y+4),(120-w-4,y+4)],mix('#7daed0','#d1edf5',j/10))
            a.rect(120-w-4,y+4,2*w+8,3,'#365b83')
        for x in (22,43,196,217):
            for y in (17,35,55):a.stick(x,y,x+4,y+8,'#9cb2c5',1)
        a.scoreboard(120,1,4,104);local([(92,111,.71),(136,104,.76)]);mal(120,94,.77,stick=False)
    elif n==12:
        a.ice_hall();a.photo(18,22,49,30);a.bench(29,83,63)
        # Frozen old wooden grandstand under translucent ice.
        for y in (41,49,57,65):a.line([(154,y),(234,y)],'#8ca6b1',2)
        for x in (160,184,210,232):a.line([(x,37),(x-3,71)],'#59758c',2)
        foe(4,145,110,1.13);foe(4,195,100,.84);local([(44,109,.88),(72,105,.8)])
    elif n==13:
        a.ice_hall();a.bench(81,98,142)
        a.scoreboard(120,1,5,92)
        for x in (107,145,183):foe(4,x,99,.9,pose='sit',stick=False)
        local([(28,109,.89),(56,107,.84)]);mal(215,111,.96,stick=False)
        for x,y in [(112,101),(155,102),(200,100)]:a.rect(x,y,5,3,'#657da4')
    elif n==14:
        a.ice_hall(crypt=True)
        for j in range(2):
            for x in (93,121,149,177,205):foe(5,x,91+j*14,.62+j*.14,stick=False)
        a.rect(161,104,7,3,'#e4d6b8')
        foe(5,81,111,1.08,pose='point');local([(27,110,.86),(51,107,.82)])
    elif n==15:
        a.ice_hall(crypt=True);a.gate(169,81,48,67,True)
        for j in range(4):
            x=81+j*28;y=98+(j%2)*7
            a.line([(x-6,y),(x+9,y-5)],'#d9cfae',3);a.ellipse(x+3,y-7,5,4,'#eee0c1')
            a.pixel(x+1,y-8,INK);a.pixel(x+5,y-8,INK)
        foe(5,88,112,.8,pose='kneel',stick=False);local([(30,108,.81),(53,105,.86)])
    elif n==16:
        a.gradient('#15283e','#577c9d',0,101)
        for k in range(6):
            pts=[(x,20+k*5+int(7*math.sin(x/30+k*.4))) for x in range(0,240,3)]
            a.line(pts,mix('#365c7d','#a9e6d4',.35+k*.09),3)
        for x in (12,44,194,227):a.poly([(x-10,79),(x,28),(x+8,79)],'#7cafd1')
        a.ice_surface(9,80,231,134,tint='#d0e7f3')
        a.arc(120,95,68,13,0,330,'#f8ffff',2)
        for x,y,s in [(92,84,.75),(146,92,.9),(194,101,1.02)]:foe(6,x,y,s)
        local([(26,109,.88),(52,107,.81)])
    elif n==17:
        a.ice_hall();a.gate(184,84,45,65,True,'swords')
        a.line([(31,84),(88,114),(127,91),(83,92),(168,109)],'#729ebb')
        a.line([(47,110),(108,88),(155,107),(73,97),(188,91)],'#809cbf')
        foe(6,133,108,1.25,pose='point');local([(43,111,.9),(68,107,.82)])
        a.scoreboard(120,2,7,94)
    elif n==18:
        a.ice_hall(throne=True);a.gate(120,73,45,61,False,'swords')
        for x in [157,183,211]:foe(7,x,105,.99)
        mal(125,106,1.1,stick=False);foe(7,93,110,1.27);local([(29,111,.79),(55,109,.81)])
    elif n==19:
        a.ice_hall(throne=True);a.scoreboard(120,2,8,94)
        for x in (153,183,213):foe(7,x,103,.82,pose='kneel',stick=False)
        a.glow(100,54,9,'#e0ffff');foe(7,103,108,1.14,pose='kneel',stick=False)
        a.ellipse(111,97,7,5,'#e1f6f8')
        local([(36,110,.85),(63,107,.89)])
    elif n==20:
        a.gradient('#261b2e','#863e39')
        for x in range(15,238,22):
            a.poly([(x-4,0),(x+9,0),(x+5,118),(x-13,118)],'#3e2634')
            a.line([(x+3,0),(x-5,118)],'#d17957')
        for x in [22,200]:a.flame(x,104,36)
        a.rect(45,26,150,89,'#263446');a.rect(48,28,144,85,'#74565a')
        for x in range(50,191,15):a.rect(x,29,3,83,'#26293c')
        a.rect(45,104,150,13,'#263446');a.rect(45,104,150,2,'#c48f65')
        a.scoreboard(120,1,8,98);mal(141,102,1.17,stick=False);hero(99,104,.99)
        a.chain(148,73,4)
    elif n==21:
        a.furnace();a.bag(163,102,1.7);a.bag(199,109,1.2)
        foe(8,161,93,.85,pose='raise',stick=False);foe(8,200,96,.8,pose='raise',stick=False)
        foe(8,130,106,.92);local([(37,109,.91),(70,107,.86)])
    elif n==22:
        a.furnace();a.gate(189,81,44,57,True)
        for j in range(5):
            x=37+j*43;y=22+(j%2)*17
            for k in range(12):
                z=k*math.pi/6;r=7+(j%2)*4
                a.line([(x+math.cos(z)*3,y+math.sin(z)*3),(x+math.cos(z)*r,y+math.sin(z)*r)],a.r.choice([GOLD,'#ff9581','#caa2e5','#8edecc']))
        for j in range(5):foe(8,115+21*j,111-j*3,.75,pose='raise',stick=False)
        local([(26,109,.83),(55,108,.87)])
    elif n==23:
        a.furnace();a.flame(35,80,42);a.flame(210,80,42)
        foe(9,154,111,1.27);foe(9,187,105,1.06);foe(9,216,100,.82)
        local([(31,110,.87),(60,108,.81)]);a.stick(121,44,122,104,'#bf986e',2)
    elif n==24:
        a.furnace(True)
        for x in (19,56,186,221):a.torch(x,62,False)
        for x in (39,80,152,209):a.ellipse(x,73,8,3,'#ae654d')
        a.gate(182,84,41,62,True)
        foe(9,112,110,1.18,pose='point');local([(29,109,.85),(57,106,.81)])
    elif n==25:
        a.gradient('#070e20','#252647')
        a.stars(38,54)
        a.ellipse(120,96,115,35,'#677992');a.ellipse(120,94,104,29,'#b6c8d9')
        for x,y in [(113,59),(153,56),(185,66)]:
            foe(10,x,y,.8,stick=False)
            a.line([(x-3,y+2),(x+4,y+12),(x+1,y+20)],'#7176a2')
        local([(26,108,.86),(51,109,.93),(77,111,.86)])
        foe(10,169,112,1.1);foe(10,203,103,.93)
    elif n==26:
        a.gradient('#0a1225','#575372')
        a.ellipse(120,99,116,33,'#9eb9cd');a.ellipse(120,99,105,28,'#c5d1dd')
        for x in (22,211):a.boulder(x,86,36,'#65697e')
        mal(126,106,1.3,stick=False);foe(10,158,101,.95,pose='point',stick=False)
        local([(30,109,.89),(56,106,.85)])
        a.gate(215,86,36,52,True)
    elif n==27:
        a.gradient('#241d31','#62474a')
        for x,h in [(12,90),(41,73),(198,77),(224,99)]:a.boulder(x,94,h,'#726b70')
        a.boulder(125,82,75,'#85818a')
        # A broken horned captain carved above the canyon, with missing face.
        a.poly([(111,26),(103,8),(119,18),(134,18),(149,7),(141,29),(133,46),(115,46)],'#5a5864')
        a.poly([(119,24),(126,32),(121,38),(132,43),(115,47)],'#282739')
        a.ice_surface(10,89,232,134,tint='#c6c8ca')
        foe(11,160,110,1.4);foe(11,208,108,1.18);local([(32,109,.87),(61,107,.81)])
    elif n==28:
        a.gradient('#2d1d32','#80554c')
        a.boulder(55,103,88,'#726775');a.boulder(185,102,94,'#928085')
        a.gate(149,93,53,76,True)
        a.line([(149,18),(132,34),(152,44),(138,59),(150,76),(138,96)],'#f2d097',2)
        foe(11,99,111,1.4,pose='kneel',stick=False);local([(24,110,.87),(54,107,.8)])
        a.scoreboard(120,2,12,98)
    elif n==29:
        a.gradient('#21192e','#70405a')
        a.scoreboard(120,4,12,145)
        a.gate(120,83,78,55,True)
        for x in (24,50,175,202):a.banner(x,32,13,36,'#914c5b')
        a.poly([(105,82),(135,82),(213,133),(28,133)],'#687186')
        for y in range(83,134,7):
            dx=(y-82)*1.6;a.line([(105-dx,y),(135+dx,y)],'#9b9bac')
        for x in (47,182):
            a.poly([(x-23,25),(x-8,15),(x,25),(x+12,13),(x+23,27),(x+8,23),(x,33),(x-9,24)],INK)
        mal(120,111,1.18,stick=False);local([(64,109,.91),(88,110,.9),(165,108,.83)])
    elif n==30:
        a.ice_hall(crowd=True,throne=True)
        for x,y in [(94,46),(156,48),(201,35)]:
            a.poly([(x,y),(x-20,y-16),(x-27,y-12),(x-14,y+11),(x,y+4),(x+14,y+11),(x+27,y-12),(x+20,y-16)],'#6c3149')
            a.line([(x-26,y-12),(x,y+4),(x+26,y-12)],'#d68084',2)
        foe(12,153,112,1.24);foe(12,197,105,1.08);local([(30,110,.86),(59,108,.86)])
    elif n==31:
        a.ice_hall(throne=True);a.scoreboard(120,1,13,99)
        for x in (121,157,193):
            foe(12,x,110,1.03,pose='sit',stick=False)
            a.poly([(x-11,84),(x-20,96),(x-10,106),(x+10,106),(x+20,96),(x+11,84),(x+8,100),(x-8,100)],'#74354e')
            a.line([(x-11,84),(x-20,96),(x-10,106)],'#d56e79')
        local([(30,109,.87),(61,108,.86)]);a.gate(218,78,36,49,True)
    elif n==32:
        a.ice_hall(crowd=True,throne=True)
        a.rect(146,16,82,40,INK);a.rect(148,18,78,37,'#a2835d')
        a.rect(151,21,72,32,'#3d3046')
        foe(13,190,49,.54,stick=False,pose='raise');a.rect(174,26,7,10,PALE);a.rect(200,23,9,8,PALE)
        foe(13,148,111,1.13);foe(13,183,105,.94);mal(99,107,1.05,stick=False)
        local([(30,109,.87),(56,106,.78)])
    elif n==33:
        a.ice_hall(throne=True);a.scoreboard(120,1,14,100)
        a.rect(146,22,85,37,INK)
        for x in range(148,228,7):a.rect(x,23,5,34,'#76566a')
        a.line([(147,23),(230,23)],GOLD)
        foe(13,152,110,1.17,pose='point');local([(31,109,.91),(61,108,.82)])
        for i in range(21):a.pixel(a.r.randrange(W),a.r.randrange(15,101),PALE)
    elif n==34:
        a.ice_hall(throne=True)
        for x in (122,165,205):a.banner(x,19,19,43,'#857876')
        foe(14,129,109,1.14,pose='point');foe(14,165,104,.88);foe(14,205,103,.84)
        mal(92,111,1.1,stick=False);local([(28,109,.85),(56,105,.79)])
    elif n==35:
        a.ice_hall(throne=True);a.scoreboard(120,2,15,100)
        foe(14,143,109,1.22,pose='point',stick=False);hero(99,110,1.01,pose='point',stick=False)
        a.stick(115,63,134,96,'#b58c68',2);a.line([(122,76),(125,72),(125,78)],INK)
        local([(27,109,.77),(52,104,.8)]);mal(206,106,1.09,stick=False)
    elif n==36:
        a.ice_hall(crowd=True,throne=True)
        a.scoreboard(120,1,15,119);a.chain(112,35,4);a.rect(120,38,5,4,STEEL)
        for x in (151,182,211):foe(15,x,106,.88)
        hero(108,111,1.31,kind='kings',stick=False);local([(30,109,.88),(59,107,.81)])
    elif n==37:
        a.ice_hall(throne=True);a.scoreboard(120,1,16,118)
        a.line([(120,31),(120,41)],'#f0d193',1)
        hero(143,110,1.28,kind='kings',pose='point',stick=False);hero(99,110,1.1,pose='point',stick=False)
        a.chain(113,103,5)
        for x in (181,208):foe(15,x,105,.82,pose='kneel',stick=False)
    elif n==38:
        a.ice_hall(crowd=True,throne=True);a.scoreboard(120,2,16,141)
        # Cup's engraved marks and faded Revenant crest read as tiny glyphs.
        a.trophy(120,104,1.9,glow=True)
        for y in range(53,68,3):
            for x in range(107,134,5):a.rect(x,y,3,1,'#fff0b8')
        a.rect(113,63,6,4,'#8eb3b8')
        local([(48,111,.84),(78,110,.94),(164,110,.92),(194,111,.87)])
        hero(88,105,.95,pose='raise',stick=False);hero(153,105,.93,pose='raise',stick=False)
    elif n==39:
        a.gradient('#18283a','#654843',0,116)
        # Warm clubroom, still-lit bar and clock barely moved.
        a.rect(5,15,83,50,'#415367');a.rect(8,19,77,43,'#283d4f')
        a.rect(9,20,75,2,'#d3d7c8')
        a.ellipse(125,23,13,13,'#b7ac91');a.ellipse(125,23,10,10,'#f1e7c9')
        a.line([(125,23),(124,17)],INK);a.line([(125,23),(129,25)],INK)
        a.rect(5,83,230,35,'#61463d');a.rect(5,83,230,4,'#bf986a');a.rect(5,90,230,3,'#3a3038')
        a.rect(109,79,23,4,'#a3927d');a.trophy(120,80,1.05)
        a.rect(145,75,14,7,'#a7c7ca');a.rect(146,73,12,3,'#d8e9e8')
        hero(176,98,.95,kind='attendant',pose='point',stick=False)
        hero(34,93,.81,pose='sit',stick=False);hero(68,94,.83,pose='sit',stick=False);hero(211,103,.9,pose='sit',stick=False)
    elif n in (41,42,43):
        a.gradient('#0b172d','#3b5271')
        a.stars(180,67)
        a.ellipse(174,36,26,26,'#527d9f');a.ellipse(170,32,23,23,'#a6c3dc')
        for x,y,r in [(161,25,8),(182,38,8),(169,48,5)]:a.ellipse(x,y,r,r,'#82a995')
        for x in (0,80,160,239):a.rect(x-2,0,4,69,'#6489a8')
        a.rect(0,63,W,5,'#86bec2');a.rect(0,68,W,3,'#405981')
        a.ice_surface(10,77,230,134,tint='#badbdc')
        if n==41:
            # Split inset in the same panel: earthly abduction on left, orbital arrivals right.
            a.poly([(0,0),(85,0),(98,104),(15,104)],'#192b45')
            a.stars(35,48)
            a.ellipse(48,6,19,6,'#80a7a4');a.ellipse(48,5,13,4,'#bde6ca')
            a.poly([(38,13),(57,13),(78,89),(19,89)],'#477e75')
            a.poly([(42,13),(53,13),(64,89),(32,89)],'#80ba9c')
            a.machine(48,78,.72,True);hero(51,63,.48,kind='attendant',pose='sit',stick=False)
            foe(16,157,109,1.17,pose='point',stick=False);local([(113,109,.74),(207,106,.82)])
        elif n==42:
            for x in (112,154,199):foe(16,x,111,1.02,pose='raise',stick=False)
            a.puck(139,64,2,True)
            local([(26,109,.86),(55,108,.82)])
            for x in (111,154,199):
                a.line([(x-17,80),(x-24,74),(x-26,68)],'#aed7bb',2)
                a.line([(x+17,80),(x+24,74),(x+26,68)],'#aed7bb',2)
        else:
            a.machine(132,95,1.28,True)
            foe(16,80,111,.98,pose='raise',stick=False);foe(16,179,109,.91,pose='raise',stick=False)
            hero(136,70,.62,kind='attendant',pose='sit',stick=False)
            local([(28,109,.8),(52,106,.76),(214,111,.91)])
            a.rect(103,48,10,6,INK);a.ellipse(107,51,3,3,'#9cf4d0')
    else:
        raise ValueError(key)
    a.finish()

for key in STORY['scenes']:scene(key)
print(f'Illustrated {len(STORY["scenes"])} story scenes at 480 × 270.')
