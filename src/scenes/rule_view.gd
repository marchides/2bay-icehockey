extends RefCounted
const Ice=preload("res://src/scenes/ice.gd")
# The official and close-up fighters use the same low-resolution palette as the rink.
const REF=[
	"   kkkkk   ","  kdddddK  ","  kkkkkkk  ","  ksksksk  ","   ksssk   ",
	"  kkkkkkk  "," kokwkwkok "," kokwkwkok "," kwkwkwkwk "," kwkwkwkwk ",
	" kkwwwwwkk ","  kkkkkkk  ","  kkk kkk  ","  kdk kdk  ","  kdk kdk  ",
	" kkkk kkkk "," www   www "]
const HELMET=[
	"    XXXXXXX   ","  XXHHHLHHHXX "," XHHAAQQAAAAAX"," XAAAAAAXXXXXX",
	"XAAQQAAAXWWZWX","XAAAXXXAXFFFFX","XAAAXFXAXXFSXX"," XXXXFXXFFFX  ",
	"   XFFFFFSSSX ","    XXSFFFFX  ","     XXXXXX   "]
const BODY=[
	"     XXXSSXXX    ","   XXBBBXXBBBXX  ","  XAAAAAAAAAAAAX ",
	" XHHHLAAABBAAAAX "," XAAQQAAABBAAAAX "," XBBBAAAAAAAQQAX ",
	" XTTTAAXXXAAQQAX "," XAAAAXAAAXAAAAX ","  XQQAAAAAAQQAX  ",
	"  XHHHHLHHHHHHX  ","  XBBBBBBBBBBBX  ","  XTTTTTTTTTTTX  ",
	"  XXXXXXXXXXXXX  ","  XDDDXXXXDDDDX  ","  XDDDDXXDDDDDX  ",
	" XDDDDXX XXDDDDX "," XAAAAX   XAAAAX "," XBBBBX   XBBBBX ",
	"XAAAAAX    XAAAAX","XDDDDDX    XDDDDX","XXZZXXX    XXZZXX",
	" ZWWWWZ    ZWWWWZ"]
const GLOVE=["  XXXXX "," XHLDDDX","XHDDDDDX","XDBBLBXX","XQDDDDX "," XXXXX  "]

func stamp(rows,x,y,scale,flip,palette):
	for j in rows.size():
		for k in rows[j].length():
			var ch=rows[j][k]
			if ch!=" ":
				var col=rows[j].length()-1-k if flip else k
				Pixel.box(x+col*scale,y+j*scale,scale,scale,palette[ch])

func official(g):
	var x=clampi(roundi(Ice.MID+(g.puck.pos.x-Ice.MID)*.73),105,Ice.WIDTH-105)
	if g.phase=="goal":
		# Beside the net, arm out: it counts.
		x=70 if g.puck.pos.x<Ice.MID else Ice.WIDTH-70
	var y=71+roundi(2*sin(g.elapsed*3))
	var palette={"k":Pixel.ink,"K":Pixel.ink,"d":Pixel.blue,"s":Color("f3b080"),"o":Pixel.coral,"w":Pixel.snow}
	Pixel.box(x-7,y,14,2,Color("a3c8df"))
	stamp(REF,x-5,y-16,1,false,palette)
	if g.phase=="goal":
		var way=-1 if x<Ice.MID else 1
		Pixel.box(x+(3 if way>0 else -9),y-7,8,3,Pixel.ink)
		Pixel.box(x+(3 if way>0 else -9),y-6,7,1,Pixel.snow)
	if g.phase in ["penalty","verdict","offer"]:
		Pixel.box(x+4,y-20,3,12,Pixel.ink)
		Pixel.box(x+5,y-17,1,8,Pixel.snow)
		Pixel.box(x+4,y-12,3,3,Pixel.coral)

