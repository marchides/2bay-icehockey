extends RefCounted
const Ice=preload("res://src/scenes/ice.gd")

# Durations use live hockey seconds. Whistles, replays and fights stop the clock.
const MINOR=20.0
const MAJOR=30.0
const OFFER=2.0
const BOUT=8.0
const STICK_DELAY=4.0
# Last names no rostered player has, so a call-up never doubles a teammate.
# Each one is used in at least three Australian shows or films (tools/player-names).
const RESERVES=["Bishop","Brennan","Brooks","Hamilton","Logan","Gallagher","Duncan","Barrett","Curtis","Novak","Riley","Bryant"]
var size=5
var squads=[[],[]]
var pulled=[false,false]
var box=[[],[]]
var injured=[[],[]]
var penalty_count=[0,0]
var power_goals=[0,0]
var heat=0
var cooldown=0.0
var reason=""
var offender=""
var sticks=[]
var fighters=[]
var controls=[-1,-1]
var shoot_held=[false,false]
var health=[100,100]
var guarding=[false,false]
var swing=[0.0,0.0]
var dodge=[0.0,0.0]
var evade_wait=[0.0,0.0]
var next_punch=[0.0,0.0]
var ai_guard=[0.0,0.0]
var initial_foul=""
var extra_foul=""
var loser=-1
var bout_count=0
var breaks=0

func setup():
	size=GameData.config.skaters
	for t in 2:
		squads[t]=GameData.match_lineup(t,1)
		add_reserve(t)

# Keep a unique shirt and identity even when multiple injuries require call-ups.
func add_reserve(t):
	var team=squads[t]
	var serial=team.size()-6
	var number=90
	var taken=team.map(func(q):return int(q.number))
	while number in taken:number=posmod(number-1,100)
	var name=RESERVES[(GameData.match_id(t)*5+serial)%RESERVES.size()]
	var entry=team[1+serial%5].duplicate(true)
	entry.id=-1-serial
	entry.number=number
	entry.first_name="Reserve"
	entry.last_name=name
	entry.position="C"
	for k in entry.stats:
		var buff={"speed":"god_speed","shot":"god_shot","passing":"god_skill","puck_control":"god_skill","checking":"god_checking"}.get(k,"")
		if not entry.get(buff,false):entry.stats[k]=maxi(50,int(entry.stats[k])-7)
	team.append(entry)

func banned(t,entry):
	if entry.id in injured[t]:return true
	for item in box[t]:
		if item.entry.id==entry.id:return true
	return false

func eligible(t,period):
	var available=[]
	for i in 5:
		var j=1+posmod(i+(period-1 if size==3 else 0),5)
		var entry=squads[t][j]
		if not banned(t,entry):available.append(entry)
	for j in range(6,squads[t].size()):
		var entry=squads[t][j]
		if not banned(t,entry):available.append(entry)
	while available.size()<size+1-box[t].size():
		add_reserve(t)
		available.append(squads[t].back())
	return available

func count(t):
	return size-box[t].size()+int(pulled[t])

func advantage(t):
	return box[1-t].size()-box[t].size()

func capacity(t):
	return box[t].size()<(2 if size==5 else 1)

func start_line(g):
	g.players.clear()
	for t in 2:
		var line=eligible(t,g.period)
		if not pulled[t]:
			var goalie=g.Skater.new()
			goalie.reset(t,0,squads[t][0])
			g.players.append(goalie)
		for i in count(t):
			var p=g.Skater.new()
			p.reset(t,i+1,line[i])
			g.players.append(p)
	g.assign()

func add_skater(g,t):
	var available=eligible(t,g.period)
	var used=[]
	var slots=[]
	for p in g.players:
		if p.team==t:
			used.append(p.data.id)
			slots.append(p.slot)
	var slot=1
	while slot in slots:slot+=1
	for entry in available:
		if entry.id in used:continue
		var p=g.Skater.new()
		p.reset(t,slot,entry)
		p.pos=Vector2(Ice.MID-85*p.dir,65)
		g.players.append(p)
		return

