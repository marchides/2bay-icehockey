extends RefCounted
const Ice=preload("res://src/scenes/ice.gd")
var rules_view=preload("res://src/scenes/rule_view.gd").new()
var show=preload("res://src/scenes/show.gd").new()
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

# A faint upside-down copy of the skater in the wet ice, cut once per pose.
var mirrors={}
func reflection(atlas,row,f,left):
	var key=Vector4i(row,f,int(left),int(atlas!="kits"))
	if not mirrors.has(key):
		var img=Pixel.images[atlas].get_region(Rect2i(f*32,row*32+14,32,13))
		img.flip_y()
		if left:img.flip_x()
		for y in 13:
			for x in 32:
				var c=img.get_pixel(x,y)
				if c.a>0:img.set_pixel(x,y,Color(c.r,c.g,c.b,c.a*.30*(1.0-y/13.0)))
		mirrors[key]=img
	return mirrors[key]

# An afterimage for a deke or a flat-out burst.
var ghosts={}
func ghost(pos,f,left,t):
	var fantasy=GameData.infernal_match() and t==1
	var atlas="infernal_kits" if fantasy else "kits"
	var row=(InfernalManager.active_match if fantasy else GameData.sides[t])*2+t
	var key=Vector4i(row,f,int(left),int(fantasy))
	if not ghosts.has(key):
		var img=Pixel.images[atlas].get_region(Rect2i(f*32,row*32,32,32))
		if left:img.flip_x()
		for y in 32:
			for x in 32:
				var c=img.get_pixel(x,y)
				if c.a>0:img.set_pixel(x,y,Color(c.r,c.g,c.b,.30))
		ghosts[key]=img
	Pixel.frame.blend_rect(ghosts[key],Rect2i(0,0,32,32),Vector2i(roundi(pos.x)-16,roundi(pos.y)-27))

# Whose skates these are, painted on the ice in the player's colour.
func ring(pos,colour,strong=true):
	var x=roundi(pos.x)
	var y=roundi(pos.y)+1
	# Bright player colours wash out on pale ice, so the paint is a deeper shade.
	colour=colour.darkened(.38 if strong else .18)
	for part in [[-6,-5,13],[-6,5,13]] if strong else [[-4,-4,9],[-4,5,9]]:Pixel.box(x+part[0],y+part[1],part[2],1,colour)
	for side in [-1,1]:
		if strong:
			Pixel.box(x+side*9-1,y-4,3,1,colour)
			Pixel.box(x+side*9-1,y+4,3,1,colour)
			Pixel.box(x+side*13,y-1,1,3,colour)
			Pixel.box(x+side*12,y-3,1,2,colour)
			Pixel.box(x+side*12,y+2,1,2,colour)
		else:
			Pixel.box(x+side*8-1,y-3,2,1,colour)
			Pixel.box(x+side*8-1,y+4,2,1,colour)
			Pixel.box(x+side*11,y-1,1,4,colour)

var spares={}
func draw_player(pos,f,left,t,number,broken=false,lift=0,halo=null):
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
	var facing=left and (f<10 or f>=16)
	if halo!=null:ring(pos,halo[0],halo[1])
	if f!=6 and lift==0:Pixel.frame.blend_rect(reflection(atlas,row,f,facing),Rect2i(0,0,32,13),Vector2i(x-16,y+1))
	y-=lift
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
	else:Pixel.sprite(atlas,x-16,y-27,f*32,row*32,32,32,facing)
	if f>=13 and f<16 and not broken:sweater_number(x,y-17+int(f==13),number,t)

var world=Image.create(Ice.WIDTH,270,false,Image.FORMAT_RGBA8)
var markers=[]
var crop_x=Ice.NEUTRAL

