extends RefCounted
const Ice=preload("res://src/scenes/ice.gd")
var pos=Vector2.ZERO
var vel=Vector2.ZERO
var face=Vector2.RIGHT
var team=0
var dir=1
var slot=0
var human=-1
var data={}
var stamina=1.0
var stun=0.0
var check=0.0
var burst=0.0
var cooldown=0.0
var charge=0.0
var swing=0.0
var stride=0.0
var aim=0.0
var decision=0.0
var broken=0.0
var network_pose=-1
func reset(t,i,entry):
	team=t
	dir=1-2*t
	slot=i
	data=entry
	face=Vector2(dir,0)
	pos=Vector2(Ice.MID-dir*[Ice.KEEPER,14,68,68,162,162,106][i],[146,146,91,201,110,182,146][i])
	vel=Vector2.ZERO
	stun=0.0
	check=0.0
	burst=0.0
	charge=0.0
	cooldown=0.0
	swing=0.0
	decision=0.0
	aim=0.0
	human=-1
func tick(dt):
	if data.get("god_stamina",false):stamina=1.0
	for k in ["stun","check","burst","cooldown","swing","decision","broken"]:set(k,maxf(0,get(k)-dt))
func skate(v,dt,turbo,fever):
	if stun>0:
		vel=vel.move_toward(Vector2.ZERO,275*dt)
	else:
		var speeding=turbo and (stamina>0.02 or data.get("god_stamina",false)) and v.length()>0.2
		stamina=1.0 if data.get("god_stamina",false) else clampf(stamina+dt*(-0.41 if speeding else (0.0 if turbo else 0.24)),0,1)
		var speed=(76+data.stats.speed*0.53)*(1.36 if speeding else 1.0)*(1.19 if fever else 1.0)*(1.20 if data.get("god_speed",false) else 1.0)
		if v.length()>0.15:
			face=v.normalized()
			aim=face.y
		if burst<=0 and check<0.55:vel=vel.move_toward(v*speed,dt*(550 if v.length()>0 else 295))
	pos+=vel*dt
	stride+=vel.length()*dt/10.0
	constrain()
func constrain():
	var center=pos.clamp(Vector2(44,84),Vector2(Ice.WIDTH-44,208))
	pos=center+(pos-center).limit_length(22)
	if absf(pos.y-146)<23:pos.x=clampf(pos.x,48,Ice.WIDTH-48)
func frame():
	if network_pose>=0:return network_pose
	if slot==0:return 8 if swing>0 else (9 if check>0 else 7)
	if stun>0:return 6
	if swing>0:return 4
	if charge>0.12:return 3
	if burst>0 or check>0.55:return 5
	var step=[0,1,0,2][int(stride)%4] if vel.length()>12 else 0
	if absf(face.y)>0.86:return (10 if face.y>0 else 13)+step
	return [0,16,1,17,0,18,2,19][int(stride*2)%8] if vel.length()>12 else 0
