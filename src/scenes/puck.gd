extends RefCounted
const Ice=preload("res://src/scenes/ice.gd")
var pos=Ice.CENTRE
var vel=Vector2.ZERO
var owner=null
var receiver=null
var lock=0.0
var passer=null
var pass_time=0.0
var trail=[]
var shot_team=-1
# What the puck struck this step, as [kind, strength]. The match turns it into sound.
var bumps=[]
func release(who,velocity,target=null):
	shot_team=-1
	owner=null
	passer=who
	receiver=target
	lock=0.17
	pass_time=0.85 if target!=null else 0.0
	vel=velocity
func carry(skater):
	shot_team=-1
	owner=skater
	vel=Vector2.ZERO
	receiver=null
	trail.clear()
	pos=(skater.pos+skater.face*7+Vector2(0,2)).clamp(Ice.CARRY_MIN,Ice.CARRY_MAX)
func step(dt):
	lock=maxf(0,lock-dt)
	pass_time=maxf(0,pass_time-dt)
	if pass_time<=0:receiver=null
	if owner!=null:
		carry(owner)
		return -1
	trail.append(pos)
	if trail.size()>5:trail.pop_front()
	# Send a dead puck out of the narrow channel behind a net.
	if (pos.x<Ice.CARRY_MIN.x or pos.x>Ice.CARRY_MAX.x) and absf(pos.y-146)<24 and vel.length()<60:
		vel.y=100 if pos.y>=146 else -100
	var old=pos
	pos+=vel*dt
	vel*=pow(0.67,dt)
	for side in 2:
		var x=Ice.LINE+2*Ice.GOAL*side
		var d=1-2*side
		if (old.x-x)*d>=0 and (pos.x-x)*d<0:
			var y=lerpf(old.y,pos.y,(x-old.x)/(pos.x-old.x))
			if absf(y-146)<15:return 1-side
			if absf(y-146)<20:
				if absf(vel.x)>70:bumps.append(["post",clampf(vel.length()/380.0,.2,1.0)])
				pos.x=x+3*d
				vel.x*=-0.74
		if (pos.x-x)*d<0 and absf(pos.y-146)<19:
			if absf(old.y-146)>=19:
				pos.y=146+signf(old.y-146)*19
				vel.y*=-0.76
			elif (pos.x-x)*d > -14:
				pos.x=x-14*d
				vel.x=-d*absf(vel.x)*0.75
	var center=pos.clamp(Vector2(43,84),Vector2(Ice.WIDTH-43,209))
	var r=pos-center
	if r.length()>26:
		pos=center+r.normalized()*26
		if vel.dot(r)>0:
			if vel.length()>60:bumps.append(["board",clampf(vel.length()/330.0,.15,1.0)])
			vel=vel.bounce(r.normalized())*0.83
			receiver=null
	return -1
