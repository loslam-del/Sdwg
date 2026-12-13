extends Node

const STEPS = [
	[1,1,"Проснись и поговори с друзьями",Vector3.ZERO],
	[2,0,"Доберись до склада",Vector3(46,0,42)],
	[3,2,"Зайди в «Стерео»",Vector3(-4,0,42)],
	[3,2,"Вернись к Санни",Vector3(21,0,28)],
	[4,1,"Посмотри, что стоит у остановки",Vector3(35,0,39)],
	[4,1,"На велосипеде до набережной",Vector3(42,0,126)],
	[5,1,"Вернись домой за деньгами",Vector3(21,0,28)],
	[5,1,"Купи аккумулятор в автомастерской",Vector3(4,0,84)],
	[5,1,"Установи аккумулятор в машину",Vector3(31,0,31)],
	[6,0,"Выйди на вторую смену",Vector3(46,0,42)],
	[6,0,"Найди Макса на восточной дороге",Vector3(84,0,146)],
	[6,0,"Вернись домой и проверь почту",Vector3(17,0,28)],
]
const FRONT = Vector3(21,0.4,29)
const PARK = Vector3(31,0.25,31)
const GOLD = Color("#ffcf82")
const MINT = Color("#98eed5")
var g
var screen: Control
var panel: Panel
var heading: Label
var copy: Label
var action: Button
var alt: Button
var bar: ColorRect
var zone: ColorRect
var tick: ColorRect
var cursor: Label3D
var bike: Node3D
var old_car: CharacterBody3D
var rival: CharacterBody3D
var cam: Camera3D
var miku: MeshInstance3D
var cans: MeshInstance3D
var visor: Node3D
var mode := ""
var lines := []
var after: Callable
var count := 0
var mistakes := 0
var clock := 0.0
var pace := 0.0
var distance := 0.0
var started := false
var wake_tween: Tween
var eyes: ColorRect
var tone_player: AudioStreamPlayer
var sound: AudioStreamGeneratorPlayback

func setup(world):
	g = world
	make_ui()
	make_world()
	restore_progress()

func restore_progress():
	var data: Dictionary = g.checkpoint_data
	if data.has("location"):
		var loc: Array = data.location
		g.player.position = Vector3(loc[0], loc[1], loc[2])
		g.player.rotation.y = data.yaw
		g.chapter.time_left = data.time_left
		g.chapter.rent_paid = data.paid
		g.chapter.overdue = data.time_left <= 0 and not data.paid
	apply_world()

func make_ui():
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	screen = Control.new()
	layer.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = g.chapter._panel(screen,Vector2(70,438),Vector2(1140,254),Color("#071318f5"))
	rectangle(panel,Vector2(0,0),Vector2(5,254),MINT)
	heading = g.chapter._label(panel,"",Vector2(34,20),22,MINT)
	copy = g.chapter._label(panel,"",Vector2(34,59),25,Color("#fff6e6"))
	copy.size = Vector2(1060,110)
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	action = g.chapter._button(panel,"",Vector2(720,175),Vector2(386,60),primary)
	alt = g.chapter._button(panel,"",Vector2(34,175),Vector2(400,60),secondary)
	bar = rectangle(panel,Vector2(34,129),Vector2(1072,22),Color("#3f5061"))
	zone = rectangle(bar,Vector2(680,0),Vector2(240,22),Color("#35977a"))
	tick = rectangle(bar,Vector2(0,-5),Vector2(8,32),GOLD)
	screen.hide()
	if DisplayServer.get_name()=="headless": return
	tone_player = AudioStreamPlayer.new()
	var source := AudioStreamGenerator.new()
	source.mix_rate = 22050
	tone_player.stream = source
	add_child(tone_player)
	tone_player.play()
	sound = tone_player.get_stream_playback()

func beep(hz:float):
	if sound and sound.get_frames_available() >= 2400:
		for i in 2400:
			var v := sin(TAU*hz*i/22050.0)*0.12*sin(PI*i/2400.0)
			sound.push_frame(Vector2(v,v))

func rectangle(parent,pos,sz,color):
	var r := ColorRect.new()
	parent.add_child(r)
	r.position = pos
	r.size = sz
	r.color = color
	return r

