extends Node
const ACTIONS=["up","down","left","right","shoot","pass","check","deke","turbo","switch"]
const KEYS=[[KEY_W,KEY_S,KEY_A,KEY_D,KEY_SPACE,KEY_E,KEY_Q,KEY_F,KEY_SHIFT,KEY_TAB],[KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_K,KEY_J,KEY_L,KEY_I,KEY_O,KEY_U]]
const PAD=[JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_A,JOY_BUTTON_X,JOY_BUTTON_B,JOY_BUTTON_Y,JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_LEFT_SHOULDER]
var devices=[-1,-1,-1,-1]
func _ready():
	if GameData.bindings.size()!=2 or not GameData.bindings[0] is Array or not GameData.bindings[1] is Array or GameData.bindings[0].size()!=10 or GameData.bindings[1].size()!=10:GameData.bindings=KEYS.duplicate(true)
	for i in 2:
		for j in 10:
			var key=GameData.bindings[i][j]
			if not (key is int or key is float) or key<1 or key>0x7fffff:
				GameData.bindings[i][j]=KEYS[i][j]
			else:GameData.bindings[i][j]=int(key)
	Input.joy_connection_changed.connect(connect_pad)
	for device in Input.get_connected_joypads():connect_pad(device,true)
	rebuild()

func connect_pad(device,connected):
	if not connected:
		var i=devices.find(device)
		if i>=0:devices[i]=-1
	elif device not in devices:
		for i in [2,3,0,1]:
			if devices[i]<0:devices[i]=device;break
	rebuild()

func rebuild():
	for i in 4:
		for j in 10:
			var a=action(i,j)
			if not InputMap.has_action(a):InputMap.add_action(a,0.2)
			Input.action_release(a)
			InputMap.action_erase_events(a)
			if i<2:
				var key=InputEventKey.new()
				key.keycode=int(GameData.bindings[i][j])
				InputMap.action_add_event(a,key)
			if devices[i]>=0:
				var button=InputEventJoypadButton.new()
				button.device=devices[i]
				button.button_index=PAD[j]
				InputMap.action_add_event(a,button)
				if j<4:
					var axis=InputEventJoypadMotion.new()
					axis.device=devices[i]
					axis.axis=JOY_AXIS_LEFT_Y if j<2 else JOY_AXIS_LEFT_X
					axis.axis_value=-1.0 if j%2==0 else 1.0
					InputMap.action_add_event(a,axis)

func action(i,j):return "bays%d_%s"%[i,ACTIONS[j]]
func pressed(i,j):return Input.is_action_pressed(action(i,j))
func tap(i,j):return Input.is_action_just_pressed(action(i,j))
func move(i):return Input.get_vector(action(i,2),action(i,3),action(i,0),action(i,1),0.22)
func available(i):return i<2 or devices[i]>=0
