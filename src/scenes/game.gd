extends Node2D
const Ice=preload("res://src/scenes/ice.gd")
const Skater=preload("res://src/scenes/player.gd")
const Disc=preload("res://src/scenes/puck.gd")
const View=preload("res://src/scenes/rink.gd")
# Presentation timing, in seconds. None of it runs on the match clock.
const FACEOFF=1.15
const OPENING=2.7
const GOAL_TIME=1.75
const BREAK_TIME=6.0
# A replay keeps the build-up short, then plays the finish in slow motion.
const REPLAY_FRAMES=220
const SLOW_FRAMES=46
const SLOW_RATE=0.42
var fx=preload("res://src/scenes/fx.gd").new()
var view=View.new()
var net_codec=preload("res://src/scenes/net_state.gd").new()
var net_applied=-1
var camera=Ice.new()
var rules=preload("res://src/scenes/match_rules.gd").new()
var pad=preload("res://src/scenes/touch_pad.gd").new()
var players=[]
var puck=Disc.new()
var score=[0,0]
var stats=[[0,0,0],[0,0,0]]
var period=1
var clock=120.0
var phase="drop"
var timer=0.0
var paused=false:
	set(value):
		paused=value
		if not testing:
			AudioManager.set_match_paused(value)
			pad.clear()
			# A paused input is cancelled, not released into a shot on resume.
			# Guests render the host's snapshot; only authority changes charge.
			if value and not NetMatch.guest():
				for player in players:
					if player.human>=0:player.charge=0
var fever=-1
var streak=[0,0]
var tape=[]
var replay=0
var flash=0.0
var callout=""
var particles=[]
var attempts=[[],[]]
var turn=0
var last_goal=-1
var elapsed=0.0
var slow=0.0
var finished=false
var testing=false
var arena=0
var pause_idx=0
var infernal_token=""
var infernal_saved=false
var season_saved=true
# Recent things worth seeing or hearing: [serial, kind, x, y, strength].
var events=[]
var event_serial=0
var touches=[]
var goals=[]
var tally={}
var last_tick=0
var guest_slowmo=false
var guest_stars=[]

func emit(kind,pos,power=1.0):
	event_serial+=1
	events.append([event_serial,kind,pos.x,pos.y,clampf(power,0.0,1.0)])
	if events.size()>16:events.pop_front()
	fx.react(self,kind,pos,clampf(power,0.0,1.0))

func _ready():
	if not testing:AudioManager.enter_match()
	rules.setup()
	if not testing:fit_screen()
	arena=int(InfernalManager.active_match/4) if GameData.infernal_match() else GameData.home_rink(int(GameData.sides[0]))
	infernal_token=InfernalManager.active_token if GameData.infernal_match() else ""
	begin_period()
	if not testing:
		# The first face-off opens with the two clubs on screen.
		timer=FACEOFF+OPENING
		view.render(self)

# Touch controls sit outside the rink wherever the screen has room for them.
func fit_screen():
	get_window().content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND if InputManager.touch_enabled() else Window.CONTENT_SCALE_ASPECT_KEEP

# Follow P1 from keyboard to touch screen, or back, while controls are default.
func follow_device(e):
	if NetMatch.guest() and paused:return
	if e is InputEventScreenTouch and e.pressed and not InputManager.touch_enabled():
		if InputManager.follow("touch"):fit_screen();assign_keep()
	elif e is InputEventKey and e.pressed and InputManager.touch_enabled() and int(e.keycode) in GameData.bindings[0]:
		if InputManager.follow("keys1"):pad.clear();fit_screen();assign_keep()

func assign_keep():
	# Same skaters, new device: only fill the seat if it was empty.
	if not players.any(func(p):return p.human==0) and period!=5:assign()

func begin_period():
	clock=60.0*GameData.config.period_minutes if period<4 else 60.0
	rules.pulled=[false,false]
	faceoff()

func faceoff():
	camera.reset()
	replay=0
	tape.clear()
	particles.clear()
	puck=Disc.new()
	touches.clear()
	# Small neutral toss breaks deterministic first-player ties.
	puck.vel=Vector2(randf_range(-16,16),randf_range(-26,26))
	var energy={}
	for p in players:energy[Vector2i(p.team,int(p.data.id))]=p.stamina
	rules.sticks.clear()
	rules.start_line(self)
	if phase!="break":
		for p in players:p.stamina=energy.get(Vector2i(p.team,int(p.data.id)),1.0)
	phase="drop"
	timer=FACEOFF
	flash=0
	slow=0

func assign():
	for p in players:p.human=-1
	for i in 4:
		var t=GameData.humans[i]
		if t<0 or not InputManager.available(i):continue
		for p in players:
			if p.team==t and p.slot>0 and p.human<0:
				p.human=i
				break

