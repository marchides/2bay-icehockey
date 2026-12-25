extends RefCounted
const Ice=preload("res://src/scenes/ice.gd")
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
	var fantasy=GameData.infernal_match() and t==1
	var atlas="infernal_kits" if fantasy else "kits"
	var row=(InfernalManager.active_match if fantasy else GameData.sides[t])*2+t
	# Layered contact shadow tapers away from the skate blades.
	Pixel.box(x-7,y-3,15,1,Color("d1e8f4"))
	Pixel.box(x-9,y-2,19,2,Color("c2dbea"))
	if f in [1,2,5,16,18]:
		var behind=1 if left else -1
		Pixel.box(x+behind*12-3,y+2,7,1,Pixel.snow)
		Pixel.box(x+behind*15,y-2,2,2,Pixel.snow)
		Pixel.box(x+behind*18,y-4,1,1,Color("91bbd6"))
		Pixel.box(x+behind*20,y+1,1,1,Color("a2c5dc"))
		Pixel.box(x+behind*10,y+3,3,1,Color("c2dbea"))
	Pixel.box(x-10,y,21,1,Color("aecfe0"))
	Pixel.box(x-8,y+1,17,1,Color("b5d3e4"))
	Pixel.box(x-5,y+2,11,1,Color("d1e7f2"))
	Pixel.box(x-5,y,11,1,Color("8ab2cf"))
	if broken and f!=6:
		# Trim the shaft and blade from a skating pose. Keep the short stub in the gloves.
		var pose=f if f in [0,1,2] else 0
		var key=Vector4i(row,pose,int(left),int(fantasy))
		if not spares.has(key):
			var img=Pixel.images[atlas].get_region(Rect2i(pose*32,row*32,32,32))
			img.fill_rect(Rect2i(24,24,8,5),Color.TRANSPARENT)
			if pose==1:img.fill_rect(Rect2i(22,24,2,5),Color.TRANSPARENT)
			if left:img.flip_x()
			spares[key]=img
		Pixel.frame.blend_rect(spares[key],Rect2i(0,0,32,32),Vector2i(x-16,y-27))
	else:Pixel.sprite(atlas,x-16,y-27,f*32,row*32,32,32,left and (f<10 or f>=16))
	if f>=13 and f<16 and not broken:sweater_number(x,y-17+int(f==13),number,t)

var world=Image.create(Ice.WIDTH,270,false,Image.FORMAT_RGBA8)
var badge=null
var home=-1
var markers=[]
var crop_x=Ice.NEUTRAL

func ice_badge():
	var id=GameData.sides[0]
	if home!=id:
		home=id
		badge=Pixel.images.crests.get_region(Rect2i((id%8)*32,int(id/8)*32,32,32))
		badge.resize(48,48,Image.INTERPOLATE_NEAREST)
		for y in 48:
			for x in 48:
				var c=badge.get_pixel(x,y)
				c.a*=.36
				badge.set_pixel(x,y,c)
	Pixel.frame.blend_rect(badge,Rect2i(0,0,48,48),Vector2i(Ice.MID-24,122))

func render_world(game):
	var prefix="infernal_" if GameData.infernal_match() else ""
	Pixel.sprite(prefix+"arena"+str(game.arena),0,0,0,0,Ice.WIDTH,270)
	ice_badge()
	var frame=int(game.elapsed*3.5)%4
	var stand=game.arena*96+frame*24
	Pixel.sprite(prefix+"fans",0,19,0,stand,Ice.WIDTH,24)
	Pixel.sprite(prefix+"fans",0,250,0,stand+13,Ice.WIDTH,4)
	# One strip repeats every 100 pixels. Use the match clock so pause freezes the boards.
	var offset=int(game.elapsed*10.0)%100
	var board_row=game.arena*22 if GameData.infernal_match() else 0
	Pixel.sprite(prefix+"strips",40,43,offset,board_row,Ice.WIDTH-80,11)
	Pixel.sprite(prefix+"strips",40,238,(150-offset)%100,board_row+11,Ice.WIDTH-80,11)
	var puck=game.puck
	var pos=puck.pos
	if game.period!=5 and game.phase!="replay":
		rules_view.official(game)
		rules_view.debris(game)
	if game.phase=="replay" and not game.tape.is_empty():
		var snap=game.tape[clampi(game.replay,0,game.tape.size()-1)]
		crop_x=snap[2]
		for p in snap[0]:
			draw_player(p[0],p[1],p[2],p[3],p[4],p[5])
			if p[6]>=0:locate(p[0],p[6])
		pos=snap[1]
	else:
		for i in puck.trail.size():
			var v=puck.trail[i]
			Pixel.box(v.x-1,v.y-1,i+1,1,Color("9bc2db"))
			if i>2:Pixel.box(v.x-1,v.y,i-1,1,Color("709bb9"))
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
				locate(p.pos,p.human)
				Pixel.sprite("fx",x-8,y-40,(1+p.human)*16,0,16,16)
				Pixel.box(x-9,y+3,19,3,Pixel.ink)
				Pixel.box(x-8,y+4,roundi(p.stamina*17),1,colors[p.human])
				if p.charge>0 and p==puck.owner:
					Pixel.box(x-9,y+6,19,4,Pixel.ink)
					Pixel.box(x-8,y+7,roundi(p.charge*17),2,Pixel.coral if p.charge<1 else Pixel.gold)
					# Keep the aim height readable on long shots before the net enters view.
					var net=Ice.MID+Ice.GOAL*p.dir
					var gx=clampi(net,crop_x+14,crop_x+Ice.VIEW-15)
					var gy=roundi(game.aim_y(p))
					if gx!=net:
						for j in 4:Pixel.box(gx+p.dir*(10-j),gy-j,1,2*j+1,Pixel.ink)
					Pixel.box(gx-4,gy-1,9,3,Pixel.ink)
					Pixel.box(gx-1,gy-4,3,9,Pixel.ink)
					Pixel.box(gx-3,gy,7,1,Pixel.gold)
					Pixel.box(gx,gy-3,1,7,Pixel.gold)
		for part in game.particles:
			Pixel.box(part[0].x,part[0].y,2,2,[Pixel.snow,Pixel.cyan,Pixel.gold,Pixel.coral][part[3]])
	Pixel.sprite("fx",pos.x-8,pos.y-8,0,0,16,16)

