extends Control
const CODE_KEYS="ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
const CLUB_PAGE_SIZE=7
const CLUB_PREV=-1
const CLUB_NEXT=-2
const CLUB_BACK=-3
var page="main"
var selected=0
var home=27
var away=1
var coop=false
var club_slot=0
var club_selected=0
var room_input=""
var buttons=[]
var notice=""
var web_state=""

func _ready():
	home=int(GameData.sides[0]);away=int(GameData.sides[1])
	if home==away:away=(home+1)%GameData.CLUB_COUNT
	NetMatch.changed.connect(render)
	AudioManager.enter_menu()
	render()

func _process(_dt):
	if OS.has_feature("web"):
		var state="network_"+page
		if state!=web_state:
			web_state=state;JavaScriptBridge.get_interface("window").hockeyState=state

func _draw():draw_texture(Pixel.texture,Vector2.ZERO)

func go(next,index=0):
	if next!=page:AudioManager.ui("ok")
	page=next;selected=index;notice="";render()

func back():
	AudioManager.ui("back")
	match page:
		"main":NetMatch.close_room();get_tree().change_scene_to_file("res://src/scenes/main_menu.tscn")
		"clubs":go("host",club_slot)
		"room":NetMatch.close_room();go("main")
		_:go("main")

func row(id,label,x,y,w,h=22):
	var on=selected==id
	buttons.append([Rect2(x,y,w,h),id])
	Pixel.box(x,y,w,h-2,Color("335679") if not on else Pixel.cyan)
	Pixel.box(x+1,y+1,w-2,h-4,Color("1c3857") if not on else Color("35ccc9"))
	Pixel.box(x,y,3,h-2,Pixel.gold if on else Pixel.muted)
	Pixel.txt(label,x+9,y+int((h-8)/2),Pixel.ink if on else Pixel.snow)

func club_page_offset():
	return int(selected/CLUB_PAGE_SIZE)*CLUB_PAGE_SIZE

func club_nav(id,label,x,y,w,enabled):
	row(id,label,x,y,w,27)
	if not enabled:
		buttons.pop_back()
		Pixel.box(x+1,y+1,w-2,23,Color("14283d"))
		Pixel.txt(label,x+9,y+9,Pixel.muted)

func tap_row(id):
	if page=="clubs":
		if id==CLUB_BACK:
			back()
			return
		if id==CLUB_PREV or id==CLUB_NEXT:
			var candidate=club_page_offset()+(-CLUB_PAGE_SIZE if id==CLUB_PREV else CLUB_PAGE_SIZE)
			if candidate>=0 and candidate<GameData.club_order.size():
				selected=candidate
				render()
			return
	selected=id
	handle(KEY_ENTER)

func render():
	if not is_inside_tree():return
	buttons.clear()
	Pixel.box(0,0,480,270,Pixel.ink)
	Pixel.box(0,35,480,214,Color("0e223d"))
	Pixel.box(0,0,480,34,Pixel.navy);Pixel.box(0,34,480,1,Pixel.cyan)
	Pixel.txt({"main":"Two-device hockey","host":"Host match","clubs":"Choose club","join":"Join match","room":"Room lobby"}.get(page,"Multiplayer"),12,11,Pixel.snow,2)
	match page:
		"main":
			Pixel.txt("TWO DEVICES / ONE MATCH",240,59,Pixel.gold,1,true)
			Pixel.txt("Connect to the same private relay.",240,76,Pixel.muted,1,true)
			row(0,"Host match",111,106,258,28)
			row(1,"Join match",111,139,258,28)
			row(2,"Back",111,172,258,28)
		"host":
			row(0,"Home club  "+GameData.clubs[home].full_name,30,55,420,32)
			row(1,"Away club  "+GameData.clubs[away].full_name,30,91,420,32)
			Pixel.crest(home,410,54);Pixel.crest(away,410,90)
			row(2,"Play mode  "+("CO-OP / BOTH HOME" if coop else "VERSUS / OPPOSITE SIDES"),30,127,420,30)
			row(3,"Create private room",95,171,290,28)
			row(4,"Back",95,203,290,28)
		"clubs":
			var offset=club_page_offset()
			var total=GameData.club_order.size()
			var end=mini(offset+CLUB_PAGE_SIZE,total)
			Pixel.txt(("HOME" if club_slot==0 else "AWAY")+"  "+str(offset+1)+"-"+str(end)+"/"+str(total),310,15,Pixel.muted)
			for i in range(offset,end):
				var c=GameData.clubs[GameData.club_order[i]]
				row(i,c.full_name,20,42+(i-offset)*24,440,24)
				for j in 3:Pixel.box(424+j*9,46+(i-offset)*24,8,13,Color(c.colors[j]))
			club_nav(CLUB_PREV,"PREV" if offset>0 else "FIRST PAGE",20,218,140,offset>0)
			club_nav(CLUB_NEXT,"NEXT" if end<total else "LAST PAGE",170,218,140,end<total)
			club_nav(CLUB_BACK,"BACK",320,218,140,true)
		"join":
			Pixel.box(42,44,396,25,Pixel.navy)
			Pixel.txt(room_input+"_",240,51,Pixel.gold,2,true)
			for i in 36:
				row(i,CODE_KEYS[i],24+(i%9)*48,77+int(i/9)*28,45,26)
			row(36,"DEL",24,191,98,29)
			row(37,"JOIN",142,191,196,29)
			row(38,"BACK",358,191,98,29)
		"room":
			Pixel.txt("ROOM CODE",240,54,Pixel.muted,1,true)
			Pixel.txt(NetMatch.code if not NetMatch.code.is_empty() else "------",240,70,Pixel.gold,3,true)
			var detail=NetMatch.message.left(68)
			Pixel.txt(detail,240,106,Pixel.snow,1,true)
			if NetMatch.role=="host":
				Pixel.txt(GameData.clubs[home].name+" VS "+GameData.clubs[away].name,240,126,Pixel.cyan,1,true)
				Pixel.crest(home,24,52,2);Pixel.crest(away,392,52,2)
				row(0,"Start match" if NetMatch.connected else "Waiting for Player 2",92,155,296,28)
				row(1,"Cancel / leave room",92,191,296,28)
			else:row(0,"Cancel / leave room",92,191,296,28)
	Pixel.box(0,246,480,24,Pixel.navy)
	Pixel.txt(notice if not notice.is_empty() else ("TAP CLUB TO SELECT   PREV/NEXT TO BROWSE" if page=="clubs" else ("ENTER SELECT   ESC BACK" if page!="join" else "TYPE OR TAP THE SIX-CHARACTER CODE")),240,255,Pixel.gold if not notice.is_empty() else Pixel.muted,1,true)
	Pixel.show_on(self)