func change(p,q):
	if p==q or q.human>=0 or q.slot==0 or p.team!=q.team:return
	q.human=p.human
	p.human=-1
	p.charge=0

func nearest(t,point,exclude=null,free_only=false):
	var best=null
	var d=INF
	for p in players:
		if p.team!=t or p.slot==0 or p==exclude or (free_only and p.human>=0):continue
		var dist=p.pos.distance_to(point)+p.stun*90+(600 if p.broken>0 else 0)
		if dist<d:best=p;d=dist
	return best

func spray(pos,kind,n):
	# Old sparks give way to new ones when a scrum throws up a lot at once.
	while particles.size()+n>120 and not particles.is_empty():particles.pop_front()
	for i in n:particles.append([pos,Vector2(randf_range(-65,65),randf_range(-80,26)),randf_range(.12,.44),kind])
func note(msg):
	flash=1.1
	callout=msg

func keeper_for(t):
	for p in players:
		if p.team==t and p.slot==0:return p
	return null

# Who has been on the puck, newest last. Goals and assists are read from this.
func touched(p):
	var id=int(p.data.id)
	if not touches.is_empty() and touches[-1][0]==p.team and touches[-1][1]==id:return
	touches.append([p.team,id,int(p.data.number),str(p.data.last_name)])
	if touches.size()>6:touches.pop_front()

# Personal totals: goals, assists, shots, hits, saves.
func credit(team,id,number,name,column):
	var key=Vector2i(team,id)
	if not tally.has(key):tally[key]=[0,0,0,0,0,number,name]
	tally[key][column]+=1

func credit_player(p,column):credit(p.team,int(p.data.id),int(p.data.number),str(p.data.last_name),column)

func log_goal(t):
	var scorer=null
	var helper=null
	for i in range(touches.size()-1,-1,-1):
		var q=touches[i]
		if scorer==null:
			if q[0]==t:scorer=q
		elif q[0]!=t:break
		elif q[1]!=scorer[1]:helper=q;break
	var length=60.0*GameData.config.period_minutes if period<4 else 60.0
	var kind=""
	if period==4:kind="OT"
	elif rules.pulled[1-t]:kind="EN"
	elif rules.advantage(t)>0:kind="PP"
	elif rules.advantage(t)<0:kind="SH"
	goals.append({"team":t,"period":period,"time":maxf(0,length-clock),"number":scorer[2] if scorer!=null else -1,"name":scorer[3] if scorer!=null else "",
		"helper_number":helper[2] if helper!=null else -1,"helper":helper[3] if helper!=null else "","kind":kind})
	if scorer!=null:credit(t,scorer[1],scorer[2],scorer[3],0)
	if helper!=null:credit(t,helper[1],helper[2],helper[3],1)

# The three best nights on the ice, as [team, number, name, line].
func stars():
	if NetMatch.guest():return guest_stars
	var ranked=[]
	for key in tally:
		var row=tally[key]
		var value=row[0]*3.0+row[1]*2.0+row[2]*.15+row[3]*.25+row[4]*.42
		# A share of the credit goes with the result.
		if key.x==int(score[1]>score[0]):value+=.75
		var line=[]
		if row[0]>0:line.append("%d G"%row[0])
		if row[1]>0:line.append("%d A"%row[1])
		if row[4]>0 and row[0]==0:line.append("%d SAVES"%row[4])
		if line.is_empty():line.append("%d HITS"%row[3] if row[3]>0 else "%d SHOTS"%row[2])
		ranked.append([value,key.x*100000+key.y,[key.x,row[5],row[6],"  ".join(line)]])
	ranked.sort_custom(func(a,b):return a[0]>b[0] if a[0]!=b[0] else a[1]<b[1])
	return ranked.slice(0,3).map(func(r):return r[2])

func aim_y(p):
	if absf(p.aim)<0.1:return 146+(9 if p.pos.y>=146 else -9)
	return 146.0+clampf(p.aim*19,-13,13)

func shoot(p,power,one=false):
	if puck.owner!=p or p.broken>0:return
	if period!=5 and power>=.85 and randf()<.022:
		rules.break_stick(self,p)
		return
	var y=aim_y(p)
	if p.human<0:
		var goalie=keeper_for(1-p.team)
		y=146.0 if goalie==null else 146+(10 if goalie.pos.y<=146 else -10)+randf_range(-1,1)*(10-GameData.difficulty*2)
	var direction=(Vector2(Ice.MID+Ice.GOAL*p.dir,y)-p.pos).normalized()
	puck.pos=p.pos+direction*minf(6,absf(Ice.MID+Ice.GOAL*p.dir-p.pos.x)-1)
	puck.release(p,direction*(222+p.data.stats.shot*0.8+power*150)*(1.17 if fever==p.team else 1.0)*(1.18 if p.data.get("god_shot",false) else 1.0))
	puck.shot_team=p.team
	touched(p)
	stats[p.team][0]+=1
	credit_player(p,2)
	p.swing=.21
	p.charge=0
	emit("shot",p.pos,power)
	if one:note("ONE TIMER!")
	spray(p.pos,1,5)