func locate(pos,user):
	var x=pos.x-crop_x
	if x>=7 and x<Ice.VIEW-7:return
	markers.append({"side":-1 if x<7 else 1,"y":roundi(pos.y),"user":user})

func draw_markers(game):
	# Keep each tag close to its skater's lane. Reserve space for a second
	# controller on the same side and for the phone controls over the corners.
	markers.sort_custom(func(a,b):return a.y<b.y)
	for side in [-1,1]:
		var group=markers.filter(func(m):return m.side==side)
		var bottom=225
		var top=68
		if InputManager.touch_enabled():
			var pad=game.pad
			if pad.screen.y>0 and pad.screen.y<415:
				if side<0 and pad.stick.x+pad.radius>pad.origin.x:
					bottom=mini(bottom,int(pad.stick.y-pad.radius-pad.origin.y-9))
				if side>0 and pad.keys[8][0].x-pad.keys[8][1]<pad.origin.x+Ice.VIEW:
					bottom=mini(bottom,int(pad.keys[8][0].y-pad.keys[8][1]-pad.origin.y-9))
		for i in group.size():
			var m=group[i]
			var y=clampi(m.y,top,bottom-16*(group.size()-i-1))
			top=y+16
			var x=2 if side<0 else Ice.VIEW-29
			var c=colors[m.user]
			var tip=x if side<0 else x+26
			var label=x+(17 if side<0 else 10)
			Pixel.box(x,y-7,27,15,Pixel.ink)
			Pixel.box(x,y-7,27,1,c)
			Pixel.box(x,y+7,27,1,c)
			for j in 5:Pixel.box(tip-side*(j+1),y-j,1,2*j+1,c)
			Pixel.txt("P"+str(m.user+1),label,y-3,c,1,true)

