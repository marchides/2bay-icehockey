extends RefCounted
# Everything here is for the eyes and ears only. It reads the match and never
# changes it, so host, guest and replay can each run their own copy.
const Ice=preload("res://src/scenes/ice.gd")
const KINDS=["shot","pass","receive","board","post","hit","save","goal","denied","loose","deke","stick","whistle","faceoff","buzzer","final","tick","fever","gloves","punch","block","miss","knockout"]
const MAX_BITS=190
const NET_BOX=Rect2i(26,129,15,34)

var rng=RandomNumberGenerator.new()
var fresh: Image
var base: Image
var base_key=""
var base_period=0
# Loose bits in the air or on the ice: [x,y,z,vx,vy,vz,life,colour,size,flutter]
var bits=[]
var bursts=[]
var motion={}
var jolt=0.0
var jolt_dir=Vector2.RIGHT
var lamp=[0.0,0.0]
var net=[0.0,0.0]
var roar=0.0
var dread=0.0
var score_pop=[0.0,0.0]
var last=-1.0
var phase=""
var glow: Image
var sweep=-1

func _init():rng.seed=2611

func calm():return bool(GameData.config.reduce_flashing)

# ---- Reacting to the match -------------------------------------------------
func react(g,kind,pos,power):
	var side=clampf((pos.x-g.camera.left-Ice.VIEW*.5)/240.0,-1,1)
	var A=AudioManager
	match kind:
		"shot":
			if power>=.75:A.play("slap",.6+.4*power,1.0,side)
			else:A.play("shot",.6+.5*power,1.0,side)
			feel(g,pos,.25+.3*power,.05)
			snow(pos,4+int(5*power),40,1.2)
		"pass":A.play("pass",.85,1.0,side)
		"receive":A.play("receive",.5+.5*power,1.0,side)
		"loose":A.play("receive",.9,.8,side)
		"board":
			A.play("board",.25+.75*power,1.12-.2*power,side)
			if power>.45:snow(pos,int(6*power),34,1.4)
		"post":
			A.play("post",.45+.55*power,1.0,side)
			if power>.35:A.play("ooh",.9)
			kick(1.0+1.4*power,Vector2.RIGHT)
			burst(pos,5)
			roar=maxf(roar,.35)
		"hit":
			if power>=.72:
				A.play("hit_big",.8+.2*power,1.0,side)
				A.play("ooh",.75)
				roar=maxf(roar,.45)
			else:A.play("hit",.55+.5*power,1.1-.2*power,side)
			feel(g,pos,.35+.65*power,.07+.12*power)
			kick(1.0+3.0*power,Vector2.RIGHT.rotated(rng.randf_range(-.6,.6)))
			burst(pos+Vector2(0,-12),4+int(5*power))
			snow(pos,8+int(14*power),70,2.0)
		"save":
			A.play("save",.45+.55*power,1.0,side)
			if power>.5:
				A.play("ooh",.5+.4*power)
				kick(1.0+power,Vector2.RIGHT)
				feel(g,pos,.4,.06)
				roar=maxf(roar,.3+.2*power)
			snow(pos,5+int(6*power),45,1.3)
		"goal":goal(g,pos)
		"denied":
			A.play("whistle",.8)
			A.play("groan",.6)
		"deke":A.play("whoosh",.8,1.0,side)
		"stick":
			A.play("stick_break",.95,1.0,side)
			A.play("ooh",.6)
			for i in 9:add(pos,rng.randf_range(4,12),Vector2(rng.randf_range(-70,70),rng.randf_range(-30,30)),rng.randf_range(40,95),1.6,Color("9a5a34") if i%2 else Color("d79a5a"),2,0)
		"whistle":A.play("whistle_stop",.9)
		"faceoff":A.play("whistle",.75)
		"buzzer":A.play("buzzer",.85);roar=maxf(roar,.3)
		"final":
			A.play("buzzer",.95)
			A.play("cheer",1.0)
			roar=1.0
			confetti(g,int(g.score[1]>g.score[0]),70)
		"tick":A.play("tick",.7)
		"fever":A.play("fever",.9)
		"gloves":
			A.play("whistle",.6)
			A.play("cheer",.45)
			roar=maxf(roar,.7)
		"punch":
			A.play("punch",1.0)
			kick(1.8,Vector2.RIGHT)
			feel(g,pos,.55,.06,true)
		"block":A.play("save",.55,1.3)
		"miss":A.play("whoosh",.9)
		"knockout":
			A.play("hit_big",.9)
			A.play("cheer",.7)
			A.play("whistle_stop",.6)
			kick(3.0,Vector2.RIGHT)
			roar=maxf(roar,.85)