func render_world(game):
	var fx=game.fx
	if game.phase=="replay" and not game.tape.is_empty():crop_x=game.tape[clampi(game.replay,0,game.tape.size()-1)][2]
	# Only the slice of rink on screen is drawn, plus room for the camera shake.
	var from=maxi(0,crop_x-6)
	var span=mini(Ice.WIDTH-from,Ice.VIEW+12)
	Pixel.frame.blit_rect(fx.base,Rect2i(from,0,span,270),Vector2i(from,0))
	var prefix="infernal_" if GameData.infernal_match() else ""
	var frame=int(game.elapsed*fx.fan_rate())%4
	var stand=game.arena*96+frame*24
	Pixel.sprite(prefix+"fans",from,19-fx.fan_bounce(),from,stand,span,24)
	Pixel.sprite(prefix+"fans",from,250,from,stand+13,span,4)
	fx.draw_cameras(game,crop_x)
	# One strip repeats every 100 pixels. Use the match clock so pause freezes the boards.
	var offset=int(game.elapsed*10.0)%100
	var board_row=game.arena*22 if GameData.infernal_match() else 0
	Pixel.sprite(prefix+"strips",40,43,offset,board_row,Ice.WIDTH-80,11)
	Pixel.sprite(prefix+"strips",40,238,(150-offset)%100,board_row+11,Ice.WIDTH-80,11)
	fx.draw_nets()
	fx.draw_ground(crop_x)
	var puck=game.puck
	var pos=puck.pos
	if game.phase=="break":
		# The ice is resurfaced while the clubs are off it.
		var spent=game.BREAK_TIME-game.timer
		var along=roundi(lerpf(crop_x-60,crop_x+Ice.VIEW+70,clampf((spent-.5)/(game.BREAK_TIME-1.0),0,1)))
		fx.resurface(along-30)
		show.resurfacer(along,206,game.elapsed)
		return
	if game.period!=5 and game.phase!="replay":
		rules_view.official(game)
		rules_view.debris(game)
	if game.phase=="replay" and not game.tape.is_empty():
		var at=clampi(game.replay,0,game.tape.size()-1)
		var snap=game.tape[at]
		var order=snap[0].duplicate()
		order.sort_custom(func(a,b):return a[0].y<b[0].y)
		for p in order:
			draw_player(p[0],p[1],p[2],p[3],p[4],p[5])
			if p[6]>=0:locate(p[0],p[6])
		pos=snap[1]
		var path=[]
		for i in range(maxi(0,at-6),at):path.append(game.tape[i][1])
		streak(path,pos,game.fever)
	else:
		streak(puck.trail,pos,game.fever)
		var halos=mark_ice(game)
		var list=game.players.duplicate()
		list.sort_custom(func(a,b):return a.pos.y<b.pos.y)
		for p in list:
			var look=fx.pose(game,p)
			if look[1]==5 and game.phase=="live":
				var was=fx.motion.get(p.team*8+p.slot)
				if was!=null and was[1].length()>80:ghost(p.pos-was[1]*.055,5,look[2],p.team)
			draw_player(look[0],look[1],look[2],p.team,int(p.data.number),p.broken>0,look[3],halos.get(p))
			if p.broken>0:
				var x0=roundi(p.pos.x)
				var y0=roundi(p.pos.y)-45 if p.human>=0 else roundi(p.pos.y)-31
				Pixel.box(x0-16,y0-5,32,11,Pixel.ink)
				Pixel.txt("NEW "+str(ceili(p.broken)),x0,y0-3,Pixel.gold,1,true)
			if p.human>=0:human_marks(game,p,look)
		for part in game.particles:
			Pixel.box(part[0].x,part[0].y,2,2,[Pixel.snow,Pixel.cyan,Pixel.gold,Pixel.coral][part[3]])
	var drop=0
	if game.phase=="drop" and game.period!=5:
		# The official lets it go in the last third of a second.
		var fall=clampf(game.timer/.34,0,1)
		drop=roundi(26*fall*fall)
		if game.timer>.34:drop=26+roundi(2*sin(game.elapsed*7))
		Pixel.box(pos.x-3,pos.y+1,7,2,Color("9cc4de"))
	Pixel.sprite("fx",pos.x-8,pos.y-8-drop,0,0,16,16)
	fx.draw_air(crop_x)
	fx.draw_lamps()

# The puck's path: a soft line in play, a hot streak behind a hard shot.
func streak(path,pos,fever):
	if path.size()<2:return
	var points=path.duplicate()
	points.append(pos)
	var pace=points[-1].distance_to(points[-2])
	var hot=pace>5.4
	for i in range(1,points.size()):
		var a=points[i-1]
		var b=points[i]
		var gap=a.distance_to(b)
		if gap>24:continue
		var share=float(i)/points.size()
		var colour=(Pixel.gold if fever>=0 else Color("35b9d6")) if hot else Color("8db7d2")
		colour=Color("cfe6f2").lerp(colour,share)
		var count=maxi(1,int(gap))
		for j in count:
			var at=a.lerp(b,float(j)/count)
			Pixel.box(at.x,at.y,1 if not hot or share<.5 else 2,1 if not hot or share<.7 else 2,colour)

# Rings under the skates: who you are, who a pass would find, who Swap gives you.
func mark_ice(game):
	var halos={}
	if game.phase not in ["live","drop"]:return halos
	for p in game.players:
		if p.human<0:continue
		halos[p]=[colors[p.human],true]
		if game.period==5 or game.phase!="live" or NetMatch.playing and p.human!=NetMatch.local_slot():continue
		var next=null
		if game.puck.owner==p:next=game.pass_target(p,InputManager.move(0 if NetMatch.guest() else p.human))
		elif game.puck.owner==null or game.puck.owner.team!=p.team:next=game.nearest(p.team,game.puck.pos,p,true)
		if next!=null and next.human<0:halos[next]=[colors[p.human],false]
	return halos

