extends RefCounted

# Draw outside the rink wherever the screen has extra room. Input uses the same
# viewport coordinates as the controls, including when a phone rotates.
var screen=Vector2.ZERO
var origin=Vector2.ZERO
var stick=Vector2.ZERO
var radius=38.0
var keys={}
var fingers={}
var font=ThemeDB.fallback_font
const PAUSE=10
const GOALIE=11
const GO=12
const QUIT=13
const LABELS={4:"SHOOT",5:"PASS",6:"HIT",7:"DEKE",8:"TURBO",9:"SWAP",10:"II",11:"PULL",12:"RESUME",13:"EXIT"}
const FIGHT={4:"PUNCH",5:"GUARD",7:"DODGE"}
const TINT={4:Pixel.gold,5:Pixel.cyan,6:Pixel.coral,7:Pixel.snow,8:Pixel.gold,9:Pixel.cyan}

func clear():
	fingers.clear()
	InputManager.clear_touch()

func layout(size):
	if size==screen:return
	clear()
	screen=size
	var gap=maxf(0,size.y-270)
	var tall=gap>=145
	origin=Vector2(floor((size.x-480)/2),floor(minf(gap*.23,130)) if tall else floor(gap*.5))
	var baseline=minf(size.y-47,origin.y+270+gap*.55) if tall else size.y-32
	var k=minf(1.65,1.12+gap/800) if tall else 1.0
	radius=39*k
	stick=Vector2(57*k,baseline-22*k)
	keys.clear()
	# Shoot is the biggest target and sits where the thumb rests.
	for spot in [[4,31,-1,27],[5,83,3,22],[9,130,3,21],[6,36,-51,22],[7,84,-45,22],[8,131,-44,22]]:
		keys[spot[0]]=[Vector2(size.x-spot[1]*k,baseline+spot[2]*k),spot[3]*k]
	var top=origin.y+310 if tall else 36
	keys[PAUSE]=[Vector2(size.x-27*k,top),18*k]
	keys[GOALIE]=[Vector2(29*k,top),20*k]
	keys[GO]=[origin+Vector2(187,103),27]
	keys[QUIT]=[origin+Vector2(293,103),27]

func visible(g):
	if NetMatch.playing and NetMatch.status=="error":return [] # Any tap leaves; the panel says so.
	if g.paused:return [GO,QUIT]
	if g.phase=="drop" and g.timer>g.FACEOFF and g.period!=5:return [PAUSE,4]
	if g.finished or g.phase in ["goal","replay","break","attempt"]:return [4]
	if g.phase=="offer":return [PAUSE,4]
	if g.phase=="fight":return [PAUSE,4,5,7]
	if g.phase not in ["drop","live"]:return [PAUSE]
	if g.period==5:return [PAUSE,4,7,8]
	return [PAUSE,GOALIE,4,5,6,7,8,9]

func move_stick(pos):
	var delta=(pos-stick)/radius
	InputManager.touch_vector=delta.limit_length(1.0) if delta.length()>.12 else Vector2.ZERO

func release(index):
	var action=fingers.get(index,-1)
	fingers.erase(index)
	if action in fingers.values():return
	if action==0:InputManager.touch_vector=Vector2.ZERO
	if action>=4:InputManager.touch_down.erase(action)

func handle(g,event):
	layout(g.get_viewport_rect().size)
	var index=event.index
	var point=event.position
	if event is InputEventScreenDrag:
		if fingers.get(index,-1)==0:move_stick(point)
		return
	release(index)
	if not event.pressed:return
	if not g.paused and g.phase in ["drop","live"] and point.distance_to(stick)<=radius*1.55:
		if not 0 in fingers.values():
			fingers[index]=0
			move_stick(point)
		return
	for a in visible(g):
		var centre=keys[a][0]
		if a in [GO,QUIT]:
			if not Rect2(centre-Vector2(51,18),Vector2(102,36)).has_point(point):continue
		elif point.distance_to(centre)>keys[a][1]+3:continue
		match a:
			PAUSE:g.touch_pause()
			GO:g.touch_resume()
			QUIT:g.leave()
			GOALIE:g.touch_goalie()
			_:
				if g.finished:
					if g.timer<0:g.leave()
					return
				fingers[index]=a
				InputManager.touch_down[a]=true
				InputManager.touch_taps[a]=true
		return