func count():
	match page:
		"main":return 3
		"host":return 5
		"clubs":return GameData.club_order.size()
		"join":return 39
		"room":return 2 if NetMatch.role=="host" else 1
	return 1

func handle(k):
	if k==KEY_ESCAPE:back();return
	if page=="join" and k==KEY_BACKSPACE:
		room_input=room_input.left(-1) if not room_input.is_empty() else "";render();return
	if k in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
		var step=1 if k in [KEY_DOWN,KEY_RIGHT] else -1
		if page=="join" and k in [KEY_UP,KEY_DOWN]:step*=9
		selected=posmod(selected+step,count());AudioManager.ui("move");render();return
	if k not in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:return
	match page:
		"main":
			match selected:
				0:go("host")
				1:room_input="";go("join")
				2:back()
		"host":
			match selected:
				0,1:
					club_slot=selected
					go("clubs",GameData.club_order.find(home if selected==0 else away))
				2:coop=not coop;render()
				3:
					if home==away:notice="Choose two different clubs";render();return
					if not InputManager.available(0):notice="Connect Player 1 controller in Options";render();return
					go("room");NetMatch.request("create")
				4:back()
		"clubs":
			var id=GameData.club_order[selected]
			if club_slot==0:home=id
			else:away=id
			go("host",club_slot)
		"join":
			if selected<36:
				if room_input.length()<6:room_input+=CODE_KEYS[selected]
				render()
			elif selected==36:
				room_input=room_input.left(-1) if not room_input.is_empty() else "";render()
			elif selected==37:
				if room_input.length()!=6:notice="Enter all six characters";render();return
				if not InputManager.available(0):notice="Connect controller in Options";render();return
				go("room");NetMatch.request("join",room_input)
			else:back()
		"room":
			if NetMatch.role=="host" and selected==0:
				if not NetMatch.start_match(home,away,coop):notice="Wait for Player 2";render()
			else:back()

func _input(e):
	if e is InputEventScreenTouch and e.pressed:
		for b in buttons:
			if b[0].has_point(e.position):tap_row(b[1]);return
	elif e is InputEventMouseMotion:
		for b in buttons:
			if b[1]>=0 and b[1]!=selected and b[0].has_point(e.position):
				selected=b[1];AudioManager.ui("move");render();return
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index==2:back();return
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			handle(KEY_UP if e.button_index==MOUSE_BUTTON_WHEEL_UP else KEY_DOWN);return
		if e.button_index==1:
			for b in buttons:
				if b[0].has_point(e.position):tap_row(b[1]);return
	elif e is InputEventKey and e.pressed and not e.echo:
		if page=="join" and e.unicode>0:
			var c=char(e.unicode).to_upper()
			if c in CODE_KEYS and c.length()==1:
				if room_input.length()<6:room_input+=c
				render();return
		handle(e.keycode)
	elif e is InputEventJoypadButton and e.pressed:
		handle({JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT}.get(e.button_index,0))
