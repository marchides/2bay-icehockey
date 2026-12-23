extends RefCounted
var rules_view=preload("res://src/scenes/rule_view.gd").new()
const colors=[Pixel.cyan,Pixel.gold,Color("ff7285"),Color("b996ff")]
const digits=[
	[7,5,5,5,7],[2,6,2,2,7],[7,1,7,4,7],[7,1,7,1,7],[5,5,7,1,1],
	[7,4,7,1,7],[7,4,7,5,7],[7,1,2,2,2],[7,5,7,5,7],[7,5,7,1,7]]
func sweater_number(x,y,n,t):
	var c=Pixel.ink if t else Pixel.snow
	var label=str(n)
	var start=x-4 if label.length()==2 else x-2
	for i in label.length():
		var glyph=digits[int(label[i])]
		for j in 5:
			for k in 3:
				if glyph[j] & (4>>k):Pixel.box(start+i*4+k,y+j,1,1,c)

var spares={}
func draw_player(pos,f,left,t,number,broken=false):
	var x=roundi(pos.x)
	var y=roundi(pos.y)
	var row=GameData.sides[t]*2+t
	Pixel.box(x-7,y-2,15,5,Color("b6d4e6"))
	Pixel.box(x-10,y-1,21,3,Color("a3c8df"))
	Pixel.box(x-6,y,13,1,Color("89b2cf"))
	if broken and f!=6:
		# Trim the shaft and blade from a skating pose. Keep the short stub in the gloves.
		var pose=f if f in [0,1,2] else 0
		var key=Vector3i(row,pose,int(left))
		if not spares.has(key):
			var img=Pixel.images.kits.get_region(Rect2i(pose*32,row*32,32,32))
			img.fill_rect(Rect2i(24,24,8,5),Color.TRANSPARENT)
			if pose==1:img.fill_rect(Rect2i(22,24,2,5),Color.TRANSPARENT)
			if left:img.flip_x()
			spares[key]=img
		Pixel.frame.blend_rect(spares[key],Rect2i(0,0,32,32),Vector2i(x-16,y-27))
	else:Pixel.sprite("kits",x-16,y-27,f*32,row*32,32,32,left and f<10)
	if f>=13:sweater_number(x,y-17+int(f==13),number,t)