func toggle_goalie(g,t):
	if t<0 or t>1 or g.period==5 or g.paused or g.phase not in ["live","drop"]:return false
	if not pulled[t]:
		var keeper=g.keeper_for(t)
		if keeper==null:return false
		g.players.erase(keeper)
		pulled[t]=true
		add_skater(g,t)
	else:
		# Take a skater off the puck, preferring an unassigned player.
		var leave=null
		for p in g.players:
			if p.team!=t or p==g.puck.owner:continue
			if leave==null or p.human<0:leave=p
		if leave==null:return false
		if g.puck.receiver==leave:g.puck.receiver=null
		g.players.erase(leave)
		pulled[t]=false
		var goalie=g.Skater.new()
		goalie.reset(t,0,squads[t][0])
		g.players.append(goalie)
		if leave.human>=0:g.assign()
	g.note(("HOME" if t==0 else "AWAY")+(" NET EMPTY" if pulled[t] else " GOALIE BACK"))
	return true

func tick_live(g,dt):
	cooldown=maxf(0,cooldown-dt)
	for stick in sticks:stick.life-=dt
	sticks=sticks.filter(func(s):return s.life>0)
	for t in 2:
		for item in box[t].duplicate():
			item.time=maxf(0,item.time-dt)
			if item.time<=0:
				box[t].erase(item)
				add_skater(g,t)
				g.note(("HOME" if t==0 else "AWAY")+" +1 SKATER")

func goal(t):
	if advantage(t)>0:
		power_goals[t]+=1
		for item in box[1-t]:
			if item.minor:
				box[1-t].erase(item)
				break
	pulled=[false,false]

func send_off(p,call,minor):
	var t=p.team
	box[t].append({"entry":p.data,"reason":call,"minor":minor,"time":MINOR if minor else MAJOR})
	penalty_count[t]+=1

func penalty(g,p,call):
	if not capacity(p.team):return
	send_off(p,call,true)
	reason=call
	offender=describe(p)
	g.phase="penalty"
	g.timer=2.1
	g.flash=0
	g.emit("whistle",p.pos,1.0)

func describe(p):
	return "%s #%02d %s"%[("HOME" if p.team==0 else "AWAY"),int(p.data.number),p.data.last_name.left(12)]

func break_stick(g,p):
	if g.period==5 or p.broken>0 or p.slot==0:return
	p.broken=STICK_DELAY
	p.charge=0
	if g.puck.owner==p:g.puck.release(p,p.face*62)
	if g.puck.receiver==p:g.puck.receiver=null
	sticks.append({"pos":p.pos+p.face*8,"life":STICK_DELAY})
	breaks+=1
	g.note("STICK BROKE  #%02d"%int(p.data.number))
	g.spray(p.pos,2,7)
	g.emit("stick",p.pos,.9)

func on_hit(g,p,q,had_puck,challenge):
	if g.period==5:return
	heat+=1
	var foul=""
	if not had_puck and g.puck.pos.distance_to(q.pos)>28:
		foul="INTERFERENCE"
	elif (q.pos.y<76 and p.face.y<-.35) or (q.pos.y>217 and p.face.y>.35) or (q.pos.x<48 and p.face.x<-.35) or (q.pos.x>Ice.WIDTH-48 and p.face.x>.35):
		foul="BOARDING"
	elif had_puck and p.face.dot(q.face)>.75 and randf()<.10:
		foul="FROM BEHIND"
	if cooldown<=0 and capacity(0) and capacity(1) and (challenge or heat>=(9 if bout_count==0 else 32)):
		offer(g,p,q,foul)
	elif not foul.is_empty() and capacity(p.team):penalty(g,p,foul)
	elif randf()<.019:break_stick(g,q)