# Whose goal was it for the people holding the controls?
func favoured(team):
	for i in 4:
		if GameData.humans[i]==team:return true
	return team==0 and GameData.humans.max()<0

func goal(g,pos):
	var team=int(g.last_goal)
	var side=1 if pos.x>Ice.MID else 0
	var ours=favoured(team)
	AudioManager.play("horn",1.0 if ours or team==0 else .5)
	AudioManager.play("cheer" if ours or team==0 else "groan",1.0)
	AudioManager.play("net",1.0,1.0,1.0 if side else -1.0)
	lamp[side]=2.2
	net[side]=.7
	roar=1.0 if ours or team==0 else .55
	score_pop[team]=1.6
	kick(3.4,Vector2.RIGHT)
	for i in 4:AudioManager.rumble(i,.9 if GameData.humans[i]==team else .3,.35)
	confetti(g,team,46 if g.period!=5 else 20)
	snow(Vector2(Ice.LINE-8 if side==0 else Ice.WIDTH-Ice.LINE+8,pos.y),16,60,2.2)

# A buzz for the skaters who were in it.
func feel(g,pos,strength,seconds,fight=false):
	for p in g.players:
		if p.human<0:continue
		if fight:
			if p.human in g.rules.controls:AudioManager.rumble(p.human,strength,seconds)
		elif p.pos.distance_to(pos)<24:AudioManager.rumble(p.human,strength,seconds)

func kick(amount,direction):
	if GameData.config.reduce_shake:return
	if amount>=jolt:jolt_dir=direction
	jolt=minf(4.6,maxf(jolt,amount))

func shake():
	if jolt<.35 or GameData.config.reduce_shake:return Vector2i.ZERO
	var swing=sin(last*74.0)*jolt
	var lift=cos(last*59.0)*jolt*.45
	return Vector2i(roundi(jolt_dir.x*swing-jolt_dir.y*lift),roundi(jolt_dir.y*swing+jolt_dir.x*lift))

func burst(pos,size):
	bursts.append([pos,.13,size])
	if bursts.size()>5:bursts.pop_front()

func add(pos,z,vel,rise,life,colour,size=1,flutter=0):
	if bits.size()>=MAX_BITS:bits.pop_front()
	bits.append([pos.x,pos.y,z,vel.x,vel.y,rise,life,colour,size,flutter])

const SNOW=[Color("ffffff"),Color("dff3fc"),Color("a9d0e6"),Color("86b6d3")]
func snow(pos,count,speed,spread=1.0,drift=Vector2.ZERO):
	for i in count:
		var way=Vector2(rng.randf_range(-1,1)*spread,rng.randf_range(-.5,.5)*spread).limit_length(1.0)*speed+drift
		add(pos+Vector2(rng.randf_range(-3,3),rng.randf_range(-1,2)),1,way,rng.randf_range(18,62),rng.randf_range(.25,.6),SNOW[rng.randi_range(0,3)],1+int(rng.randf()<.35))

func confetti(g,team,count):
	var club=GameData.match_club(team)
	var tints=[Color(club.colors[0]).lightened(.15),Color(club.colors[1]),Color(club.colors[2]),Pixel.gold,Color("ffffff")]
	for i in count:
		add(Vector2(g.camera.left+rng.randf_range(4,Ice.VIEW-4),rng.randf_range(70,228)),rng.randf_range(90,230),Vector2(rng.randf_range(-12,12),0),rng.randf_range(-30,10),rng.randf_range(3.4,5.4),tints[rng.randi_range(0,4)],2,rng.randf_range(2.5,6))