func make_world():
	cam = Camera3D.new()
	g.add_child(cam)
	cursor = Label3D.new()
	g.target.add_child(cursor)
	cursor.text = "◆"
	cursor.font_size = 100
	cursor.modulate = GOLD
	cursor.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	cursor.no_depth_test = true
	cursor.fixed_size = true
	cursor.pixel_size = 0.00055
	for entry in [[1,"04   /   СКЛАД","#a55339"],[2,"СТЕРЕО","#604483"],[7,"АВТО   /   12 V","#246764"]]:
		var booth := Node3D.new()
		g.add_child(booth)
		booth.position = STEPS[entry[0]][3]
		booth.rotation.y = PI/2 if entry[0]==2 else -PI/2
		var col := Color(entry[2])
		# Keep the clerk behind the counter, separate from moving pedestrians.
		g._make_person(false,Vector3.ZERO)
		var clerk: CharacterBody3D = g.people.pop_back()["body"]
		clerk.reparent(booth)
		clerk.position = Vector3(1.32,.06,-.88)
		clerk.collision_layer = 0
		clerk.collision_mask = 0
		g._box(booth,Vector3(0,1.65,-1.3),Vector3(4.5,3.3,0.18),col,true)
		g._box(booth,Vector3(0,0.5,-0.42),Vector3(4.5,1,.6),col,true)
		g._box(booth,Vector3(0,3,-0.25),Vector3(4.7,0.25,2.4),col)
		var sign := Label3D.new()
		booth.add_child(sign)
		sign.text = entry[1]
		sign.position = Vector3(0,2.47,-1.15)
		sign.pixel_size = 0.009
		sign.font_size = 52
		if entry[0]==1:
			for i in 4:
				g._box(booth,Vector3(-1.5+i,1.28,-0.6),Vector3(.74,.56,.63),Color("#ba875c"))
		if entry[0]==7:
			g._box(booth,Vector3(0,1.28,-.6),Vector3(.95,.56,.52),Color("#343847"))
			for x in [-.31,.31]:
				g._box(booth,Vector3(x,1.6,-.6),Vector3(.14,.1,.14),Color.SILVER if x<0 else Color.RED)
		if entry[0]==2:
			miku = g.hero_models[2].find_children("*","MeshInstance3D",true,false)[0]
			cans = MeshInstance3D.new()
			booth.add_child(cans)
			var display := ArrayMesh.new()
			for i in range(24,31):
				display.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,miku.mesh.surface_get_arrays(i))
				display.surface_set_material(i-24,miku.mesh.surface_get_material(i))
			cans.mesh = display
			cans.scale = Vector3.ONE*2.7
			cans.position = Vector3(0,-2.14,-.74)
	var post := Node3D.new()
	g.add_child(post)
	post.position = Vector3(17,0,27.5)
	g._box(post,Vector3(0,.7,0),Vector3(.11,1.4,.11),Color("#635347"))
	g._box(post,Vector3(0,1.4,0),Vector3(.72,.5,.38),Color("#ac4332"))
	g._box(post,Vector3(0,1.49,.21),Vector3(.55,.07,.07),Color("#201e2e"))
	g._box(post,Vector3(0,1.53,.26),Vector3(.4,.14,.025),Color.WHITE)
	old_car = g._make_car(4)
	rival = g._make_car(0)
	for car in [old_car,rival]:
		car.collision_layer = 0
		car.collision_mask = 0
	rival.hide()
	var finish := Node3D.new()
	g.add_child(finish)
	finish.position = Vector3(84,0,-140)
	for i in 20:
		for j in 2:
			g._box(finish,Vector3(-4.75+i*.5,.07,j*.5),Vector3(.5,.04,.5),Color.BLACK if (i+j)%2 else Color.WHITE)
	g._sign(Vector3(84,4,-140),"Ф И Н И Ш")
	bike = Node3D.new()
	g.add_child(bike)
	for z in [-.68,.68]:
		var wheel := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = .31
		ring.outer_radius = .36
		wheel.mesh = ring
		wheel.rotation.z = PI/2
		wheel.position = Vector3(0,.37,z)
		wheel.material_override = g._material(Color("#242533"))
		bike.add_child(wheel)
		for a in 6:
			var v := Vector3(0,cos(a*PI/6),sin(a*PI/6))*.32
			g._hero_limb(bike,wheel.position-v,wheel.position+v,.006,.006,Color.SILVER)
	var points := [Vector3(0,.37,.68),Vector3(0,.91,.26),Vector3(0,.36,.06),Vector3(0,.9,-.47),Vector3(0,.37,-.68),Vector3(0,1.12,-.4)]
	for edge in [[0,1],[0,2],[1,2],[1,3],[2,3],[3,4],[3,5]]:
		g._hero_limb(bike,points[edge[0]],points[edge[1]],.033,.033,Color("#eba03b"))
	g._box(bike,points[1],Vector3(.19,.08,.28),Color("#232431"))
	g._box(bike,points[5],Vector3(.63,.04,.05),Color.SILVER)
	visor = Node3D.new()
	g.camera.add_child(visor)
	g._box(visor,Vector3(0,-.33,-.55),Vector3(.88,.035,.04),Color.SILVER)
	for x in [-.4,.4]:
		g._box(visor,Vector3(x,-.33,-.55),Vector3(.18,.05,.06),Color("#242331"))