func strength(g):
	var r=g.rules
	for t in 2:
		var x=4 if t==0 else 344
		var status="%d SKATERS"%r.count(t)
		var colour=Pixel.muted
		if r.advantage(t)>0:
			status="POWER PLAY"
			colour=Pixel.gold
		if r.advantage(t)<0:
			status="PENALTY KILL"
			colour=Pixel.coral
		if r.pulled[t]:
			status+=" / EN"
			colour=Pixel.gold
		if r.box[t].size()>0 or r.box[1-t].size()>0 or r.pulled[t]:
			Pixel.box(x,19,132,12,Pixel.ink)
			Pixel.txt("%s  %dv%d"%[status,r.count(t),r.count(1-t)],x+66,21,colour,1,true)
		for j in r.box[t].size():
			var item=r.box[t][j]
			var xx=x+j*66
			Pixel.box(xx,31,66,12,Pixel.navy)
			Pixel.box(xx,31,2,12,Pixel.gold if item.minor else Pixel.coral)
			Pixel.txt("#%02d 0:%02d"%[item.entry.number,ceili(item.time)],xx+5,33,Pixel.snow)

func debris(g):
	for item in g.rules.sticks:
		var x=int(item.pos.x)
		var y=int(item.pos.y)
		for i in 6:
			Pixel.box(x-11+i*2,y+3-i,3,2,Pixel.navy)
			Pixel.box(x+4+i,y-2+i,2,2,Color("8f492d"))
		Pixel.box(x+10,y+4,6,2,Pixel.ink)

func fighter(p,i,r,elapsed):
	var colours=GameData.match_club(p.team).colors
	var a=Color(colours[0]) if p.team==0 else Color("e2edf4")
	var b=Color(colours[1]) if p.team==0 else Color(colours[0])
	var palette={"X":Pixel.ink,"D":Color("293d5a"),"A":a,"B":b,"W":Pixel.snow,"T":Color(colours[2-p.team]), "Q":a.darkened(.2), "L":b.lightened(.25), "Z":Color("809bb7"),
		"H":a.lightened(.35),"S":Color("bf725a"),"F":Color("ffbd8e")}
	var dir=1-2*i
	var attack=r.swing[i]>0
	var guard=r.guarding[i]
	var evade=r.dodge[i]>0
	var hit=r.swing[1-i]>.08 and not guard and not evade
	var x=240-dir*(40+(16 if evade else 0)+(6 if hit else 0)-(10 if attack else 0))
	var y=132+roundi(2*sin(elapsed*8+2*i))+(5 if evade else 0)
	Pixel.box(x-27,193,54,4,Color("6285a8"))
	Pixel.box(x-19,197,38,2,Color("9dc2db"))
	stamp(BODY,x-25,y,3,i==1,palette)
	if GameData.infernal_match() and p.team==1:
		# Use the real opponent head silhouette even during close-up brawls.
		Pixel.sprite("infernal_kits",x-21+dir*(6 if not hit else -6),y-30,12,(InfernalManager.active_match*2+1)*32,16,11,i==1,3)
	else:stamp(HELMET,x-21+dir*(6 if not hit else -6),y-30,3,i==1,palette)
	var glove_x=x+dir*(47 if attack else 21)
	var glove_y=y+(-16 if attack or guard else 4)
	Pixel.box(mini(x,glove_x),glove_y+8,absi(glove_x-x),13,Pixel.ink)
	Pixel.box(mini(x,glove_x),glove_y+10,absi(glove_x-x),8,b)
	stamp(GLOVE,glove_x-12,glove_y,3,i==1,palette)
	stamp(GLOVE,x-11-dir*7,y+(-5 if guard else 11),3,i==1,palette)
	if hit and not GameData.config.reduce_flashing:
		Pixel.box(x+dir*26-6,y-18,14,3,Pixel.gold)
		Pixel.box(x+dir*26,y-24,3,15,Pixel.gold)