func pass_to(p,q):
	if q==null or puck.owner!=p or p.broken>0 or q.broken>0:return
	var speed=197+p.data.stats.passing
	var dest=q.pos+q.vel*minf(.32,p.pos.distance_to(q.pos)/speed)
	puck.pos=p.pos
	puck.release(p,(dest-p.pos).normalized()*speed,q)
	puck.pass_time=clampf(p.pos.distance_to(q.pos)/speed+.32,.85,1.8)
	p.swing=.13
	touched(p)
	emit("pass",p.pos,.6)
	if p.human>=0:change(p,q)

func check(p,challenge=false):
	if p.check>0 or puck.owner==p or period==5 or phase!="live":return
	p.check=.69
	var speed_in=p.vel.length()
	p.vel=p.face*187
	for q in players:
		if p.team==q.team or q.slot==0 or q.burst>0 or q.stun>0:continue
		if p.human<0 and puck.owner!=q:continue
		var diff=q.pos-p.pos
		if diff.length()>22 or diff.normalized().dot(p.face)<-.15:continue
		# How hard it looked and sounded: speed, size and a held Turbo.
		var weight=clampf((speed_in+maxf(0,-q.vel.dot(p.face))*.6)/260.0+(p.data.stats.checking-60)/170.0+(.22 if challenge else 0.0),.25,1.0)
		q.stun=.22+p.data.stats.checking*.003
		q.vel=diff.normalized()*145
		q.charge=0
		stats[p.team][1]+=1
		var had_puck=puck.owner==q
		if had_puck:puck.release(q,q.vel*1.3)
		slow=.115 if weight<.72 else .17
		spray(q.pos,0,10)
		credit_player(p,3)
		emit("hit",q.pos,weight)
		if weight>=.72:note("BIG HIT!")
		rules.on_hit(self,p,q,had_puck,challenge)
		return

# The teammate a pass would go to, given the stick. The rink marks the same one.
func pass_target(p,v):
	var target=null
	var best=-INF
	for q in players:
		if q==p or q.team!=p.team or q.slot==0 or q.broken>0:continue
		var value=(q.pos-p.pos).normalized().dot(v)*130-q.pos.distance_to(p.pos)-q.stun*60
		if value>best:best=value;target=q
	return target

func human(p,dt):
	var i=p.human
	var v=InputManager.move(i)
	p.skate(v,dt,InputManager.pressed(i,8),fever==p.team)
	if InputManager.tap(i,7) and p.cooldown<=0 and p.stamina>.18:
		p.vel=Vector2(p.dir*104,150*(signf(v.y) if absf(v.y)>.2 else (1 if p.pos.y<=146 else -1)))
		p.burst=.16
		p.cooldown=.78
		if not p.data.get("god_stamina",false):p.stamina-=.16
		spray(p.pos,0,5)
		emit("deke",p.pos,.6)
	if puck.owner==p:
		if InputManager.pressed(i,4) or InputManager.tap(i,4):p.charge=minf(1,p.charge+dt*1.8)
		elif p.charge>0:shoot(p,p.charge)
		if InputManager.tap(i,5) and period!=5:
			pass_to(p,pass_target(p,v))
	elif period!=5:
		if InputManager.tap(i,6):check(p,InputManager.pressed(i,8))
		if phase!="live":return
		if InputManager.tap(i,9) or InputManager.tap(i,5):
			var q=nearest(p.team,puck.pos,p,true)
			if q!=null:change(p,q)