func human_marks(game,p,look):
	var x=roundi(look[0].x)
	var y=roundi(look[0].y)
	locate(p.pos,p.human)
	Pixel.sprite("fx",x-8,y-40-look[3],(1+p.human)*16,0,16,16)
	Pixel.box(x-9,y+7,19,3,Pixel.ink)
	var tired=p.stamina<.2 and int(game.elapsed*8)%2==0 and not GameData.config.reduce_flashing
	Pixel.box(x-8,y+8,roundi(p.stamina*17),1,Pixel.coral if tired else colors[p.human])
	if p.charge<=0 or p!=game.puck.owner:return
	Pixel.box(x-9,y+10,19,4,Pixel.ink)
	Pixel.box(x-8,y+11,roundi(p.charge*17),2,Pixel.coral if p.charge<1 else Pixel.gold)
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
	game.fx.update(game)
	Pixel.frame=world
	render_world(game)
	Pixel.frame=screen
	var jump=game.fx.shake() if not game.paused else Vector2i.ZERO
	screen.blit_rect(world,Rect2i(clampi(crop_x+jump.x,0,Ice.END),maxi(0,jump.y),Ice.VIEW,270),Vector2i(0,maxi(0,-jump.y)))
	if game.phase=="replay" and game.replay_slow():close_up(game)
	elif game.phase in ["live","drop","replay"]:draw_markers(game)
	if game.phase=="replay":show.replay(game)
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
		var pop=game.fx.score_pop[t]
		if pop>0:Pixel.box(143+144*t,1,33,16,Pixel.gold if GameData.config.reduce_flashing or int(pop*7)%2==0 else Color("060f21"))
		Pixel.txt(game.score[t],159+144*t,2,Pixel.ink if pop>0 and (GameData.config.reduce_flashing or int(pop*7)%2==0) else Pixel.gold,2,true)
		Pixel.box(2+469*t,2,7,14,Color(club.colors[0]))
		Pixel.box(2+473*t,2,3,14,Color(club.colors[1]))
		Pixel.box(2+469*t,11,7,2,Color(club.colors[2]))
		if game.fever==t and game.phase in ["live","drop"]:banner("FEVER",80+t*320,44 if game.rules.box!=[[],[]] or game.rules.pulled[t] else 19,Pixel.gold if int(game.elapsed*4)%2 or GameData.config.reduce_flashing else Pixel.coral)
	var time=ceili(game.clock)
	Pixel.txt(["","P1","P2","P3","OT","SO"][game.period],196,6,Pixel.cyan)
	var closing=game.clock<=10 and game.clock>0 and game.period!=5 and game.phase=="live"
	Pixel.txt("%d:%02d"%[int(time/60),time%60],252,2,Pixel.coral if closing and (GameData.config.reduce_flashing or fmod(game.clock,1.0)>.35) else Pixel.snow,2,true)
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
	# Empty player slots carry the running match figures.
	if not game.players.any(func(p):return p.human>1) and game.period!=5:
		for i in 2:
			Pixel.txt(["SHOTS","HITS"][i],300+120*i,258,Color("5f83a0"),1,true)
			Pixel.txt(game.stats[0][i],258+120*i,258,Pixel.muted)
			var away=str(game.stats[1][i])
			Pixel.txt(away,343+120*i-away.length()*6,258,Pixel.muted)
	if NetMatch.playing and NetMatch.status=="error":
		panel("LINK LOST",NetMatch.message.left(42).to_upper(),"TAP TO RETURN" if InputManager.touch_enabled() else "ENTER TO RETURN")
		Pixel.show_on(game)
		return
	if game.paused:
		show.pause(game)
		Pixel.show_on(game)
		return
	match game.phase:
		"drop":
			if game.timer>game.FACEOFF and game.period!=5:show.opening(game)
			else:banner({4:"SUDDEN DEATH",5:"%s TO SHOOT"%GameData.match_club(game.turn%2).name}.get(game.period,"PUCK DROP"),240,98,Pixel.snow)
		"offer","fight","declined","penalty","verdict":rules_view.events(game)
		"goal":show.goal(game)
		"attempt":banner("GOAL!" if game.attempts[(game.turn-1)%2][-1] else "DENIED",240,93,Pixel.gold)
		"break":show.intermission(game)
		"final":show.result(game)
	Pixel.show_on(game)

# Double-size view around the puck for the slow-motion finish.
func close_up(game):
	var snap=game.tape[clampi(game.replay,0,game.tape.size()-1)]
	var at=snap[1]
	var x=clampi(roundi(at.x)-120,0,Ice.WIDTH-240)
	var y=clampi(roundi(at.y)-72,19,254-135)
	x=clampi(x,maxi(0,crop_x-6),mini(Ice.WIDTH,crop_x+Ice.VIEW+6)-240)
	var part=world.get_region(Rect2i(x,y,240,135))
	part.resize(480,270,Image.INTERPOLATE_NEAREST)
	Pixel.frame.blit_rect(part,Rect2i(0,0,480,270),Vector2i.ZERO)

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