func render(game):
	var screen=Pixel.frame
	markers.clear()
	crop_x=game.camera.offset()
	Pixel.frame=world
	render_world(game)
	Pixel.frame=screen
	screen.blit_rect(world,Rect2i(crop_x,0,Ice.VIEW,270),Vector2i.ZERO)
	if game.phase in ["live","drop","replay"]:draw_markers(game)
	# A compact broadcast-style scoreboard, with high contrast clock and club panels.
	Pixel.box(0,0,480,19,Pixel.ink)
	Pixel.box(0,0,480,1,Color("6b8ca8"))
	Pixel.box(0,1,480,16,Color("132c49"))
	Pixel.box(0,8,480,9,Color("0b2039"))
	Pixel.box(143,1,33,16,Color("060f21"))
	Pixel.box(178,1,108,16,Color("081529"))
	Pixel.box(287,1,33,16,Color("060f21"))
	for edge in [142,176,286,320]:Pixel.box(edge,2,1,14,Color("375a79"))
	Pixel.box(0,17,480,1,Color("3b6481"))
	Pixel.box(0,18,480,1,Pixel.cyan)
	for t in 2:
		var club=GameData.match_club(t)
		Pixel.txt(club.name,79+322*t,6,Pixel.snow,1,true)
		Pixel.txt(game.score[t],159+144*t,2,Pixel.gold,2,true)
		Pixel.box(2+469*t,2,7,14,Color(club.colors[0]))
		Pixel.box(2+473*t,2,3,14,Color(club.colors[1]))
		Pixel.box(2+469*t,11,7,2,Color(club.colors[2]))
		if game.fever==t:banner("FEVER",80+t*320,44 if game.rules.box!=[[],[]] or game.rules.pulled[t] else 19,Pixel.gold)
	var time=ceili(game.clock)
	Pixel.txt(["","P1","P2","P3","OT","SO"][game.period],196,6,Pixel.cyan)
	Pixel.txt("%d:%02d"%[int(time/60),time%60],252,2,Pixel.snow,2,true)
	if game.period!=5 and game.phase not in ["replay","final","fight","offer","declined","verdict","penalty"]:rules_view.strength(game)
	if game.period==5:banner("SO  %d - %d   TRY %d"%[game.attempts[0].count(1),game.attempts[1].count(1),game.turn+1],240,21,Pixel.gold)
	elif game.flash>0 and game.phase=="live":banner(game.callout,240,21,Pixel.gold)
	Pixel.box(0,254,480,16,Pixel.ink)
	Pixel.box(0,254,480,1,Color("7496b1"))
	Pixel.box(0,255,480,14,Color("102743"))
	Pixel.box(0,263,480,6,Color("0a1c32"))
	for i in [120,240,360]:Pixel.box(i,256,1,12,Color("324d66"))
	for p in game.players:
		if p.human>=0:Pixel.txt("P%d #%02d %s"%[p.human+1,p.data.number,p.data.last_name.left(10)],6+120*p.human,258,colors[p.human])
	if NetMatch.playing and NetMatch.status=="error":
		panel("LINK LOST",NetMatch.message.left(42).to_upper(),"" if InputManager.touch_enabled() else "ENTER TO RETURN")
		Pixel.show_on(game)
		return
	if game.paused:
		if InputManager.touch_enabled():
			panel("TIME OUT","","")
		else:
			panel("TIME OUT",["RESUME","EXIT MATCH"][game.pause_idx],"RECONNECT PLAYER 1 TO RESUME" if GameData.infernal_match() and not InputManager.available(0) else "UP / DOWN    ENTER TO SELECT")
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
			panel("GOAL!",GameData.match_club(game.last_goal).full_name,"TAP NEXT TO SKIP" if InputManager.touch_enabled() else "SHOOT TO SKIP REPLAY")
			if not GameData.config.reduce_flashing and game.timer>.73:Pixel.box(0,20,480,3,Pixel.gold)
		"replay":banner("REPLAY   /   TAP NEXT" if InputManager.touch_enabled() else "REPLAY   /   SHOOT TO SKIP",240,221,Pixel.cyan)
		"attempt":banner("GOAL!" if game.attempts[(game.turn-1)%2][-1] else "DENIED",240,93,Pixel.gold)
		"break":panel("INTERMISSION","END OF PERIOD "+str(game.period),"TAP NEXT TO CONTINUE" if InputManager.touch_enabled() else "ENTER TO CONTINUE")
		"final":
			var winner=GameData.match_club(int(game.score[1]>game.score[0]))
			panel("FINAL",winner.full_name+" WIN","SAVE FAILED - RETRY TO CONTINUE" if (GameData.infernal_match() and not game.infernal_saved) or not game.season_saved else ("TAP NEXT TO CONTINUE" if InputManager.touch_enabled() else "ENTER TO CONTINUE"))
			for i in 3:banner("%d   %s   %d"%[game.stats[0][i],["SHOTS","HITS","SAVES"][i],game.stats[1][i]],240,181+14*i,Pixel.snow)
			banner("%d   PENALTIES   %d"%game.rules.penalty_count,240,223,Pixel.gold)
			banner("%d   POWER PLAY GOALS   %d"%game.rules.power_goals,240,237,Pixel.gold)
	Pixel.show_on(game)
func banner(msg,x,y,col):
	var w=msg.length()*6+12
	var lx=x-3*msg.length()-6
	Pixel.box(lx+1,y+1,w,13,Pixel.ink)
	Pixel.box(lx,y,w,12,Color("18344e"))
	Pixel.box(lx,y,w,1,Color("527c98"))
	Pixel.box(lx,y+11,w,1,Color("09162f"))
	Pixel.txt(msg,x,y+3,col,1,true)
func panel(title,msg,detail):
	Pixel.box(103,106,280,77,Color("071329"))
	Pixel.box(100,103,280,77,Pixel.blue)
	Pixel.box(102,105,276,73,Color("102640"))
	Pixel.box(102,105,276,25,Color("183752"))
	Pixel.box(102,130,276,1,Color("345875"))
	Pixel.box(100,103,280,2,Pixel.cyan)
	Pixel.box(100,178,280,1,Color("476b89"))
	Pixel.txt(title,240,114,Pixel.gold,2,true)
	Pixel.txt(msg,240,139,Pixel.snow,1,true)
	Pixel.txt(detail,240,159,Pixel.cyan,1,true)