# ---- Frame update ----------------------------------------------------------
func update(g):
	var dt=clampf(g.elapsed-last,0.0,.1) if last>=0 else 0.0
	last=g.elapsed
	prepare(g)
	if g.phase!=phase:
		if g.phase=="drop":
			bits=bits.filter(func(b):return b[9]==0)
			bursts.clear()
			motion.clear()
		phase=g.phase
	if dt<=0:return
	jolt=maxf(0,jolt-dt*(9.0+jolt*4.0))
	for i in 2:
		lamp[i]=maxf(0,lamp[i]-dt)
		net[i]=maxf(0,net[i]-dt)
		score_pop[i]=maxf(0,score_pop[i]-dt)
	for i in range(bursts.size()-1,-1,-1):
		bursts[i][1]-=dt
		if bursts[i][1]<=0:bursts.remove_at(i)
	for i in range(bits.size()-1,-1,-1):
		var b=bits[i]
		b[6]-=dt
		if b[6]<=0:bits.remove_at(i);continue
		if b[2]<=0 and b[9]>0:continue
		b[0]+=(b[3]+(sin(last*b[9]+i)*16 if b[9]>0 else 0.0))*dt
		b[1]+=b[4]*dt
		b[5]-=(46.0 if b[9]>0 else 190.0)*dt
		if b[9]>0:b[5]=maxf(b[5],-52.0)
		b[2]+=b[5]*dt
		if b[2]<=0:
			b[2]=0
			b[3]*=.2;b[4]*=.2;b[5]=0
	skaters(g,dt)
	building(g,dt)

# The crowd follows the puck: loudest around a net, late, and in a close game.
func building(g,dt):
	roar=maxf(0,roar-dt*.30)
	var level=.30
	if g.phase=="live":
		var depth=absf(g.puck.pos.x-Ice.MID)/Ice.GOAL
		level+=.22*smoothstep(.45,.95,depth)
		if absi(g.score[0]-g.score[1])<=1 and (g.period>=3) and g.clock<25:level+=.18
		if g.period>=4:level+=.10
	elif g.phase=="fight":level=.72
	elif g.phase in ["break","replay"]:level=.36
	AudioManager.set_crowd(maxf(level,roar))

func skaters(g,dt):
	if g.phase not in ["live","drop"]:return
	var turbo=g.phase=="live"
	for p in g.players:
		var key=p.team*8+p.slot
		var was=motion.get(key)
		if was==null or was[0].distance_to(p.pos)>34:
			motion[key]=[p.pos,Vector2.ZERO,0.0,0.0,0.0]
			continue
		var step=p.pos-was[0]
		if step==Vector2.ZERO and was[1]==Vector2.ZERO:continue
		var vel=step/dt
		# Guests see the ice twenty times a second; ease between those poses.
		vel=was[1].lerp(vel,minf(1.0,dt*14.0))
		var speed=vel.length()
		was[2]+=step.length()
		was[3]=maxf(0,was[3]-dt)
		if p.slot>0 and speed>38 and step.length()>.4:
			scratch(was[0],p.pos,vel/speed,was[2])
			var near=1.0 if p.human>=0 else .34
			if was[2]-was[4]>27:
				was[4]=was[2]
				AudioManager.play("skate",near*clampf(speed/150.0,.35,1.0),.92+speed/900.0,clampf((p.pos.x-g.camera.left-240)/240.0,-1,1))
			# Digging in against the way you are sliding throws snow off the blades.
			if turbo and was[3]<=0 and speed>78 and p.face.dot(vel/speed)<-.12:
				was[3]=.42
				AudioManager.play("stop",near*clampf(speed/140.0,.5,1.0),1.0,clampf((p.pos.x-g.camera.left-240)/240.0,-1,1))
				snow(p.pos+vel/speed*5,13 if p.human>=0 else 7,34,1.0,vel*.55)
			elif speed>112 and rng.randf()<dt*17:snow(p.pos-vel/speed*5,1,12,1.0,-vel*.12)
			if g.fever==p.team and rng.randf()<dt*13:
				add(p.pos+Vector2(rng.randf_range(-5,5),0),2,-vel*.08,rng.randf_range(24,55),.34,Pixel.gold if rng.randf()<.5 else Pixel.coral,2)
		was[0]=p.pos
		was[1]=vel