func bot(p,dt):
	var goal=Vector2(Ice.MID+Ice.GOAL*p.dir,146)
	var target=puck.pos+puck.vel*.08
	var dist=p.pos.distance_to(goal)
	var d=GameData.difficulty
	var carrier=puck.owner
	if p.broken>0:
		target=Vector2(Ice.MID-138*p.dir,146+45*(1 if p.slot%2 else -1))
	elif carrier==p:
		target=goal+Vector2(0,17*sin(elapsed*4))
		if p.decision<=0:
			p.decision=.09+(.05*(2-d))
			if dist<79+d*9 or (period==5 and clock<1.2) or (period!=5 and rules.pulled[1-p.team] and dist<245):
				shoot(p,randf_range(.3,1))
			elif period<5:
				var q=nearest(p.team,goal,p)
				if q!=null and (q.pos.x-p.pos.x)*p.dir>30 and randf()<.25:pass_to(p,q)
	elif puck.receiver==p:
		target=puck.pos+puck.vel*minf(.25,p.pos.distance_to(puck.pos)/240)
	elif carrier!=null and carrier.team==p.team:
		# Wings stretch wide, defenders trail at the points, extra attacker crashes the net.
		var dx=[0,58,72,72,-99,-99,118][p.slot]
		var lane=[0,0,-57,57,-38,38,15][p.slot]
		target=Vector2(clampf(carrier.pos.x+dx*p.dir,68,Ice.WIDTH-68),146+lane)
	elif nearest(p.team,puck.pos)!=p:
		var depth=[0,.66,.59,.59,.32,.32,.81][p.slot]
		var lane=[0,0,-56,56,-29,29,18][p.slot]
		target=Vector2(lerpf(Ice.MID-Ice.KEEPER*p.dir,puck.pos.x,depth),clampf(146+lane+(puck.pos.y-146)*.24,73,219))
	elif carrier!=null and p.pos.distance_to(carrier.pos)<18 and randf()<dt*(.34+.24*d):check(p)
	var move=(target-p.pos).limit_length(9)/9
	p.skate(move*(.81+.09*d),dt,false,fever==p.team)

func keeper(p,dt):
	var gap=absf(puck.pos.x-p.pos.x)
	var y=clampf((puck.pos.y-146)*.63,-12,12)
	var dest=Vector2(Ice.MID-p.dir*(Ice.KEEPER+minf(5,gap*.04)),146+y)
	p.pos=p.pos.move_toward(dest,dt*(43+p.data.stats.positioning*.48)*(1.20 if p.data.get("god_goalie",false) else 1.0))
	if p.cooldown>0 or gap>12 or p.pos.distance_to(puck.pos)>11.85:return
	if puck.owner!=null and (puck.owner.team==p.team or puck.owner.burst>0):return
	if puck.vel.x*p.dir>0 and puck.owner==null:return
	p.cooldown=.18
	var chance=.795+p.data.stats.reflexes*.002
	if puck.shot_team>=0 and puck.passer!=null and puck.passer.human>=0:
		chance-=clampf((puck.vel.length()-310)/800,0,.16)
	if puck.vel.length()>230 and not p.data.get("god_goalie",false) and randf()>chance:return
	var saved=puck.shot_team==1-p.team
	var pace=clampf(puck.vel.length()/380.0,.2,1.0)
	if saved:
		stats[p.team][2]+=1
		credit_player(p,4)
	touched(p)
	p.swing=.25
	p.check=.45
	if puck.owner!=null:puck.owner.charge=0
	# A clean save sets up a breakout. Hard angled shots can still rebound.
	if period!=5 and randf()<.78:
		var outlet=null
		var space=-INF
		for mate in players:
			if mate.team!=p.team or mate.slot==0 or mate.broken>0:continue
			var rating=nearest(1-p.team,mate.pos).pos.distance_to(mate.pos)-mate.stun*80-absf(mate.pos.x-p.pos.x)*.12
			if rating>space:space=rating;outlet=mate
		if outlet!=null:
			var point=outlet.pos+outlet.vel*.14
			puck.pos=p.pos+Vector2(6*p.dir,0)
			puck.release(p,(point-p.pos).normalized()*280,outlet)
			puck.pass_time=1.35
		else:puck.release(p,Vector2(p.dir*180,45))
	else:
		puck.release(p,Vector2(p.dir*randf_range(155,216),randf_range(-142,142)))
	spray(p.pos,1,5)
	if saved:note("SAVE!")
	emit("save",p.pos,pace if saved else .2)
	if period==5:attempt(false)

func collect():
	if puck.owner!=null:return
	var best=null
	var radius=10.0
	for p in players:
		if p.slot==0 or p.broken>0 or p.stun>0 or (puck.passer==p and puck.lock>0):continue
		var dist=p.pos.distance_to(puck.pos)
		if dist>radius or (puck.vel.length()>215 and p!=puck.receiver):continue
		if dist<5.5+p.data.stats.puck_control*.033+(2 if p==puck.receiver else 0):best=p;radius=dist
	if best==null:return
	var q=best
	var one=puck.receiver==q and puck.passer.slot!=0 and (InputManager.pressed(q.human,4) if q.human>=0 else absf(q.pos.x-(Ice.MID+Ice.GOAL*q.dir))<150)
	var arrival=puck.vel.length()
	puck.carry(q)
	touched(q)
	if q.human<0 and period!=5:
		var candidate=null
		for p in players:
			if p.team==q.team and p.human>=0 and (candidate==null or p.pos.distance_to(q.pos)<candidate.pos.distance_to(q.pos)):candidate=p
		if candidate!=null:change(candidate,q)
	if one:shoot(q,1,true)
	else:emit("receive",q.pos,clampf(arrival/260.0,.3,1.0))