func offer(g,p,q,foul=""):
	if g.period==5 or g.phase!="live" or not capacity(0) or not capacity(1):return
	fighters=[p,q]
	controls=[p.human,q.human]
	for i in 2:
		if controls[i]<0:
			for user in 4:
				if GameData.humans[user]==fighters[i].team and InputManager.available(user):
					controls[i]=user
					break
		shoot_held[i]=controls[i]>=0 and InputManager.pressed(controls[i],4)
		fighters[i].charge=0
	initial_foul=foul
	g.phase="offer"
	g.timer=OFFER
	g.slow=0
	g.flash=0
	heat=0
	cooldown=40.0
	g.emit("gloves",(p.pos+q.pos)*.5,1.0)

func offer_tick(g):
	# Only a fresh Shoot press after the hit declines. A held charge is harmless.
	for i in 2:
		var user=controls[i]
		if user<0:continue
		var down=InputManager.pressed(user,4)
		var fresh=not shoot_held[i] and (down or InputManager.tap(user,4))
		shoot_held[i]=down
		if fresh:
			if initial_foul!="":penalty(g,fighters[0],initial_foul)
			else:
				g.phase="declined"
				g.timer=.8
			return
	if g.timer>0:return
	g.phase="fight"
	g.timer=BOUT
	health=[100,100]
	guarding=[false,false]
	swing=[0.0,0.0]
	dodge=[0.0,0.0]
	evade_wait=[0.0,0.0]
	next_punch=[.3,.3]
	ai_guard=[0.0,0.0]
	bout_count+=1

func fight_tick(g,dt):
	var hits=[false,false]
	for i in 2:
		swing[i]=maxf(0,swing[i]-dt)
		dodge[i]=maxf(0,dodge[i]-dt)
		evade_wait[i]=maxf(0,evade_wait[i]-dt)
		next_punch[i]-=dt
		var user=controls[i]
		if user<0 or not InputManager.available(user):
			ai_guard[i]-=dt
			if next_punch[i]<=0:
				hits[i]=true
				next_punch[i]=randf_range(.62,1.10)-GameData.difficulty*.06
				ai_guard[i]=randf_range(.25,.64)
			guarding[i]=ai_guard[i]>0 and swing[i]<=0 and not hits[i]
		else:
			if InputManager.tap(user,7) and evade_wait[i]<=0:
				dodge[i]=.26
				evade_wait[i]=1.05
			guarding[i]=InputManager.pressed(user,5) and swing[i]<=0
			if not guarding[i] and dodge[i]<=0 and next_punch[i]<=0 and (InputManager.tap(user,4) or InputManager.tap(user,6)):
				hits[i]=true
				next_punch[i]=.39
	for i in 2:
		if not hits[i]:continue
		swing[i]=.20
		var other=1-i
		if dodge[other]>0:
			g.emit("miss",fighters[other].pos,.5)
			continue
		var strength=12+int(fighters[i].data.stats.checking/15)
		health[other]=maxi(0,health[other]-(3 if guarding[other] else strength))
		g.emit("block" if guarding[other] else "punch",fighters[other].pos,.8)
	if g.timer<=0 or health.min()<=0:
		var defeated=0 if health[0]<health[1] else 1
		if health[0]==health[1]:
			var rating=func(p):return p.data.stats.checking+p.stamina*20
			defeated=0 if rating.call(fighters[0])<rating.call(fighters[1]) else 1
		resolve(g,defeated)

func resolve(g,defeated):
	if g.phase!="fight":return
	loser=defeated
	for p in fighters:send_off(p,"FIGHTING",false)
	var hurt=fighters[loser]
	injured[hurt.team].append(hurt.data.id)
	# Dropping the gloves does not wipe out the hit that started it.
	extra_foul=""
	if initial_foul!="" and capacity(fighters[0].team):
		send_off(fighters[0],initial_foul,true)
		extra_foul=initial_foul
	g.phase="verdict"
	g.timer=2.8
	g.emit("knockout",hurt.pos,1.0)