func reset_world():
	started = false
	g.checkpoint_data.clear()
	for i in 3:
		g.hero_models[i].position = Vector3(19.9+i*1.1,.35,20.5)
	apply_world()

func apply_world():
	var n:int = g.mission_index
	var hidden := StandardMaterial3D.new()
	hidden.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hidden.albedo_color = Color.TRANSPARENT
	for i in range(24,31):
		miku.set_surface_override_material(i,hidden if n<3 else null)
	cans.visible = n<3
	bike.position = Vector3(35,.22,39) if n<5 else Vector3(25,.22,29)
	bike.visible = n!=5 and n!=6
	bike.rotation.y = 1.15
	visor.visible = n in [5,6]
	g.hand.visible = not visor.visible
	g.hud.get_node("Slap").visible = n>=12
	g.hero_button.disabled = n<12
	old_car.position = PARK if n!=10 else Vector3(82,.05,140)
	rival.visible = n==10
	rival.position = Vector3(86,.05,140)
	g.sun.light_energy = .5 if n in [8,10,11,12] else .85
	g.sun.light_color = Color("#ffbd91") if n in [8,10,11,12] else Color.WHITE
	mark_target()

func mark_target():
	var n:int = g.mission_index
	g.target.visible = n>0 and n<12
	if g.target.visible:
		g.target.position = STEPS[n][3]+Vector3.UP*.23

func speed():
	return 12.5 if g.mission_index in [5,6] else 5.7

func objective():
	if g.mission_index>=12:
		return "Глава 1 завершена  •  Свободная игра" if g.story_complete else "Квитанция за дом  •  Телефон → Банк"
	var step:Array = STEPS[g.mission_index]
	return "%d / 6    %s" % [step[0],step[2]]

func direction():
	if not g.target.visible: return ""
	var delta:Vector3 = g.target.position-g.player.position
	var local:Vector3 = g.player.basis.inverse()*delta
	var arrow:String = ["↑","↗","→","↘","↓","↙","←","↖"][posmod(roundi(atan2(local.x,-local.z)*4/PI),8)]
	return "%s   %d м    •    X %d   Z %d" % [arrow,delta.length(),g.target.position.x,g.target.position.z]

func release_input():
	g.firing = false
	g.move_axis = Vector2.ZERO
	g.move_touch = -1
	g.look_touch = -1
	g.knob.position = Vector2(72,72)
	g.player.velocity = Vector3.ZERO

func resume():
	g.hero_models[0].visible = g.hero!=0 and g.mission_index not in [2,3]
	if g.mission_index == 0:
		g.hero = 1
		g._update_hero()
		arrive(0)
	elif not started:
		apply_world()
	started = true

func go(n:int,at:Vector3):
	mode = ""
	screen.hide()
	g.mission_index = n
	g.hero = STEPS[n][1] if n<12 else 0
	g.player.position = at
	g.pivot.rotation.x = 0
	apply_world()
	if n<12:
		g.player.rotation.y = atan2(at.x-g.target.position.x,at.z-g.target.position.z)
	if n==4: g.player.rotation.y = PI
	g._update_hero()
	if n in [2,3]: g.hero_models[0].hide()
	g.camera.make_current()
	g.hud.show()
	g.playing = true
	g._refresh_hud()
	g._save_game()

func check_arrival():
	if g.target.visible and g.player.position.distance_to(g.target.position)<2.65:
		arrive(g.mission_index)