func fight_screen(g):
	var r=g.rules
	Pixel.box(66,45,352,185,Pixel.ink)
	Pixel.box(64,43,352,185,Color("345774"))
	Pixel.box(66,45,348,181,Color("112640"))
	Pixel.box(64,43,352,2,Pixel.coral)
	Pixel.box(66,85,348,1,Color("6b90a7"))
	Pixel.box(68,87,344,114,Color("aacfe3"))
	Pixel.box(68,87,344,33,Color("285179"))
	Pixel.sprite("infernal_fans" if GameData.infernal_match() else "fans",68,87,0,g.arena*96+int(g.elapsed*4)%4*24,344,24)
	Pixel.box(68,111,344,9,Pixel.snow)
	Pixel.box(68,111,344,1,Color("9eb8cf"))
	for x in range(68,412,40):
		Pixel.box(x,112,1,5,Color("a7bed1"))
	Pixel.box(68,118,344,3,Pixel.gold)
	Pixel.box(68,121,344,1,Color("9bbbd4"))
	for x in range(71,411,21):
		Pixel.box(x,187+(x%9),7,1,Color("c7e0ed"))
		Pixel.box(x+5,155+(x%16),5,1,Color("c7e0ed"))
	Pixel.box(237,121,6,80,Color("d793a4"))
	for i in 2:
		var p=r.fighters[i]
		var x=79+i*184
		var who="P"+str(r.controls[i]+1) if r.controls[i]>=0 else "CPU"
		var c=Pixel.cyan if i==0 else Pixel.gold
		Pixel.txt("%s  #%02d %s"%[who,p.data.number,p.data.last_name.left(12)],x,54,c)
		Pixel.box(x,68,136,8,Pixel.blue)
		Pixel.box(x+1,69,roundi(r.health[i]*1.34),6,c)
		Pixel.match_crest(p.team,x+52*i,142,2)
		fighter(p,i,r,g.elapsed)
		if r.guarding[i] or r.dodge[i]>0:
			Pixel.txt("GUARD" if r.guarding[i] else "DODGE",x+67,78,Pixel.snow,1,true)
	Pixel.txt(str(ceili(g.timer)),240,55,Pixel.snow,2,true)
	Pixel.txt("SHOOT: PUNCH    PASS: GUARD    DEKE: DODGE",240,211,Pixel.cyan,1,true)

func card(title,subtitle,detail,colour):
	Pixel.box(72,98,342,88,Pixel.ink)
	Pixel.box(69,95,342,88,Color("335574"))
	Pixel.box(71,98,338,83,Color("132943"))
	Pixel.box(71,98,338,26,Color("203d58"))
	Pixel.box(71,124,338,1,Color("3e5d7a"))
	Pixel.box(69,95,342,3,colour)
	Pixel.txt(title,240,108,colour,2,true)
	Pixel.txt(subtitle,240,135,Pixel.snow,1,true)
	Pixel.txt(detail,240,158,Pixel.cyan,1,true)

func events(g):
	var r=g.rules
	match g.phase:
		"offer":
			var names=[]
			for i in 2:
				var user=r.controls[i]
				var who="P"+str(user+1) if user>=0 else "CPU"
				names.append(who+"  #"+str(int(r.fighters[i].data.number))+" "+r.fighters[i].data.last_name.left(11))
			var hint="TAP OPT OUT TO DECLINE" if InputManager.touch_enabled() else "EITHER SIDE: SHOOT TO OPT OUT"
			card("DROP THE GLOVES?",names[0]+"   VS   "+names[1],hint+"   %.1f"%maxf(0,g.timer),Pixel.gold)
			Pixel.box(69,180,roundi(342*g.timer/r.OFFER),3,Pixel.gold)
		"declined":card("WALKED AWAY","NO FIGHT","CENTRE ICE FACEOFF",Pixel.cyan)
		"fight":fight_screen(g)
		"verdict":
			card("FIGHTING",r.describe(r.fighters[r.loser])+" INJURED  /  OUT FOR MATCH","BOTH SKATERS  /  30 SEC IN THE BOX" if r.extra_foul=="" else "30 SEC EACH  /  PLUS 20 FOR "+r.extra_foul,Pixel.coral)
		"penalty":card(r.reason,r.offender,"20 SEC MINOR  /  PENALTY BOX",Pixel.coral)
