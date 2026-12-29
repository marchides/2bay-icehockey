extends Node
const ink = Color("09162f")
const navy = Color("12294a")
const blue = Color("234573")
const cyan = Color("4df2ed")
const snow = Color("efffff")
const gold = Color("ffdc72")
const coral = Color("ff7959")
const muted = Color("a2c7e1")
var images = {}
var fonts = {}
var frame = Image.create(480,270,false,Image.FORMAT_RGBA8)
var texture: ImageTexture
# Cosmetic title entrance is played only once per running game.
var title_entrance_seen=false

func _ready():
	# Keep the project name unchanged so existing user:// saves stay in place.
	get_window().title = "Monty's 2 Bays Ice Hockey League"
	for id in ["cover","cover_rivalry","cover_logo","arena0","arena1","arena2","arena3","crests","kits","fx","type","fans","strips"]:
		var path = "res://art/"+id+".png"
		var image = load(path).get_image()
		if image.is_compressed(): image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		images[id] = image
	texture = ImageTexture.create_from_image(frame)

# Whole-number scaling keeps every pixel square, but on a phone it could leave
# a quarter of the screen empty. Fill the screen when it would waste over 8%.
const SIZE = Vector2(480,270)
var fitted=Vector2i.ZERO
func _process(_dt):
	if get_window().size!=fitted:fill_screen()

func fill_screen():
	var window=get_window()
	fitted=window.size
	var room=Vector2(window.size)/SIZE
	var fit=minf(room.x,room.y)
	var wasteful=fit<1.0 or floorf(fit)/fit<0.92
	var stretch=Window.CONTENT_SCALE_STRETCH_FRACTIONAL if wasteful else Window.CONTENT_SCALE_STRETCH_INTEGER
	if window.content_scale_stretch!=stretch:window.content_scale_stretch=stretch

func box(x,y,w,h,color):
	frame.fill_rect(Rect2i(int(x),int(y),int(w),int(h)),color)

# Mirrored sprite cells are kept, so a left-facing skater costs one copy ever.
var mirrored = {}
func flipped(id,sx,sy,w,h):
	var bank=mirrored.get_or_add(id,{})
	var key=Vector4i(sx,sy,w,h)
	if not bank.has(key):
		var cell=images[id].get_region(Rect2i(sx,sy,w,h))
		cell.flip_x()
		bank[key]=cell
	return bank[key]

func sprite(id,x,y,sx=0,sy=0,w=480,h=270,flip=false,scale=1):
	var source = images[id]
	var rect = Rect2i(sx,sy,w,h)
	if flip and scale==1:
		source=flipped(id,sx,sy,w,h)
		rect=Rect2i(0,0,w,h)
	elif flip or scale!=1:
		source = source.get_region(rect)
		if flip: source.flip_x()
		if scale!=1: source.resize(w*scale,h*scale,Image.INTERPOLATE_NEAREST)
		rect = Rect2i(0,0,w*scale,h*scale)
	frame.blend_rect(source,rect,Vector2i(roundi(x),roundi(y)))

# Ink or snow, whichever reads on this colour.
func on(colour):return ink if colour.get_luminance()>.42 else snow

# A club colour that is safe behind white lettering.
func backing(colour):
	var c=Color(colour)
	while c.get_luminance()>.20:c=c.darkened(.18)
	return c

func crest(id,x,y,scale=1):
	sprite("crests",x,y,(id%8)*32,int(id/8)*32,32,32,false,scale)

func txt(s,x,y,color=snow,scale=1,center=false):
	s = str(s).to_upper()
	if center: x -= int(s.length()*3*scale)
	var key = str(color)+str(scale)
	if not fonts.has(key):
		var masked = images.type.duplicate()
		var mask = images.type.duplicate()
		mask.fill(color)
		masked.blit_rect_mask(mask,images.type,Rect2i(0,0,576,7),Vector2i.ZERO)
		if scale!=1: masked.resize(576*scale,7*scale,Image.INTERPOLATE_NEAREST)
		fonts[key]=masked
	for i in s.length():
		var code = s.unicode_at(i)
		if code<32 or code>126: code = 63
		frame.blend_rect(fonts[key],Rect2i((code-32)*6*scale,0,6*scale,7*scale),Vector2i(x+i*6*scale,y))

func show_on(node):
	texture.update(frame)
	node.queue_redraw()

func infernal_crest(id,x,y,scale=1):
	sprite("infernal_crests",x,y,(id%8)*32,int(id/8)*32,32,32,false,scale)

func match_crest(t,x,y,scale=1):
	if GameData.infernal_match() and t==1:infernal_crest(InfernalManager.active_match,x,y,scale)
	else:crest(GameData.sides[t],x,y,scale)