# ---- The ice sheet ---------------------------------------------------------
# The arena, badge and skate marks live in one opaque image that is copied to
# the screen in rows. That is cheaper than blending the arena in every frame.
func prepare(g):
	var infernal=GameData.infernal_match()
	var key="%s%d/%d"%["i" if infernal else "a",g.arena,int(GameData.sides[0])]
	if key!=base_key:
		base_key=key
		fresh=Image.create(Ice.WIDTH,270,false,Image.FORMAT_RGBA8)
		fresh.fill(Pixel.ink)
		var sheet=Pixel.images[("infernal_" if infernal else "")+"arena"+str(g.arena)]
		fresh.blend_rect(sheet,Rect2i(0,0,Ice.WIDTH,270),Vector2i.ZERO)
		var id=int(GameData.sides[0])
		var badge=Pixel.images.crests.get_region(Rect2i((id%8)*32,int(id/8)*32,32,32))
		badge.resize(48,48,Image.INTERPOLATE_NEAREST)
		for y in 48:
			for x in 48:
				var c=badge.get_pixel(x,y)
				c.a*=.36
				badge.set_pixel(x,y,c)
		fresh.blend_rect(badge,Rect2i(0,0,48,48),Vector2i(Ice.MID-24,122))
		base=null
	if base==null or base_period!=g.period:
		base=fresh.duplicate()
		base_period=g.period
		sweep=-1

func on_ice(x,y):
	var dx=x-clampf(x,46,Ice.WIDTH-46)
	var dy=y-clampf(y,87,206)
	return dx*dx+dy*dy<430

func scratch(from,to,way,travel):
	# Left blade, right blade: one edge bites per stride.
	var push=int(travel/15.0)%2
	var across=Vector2(-way.y,way.x)*(2.4 if push else -2.4)
	var count=clampi(int(ceil(from.distance_to(to))),1,6)
	# Each push cuts, lifts and cuts again, so tracks read as strokes, not lines.
	if fmod(travel,15.0)>8.5:return
	var depth=.055 if int(travel/30.0)%3 else -.0
	if depth==0:
		for i in count:
			var at=from.lerp(to,float(i)/count)+across+Vector2(0,1)
			if on_ice(int(at.x),int(at.y)):base.set_pixel(int(at.x),int(at.y),base.get_pixel(int(at.x),int(at.y)).lerp(Color.WHITE,.30))
		return
	for i in count:
		var at=from.lerp(to,float(i)/count)+across+Vector2(0,1)
		var x=int(at.x)
		var y=int(at.y)
		if not on_ice(x,y):continue
		var clean=fresh.get_pixel(x,y)
		base.set_pixel(x,y,base.get_pixel(x,y).lerp(clean.darkened(depth),.45))

# The resurfacer lays clean ice behind it during the intermission.
func resurface(x):
	var to=clampi(x,0,Ice.WIDTH)
	if to<=sweep:return
	var from=maxi(0,sweep)
	base.blit_rect(fresh,Rect2i(from,0,to-from,270),Vector2i(from,0))
	sweep=to

# ---- Drawing, in rink coordinates ------------------------------------------
func draw_ground(left):
	# Settled confetti lies under the skates.
	for b in bits:
		if b[2]<=0 and b[9]>0 and b[0]>left-2 and b[0]<left+Ice.VIEW:Pixel.box(b[0],b[1],2,1,b[7])

func draw_air(left):
	for b in bits:
		if b[0]<left-2 or b[0]>left+Ice.VIEW or (b[2]<=0 and b[9]>0):continue
		var y=b[1]-b[2]
		if y<20 or y>252:continue
		if b[9]>0 and int(last*9+b[0])%3==0:Pixel.box(b[0],y,1,2,b[7])
		else:Pixel.box(b[0],y,b[8],b[8] if b[9]==0 else 1,b[7])
	for s in bursts:
		if calm():continue
		var r=int(s[2]*(1.5-s[1]/.13))
		var x=int(s[0].x)
		var y=int(s[0].y)
		for d in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1),Vector2i(1,1),Vector2i(-1,-1),Vector2i(1,-1),Vector2i(-1,1)]:
			var reach=r if d.x==0 or d.y==0 else int(r*.7)
			for k in range(maxi(2,reach-3),reach+2):Pixel.box(x+d.x*k,y+d.y*k,2,2,Pixel.gold if k>reach-1 else Pixel.snow)