func action_step(dt):
	var used=[]
	for p in players:
		p.tick(dt)
		if p.slot==0:continue
		if p.stun>0:p.skate(Vector2.ZERO,dt,false,false)
		elif p.human>=0:
			if p.human not in used:
				used.append(p.human)
				human(p,dt)
		else:bot(p,dt)
		if phase!="live":return
		if p.vel.length()>135 and randf()<.24:spray(p.pos,0,1)
	for i in players.size():
		var p=players[i]
		if p.slot==0:continue
		for j in range(i):
			var q=players[j]
			if q.slot==0:continue
			var diff=p.pos-q.pos
			if diff.length()>=12:continue
			var push=(diff.normalized() if diff.length()>0 else Vector2.RIGHT)*(12-diff.length())*.5
			p.pos+=push
			q.pos-=push
			p.constrain()
			q.constrain()
			if p.team!=q.team and randf()<dt*.77:
				var owner=puck.owner
				if owner in [p,q] and owner.burst<=0:
					owner.charge=0
					puck.release(owner,Vector2(randf_range(-86,86),randf_range(-68,68)))
					note("LOOSE PUCK")
					emit("loose",owner.pos,.5)
	for p in players:
		if p.slot==0:keeper(p,dt)
		if phase!="live":return
	var result=puck.step(dt)
	for bump in puck.bumps:
		emit(bump[0],puck.pos,bump[1])
		if bump[0]=="post" and puck.shot_team>=0 and bump[1]>.45:note("OFF THE POST!")
	puck.bumps.clear()
	camera.follow(puck.pos.x,dt)
	if result>=0:
		remember()
		if period==5:attempt(result==turn%2)
		else:goal(result)
		return
	collect()
	if period!=5:remember()

func remember():
	var pose=[]
	for p in players:pose.append([p.pos,p.frame(),p.face.x<0,p.team,int(p.data.number),p.broken>0,p.human])
	tape.append([pose,puck.pos,camera.offset()])
	if tape.size()>REPLAY_FRAMES+40:tape.pop_front()

func goal(t):
	if phase!="live":return
	# Every goal is somebody's shot, even one that slid in off a pass or a hit.
	if puck.shot_team!=t:stats[t][0]+=1
	log_goal(t)
	score[t]+=1
	streak[t]+=1
	streak[1-t]=0
	var hot=fever
	fever=t if streak[t]>=3 else -1
	last_goal=t
	rules.goal(t)
	phase="goal"
	timer=GOAL_TIME
	slow=0
	emit("goal",puck.pos,1.0)
	if fever==t and hot!=t:emit("fever",puck.pos,1.0)
	spray(puck.pos,3,25)

func start_attempt():
	phase="drop"
	timer=1.0
	clock=7.0
	period=5
	rules.pulled=[false,false]
	rules.sticks.clear()
	fever=-1
	particles.clear()
	tape.clear()
	flash=0
	var t=turn%2
	camera.reset(1-2*t)
	players=[Skater.new(),Skater.new()]
	var shooters=rules.eligible(t,1)
	players[0].reset(t,1,shooters[int(turn/2)%shooters.size()])
	players[0].pos=Vector2(Ice.MID,146)
	var users=[]
	for i in 4:
		if GameData.humans[i]==t and InputManager.available(i):users.append(i)
	if users.size()>0:players[0].human=users[int(turn/2)%users.size()]
	players[1].reset(1-t,0,GameData.match_lineup(1-t,1)[0])
	puck=Disc.new()
	puck.carry(players[0])

func attempt(made):
	if phase!="live":return
	attempts[turn%2].append(int(made))
	turn+=1
	phase="attempt"
	timer=1.35
	last_goal=(turn-1)%2
	emit("goal" if made else "denied",puck.pos,1.0)

func next_attempt():
	var a=attempts[0].count(1)
	var b=attempts[1].count(1)
	var n=GameData.config.shootout_rounds
	if (turn<=2*n and (a>b+n-attempts[1].size() or b>a+n-attempts[0].size())) or (turn>=2*n and turn%2==0 and a!=b):
		score[0 if a>b else 1]+=1
		finish()
	else:start_attempt()