func shot(pos:Vector3,focus:Vector3):
	g.hand.hide()
	visor.hide()
	cam.position = pos
	cam.look_at(focus)
	cam.make_current()

func talk(rows:Array,done:Callable):
	mode = "talk"
	lines = rows.duplicate()
	after = done
	bar.hide()
	alt.hide()
	action.text = "ДАЛЬШЕ    ›"
	next_line()

func next_line():
	if lines.is_empty():
		after.call()
		return
	var row:String = lines.pop_front()
	if row.begins_with("ДЕНЬ 2"):
		g.sun.light_color = Color.WHITE
		g.sun.light_energy = .85
		g.hero_models[0].hide()
		g.hero_models[1].show()
		shot(Vector3(21.6,1.7,23.5),Vector3(21.6,1.15,20.5))
	if row.begins_with("ПРОДАВЕЦ|Ключи"):
		cans.hide()
	heading.text = row.get_slice("|",0)
	copy.text = row.get_slice("|",1)
	heading.modulate = GOLD if heading.text.begins_with("МИКУ") else Color.WHITE
	if lines.is_empty():
		action.text = {4:"УЕХАТЬ НА ВЕЛОСИПЕДЕ",7:"КУПИТЬ   /   $180",8:"НА СЛЕДУЮЩИЙ ДЕНЬ"}.get(g.mission_index,"ПРОДОЛЖИТЬ    ›")