func render(game):
	Pixel.sprite("arena"+str(game.arena),0,0)
	var frame=int(game.elapsed*3.5)%4
	var stand=game.arena*96+frame*24
	Pixel.sprite("fans",0,19,0,stand,480,24)
	Pixel.sprite("fans",0,250,0,stand+13,480,4)
	# One strip repeats every 100 pixels. Use the match clock so pause freezes the boards.
	var offset=int(game.elapsed*10.0)%100
	Pixel.sprite("strips",40,43,offset,0,400,11)
	Pixel.sprite("strips",40,238,(150-offset)%100,11,400,11)
	var puck=game.puck
	var pos=puck.pos
	if game.period!=5 and game.phase!="replay":
		rules_view.official(game)
		rules_view.debris(game)
	if game.phase=="replay" and not game.tape.is_empty():
		var snap=game.tape[clampi(game.replay,0,game.tape.size()-1)]
		for p in snap[0]:draw_player(p[0],p[1],p[2],p[3],p[4],p[5])
		pos=snap[1]
	else:
		for i in puck.trail.size():
			var v=puck.trail[i]
			Pixel.box(v.x-1,v.y-1,i+1,2,Color("6191b9"))
		var list=game.players.duplicate()
		list.sort_custom(func(a,b):return a.pos.y<b.pos.y)
		for p in list:
			draw_player(p.pos,p.frame(),p.face.x<0,p.team,int(p.data.number),p.broken>0)
			if p.broken>0:
				var x0=roundi(p.pos.x)
				var y0=roundi(p.pos.y)-45 if p.human>=0 else roundi(p.pos.y)-31
				Pixel.box(x0-16,y0-5,32,11,Pixel.ink)
				Pixel.txt("NEW "+str(ceili(p.broken)),x0,y0-3,Pixel.gold,1,true)
			if p.human>=0:
				var x=roundi(p.pos.x)
				var y=roundi(p.pos.y)
				Pixel.sprite("fx",x-8,y-40,(1+p.human)*16,0,16,16)
				Pixel.box(x-9,y+3,19,3,Pixel.ink)
				Pixel.box(x-8,y+4,roundi(p.stamina*17),1,colors[p.human])
				if p.charge>0 and p==puck.owner:
					Pixel.box(x-9,y+6,19,4,Pixel.ink)
					Pixel.box(x-8,y+7,roundi(p.charge*17),2,Pixel.coral if p.charge<1 else Pixel.gold)
					var gx=240+198*p.dir
					var gy=roundi(game.aim_y(p))
					Pixel.box(gx-4,gy-1,9,3,Pixel.ink)
					Pixel.box(gx-1,gy-4,3,9,Pixel.ink)
					Pixel.box(gx-3,gy,7,1,Pixel.gold)
					Pixel.box(gx,gy-3,1,7,Pixel.gold)
		for part in game.particles:
			Pixel.box(part[0].x,part[0].y,2,2,[Pixel.snow,Pixel.cyan,Pixel.gold,Pixel.coral][part[3]])
	Pixel.sprite("fx",pos.x-8,pos.y-8,0,0,16,16)
	Pixel.box(0,0,480,19,Pixel.ink)
	Pixel.box(0,18,480,1,Pixel.cyan)
	for t in 2:
		var club=GameData.clubs[GameData.sides[t]]
		Pixel.txt(club.name,79+322*t,6,Pixel.snow,1,true)
		Pixel.txt(game.score[t],159+144*t,2,Pixel.gold,2,true)
		Pixel.box(2+472*t,2,4,14,Color(club.colors[1]))
		if game.fever==t:banner("FEVER",80+t*320,44 if game.rules.box!=[[],[]] or game.rules.pulled[t] else 19,Pixel.gold)
	var time=ceili(game.clock)
	Pixel.txt(["","P1","P2","P3","OT","SO"][game.period],196,6,Pixel.cyan)
	Pixel.txt("%d:%02d"%[int(time/60),time%60],252,2,Pixel.snow,2,true)
	if game.period!=5 and game.phase not in ["replay","final","fight","offer","declined","verdict","penalty"]:rules_view.strength(game)
	if game.period==5:banner("SO  %d - %d   TRY %d"%[game.attempts[0].count(1),game.attempts[1].count(1),game.turn+1],240,21,Pixel.gold)
	elif game.flash>0 and game.phase=="live":banner(game.callout,240,21,Pixel.gold)
	Pixel.box(0,254,480,16,Pixel.ink)
	for p in game.players:
		if p.human>=0:Pixel.txt("P%d #%02d %s"%[p.human+1,p.data.number,p.data.last_name.left(10)],6+120*p.human,258,colors[p.human])
	if game.paused:
		if InputManager.touch_mode:
			panel("TIME OUT","","")
		else:
			panel("TIME OUT",["RESUME","EXIT MATCH"][game.pause_idx],"UP / DOWN    ENTER TO SELECT")
		for t in 2:
			var x=122+t*236
			for j in game.rules.box[t].size():
				var item=game.rules.box[t][j]
				banner("#%02d %s  %ds"%[item.entry.number,item.reason,ceili(item.time)],x,190+j*15,Pixel.gold)
		Pixel.show_on(game)
		return
	match game.phase:
		"drop":banner("PUCK DROP" if game.period!=4 else "SUDDEN DEATH",240,98,Pixel.snow)
		"offer","fight","declined","penalty","verdict":rules_view.events(game)
		"goal":
			panel("GOAL!",GameData.clubs[GameData.sides[game.last_goal]].full_name,"TAP NEXT TO SKIP" if InputManager.touch_mode else "SHOOT TO SKIP REPLAY")
			if not GameData.config.reduce_flashing and game.timer>.73:Pixel.box(0,20,480,3,Pixel.gold)
		"replay":banner("REPLAY   /   TAP NEXT" if InputManager.touch_mode else "REPLAY   /   SHOOT TO SKIP",240,221,Pixel.cyan)
		"attempt":banner("GOAL!" if game.attempts[(game.turn-1)%2][-1] else "DENIED",240,93,Pixel.gold)
		"break":panel("INTERMISSION","END OF PERIOD "+str(game.period),"TAP NEXT TO CONTINUE" if InputManager.touch_mode else "ENTER TO CONTINUE")
		"final":
			var winner=GameData.sides[int(game.score[1]>game.score[0])]
			panel("FINAL",GameData.clubs[winner].full_name+" WIN","TAP NEXT TO CONTINUE" if InputManager.touch_mode else "ENTER TO CONTINUE")
			for i in 3:banner("%d   %s   %d"%[game.stats[0][i],["SHOTS","HITS","SAVES"][i],game.stats[1][i]],240,181+14*i,Pixel.snow)
			banner("%d   PENALTIES   %d"%game.rules.penalty_count,240,223,Pixel.gold)
			banner("%d   POWER PLAY GOALS   %d"%game.rules.power_goals,240,237,Pixel.gold)
	Pixel.show_on(game)
func banner(msg,x,y,col):
	Pixel.box(x-3*msg.length()-6,y,msg.length()*6+12,13,Pixel.navy)
	Pixel.txt(msg,x,y+3,col,1,true)
func panel(title,msg,detail):
	Pixel.box(100,103,280,77,Pixel.ink)
	Pixel.box(100,103,280,2,Pixel.cyan)
	Pixel.txt(title,240,114,Pixel.gold,2,true)
	Pixel.txt(msg,240,139,Pixel.snow,1,true)
	Pixel.txt(detail,240,159,Pixel.cyan,1,true)