func finish():
	if finished:return
	finished=true
	phase="final"
	timer=.35
	touches.clear()
	if GameData.infernal_match():
		infernal_saved=InfernalManager.result(score[0],score[1],infernal_token)
	elif GameData.mode!="Exhibition":
		SeasonManager.record(score[0],score[1])
		season_saved=SeasonManager.advance()
	emit("final",Ice.CENTRE,1.0)

func tick(dt,skip=false):
	if paused:return
	elapsed+=dt
	flash=maxf(0,flash-dt)
	slow=maxf(0,slow-dt)
	timer-=dt
	for j in range(particles.size()-1,-1,-1):
		var part=particles[j]
		part[0]+=part[1]*dt
		part[1].y+=180*dt
		part[2]-=dt
		if part[2]<=0:particles.remove_at(j)
	match phase:
		"drop":
			if skip:timer=minf(timer,FACEOFF)
			if timer<=0:
				phase="live"
				emit("faceoff",Ice.CENTRE,.7)
		"offer":rules.offer_tick(self)
		"fight":rules.fight_tick(self,dt)
		"penalty","verdict","declined":
			if timer<=0:faceoff()
		"live":
			if slow>0:dt*=.36
			if period!=5:
				rules.tick_live(self,dt)
				for t in 2:
					if period==3 and clock<25 and score[t]+1==score[1-t] and not rules.pulled[t] and t not in GameData.humans and puck.owner!=null and puck.owner.team==t:
						rules.toggle_goalie(self,t)
			action_step(dt)
			if phase!="live":return
			clock=maxf(0,clock-dt)
			if clock<10 and clock>0 and ceili(clock)!=last_tick:
				last_tick=ceili(clock)
				if period!=5 or last_tick<4:emit("tick",puck.pos,.6)
			if clock<=0:
				if period==5:attempt(false)
				elif period==4:start_attempt()
				elif period==3 and score[0]!=score[1]:finish()
				else:
					phase="break"
					timer=BREAK_TIME
					emit("buzzer",Ice.CENTRE,1.0)
		"goal","replay":
			if skip or (phase=="replay" and timer<=0):
				if period==4:finish()
				else:faceoff()
			elif phase=="goal" and timer<=0:
				phase="replay"
				timer=replay_length(tape.size())
				replay=replay_frame(timer,tape.size())
			elif phase=="goal":settle_puck(dt)
			elif phase=="replay":replay=replay_frame(timer,tape.size())
		"break":
			if skip or timer<=0:period+=1;begin_period()
		"attempt":
			if timer<=0 or skip:next_attempt()

func replay_length(size):
	var n=mini(size,REPLAY_FRAMES)
	var finish_frames=mini(n,SLOW_FRAMES)
	return (n-finish_frames)/60.0+finish_frames/(60.0*SLOW_RATE)

func replay_frame(remaining,size):
	var finish_frames=mini(size,SLOW_FRAMES)
	var finish_time=finish_frames/(60.0*SLOW_RATE)
	var back=ceili(remaining*60.0*SLOW_RATE-.001) if remaining<=finish_time else finish_frames+ceili((remaining-finish_time)*60.0-.001)
	return clampi(size-back,maxi(0,size-REPLAY_FRAMES),maxi(0,size-1))

func replay_slow():return phase=="replay" and guest_slowmo if NetMatch.guest() else phase=="replay" and timer<=SLOW_FRAMES/(60.0*SLOW_RATE)

# Let a scoring shot finish in the back of the net, on the replay too.
func settle_puck(dt):
	var side=1 if puck.pos.x>Ice.MID else 0
	var line=Ice.LINE+2*Ice.GOAL*side
	if puck.owner!=null or absf(puck.pos.x-line)>22 or GOAL_TIME-timer>.35 or period==5:return
	var back=line-(1-2*side)*11.0
	puck.pos.x=move_toward(puck.pos.x,back,maxf(60.0,absf(puck.vel.x))*dt)
	puck.pos.y=clampf(puck.pos.y+puck.vel.y*dt*.3,134,158)
	puck.trail.clear()
	remember()

func _notification(what):
	if (what==NOTIFICATION_APPLICATION_FOCUS_OUT or (OS.has_feature("web") and what==NOTIFICATION_WM_WINDOW_FOCUS_OUT)) and not testing and not finished:
		if NetMatch.guest():
			pad.clear()
			if NetMatch.connected:NetMatch.queue_local(NetMatch.PAUSE_REQUEST)
		else:paused=true

func _exit_tree():
	if not testing:
		pad.clear()
		if InputManager.touch_enabled():get_window().content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP

func local_player_slot():return NetMatch.local_slot()

func touch_pause():
	if NetMatch.guest():
		NetMatch.queue_local(NetMatch.PAUSE_REQUEST);pad.clear()
	else:paused=true;pause_idx=0