func arrive(n:int):
	release_input()
	g.playing = false
	g.target.hide()
	g.hud.hide()
	g.chapter.clock_status.hide()
	screen.show()
	match n:
		0:
			shot(Vector3(21,1.17,18.3),Vector3(21,1.95,20.5))
			for i in [0,2]: g.hero_models[i].rotation.y = PI
			eyes = rectangle(screen,Vector2.ZERO,Vector2(1280,720),Color.BLACK)
			wake_tween = create_tween()
			wake_tween.tween_property(eyes,"modulate:a",0.,1.1)
			wake_tween.parallel().tween_property(cam,"position:y",1.82,1.3).set_trans(Tween.TRANS_SINE)
			wake_tween.parallel().tween_property(cam,"rotation:x",-.24,1.3).set_trans(Tween.TRANS_SINE)
			talk([
				"ДЕНЬ 1   /   07:10     •     САННИ|Сначала слышу, как капает в кастрюлю. Потом — как Нико переставляет её поближе к кровати.",
				"НИКО|Подъём, Санни. Ещё полчаса — и у тебя будет бассейн.",
				"САННИ|Когда мы сюда въехали, ты сказал, что крышу починишь за выходные.",
				"НИКО|Я тогда ещё в мастерской работал. Думал, с первой зарплаты куплю железо. А мастерскую закрыли.",
				"МИКУ|Зато мы теперь знаем, что у нас ровно шесть кастрюль. Чаю?",
				"САННИ|Мику первой нашла этот дом. Она тогда ночевала в подсобке при музыкальном магазине. Мы с Нико приехали помочь с переездом. Так и остались.",
				"МИКУ|Я вчера пересчитала. На троих двести пятьдесят. И хозяин дома уже два раза звонил.",
				"САННИ|Я бы снова развозил заказы. Только машина с зимы стоит. Аккумулятор совсем сдох.",
				"НИКО|Мне дали две смены на складе. Сегодняшнюю пустим на твою машину. Дальше хоть один из нас на колёсах будет.",
				"МИКУ|Санни, ты пока хотя бы шторы открой. А то я скоро забуду, какого цвета у тебя глаза."
			],finish_wake)
		1,9:
			shot(Vector3(42,1.9,42),Vector3(46,.95,42))
			talk(["СКЛАД   /   СМЕНА %d"% (1 if n==1 else 2)+"|Нико, сегодня по той же ставке. $240 в конце смены. Сначала рассортируй коробки, потом запусти пресс.","БРИГАДИР|Стекло клади в мягкий лоток. Книги — на паллету. Ошибёшься, просто переложи."],begin_sort)
		2:
			shot(Vector3(-1.85,1.76,41.55),Vector3(-4.5,1.13,41.55))
			talk(["ТЕМ ЖЕ УТРОМ   /   10:20     •     МИКУ|У Нико до конца смены ещё семь часов. До магазина я дохожу за восемь минут. Помню каждый поворот.",
				"ПРОДАВЕЦ|Мику? Давненько тебя здесь не было. Опять свои фиолетовые слушать?",
				"МИКУ|По вечерам я в них весь зал подметала. Можно на минутку?",
				"ПРОДАВЕЦ|Давай. Только аккуратно. Последняя пара.",
				"МИКУ|Музыка кончается. Я снимаю наушники, а руки сами прячут их в куртку. Уже у двери слышу своё имя.",
				"ПРОДАВЕЦ|Мику! Подожди.",
				"МИКУ|Сердце так колотится, что я не разбираю, что он говорит. Вдох. Ещё один."],func(): begin_meter("breath"))
		3:
			g.hero_models[2].show()
			shot(Vector3(21.5,1.74,22.85),Vector3(21.5,1.28,20.5))
			talk(["САННИ|Погоди. Ты же говорила, что они стоят как наша еда на неделю.",
				"МИКУ|Ага.",
				"САННИ|Мику. Ты заплатила?",
				"МИКУ|Нет. И всю дорогу сюда шла в них. Даже музыку не включила.",
				"САННИ|Хочешь, я схожу с тобой обратно?",
				"МИКУ|Потом. Ты сам когда последний раз на улицу выходил? Давай хоть до остановки и обратно. Я пока чай поставлю."],func(): go(4,Vector3(21,.4,23.6)))
		4:
			shot(Vector3(35,1.5,41.6),Vector3(35,.49,39))
			talk(["САННИ   /   ОСТАНОВКА|У скамейки стоит жёлтый велик. На раме детским почерком выведено «Лёва».",
				"САННИ|Сейчас скажу себе, что только до набережной. Что верну до того, как он выйдет.",
				"САННИ|Я сажусь на чужой велосипед. За спиной кто-то кричит. Я кручу педали быстрее."],func(): go(5,Vector3(36,.4,40)))
		5:
			talk(["САННИ   /   НАБЕРЕЖНАЯ|Телефон вибрирует в кармане. Три пропущенных от Нико.",
				"НИКО   /   СООБЩЕНИЕ|Смену закрыл. Деньги дома на кухне. Успей в мастерскую до шести."],func(): go(6,g.player.position))
		6:
			shot(Vector3(20.3,1.75,22.85),Vector3(20.3,1.25,20.5))
			talk(["НИКО   /   17:15|Вот мои $240 за смену. Подходящий аккумулятор я нашёл за $180. Остальное на продукты.",
				"САННИ|Спасибо. Серьёзно. Я уж думал, она так и сгниёт во дворе.",
				"НИКО|А это чей велосипед?",
				"САННИ|Я… потом объясню."],first_pay)
		7:
			shot(Vector3(1.7,1.75,84),Vector3(4.4,1.02,84))
			talk(["АВТОМАСТЕРСКАЯ   /   $180|Продавец ставит на стойку тяжёлый аккумулятор и протягивает чек.",
				"САННИ|Пересчитываю деньги Нико. Шестьдесят сдачи. Лишь бы завелась."],buy)
			action.text = "ПОСМОТРЕТЬ ЧЕК"
		8:
			shot(Vector3(34,1.7,27),PARK+Vector3.UP*.6)
			talk(["САННИ   /   ВЕЧЕР|Поворачиваю ключ. Старушка кашляет, гремит всем кузовом и вдруг начинает ровно урчать.",
				"МИКУ|Клянусь, я слышала, как ты ей сказал «умница».",
				"НИКО|Санни, одолжишь завтра после смены? Есть одно дело.",
				"САННИ|Только спокойно. Ты же помнишь, сколько ей лет.",
				"ДЕНЬ 2   /   07:40     •     НИКО|Ключи лежат на столе. Рядом записка Санни. «Верни целой». Кладу её в карман."],func(): go(9,FRONT))
		10:
			shot(Vector3(84,2.3,146),Vector3(84,.6,140))
			talk(["ДЕНЬ 2   /   ПОСЛЕ СМЕНЫ     •     НИКО|У старта уже стоит красная машина. Водитель опускает стекло и смотрит на ржавчину над колесом.",
				"МАКС|Ты на этой приехал гоняться? Ладно. До белой полосы. Обойдёшь меня — отдам обещанные $450.",
				"НИКО|В кармане шуршит записка Санни. Успокаиваю себя тем, что дорога прямая.",
				"СТАРТ   /   280 М|Разгон автоматический. Нажимай «Переключить», когда метка в зелёной зоне. Три удачных переключения дадут шанс обойти Макса."],begin_race)
		11:
			shot(Vector3(17,1.9,29.4),Vector3(17,1.22,27.5))
			talk(["НИКО   /   19:42|Машина цела. Деньги в кармане. Уже у калитки замечаю белый уголок в почтовом ящике.",
				"КВИТАНЦИЯ    /    SAN VERO    •    ДОМ 21|Плата за жильё                                      $1 000\nСрок оплаты                                          3 дня\nПолучатель                                           Управление жильём",
				"МИКУ|Ты чего там стоишь? Мы тебя ужинать ждём.",
				"НИКО|Я дважды проверяю адрес. Потом складываю бумажку и зову обоих. У нас ровно тысяча. До последнего доллара.",
				"КОНЕЦ ПЕРВОЙ ГЛАВЫ    /    КВИТАНЦИЯ|Счёт на $1000 появится в телефоне. Теперь вы можете оплатить дом в банке или продолжить прогулку."],func(): go(12,FRONT))

