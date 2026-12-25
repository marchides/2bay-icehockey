extends Node
var schedule=[]
var table=[]
var stage=""
var clubs=[]
var index=0
var round_start=0
var champion=-1
var size_limit=16
var power=[]
var cup=false
var managed=[]
var return_to_table=false

func _ready():
	for roster in GameData.rosters:
		var total=0.0
		for p in roster:
			for stat in p.stats.values():total+=stat
		power.append(total/27.0)

func fixture(a,b):
	schedule.append([a,b,-1,-1])

func start(ids,quick=false):
	managed=ids.duplicate()
	cup=quick
	index=0
	round_start=0
	champion=-1
	table.clear()
	schedule.clear()
	clubs=range(GameData.clubs.size())
	size_limit=GameData.config.finals_size
	for i in GameData.clubs.size():table.append([0,0,0,0])
	if cup:
		clubs.shuffle()
		for t in ids:clubs.erase(t)
		clubs=ids+clubs.slice(0,16-ids.size())
		clubs.shuffle()
		bracket()
	else:
		stage="Season"
		# A directed cycle adds one home and one away fixture for each club.
		# Local cycles plus a shuffled league cycle keep all club counts exact.
		var groups=[]
		for a in GameData.areas:
			var group=clubs.filter(func(i):return GameData.clubs[i].area==a)
			group.shuffle()
			groups.append(group)
		for d in range(1,int(GameData.config.season_length/2)):
			for group in groups:
				var stride=1+(d-1)%(group.size()-1)
				for j in group.size():fixture(group[j],group[(j+stride)%group.size()])
		var tour=clubs.duplicate()
		tour.shuffle()
		for j in tour.size():fixture(tour[j],tour[(j+1)%tour.size()])
		schedule.shuffle()
	advance()

func ranked(area=""):
	var ids=range(table.size()).filter(func(i):return area=="" or GameData.clubs[i].area==area)
	ids.sort_custom(func(a,b):
		var x=table[a]
		var y=table[b]
		if x[0]!=y[0]:return x[0]>y[0]
		if x[2]-x[3]!=y[2]-y[3]:return x[2]-x[3]>y[2]-y[3]
		if x[2]!=y[2]:return x[2]>y[2]
		return a<b)
	return ids

func qualifiers():
	var result=[]
	for area in GameData.areas:result.append(ranked(area)[0])
	var order=ranked()
	for t in order:
		if result.size()>=size_limit:break
		if not t in result:result.append(t)
	return order.filter(func(i):return i in result)

func bracket():
	round_start=schedule.size()
	stage={16:"Round of 16",8:"Quarterfinals",4:"Semifinals",2:"Grand final"}[clubs.size()]
	for j in int(clubs.size()/2):fixture(clubs[j],clubs[-1-j])

func record(a,b):
	if index>=schedule.size() or a==b or mini(a,b)<0:return
	var f=schedule[index]
	if f[2]>=0:return
	f[2]=a
	f[3]=b
	if stage=="Season":
		for j in 2:
			var row=table[f[j]]
			row[0]+=int(f[2+j]>f[3-j])
			row[1]+=1
			row[2]+=f[2+j]
			row[3]+=f[3-j]
	index+=1

func simulate():
	var f=schedule[index]
	var diff=(power[f[0]]-power[f[1]])*0.008
	var a=0
	var b=0
	for j in 10:
		a+=int(randf()<0.30+diff)
		b+=int(randf()<0.28-diff)
	if a==b:
		if randf()<0.5+diff:a+=1
		else:b+=1
	record(a,b)

func advance():
	while champion<0:
		if index==schedule.size():
			if stage=="Season":clubs=qualifiers()
			else:
				clubs=[]
				for j in range(round_start,index):
					var f=schedule[j]
					clubs.append(f[0] if f[2]>f[3] else f[1])
			if clubs.size()==1:
				champion=clubs[0]
				stage="Champion"
				break
			bracket()
		var f=schedule[index]
		if f[0] in managed or f[1] in managed:break
		simulate()
	if not cup:
		GameData.season={"fixtures":schedule.duplicate(true),"table":table.duplicate(true),"stage":stage,"managed":managed.duplicate(),"index":index,"start":round_start,"winner":champion,"size":size_limit}
		return GameData.save()
	return true

func whole(v,low,high):
	return (v is int or v is float) and v>=low and v<=high and int(v)==v

func resume_season():
	var s=GameData.season
	if not s.has_all(["fixtures","table","stage","managed","index","start","winner","size"]):return false
	if not s.fixtures is Array or not s.table is Array or not s.table.size() in [53,GameData.clubs.size()] or not s.managed is Array:return false
	var saved_club_count=s.table.size()
	if s.managed.size()<1 or s.managed.size()>4 or (s.size!=8 and s.size!=16):return false
	for id in s.managed:
		if not whole(id,0,saved_club_count-1) or s.managed.count(id)!=1:return false
	if not whole(s.index,0,s.fixtures.size()) or not whole(s.start,0,s.index) or not whole(s.winner,-1,saved_club_count-1):return false
	if s.stage=="Champion":
		if s.winner<0 or s.index!=s.fixtures.size() or s.index-s.start!=1:return false
	else:
		if s.winner!=-1 or s.index>=s.fixtures.size():return false
		if s.stage=="Season":
			if s.start!=0 or s.fixtures.size()%saved_club_count!=0 or not whole(s.fixtures.size()/saved_club_count,4,11):return false
		else:
			var stages={"Round of 16":8,"Quarterfinals":4,"Semifinals":2,"Grand final":1}
			if not s.stage is String or not s.stage in stages or s.fixtures.size()-s.start!=stages[s.stage]:return false
	for row in s.table:
		if not row is Array or row.size()!=4:return false
		for n in row:
			if not whole(n,0,99999):return false
		if row[0]>row[1] or row[1]>22:return false
	for j in s.fixtures.size():
		var f=s.fixtures[j]
		if not f is Array or f.size()!=4 or not whole(f[0],0,saved_club_count-1) or not whole(f[1],0,saved_club_count-1) or f[0]==f[1]:return false
		if j<s.index:
			if not whole(f[2],0,9999) or not whole(f[3],0,9999) or f[2]==f[3]:return false
		elif f[2]!=-1 or f[3]!=-1:return false
	schedule=s.fixtures.duplicate(true)
	table=s.table.duplicate(true)
	for rows in [schedule,table]:
		for row in rows:
			for j in row.size():row[j]=int(row[j])
	stage=s.stage
	managed=s.managed.map(func(v):return int(v))
	index=int(s.index)
	round_start=int(s.start)
	champion=int(s.winner)
	size_limit=int(s.size)
	cup=false
	GameData.mode="Season"
	return true