func draw_nets():
	for side in 2:
		if net[side]<=0:continue
		# The mesh billows out where the puck went in, then settles.
		var pull=roundi(absf(sin(net[side]*15.0))*net[side]*5.0)
		var x=NET_BOX.position.x if side==0 else Ice.WIDTH-NET_BOX.position.x-NET_BOX.size.x
		Pixel.frame.blit_rect(fresh,Rect2i(x,NET_BOX.position.y,NET_BOX.size.x,NET_BOX.size.y),Vector2i(x+(-pull if side==0 else pull),NET_BOX.position.y))

func draw_lamps():
	for side in 2:
		if lamp[side]<=0:continue
		var on=calm() or int(lamp[side]*7.0)%2==0
		if not on:continue
		if glow==null:
			glow=Image.create(72,72,false,Image.FORMAT_RGBA8)
			for y in 72:
				for x in 72:
					var d=Vector2(x-35.5,y-35.5).length()/36.0
					# Stepped rings keep the glow in the same pixel language as the rink.
					var a=floorf(maxf(0.0,1.0-d)*6.0)/6.0
					glow.set_pixel(x,y,Color(1.0,.16,.2,a*.62))
		var x=5 if side==0 else Ice.WIDTH-6
		Pixel.frame.blend_rect(glow,Rect2i(0,0,72,72),Vector2i(x-36,143-36))
		Pixel.box(x-3,140,6,6,Color("ffd6cf"))
		Pixel.box(x-2,141,4,4,Color("ff4a48"))

# How far up the fans are out of their seats this frame, and how fast they move.
func fan_rate():return 3.5+6.5*roar
func fan_bounce():return int(roar>.5 and int(last*8.0)%2==0)

func draw_cameras(g,left):
	if calm() or roar<.6:return
	for i in 3:
		var tick=int(last*11.0)+i*37
		var x=left+(tick*7919+i*211)%Ice.VIEW
		var y=22+(tick*104729)%17
		Pixel.box(x-1,y,3,1,Pixel.snow)
		Pixel.box(x,y-1,1,3,Pixel.snow)

# ---- Celebrations ----------------------------------------------------------
# Where to draw a skater while a goal is being enjoyed: [position, frame, flip, hop].
func pose(g,p):
	var plain=[p.pos,p.frame(),p.face.x<0,0]
	var scored=g.phase=="goal" or (g.phase=="attempt" and not g.attempts[(g.turn-1)%2].is_empty() and g.attempts[(g.turn-1)%2][-1]==1)
	if not scored or p.slot==0:return plain
	if p.team!=g.last_goal:
		return [p.pos,0 if p.stun<=0 else plain[1],plain[2],0]
	var hero=null
	if not g.goals.is_empty() and g.phase=="goal":
		for q in g.players:
			if q.team==p.team and q.slot>0 and int(q.data.number)==g.goals[-1].number:hero=q
	if hero==null:
		for q in g.players:
			if q.team==p.team and q.slot>0 and (hero==null or q.pos.distance_to(g.puck.pos)<hero.pos.distance_to(g.puck.pos)):hero=q
	var spent=clampf((g.GOAL_TIME-g.timer)/1.05,0,1)
	var goal_at=hero.pos
	if p!=hero:
		var angle=p.slot*1.31+.4
		goal_at=(hero.pos+Vector2(cos(angle)*19,sin(angle)*11)).clamp(Vector2(52,70),Vector2(Ice.WIDTH-52,224))
	var gap=goal_at-p.pos
	var reach=gap.limit_length(96)*(spent*spent*(3-2*spent))
	var there=p==hero or (gap-reach).length()<8
	var hop=absf(sin(last*9.0+p.slot))*4.0 if there else 0.0
	var frame=(3 if int(last*5.0+p.slot)%2 else 4) if there else [0,16,1,17,0,18,2,19][int(last*13.0+p.slot*3)%8]
	return [p.pos+reach,frame,gap.x<0 if absf(gap.x)>3 else plain[2],roundi(hop)]