func buy():
	g.money -= 180
	go(8,g.player.position)

func begin_sort():
	mode = "sort"
	count = 0
	mistakes = 0
	action.text = "ПАЛЛЕТА"
	alt.text = "МЯГКИЙ ЛОТОК"
	alt.show()
	show_box()

func glass():
	return (count + int(g.mission_index==9)) % 5 in [0,2,3]

func show_box():
	heading.text = "01   /   СОРТИРОВКА     •     %d ИЗ 5" % count
	copy.text = "На коробке нарисован бокал. Внутри — стекло." if glass() else "На этикетке написано «Книги». Тяжёлая коробка."
	if mistakes: copy.text += "\nНе тот лоток. Попробуй ещё раз."

func sort_box(soft:bool):
	if soft==glass():
		count += 1
		mistakes = 0
		beep(570)
	else:
		mistakes += 1
		beep(150)
	if count==5: begin_meter("press")
	else: show_box()

func begin_meter(kind:String):
	mode = kind
	alt.hide()
	bar.show()
	tick.show()
	count = 0
	clock = 0
	mistakes = 0
	tick.position.x = 0
	zone.position.x = 590
	zone.size.x = 310
	if kind=="press":
		heading.text = "02   /   ПРЕСС     •     0 ИЗ 3"
		copy.text = "Останови рычаг в зелёной зоне три раза."
		action.text = "ПРЕСС"
	else:
		heading.text = "МИКУ    /    ПУЛЬС     •     0 ИЗ 3"
		copy.text = "Выдыхай на зелёной отметке. В ушах стучит кровь."
		action.text = "ВЫДОХНУТЬ"

func attempt():
	if tick.position.x < zone.position.x or tick.position.x > zone.position.x+zone.size.x:
		beep(125)
		mistakes += 1
		copy.text = "Руки дрожат. Продавец делает шаг ко мне…" if mode=="breath" else "Рычаг сорвался. Дождись зелёной отметки."
		zone.size.x = minf(zone.size.x+35,420)
		return
	count += 1
	beep(460+count*65)
	clock = 0
	tick.position.x = 0
	zone.position.x = 300 if count==1 else 600
	if count<3:
		heading.text = ("МИКУ    /    ПУЛЬС" if mode=="breath" else "02   /   ПРЕСС")+"     •     %d ИЗ 3"%count
		copy.text = (["","«Ты кое-что забыла…» Я замираю.","Он тянется ко мне через прилавок. Ещё один вдох."][count] if mode=="breath" else "Готово. Следующая коробка.")
	elif mode=="breath":
		talk(["ПРОДАВЕЦ|Ключи. Ты их у кассы оставила.",
			"МИКУ|На секунду мне хочется всё выложить на прилавок. Но я только шепчу «спасибо» и выхожу.",
			"МИКУ|За углом надеваю наушники на шею. В отражении витрины они выглядят ровно так, как я представляла. Почему же меня до сих пор трясёт?"],func(): go(3,g.player.position))
	elif g.mission_index==1:
		talk(["СКЛАД   /   10:20     •     НИКО|Бригадир подгоняет вторую тележку. До конца смены ещё семь часов. Интересно, Мику вытащила Санни на улицу?"],func(): go(2,FRONT))
	else:
		talk(["СКЛАД   /   17:05     •     +$240|Расписываюсь за вторую смену. На экране телефона загорается сообщение.",
			"МАКС   /   СООБЩЕНИЕ|Восточная дорога. Через десять минут. Ты же не передумал?",
			"НИКО|Ещё утром я оставил машину Санни у старта. На приборной панели смешные часы, которые он никак не выставит. По ним сейчас три ночи."],second_pay)