func touch_resume():
	if NetMatch.guest():NetMatch.queue_local(NetMatch.RESUME_REQUEST)
	elif not NetMatch.playing or NetMatch.connected:paused=false

func touch_goalie():
	if NetMatch.guest():NetMatch.queue_local(10)
	else:rules.toggle_goalie(self,GameData.humans[0])

func guest_input(e):
	if NetMatch.status=="error" and e is InputEventScreenTouch and e.pressed:leave();return
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		if InputManager.touch_enabled():pad.handle(self,e)
		return
	var key=0
	if e is InputEventKey and e.pressed and not e.echo:key=e.keycode
	elif e is InputEventJoypadButton and e.pressed and InputManager.devices[0]==e.device:
		key={JOY_BUTTON_START:KEY_ESCAPE,JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN}.get(e.button_index,0)
	if e.is_action_pressed(InputManager.action(0,10)):NetMatch.queue_local(10)
	if NetMatch.status=="error":
		if key in [KEY_ENTER,KEY_ESCAPE,KEY_SPACE]:leave()
		return
	if finished:
		if key in [KEY_ENTER,KEY_ESCAPE,KEY_SPACE]:leave()
		return
	if key==KEY_ESCAPE:NetMatch.queue_local(NetMatch.RESUME_REQUEST if paused else NetMatch.PAUSE_REQUEST);return
	if paused:
		if key in [KEY_UP,KEY_DOWN,KEY_W,KEY_S]:pause_idx=1-pause_idx;AudioManager.ui("move")
		if key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:choose_pause()
	elif key in [KEY_ENTER,KEY_KP_ENTER] and phase in ["goal","replay","break","attempt"]:NetMatch.queue_local(12)

# The pause rows answer to a mouse as well as the keys.
func pause_mouse(e):
	var at=e.position-(pad.origin if InputManager.touch_enabled() else Vector2.ZERO)
	for i in 2:
		if not view.show.pause_row(i).has_point(at):continue
		if pause_idx!=i:pause_idx=i;AudioManager.ui("move")
		if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:choose_pause()

func choose_pause():
	if pause_idx==1:
		AudioManager.ui("back")
		leave()
	elif NetMatch.guest():NetMatch.queue_local(NetMatch.RESUME_REQUEST)
	elif not GameData.infernal_match() or InputManager.available(0):paused=false
	else:AudioManager.ui("deny")

func _input(e):
	if testing:return
	follow_device(e)
	if NetMatch.guest():guest_input(e);return
	if NetMatch.playing and NetMatch.status=="error":
		if e is InputEventKey and e.pressed and e.keycode in [KEY_ENTER,KEY_ESCAPE,KEY_SPACE]:leave()
		elif e is InputEventScreenTouch and e.pressed:leave()
		return
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		if InputManager.touch_enabled():pad.handle(self,e)
		return
	if e is InputEventKey and e.echo:return
	if e is InputEventMouse and paused:pause_mouse(e);return
	var key=e.keycode if e is InputEventKey and e.pressed else 0
	if e is InputEventJoypadButton and e.pressed:
		var slot=InputManager.devices.find(e.device)
		if slot<0 or (NetMatch.host() and slot!=0):return
		if GameData.humans[slot]<0:
			if e.button_index!=JOY_BUTTON_START or paused or finished:return
			key=KEY_F1+slot
		elif e.button_index==JOY_BUTTON_A and not paused and phase in ["goal","replay","break","attempt"]:
			tick(0,true)
			return
		else:key={JOY_BUTTON_START:KEY_ESCAPE,JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN}.get(e.button_index,0)
	if key==KEY_ESCAPE and not finished:
		if paused and GameData.infernal_match() and not InputManager.available(0):return
		paused=!paused;pause_idx=0;return
	if not paused and period!=5:
		for user in (1 if NetMatch.host() else 4):
			if e.is_action_pressed(InputManager.action(user,10)):
				rules.toggle_goalie(self,GameData.humans[user])
				return
	if finished and timer>=0:return
	if paused:
		if key in [KEY_UP,KEY_DOWN,KEY_W,KEY_S]:pause_idx=1-pause_idx;AudioManager.ui("move")
		if key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:choose_pause()
	elif finished and timer<0 and (key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_ESCAPE] or (e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT)):leave()
	elif e is InputEventKey and key in [KEY_ENTER,KEY_KP_ENTER] and phase in ["drop","goal","replay","break","attempt"]:tick(0,true)
	elif not NetMatch.playing and key in [KEY_F1,KEY_F2,KEY_F3,KEY_F4] and period!=5 and phase not in ["offer","fight","verdict"]:
		var idx=key-KEY_F1
		if InputManager.available(idx):
			var old=GameData.humans[idx]
			var new_side=(0 if old<0 else -1) if GameData.infernal_match() else (old+2)%3-1
			if GameData.infernal_match() and idx==0:return
			if GameData.humans.count(new_side)>=2 and new_side>=0:
				new_side=1 if not GameData.infernal_match() and new_side==0 and GameData.humans.count(1)<2 else -1
			GameData.humans[idx]=new_side
			assign()