func label(g,pos,msg,colour,height):
	var width=font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,height).x
	g.draw_string(font,(pos+Vector2(-width/2,height*.36)).round(),msg,HORIZONTAL_ALIGNMENT_LEFT,-1,height,colour)

func background(g):
	g.draw_rect(Rect2(Vector2.ZERO,screen),Pixel.ink)
	if screen.y<415:
		for x in [origin.x-2,origin.x+480]:
			g.draw_rect(Rect2(x,0,2,screen.y),Pixel.blue)
	else:
		var y=origin.y+270
		g.draw_rect(Rect2(0,y,screen.x,80),Pixel.navy)
		g.draw_rect(Rect2(0,y,screen.x,2),Pixel.cyan)
		g.draw_rect(Rect2(0,y+79,screen.x,1),Pixel.blue)
		for p in g.players:
			if p.human!=g.local_player_slot():continue
			var name="#%02d  %s"%[int(p.data.number),p.data.last_name.to_upper()]
			label(g,Vector2(screen.x/2,y+29),name,Pixel.snow,18)
			g.draw_rect(Rect2(screen.x/2-75,y+50,150,5),Pixel.blue)
			g.draw_rect(Rect2(screen.x/2-75,y+50,150*p.stamina,5),Pixel.gold if p.broken>0 else Pixel.cyan)

func paint(g):
	var attacking=g.puck.owner!=null and g.puck.owner.human==g.local_player_slot()
	if not g.paused and g.phase in ["drop","live"] and visible(g).size()>2:
		g.draw_circle(stick,radius,Color("0c24419e"))
		g.draw_arc(stick,radius-4,PI,TAU,32,Color("365974cc"),1.2,true)
		g.draw_arc(stick,radius,0,TAU,48,Color("bcfcffdb"),1.7,true)
		for i in 4:
			var v=Vector2.RIGHT.rotated(i*PI/2)
			g.draw_line(stick+v*radius*.71,stick+v*radius*.9,Pixel.cyan,2)
		var knob=stick+InputManager.touch_vector*radius*.61
		g.draw_circle(knob,radius*.39,Color("1f527be5"))
		g.draw_arc(knob,radius*.32,PI,TAU,20,Color("6cacc0"),1,true)
		g.draw_arc(knob,radius*.39,0,TAU,28,Pixel.cyan,2,true)
	for a in visible(g):
		var pos=keys[a][0]
		var r=keys[a][1]
		var text=LABELS[a]
		if a in [GO,QUIT]:
			var area=Rect2(pos-Vector2(49,14),Vector2(98,28))
			g.draw_rect(area,Pixel.cyan if a==GO else Pixel.blue)
			g.draw_rect(Rect2(area.position+Vector2.ONE,area.size-Vector2(2,2)),Color("e1fffb") if a==GO else Color("416a89"),false,1)
			label(g,pos,text,Pixel.ink if a==GO else Pixel.snow,12)
			continue
		if a==GOALIE:
			var t=GameData.humans[g.local_player_slot()]
			if t<0:continue
			if g.rules.pulled[t]:text="BACK"
		if g.phase=="fight":text=FIGHT.get(a,text)
		if a==4 and g.phase=="offer":text="OPT OUT"
		if a==4 and (g.phase in ["goal","replay","break","attempt","final"] or (g.phase=="drop" and g.timer>g.FACEOFF and g.period!=5)):text="NEXT"
		var down=InputManager.touch_down.has(a)
		var tint=TINT.get(a,Pixel.snow)
		# Bring forward what is useful with, or without, the puck.
		if g.phase=="live" and not down and a in ([6,9] if attacking else [4]):tint=tint.lerp(Color("35506c"),.62)
		g.draw_circle(pos,r,Color("102742c9") if not down else tint)
		if not down:g.draw_arc(pos,r-4,PI,TAU,28,tint.darkened(.5),1,true)
		g.draw_arc(pos,r-1,0,TAU,40,tint,2.0,true)
		if a==4 and attacking and g.puck.owner.charge>0:
			# The charge fills around the button under the thumb.
			g.draw_arc(pos,r+2.5,-PI/2,-PI/2+TAU*g.puck.owner.charge,40,Pixel.gold if g.puck.owner.charge>=1 else Pixel.coral,4.0,true)
		label(g,pos,text,Pixel.ink if down else tint,roundi(minf(r*.48,r*2.65/text.length())))