func second_pay():
	g.money += 240
	go(10,Vector3(42,.2,47))

func begin_race():
	mode = "race"
	count = 0
	pace = 14
	distance = 0
	clock = -3
	mistakes = 0
	old_car.position = Vector3(82,.05,140)
	rival.position = Vector3(86,.05,140)
	heading.text = "ВОСТОЧНАЯ ДОРОГА    /    280 М"
	copy.text = "На старт…"
	action.text = "ПЕРЕКЛЮЧИТЬ"
	alt.hide()
	bar.show()
	tick.position.x = 0
	zone.position.x = 590
	zone.size.x = 335
	shot(Vector3(82.9,3.8,147),Vector3(83,.2,130))

func shift():
	if clock<0 or count>=5: return
	if tick.position.x>=zone.position.x and tick.position.x<=zone.position.x+zone.size.x:
		count += 1
		pace += 3.8
		beep(310+count*60)
		mistakes = 0
	else:
		beep(105)
		mistakes = 1
	tick.position.x = 0

func race_step(dt:float):
	var old := clock
	clock += dt
	if clock<0:
		copy.text = "Старт через %d…" % ceili(-clock)
		if ceili(old)!=ceili(clock): beep(410)
		return
	if old<0: beep(800)
	distance += pace*dt
	old_car.position.z = 140-distance
	rival.position.z = 140-clock*21.0
	shot(old_car.position+Vector3(.85,3.75,7),old_car.position+Vector3(1.1,.14,-11))
	tick.position.x = fmod(tick.position.x+dt*550,1064)
	heading.text = "НИКО    %03d М        /        МАКС    %03d М        •        ФИНИШ    280 М" % [distance,clock*21]
	copy.text = "%d км/ч     •     %d передача     %s" % [pace*3.6,count+1,"Сбой! Попробуй снова." if mistakes else ("Держи темп!" if count==5 else "Переключай на зелёном.")]
	if distance>=280 or clock*21>=280:
		if distance>=clock*21:
			talk(["МАКС   /   ФИНИШ|Ну и ну. Я уже думал, ты на старте заглохнешь. Держи свои четыреста пятьдесят.",
				"НИКО|Смотрю на часы. Три семнадцать. Надо будет сказать Санни, что они хотя бы идут."],prize)
		else:
			talk(["МАКС   /   ФИНИШ|Я первый. Ещё заезд? Дай мотору раскрутиться до зелёной отметки, потом переключай."],begin_race)
			action.text = "ПОВТОРИТЬ ЗАЕЗД"

func prize():
	g.money += 450
	go(11,Vector3(42,.3,42))

func primary():
	match mode:
		"talk": next_line()
		"sort": sort_box(false)
		"breath","press": attempt()
		"race": shift()

func secondary():
	if mode=="sort": sort_box(true)

func _input(e):
	if screen.visible and e is InputEventKey and e.pressed and not e.echo:
		if e.keycode in [KEY_ENTER,KEY_SPACE,KEY_RIGHT,KEY_LEFT]:
			get_viewport().set_input_as_handled()
			if e.keycode==KEY_LEFT: secondary()
			else: primary()

func _process(dt):
	if g==null: return
	cursor.position.y = 2.4+.12*sin(Time.get_ticks_msec()*.003)
	if mode in ["press","breath"]:
		var prev := clock
		clock += dt
		tick.position.x = 1064*absf(sin(clock*(1.15 if mode=="press" else .93)))
		if mode=="breath" and int(prev*2)!=int(clock*2): beep(82)
	elif mode=="race": race_step(dt)

func finish_wake():
	wake_tween.kill()
	eyes.queue_free()
	for i in [0,2]: g.hero_models[i].rotation.y = 0
	go(1,FRONT)

func first_pay():
	g.money += 240
	go(7,FRONT)