func leave():
	if NetMatch.playing:
		NetMatch.close_room()
		get_tree().change_scene_to_file("res://src/scenes/network_menu.tscn")
		return
	# The completed fixture is already recorded in memory; retry the same
	# snapshot rather than advance a second time or silently drop the result.
	if finished and not season_saved:
		season_saved=GameData.save()
		if not season_saved:return
	if GameData.infernal_match():
		if finished and not infernal_saved:
			infernal_saved=InfernalManager.result(score[0],score[1],infernal_token)
			if not infernal_saved:return
		InfernalManager.return_to_hub=true
		SeasonManager.return_to_table=false
	else:SeasonManager.return_to_table=GameData.mode!="Exhibition"
	get_tree().change_scene_to_file("res://src/scenes/main_menu.tscn")

func _physics_process(dt):
	if testing:return
	if NetMatch.guest():
		if NetMatch.status=="error":
			if not paused:paused=true
			return
		if NetMatch.state_seq>net_applied and not NetMatch.latest.is_empty():
			if not net_codec.apply(self,NetMatch.latest):NetMatch.fail("Invalid match update");return
			net_applied=NetMatch.state_seq
		NetMatch.send_input(dt)
		InputManager.touch_taps.clear()
		return
	if NetMatch.host():
		if NetMatch.status=="error":
			if not paused:paused=true
			return
		if not NetMatch.remote_fresh():
			for player in players:
				if player.human==1:player.charge=0
			if not paused:paused=true
		else:
			# Consume both edges; a pause wins if they arrive in one tick.
			var request_pause=NetMatch.take_remote(NetMatch.PAUSE_REQUEST)
			var request_resume=NetMatch.take_remote(NetMatch.RESUME_REQUEST)
			if not finished and request_pause:
				for player in players:
					if player.human==1:player.charge=0
				NetMatch.remote_move=Vector2.ZERO
				NetMatch.remote_down.clear()
				NetMatch.remote_taps.clear()
				if not paused:paused=true;pause_idx=0
			elif not finished and request_resume and paused:
				paused=false;pause_idx=0
		if NetMatch.remote_fresh() and NetMatch.take_remote(10):rules.toggle_goalie(self,GameData.humans[1])
	for p in players:
		if p.human>=0 and not InputManager.available(p.human):
			if not (GameData.infernal_match() and p.human==0):GameData.humans[p.human]=-1
			else:paused=true
			p.human=-1
			p.charge=0
	# Reconnect a campaign P1 to a free existing home skater; the assigned
	# home seat was retained on disconnect. Other users can rejoin via Start/F keys.
	if GameData.infernal_match() and period!=5 and GameData.humans[0]==0 and InputManager.available(0) and not players.any(func(p):return p.human==0):
		for p in players:
			if p.team==0 and p.slot>0 and p.human<0:p.human=0;break
	var skip=NetMatch.host() and NetMatch.take_remote(12)
	for i in 4:skip=skip or (GameData.humans[i]>=0 and InputManager.tap(i,4))
	# Still mashing Shoot as it went in? Let the goal land before it can be skipped.
	if phase=="goal" and timer>GOAL_TIME-.5:skip=false
	tick(dt,skip)
	if NetMatch.host():
		NetMatch.remote_taps.clear()
		NetMatch.send_snapshot(dt,self)
	InputManager.touch_taps.clear()

var web_state=""
var web_phase=""
func _process(_dt):
	if OS.has_feature("web"):
		if web_phase!=phase:
			web_phase=phase
			JavaScriptBridge.get_interface("window").hockeyPhase=web_phase
		var current_state = ("menu" if paused or finished else "play")
		if current_state!=web_state:
			web_state=current_state
			JavaScriptBridge.get_interface("window").hockeyState=web_state
	if not testing:view.render(self)

func _draw():
	# Impact shake moves the ice under a steady scoreboard, inside the rink view.
	var offset=Vector2.ZERO
	if InputManager.touch_enabled():
		pad.layout(get_viewport_rect().size)
		pad.background(self)
		offset+=pad.origin
	draw_texture(Pixel.texture,offset)
	if InputManager.touch_enabled():pad.paint(self)
