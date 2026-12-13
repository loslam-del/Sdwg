extends Control
const MONO = preload("res://DejaVuSansMono.ttf")
const FACE = preload("res://BebasNeue_400Regular.ttf")
const ICE = Color("#abeada")
const PAPER = Color("#ecf3eb")
const DIM = Color("#84a5a9")
const AMBER = Color("#ffae65")
var game
var page: Control
var led: ColorRect
var clock: Label
var paused := false

func setup(world):
	game = world
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	add_child(bg)
	bg.texture = preload("res://room.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.size = Vector2(1280,720)
	var m := ShaderMaterial.new()
	m.shader = preload("res://broadcast.gdshader")
	bg.material = m
	for x in [24,1255]:
		for y in [24,695]:
			rect(self,x if x<100 else x-19,y,20,2,Color("#95b7b9ac"))
			rect(self,x,y if y<100 else y-18,2,20,Color("#95b7b9ac"))
	for i in 5:
		rect(self,68+i*6,67-4*i,4,5+4*i,ICE)
	caption(self,"SAN VERO   /   CH 01",112,49,17,ICE)
	led = rect(self,1063,56,10,10,AMBER)
	caption(self,"REC",1084,47,19,PAPER)
	clock = caption(self,"00:00:00",1136,49,16,PAPER)
	caption(self,"CAM 01   /   ДОМ 21",1021,644,16,PAPER)
	page = Control.new()
	add_child(page)
	page.size = Vector2(1280,720)
	home()

func _process(_dt):
	if not is_visible_in_tree() or not led: return
	led.modulate.a = .4+.6*absf(sin(Time.get_ticks_msec()*.002))
	clock.text = Time.get_time_string_from_system()

func rect(parent,x,y,w,h,tint):
	var r := ColorRect.new()
	parent.add_child(r)
	r.position = Vector2(x,y)
	r.size = Vector2(w,h)
	r.color = tint
	r.mouse_filter = MOUSE_FILTER_IGNORE
	return r

func caption(parent,value,x,y,sz,tint,font=MONO):
	var l := Label.new()
	parent.add_child(l)
	l.text = value
	l.position = Vector2(x,y)
	l.add_theme_font_override("font",font)
	l.add_theme_font_size_override("font_size",sz)
	l.add_theme_color_override("font_color",tint)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	return l

func clean():
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()

func style(col,edge):
	var box := StyleBoxFlat.new()
	box.bg_color = col
	box.border_color = edge
	box.border_width_left = 4
	box.content_margin_left = 23
	box.content_margin_right = 16
	return box

func row(text,y,callback,hot=false,width=392,height=64):
	var button := Button.new()
	page.add_child(button)
	button.text = text
	button.size = Vector2(width,height)
	button.position = Vector2(68,y)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = FOCUS_NONE
	button.add_theme_font_override("font",MONO)
	button.add_theme_font_size_override("font_size",22)
	button.add_theme_stylebox_override("normal",style(ICE if hot else Color("#09161cda"),PAPER if hot else Color("#5e8383")))
	button.add_theme_stylebox_override("hover",style(Color("#d0ffec"),Color.WHITE))
	button.add_theme_stylebox_override("pressed",style(AMBER,PAPER))
	button.add_theme_color_override("font_color",Color("#0c2426") if hot else PAPER)
	for state in ["hover","pressed"]:
		button.add_theme_color_override(state+"_color",Color("#0c2426"))
	button.pressed.connect(func():
		game.story.beep(680)
		callback.call())
	return button

func home():
	clean()
	var has_save:bool = game.slot_data(game.slot).size()>0
	caption(page,"KNIGHT DALL",65,107,103,Color("#30768a"),FACE)
	caption(page,"KNIGHT DALL",68,105,103,PAPER,FACE)
	caption(page,"A  D A R L I N G   J O U R N E Y",72,221,19,ICE)
	rect(page,69,267,392,1,Color("#54716e"))
	var y = 309
	if has_save:
		row("▶   ПРОДОЛЖИТЬ",y,game._start_game,true)
		y+=73
	row("+   НОВАЯ ИГРА",y,func(): slots(true),not has_save)
	row("≡   СОХРАНЕНИЯ",y+73,func(): slots(false))
	row("⚙   НАСТРОЙКИ",y+146,game.chapter.open_settings)
	caption(page,"ГЛАВА 01   /   ДО ПОСЛЕДНЕГО ДОЛЛАРА",69,615,16,ICE)
	var status = "V.0.3.0    //    %s" % ("ПАУЗА" if paused else "СИГНАЛ СТАБИЛЕН")
	caption(page,status,69,645,15,DIM)

func slots(fresh:bool):
	clean()
	rect(page,48,110,550,544,Color("#061015ee"))
	caption(page,"НОВАЯ ИГРА" if fresh else "СОХРАНЕНИЯ",68,129,30,PAPER)
	caption(page,"Выберите слот для новой игры" if fresh else "Выберите запись для загрузки",68,183,17,ICE)
	for i in 3:
		var data:Dictionary = game.slot_data(i)
		var y := 234+106*i
		var title:String = "%02d   "%(i+1)
		if data.is_empty():
			title += "ПУСТО"
		else:
			var n = int(data.mission)
			title += game.HEROES[int(data.hero)]+"   /   "+("ФИНАЛ" if n>=12 else "ЗАДАНИЕ %d/6"%game.story.STEPS[n][0])
			title += "   $%d"%int(data.money)
		var b = row(title,y,func(): choose(i,fresh),false,510,94)
		if not data.is_empty():
			b.text = title+"\n"+str(data.get("stamp","Первая глава")).replace("T"," ")
			b.add_theme_font_size_override("font_size",19)
		elif not fresh:
			b.disabled = true
			b.add_theme_stylebox_override("disabled",style(Color("#10202688"),Color("#425957")))
			b.add_theme_color_override("font_disabled_color",DIM)
	row("‹   НАЗАД",568,home,false,510)

func choose(i,fresh):
	if not fresh:
		game.restore_slot(i)
	elif game.slot_data(i).is_empty():
		begin(i)
	else:
		clean()
		rect(page,48,175,515,390,Color("#061015f5"))
		caption(page,"ПЕРЕЗАПИСАТЬ СЛОТ %02d?"%(i+1),68,210,27,AMBER)
		caption(page,"Старое прохождение будет заменено.",68,280,18,PAPER)
		row("ОТМЕНА",360,func(): slots(true),true,470)
		row("ПЕРЕЗАПИСАТЬ",439,func(): begin(i),false,470)

func begin(i):
	game.slot = i
	game._new_game()
