extends Node3D
# Original procedural city, first-person controller and mobile HUD.
var rng := RandomNumberGenerator.new()
const HOME := Vector3(21,0.3,22)
const HEROES := ["Нико", "Санни", "Мику"]
var hero := 0
var chapter
var hero_models: Array[Node3D] = []
var hero_sleeve: MeshInstance3D
var hero_hand_skin: Array[MeshInstance3D] = []
var hero_button: Button
var static_boxes: Dictionary = {}
var story_notes := ["Выйди из дома и осмотри город", "Осмотри мост на материк", "Найди вход в старую шахту", "Осмотри заброшенный тоннель", "Вернись домой", "Подработай: вернись к дому", "Оплати $1000 за жильё через телефон"]
var story_complete := false
var note_clock := 0.0
var note_label: Label
var player: CharacterBody3D
var pivot: Node3D
var camera: Camera3D
var hand: Node3D
var gun: Node3D
var hud: Control
var menu: Control
var stats: Label
var mission_label: Label
var crosshair: Label
var stick: Control
var knob: Panel
var map_label: Label
var ui_buttons: Array[Button] = []
var cars: Array[Dictionary] = []
var people: Array[Dictionary] = []
var active_car := -1
var move_touch := -1
var look_touch := -1
var move_origin := Vector2.ZERO
var move_axis := Vector2.ZERO
var health := 100.0
var money := 250
var wanted := 0
var wanted_clock := 0.0
var weapon := 0
var ammo := [0, 12, 30, 6]
var capacity := [0, 12, 30, 6]
var weapon_names := ["FISTS", "PISTOL", "CARBINE", "SHOTGUN"]
var fire_delay := [0.45, 0.28, 0.12, 0.75]
var damage := [30, 35, 21, 65]
var cooldown := 0.0
var recoil := 0.0
var firing := false
var playing := false
var drive_speed := 0.0
var time_of_day := 0.0
var sun: DirectionalLight3D
var mission_index := 0
var target: Node3D
var checkpoints := [Vector3(21,0.2,30), Vector3(0,0.2,168), Vector3(147,0.2,-134), Vector3(147,0.2,-151), HOME, Vector3(21,0.2,30), HOME]
var materials: Dictionary = {}
const ROAD := 42.0
const EDGE := 170.0

func _ready() -> void:
	rng.seed = 7056
	_make_environment()
	_make_city()
	_make_landmarks()
	_flush_static_boxes()
	_make_player()
	for i in range(6):
		_make_person(false, _street_position())
	target = Node3D.new()
	add_child(target)
	_box(target, Vector3(0,0.12,0), Vector3(3,0.15,3), Color("#f6c94a"))
	_set_target()
	_make_ui()
	_load_game()
	_update_hero()
	_update_weapon()
	chapter = load("res://chapter_one.gd").new()
	add_child(chapter)
	chapter.setup(self)
	_refresh_hud()

func _material(c: Color) -> StandardMaterial3D:
	if materials.has(c):
		return materials[c]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.84
	materials[c] = m
	return m

func _box(parent: Node3D, at: Vector3, size: Vector3, c: Color, solid := false) -> MeshInstance3D:
	if parent == self and not solid:
		if not static_boxes.has(c):
			static_boxes[c] = []
		static_boxes[c].append(Transform3D(Basis.from_scale(size),at))
		return null
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.material_override = _material(c)
	parent.add_child(mesh)
	mesh.position = at
	if solid:
		var body := StaticBody3D.new()
		mesh.add_child(body)
		var col := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = size
		col.shape = s
		body.add_child(col)
	return mesh

func _sphere(parent: Node3D, at: Vector3, size: Vector3, c: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radial_segments = 8
	s.rings = 4
	mesh.mesh = s
	mesh.material_override = _material(c)
	parent.add_child(mesh)
	mesh.position = at
	mesh.scale = size
	return mesh

func _make_environment() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#58a8ef")
	sky_mat.sky_horizon_color = Color("#d3edff")
	sky_mat.ground_horizon_color = Color("#b5c8bf")
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#cbdcf9")
	env.ambient_light_energy = 0.65
	env.fog_enabled = true
	env.fog_light_color = Color("#c8e7f8")
	env.fog_density = 0.002
	world.environment = env
	add_child(world)
	sun = DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-48,-35,0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	_box(self, Vector3(0,-0.5,0), Vector3(358,1,358), Color("#83ae65"), true)

func _make_city() -> void:
	for i in range(-4,5):
		var n := i * ROAD
		_box(self, Vector3(n,0.018,0), Vector3(10,0.035,350), Color("#515761"))
		_box(self, Vector3(0,0.02,n), Vector3(350,0.035,10), Color("#515761"))
		for j in range(-28,29):
			if absi(j) % 7 == 0:
				continue
			_box(self, Vector3(n,0.045,j*6.0), Vector3(0.13,0.018,2.4), Color("#e6dca5"))
			_box(self, Vector3(j*6.0,0.045,n), Vector3(2.4,0.018,0.13), Color("#e6dca5"))
	for x in range(-4,4):
		for z in range(-4,4):
			var center := Vector3((x+0.5)*ROAD,0,(z+0.5)*ROAD)
			_box(self, center+Vector3(0,0.11,0), Vector3(31,0.22,31), Color("#d1cfbc"))
			if (x == 0 and z == 0) or (x == 3 and z == -4):
				continue
			if (x+z+16)%5 == 0:
				_box(self, center+Vector3(0,0.24,0), Vector3(27,0.15,27), Color("#74a85d"))
				for k in range(5):
					_tree(center+Vector3(rng.randf_range(-11,11),0.3,rng.randf_range(-11,11)))
				_box(self,center+Vector3(0,0.36,0),Vector3(4,0.12,26),Color("#ddd3bb"))
			else:
				for k in range(2):
					var pos := center+Vector3(-7.3+k*14.6,0,rng.randf_range(-3,3))
					_building(pos, rng.randf_range(5,16), rng.randf_range(10,12), rng.randf_range(12,21))
				_tree(center+Vector3(0,0,13))
			var lamp := center+Vector3(-14,0,-14)
			_box(self,lamp+Vector3(0,2,0),Vector3(0.16,4,0.16),Color("#555b65"))
			_box(self,lamp+Vector3(0.5,4,0),Vector3(1.2,0.18,0.4),Color("#f5e6ae"))

func _tree(p: Vector3) -> void:
	_box(self,p+Vector3(0,1.3,0),Vector3(0.4,2.6,0.4),Color("#806345"),true)
	_sphere(self,p+Vector3(0,3.0,0),Vector3(2.5,3.1,2.5),Color("#438955"))
	_sphere(self,p+Vector3(0.9,3.1,0),Vector3(2.0,2.2,2.0),Color("#62a55a"))

func _building(p: Vector3, h: float, w: float, d: float) -> void:
	var palette := [Color("#f1c79a"),Color("#e4a093"),Color("#e8e2c9"),Color("#9dbbd1"),Color("#c4b8db")]
	var color: Color = palette[rng.randi_range(0,palette.size()-1)]
	_box(self,p+Vector3(0,h/2+0.2,0),Vector3(w,h,d),color,true)
	_box(self,p+Vector3(0,h+0.35,0),Vector3(w+0.5,0.4,d+0.5),Color("#696b79"))
	_box(self,p+Vector3(0,1.3,d/2+0.03),Vector3(1.4,2.2,0.1),Color("#65564c"))
	for floor_i in range(1,int(h/2.5)+1):
		var y := floor_i*2.35
		if y > h-0.8:
			break
		for side in [-1,1]:
			for k in range(3):
				_box(self,p+Vector3((k-1)*w/3.5,y,side*(d/2+0.045)),Vector3(1.25,1.25,0.09),Color("#58778d"))
			for k in range(3):
				_box(self,p+Vector3(side*(w/2+0.045),y,(k-1)*d/3.5),Vector3(0.09,1.25,1.25),Color("#58778d"))

func _make_player() -> void:
	player = CharacterBody3D.new()
	add_child(player)
	player.position = HOME
	var col := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.7
	capsule.radius = 0.34
	col.shape = capsule
	col.position.y = 0.85
	player.add_child(col)
	pivot = Node3D.new()
	player.add_child(pivot)
	pivot.position.y = 1.58
	camera = Camera3D.new()
	pivot.add_child(camera)
	camera.current = true
	camera.fov = 78
	camera.near = 0.04
	camera.far = 420
	hand = Node3D.new()
	camera.add_child(hand)
	hand.position = Vector3(0.36,-0.33,-0.63)
	hero_sleeve = _hero_limb(hand,Vector3(0,-0.13,0.36),Vector3(0,-0.01,0.07),0.105,0.081,_hero_color(0))
	hero_hand_skin.append(_hero_oval(hand,Vector3(0,0.005,-0.055),Vector3(0.165,0.135,0.22),_hero_skin(0)))
	hero_hand_skin.append(_hero_limb(hand,Vector3(-0.06,0.012,0.025),Vector3(-0.093,0.054,-0.073),0.033,0.027,_hero_skin(0)))
	for k in range(4):
		var x := -0.052+k*0.035
		hero_hand_skin.append(_hero_limb(hand,Vector3(x,0.025,-0.104),Vector3(x,0.064,-0.151),0.024,0.018,_hero_skin(0)))
	gun = Node3D.new()
	hand.add_child(gun)

func _update_weapon() -> void:
	for n in gun.get_children():
		gun.remove_child(n)
		n.queue_free()
	if weapon == 0:
		return
	var dark := Color("#343c46")
	var length: float = [0.0,0.34,0.69,0.78][weapon]
	_box(gun,Vector3(0,0.13,-length*0.34),Vector3(0.13,0.13,length),dark)
	_box(gun,Vector3(0,0.04,0.02),Vector3(0.11,0.18,0.13),Color("#242a32"))
	_box(gun,Vector3(0,0.20,-length*0.7),Vector3(0.025,0.035,0.035),Color("#14191f"))
	if weapon > 1:
		_box(gun,Vector3(0,0.12,0.2),Vector3(0.13,0.11,0.35),Color("#5c5347"))
		_box(gun,Vector3(0,0.015,-0.24),Vector3(0.09,0.21,0.13),dark)

func _street_position() -> Vector3:
	var road := rng.randi_range(-3,3)*ROAD
	var along := rng.randf_range(-145,145)
	if rng.randf() < 0.5:
		return Vector3(road+3.1,0.2,along)
	return Vector3(along,0.2,road+3.1)

func _make_car(i: int) -> void:
	var b := CharacterBody3D.new()
	add_child(b)
	b.position = _street_position()
	var colors := [Color("#d35b4c"),Color("#f1bf45"),Color("#51a3c4"),Color("#e8e9de"),Color("#526085")]
	_box(b,Vector3(0,0.65,0),Vector3(1.8,0.6,3.5),colors[i%5])
	_box(b,Vector3(0,1.13,0.18),Vector3(1.55,0.55,1.7),colors[i%5])
	_box(b,Vector3(0,1.14,-0.69),Vector3(1.4,0.38,0.07),Color("#56798b"))
	_box(b,Vector3(0,1.14,1.03),Vector3(1.4,0.38,0.07),Color("#56798b"))
	for side in [-1,1]:
		_box(b,Vector3(side*0.79,1.14,0.16),Vector3(0.06,0.37,1.45),Color("#56798b"))
		for end in [-1,1]:
			var wheel := _sphere(b,Vector3(side*0.93,0.37,end*1.12),Vector3(0.42,0.69,0.69),Color("#24282e"))
			_sphere(wheel,Vector3(side*0.45,0,0),Vector3(0.26,0.52,0.52),Color("#93989c"))
		_box(b,Vector3(side*0.57,0.66,-1.77),Vector3(0.38,0.22,0.06),Color("#fff0bf"))
		_box(b,Vector3(side*0.57,0.66,1.77),Vector3(0.38,0.22,0.06),Color("#b32236"))
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.8,1.4,3.5)
	col.shape = shape
	col.position.y = 0.7
	b.add_child(col)
	cars.append({"body":b})

func _make_person(police: bool, pos: Vector3) -> void:
	var b := CharacterBody3D.new()
	add_child(b)
	b.position = pos
	# Six distinct original anime-inspired residents; separate palettes and hair silhouettes.
	var variant_id: int = people.size() % 6
	var shirts: Array[Color] = [Color("#8d596a"),Color("#3b8190"),Color("#b48b59"),Color("#665e99"),Color("#54785b"),Color("#a86653")]
	var hair_colors: Array[Color] = [Color("#543649"),Color("#cba77c"),Color("#333d55"),Color("#a66561"),Color("#e4d1aa"),Color("#4c7a86")]
	var eye_colors: Array[Color] = [Color("#6b92ad"),Color("#447e70"),Color("#986e5c"),Color("#645b9e"),Color("#568d9b"),Color("#7a6096")]
	var shirt: Color = Color("#344b77") if police else shirts[variant_id]
	var hair_color: Color = Color("#233347") if police else hair_colors[variant_id]
	_box(b,Vector3(0,0.99,0),Vector3(0.47,0.61,0.29),shirt)
	_sphere(b,Vector3(0,1.52,0),Vector3(0.38,0.43,0.38),Color("#e3b89e"))
	_sphere(b,Vector3(0,1.76,-0.05),Vector3(0.40,0.23,0.38),hair_color)
	for lock_i in range(3+variant_id%3):
		var hx: float = -0.15+lock_i*0.095
		var strand := _sphere(b,Vector3(hx,1.77-(lock_i%2)*0.07,0.165),Vector3(0.14,0.22,0.16),hair_color)
		strand.rotation.z = -0.15+lock_i*0.09
	if variant_id%2 == 0:
		for side in [-1,1]:
			_sphere(b,Vector3(side*0.26,1.44,-0.03),Vector3(0.14,0.40,0.20),hair_color)
	var eyes: Array[MeshInstance3D] = []
	for side in [-1,1]:
		var ex: float = side*0.13
		_sphere(b,Vector3(ex,1.54,0.346),Vector3(0.085,0.078,0.026),Color("#fbf5eb"))
		var iris := _sphere(b,Vector3(ex,1.54,0.369),Vector3(0.044,0.057,0.018),eye_colors[variant_id])
		eyes.append(iris)
		_box(b,Vector3(ex,1.63,0.343),Vector3(0.09,0.018,0.018),hair_color)
	_sphere(b,Vector3(0,1.40,0.355),Vector3(0.080,0.014,0.017),Color("#985f65"))
	var left := _box(b,Vector3(-0.13,0.38,0),Vector3(0.19,0.72,0.21),Color("#48536a"))
	var right := _box(b,Vector3(0.13,0.38,0),Vector3(0.19,0.72,0.21),Color("#48536a"))
	_box(b,Vector3(-0.32,0.98,0),Vector3(0.14,0.55,0.15),shirt)
	_box(b,Vector3(0.32,0.98,0),Vector3(0.14,0.55,0.15),shirt)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.65
	col.shape = cap
	col.position.y = 0.83
	b.add_child(col)
	people.append({"body":b,"left":left,"right":right,"eyes":eyes,"hp":100,"police":police,"dir":rng.randf_range(-PI,PI),"turn":rng.randf_range(1,5),"phase":rng.randf()*TAU})

func _label(parent: Control, text_value: String, at: Vector2, size_value: int) -> Label:
	var l := Label.new()
	l.text = text_value
	l.position = at
	l.add_theme_font_size_override("font_size",size_value)
	l.add_theme_color_override("font_shadow_color",Color(0,0,0,0.8))
	l.add_theme_constant_override("shadow_offset_x",2)
	l.add_theme_constant_override("shadow_offset_y",2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _button(parent: Control, text_value: String, at: Vector2, dimensions: Vector2, action: Callable) -> Button:
	var b := Button.new()
	b.text = text_value
	b.position = at
	b.size = dimensions
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",22)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08,0.13,0.17,0.70)
	style.border_color = Color(1,1,1,0.5)
	style.set_border_width_all(2)
	style.set_corner_radius_all(20)
	b.add_theme_stylebox_override("normal",style)
	b.add_theme_stylebox_override("hover",style)
	var pressed := style.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#287d85")
	b.add_theme_stylebox_override("pressed",pressed)
	parent.add_child(b)
	if action.is_valid():
		b.pressed.connect(action)
	return b

func _make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats = _label(hud,"",Vector2(24,18),25)
	mission_label = _label(hud,"",Vector2(24,100),20)
	map_label = _label(hud,"",Vector2(24,132),18)
	crosshair = _label(hud,"+",Vector2(627,335),38)
	stick = Control.new()
	hud.add_child(stick)
	stick.position = Vector2(22,470)
	stick.size = Vector2(210,210)
	stick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base := Panel.new()
	base.size = Vector2(170,170)
	base.position = Vector2(20,20)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color(0,0,0,0.2)
	skin.border_color = Color(1,1,1,0.32)
	skin.set_border_width_all(3)
	skin.set_corner_radius_all(85)
	base.add_theme_stylebox_override("panel",skin)
	stick.add_child(base)
	knob = Panel.new()
	knob.size = Vector2(66,66)
	knob.position = Vector2(72,72)
	knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ks := StyleBoxFlat.new()
	ks.bg_color = Color(1,1,1,0.44)
	ks.set_corner_radius_all(33)
	knob.add_theme_stylebox_override("panel",ks)
	stick.add_child(knob)
	note_label = _label(hud,"",Vector2(350,55),22)
	note_label.modulate = Color("#ffe4a0")
	hero_button = _button(hud,"Нико",Vector2(1030,20),Vector2(135,62),_cycle_hero)
	var fire := _button(hud,"ШЛЕПОК",Vector2(1115,470),Vector2(135,135),Callable())
	fire.button_down.connect(func(): firing=true)
	fire.button_up.connect(func(): firing=false)
	_button(hud,"ПРЫЖОК",Vector2(1010,600),Vector2(108,85),_jump)
	_button(hud,"АВТО",Vector2(1130,615),Vector2(120,72),_interact)

	_button(hud,"II",Vector2(1180,20),Vector2(70,62),_pause_game)
	menu = Control.new()
	layer.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.03,0.10,0.14,0.81)
	menu.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label(menu,"SAN VERO",Vector2(100,70),100)
	_label(menu,"Остров тайн",Vector2(108,190),44)
	_label(menu,"Балтийское море • исчезновения с 1947 года",Vector2(108,258),24)
	_label(menu,"Нико  /  Санни  /  Мику",Vector2(108,310),28)
	_label(menu,"Старые шахты закрыты.\nГоворят, там пропадают люди.\nНо так ли это?",Vector2(655,200),28)
	_button(menu,"ИГРАТЬ / ПРОДОЛЖИТЬ",Vector2(110,390),Vector2(400,85),_start_game)
	_button(menu,"НОВАЯ ИГРА",Vector2(110,490),Vector2(400,75),_new_game)
	_label(menu,"Джойстик • свайп для обзора • смена героя",Vector2(110,610),22)
	hud.hide()

func _start_game() -> void:
	playing = true
	menu.hide()
	hud.show()

func _pause_game() -> void:
	playing = false
	firing = false
	move_axis = Vector2.ZERO
	move_touch = -1
	look_touch = -1
	knob.position = Vector2(72,72)
	_save_game()
	hud.hide()
	menu.show()

func _new_game() -> void:
	_exit_car()
	player.position = HOME
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	pivot.rotation = Vector3.ZERO
	health = 100
	money = 250
	wanted = 0
	mission_index = 0
	story_complete = false
	hero = 0
	_update_hero()
	weapon = 0
	ammo = capacity.duplicate()
	chapter.reset()
	_set_target()
	_update_weapon()
	_save_game()
	_start_game()

func _input(event: InputEvent) -> void:
	if not playing:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and t.position.x < 400 and t.position.y > 340:
			move_touch = t.index
			move_origin = t.position
		elif t.pressed and t.position.x > 400 and t.position.x < 990:
			look_touch = t.index
		elif not t.pressed:
			if t.index == move_touch:
				move_touch = -1
				move_axis = Vector2.ZERO
				knob.position = Vector2(72,72)
			if t.index == look_touch:
				look_touch = -1
	if event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == move_touch:
			move_axis = ((d.position-move_origin)/70.0).limit_length()
			knob.position = Vector2(72,72)+move_axis*58
		elif d.index == look_touch:
			_look(d.relative)
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_look(event.relative)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE: _jump()
			KEY_Q: chapter.open_phone()
			KEY_R: chapter.open_phone()
			KEY_E: _interact()
			KEY_H: _cycle_hero()
			KEY_ESCAPE: _pause_game()
			KEY_P: chapter.open_phone()

func _unhandled_input(event: InputEvent) -> void:
	if playing and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		firing = event.pressed

func _look(delta: Vector2) -> void:
	var sensitivity: float = chapter.camera_sensitivity if chapter != null else 1.0
	player.rotation.y -= delta.x*0.004*sensitivity
	pivot.rotation.x = clampf(pivot.rotation.x-delta.y*0.004*sensitivity,-1.3,1.3)

func _jump() -> void:
	if playing and active_car < 0 and player.is_on_floor():
		player.velocity.y = 5.3

func _swap() -> void:
	weapon = 0
	_update_weapon()

func _reload() -> void:
	if weapon > 0 and ammo[weapon] < capacity[weapon] and money >= 5:
		money -= 5
		ammo[weapon] = capacity[weapon]
		cooldown = 0.8

func _fire() -> void:
	if cooldown > 0 or active_car >= 0:
		return
	if weapon > 0:
		if ammo[weapon] <= 0:
			_reload()
			return
		ammo[weapon] -= 1
		wanted = maxi(wanted,1)
		wanted_clock = 25
	cooldown = fire_delay[weapon]
	recoil = 0.12
	var origin := camera.global_position
	var reach := 2.2
	var end := origin-camera.global_basis.z*reach
	var query := PhysicsRayQueryParameters3D.create(origin,end)
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		for i in range(people.size()-1,-1,-1):
			if people[i]["body"] == hit["collider"]:
				people[i]["hp"] -= damage[weapon]
				wanted = mini(5,wanted+1)
				wanted_clock = 35
				if people[i]["hp"] <= 0:
					people[i]["body"].queue_free()
					people.remove_at(i)
				break

func _interact() -> void:
	if active_car >= 0:
		_exit_car()
		return
	var best := 3.2
	for i in range(cars.size()):
		var b: CharacterBody3D = cars[i]["body"]
		var dist := player.position.distance_to(b.position)
		if dist < best:
			best = dist
			active_car = i
	if active_car >= 0:
		player.collision_layer = 0
		player.collision_mask = 0
		hand.hide()
		pivot.position.y = 2.1
		drive_speed = 0

func _exit_car() -> void:
	if active_car < 0:
		return
	var b: CharacterBody3D = cars[active_car]["body"]
	player.position = b.position+b.global_basis.x*2.1+Vector3.UP*0.2
	active_car = -1
	player.collision_layer = 1
	player.collision_mask = 1
	hand.show()
	pivot.position.y = 1.58
	drive_speed = 0

func _physics_process(dt: float) -> void:
	if not playing:
		return
	var axis := move_axis
	if Input.is_key_pressed(KEY_W): axis.y -= 1
	if Input.is_key_pressed(KEY_S): axis.y += 1
	if Input.is_key_pressed(KEY_A): axis.x -= 1
	if Input.is_key_pressed(KEY_D): axis.x += 1
	axis = axis.limit_length()
	if active_car < 0:
		var wish := player.global_basis*Vector3(axis.x,0,axis.y)
		player.velocity.x = wish.x*5.7
		player.velocity.z = wish.z*5.7
		if not player.is_on_floor():
			player.velocity.y -= 15*dt
		player.move_and_slide()
	else:
		var b: CharacterBody3D = cars[active_car]["body"]
		drive_speed = move_toward(drive_speed,-axis.y*19.0,dt*11)
		b.rotation.y -= axis.x*dt*1.5*clampf(absf(drive_speed)/3,0,1)
		b.velocity = -b.global_basis.z*drive_speed
		b.move_and_slide()
		if b.get_slide_collision_count()>0:
			drive_speed *= 0.55
		player.position = b.position
		player.rotation.y = b.rotation.y
	player.position.x = clampf(player.position.x,-EDGE,EDGE)
	var coast_limit := 260.0 if absf(player.position.x) < 4.2 else EDGE
	player.position.z = clampf(player.position.z,-EDGE,coast_limit)
	if note_clock > 0:
		note_clock -= dt
		if note_clock <= 0:
			note_label.text = ""
	cooldown = maxf(0,cooldown-dt)
	if firing:
		_fire()
	recoil = move_toward(recoil,0,dt*0.7)
	hand.position.z = -0.63+recoil
	hand.position.y = -0.33+sin(Time.get_ticks_msec()*0.012)*axis.length()*0.017
	_update_people(dt)
	if wanted > 0:
		wanted_clock -= dt
		if wanted_clock <= 0:
			wanted -= 1
			wanted_clock = 15
		var police_count := 0
		for p in people:
			if p["police"]: police_count += 1
		if police_count < wanted*2:
			var offset := Vector3(rng.randf_range(-18,18),0,rng.randf_range(-18,18))
			if offset.length() < 10: offset.z += 14
			_make_person(true,player.position+offset)
	if not story_complete and mission_index < 6 and player.position.distance_to(target.position) < 3.0:
		money += 150
		mission_index += 1
		if mission_index == 6:
			note_label.text = "Проверь телефон: счёт за жильё $1000."
		else:
			var notes := ["", "Город связан с материком старым мостом.", "С 1947 года шахтёры исчезают.", "В тоннеле тихо. Что произошло здесь?", "Пора вернуться к остальным.", "Проверь телефон: счёт за жильё $1000."]
			note_label.text = notes[mission_index]
		note_clock = 6.0
		_set_target()
		_save_game()
	if health <= 0:
		_exit_car()
		health = 100
		money = maxi(0,money-100)
		wanted = 0
		player.position = HOME
		_save_game()
	if player.position.y < -10:
		player.position = HOME
	_refresh_hud()

func _update_people(dt: float) -> void:
	for p in people:
		var b: CharacterBody3D = p["body"]
		p["turn"] -= dt
		var dir := Vector3(sin(p["dir"]),0,cos(p["dir"]))
		var speed := 1.4
		if p["police"] and wanted > 0:
			dir = player.position-b.position
			dir.y = 0
			if dir.length() < 2.4:
				health -= dt*8
			dir = dir.normalized()
			speed = 3.2
		elif p["turn"] < 0 or b.get_slide_collision_count()>0:
			p["dir"] = rng.randf_range(-PI,PI)
			p["turn"] = rng.randf_range(2,7)
		b.velocity.x = dir.x*speed
		b.velocity.z = dir.z*speed
		b.velocity.y -= dt*14
		b.move_and_slide()
		b.rotation.y = atan2(-dir.x,-dir.z)
		p["phase"] += dt*speed*5
		var blink: float = 0.13 if fmod(p["phase"], 19.0) < 0.38 else 1.0
		for iris in p["eyes"]:
			iris.scale.y = 0.057 * blink
		p["left"].rotation.x = sin(p["phase"])*0.45
		p["right"].rotation.x = -sin(p["phase"])*0.45
		if absf(b.position.x)>EDGE or absf(b.position.z)>EDGE or b.position.y < -8:
			b.position = _street_position()

func _set_target() -> void:
	target.visible = not story_complete and mission_index < 6
	target.position = checkpoints[mini(mission_index,checkpoints.size()-1)]

func _refresh_hud() -> void:
	var rounds := "—" if weapon == 0 else str(ammo[weapon])+"/"+str(capacity[weapon])
	stats.text = "HP %d   $%d   %s\n%s  %s" % [int(health),money,"★".repeat(wanted)+"☆".repeat(5-wanted),weapon_names[weapon],rounds]
	mission_label.text = "Свободная игра • пролог завершён" if story_complete else story_notes[mini(mission_index,story_notes.size()-1)]
	stats.text = HEROES[hero] + "  |  " + stats.text
	var delta := target.position-player.position
	map_label.text = "" if story_complete else "Цель: %.0f м  •  X %.0f / Z %.0f" % [delta.length(),target.position.x,target.position.z]

func _save_game() -> void:
	var f := FileAccess.open("user://save.json",FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"money":money,"mission":mission_index,"weapon":weapon,"ammo":ammo,"hero":hero,"story_complete":story_complete}))

func _load_game() -> void:
	if not FileAccess.file_exists("user://save.json"):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))
	if data is Dictionary:
		money = maxi(0,int(data.get("money",250)))
		mission_index = clampi(int(data.get("mission",0)),0,checkpoints.size())
		hero = clampi(int(data.get("hero",0)),0,2)
		story_complete = bool(data.get("story_complete",false))
		weapon = 0
		var saved = data.get("ammo",[])
		if saved is Array and saved.size()==4:
			for i in range(4):
				ammo[i] = clampi(int(saved[i]),0,capacity[i])
		_set_target()

func _flush_static_boxes() -> void:
	for color in static_boxes:
		var instances: Array = static_boxes[color]
		var mesh := BoxMesh.new()
		mesh.material = _material(color)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = instances.size()
		for i in range(instances.size()):
			mm.set_instance_transform(i,instances[i])
		var group := MultiMeshInstance3D.new()
		group.multimesh = mm
		add_child(group)
	static_boxes.clear()

func _sign(at: Vector3, words: String, angle: float = 0.0) -> void:
	var l := Label3D.new()
	l.text = words
	l.font_size = 70
	l.pixel_size = 0.009
	l.outline_size = 8
	l.modulate = Color("#fff2cf")
	add_child(l)
	l.position = at
	l.rotation.y = angle

func _make_landmarks() -> void:
	# Baltic Sea surrounds the island; mainland is visible across the bridge.
	_box(self,Vector3(0,-0.65,0),Vector3(1700,0.12,1700),Color("#397d9c"))
	_box(self,Vector3(0,-0.2,280),Vector3(300,0.8,100),Color("#87a36d"),true)
	_box(self,Vector3(0,0.12,207),Vector3(10,0.25,60),Color("#777d81"),true)
	for side in [-1,1]:
		_box(self,Vector3(side*4.8,0.9,207),Vector3(0.18,0.22,60),Color("#c6d0cc"))
		for i in range(10):
			_box(self,Vector3(side*4.8,0.55,180+i*6),Vector3(0.16,1.1,0.16),Color("#697c80"),true)
	_sign(Vector3(0,3.8,173),"SAN VERO",PI)
	# Dilapidated home, with walkable doorway and visible furniture.
	var h := Vector3(21,0,21)
	var wall := Color("#9e907e")
	_box(self,h+Vector3(0,0.26,0),Vector3(12,0.16,10),Color("#897a61"),true)
	_box(self,h+Vector3(0,1.65,-4.9),Vector3(12,3,0.28),wall,true)
	for side in [-1,1]:
		_box(self,h+Vector3(side*5.9,1.65,0),Vector3(0.28,3,10),wall,true)
		_box(self,h+Vector3(side*3.65,1.65,4.9),Vector3(4.5,3,0.28),wall,true)
	_box(self,h+Vector3(0,2.85,4.9),Vector3(3.0,0.55,0.28),wall,true)
	_box(self,h+Vector3(-2.2,3.2,0),Vector3(7.5,0.2,10.6),Color("#67574c"),true)
	_box(self,h+Vector3(4.7,3.1,-1.0),Vector3(2.4,0.2,8.0),Color("#67574c"),true)
	for i in range(3):
		_box(self,h+Vector3(-3.9+i*3.4,0.55,-3.3),Vector3(2.2,0.4,1.1),Color("#6f5444"),true)
		_box(self,h+Vector3(-3.9+i*3.4,0.8,-3.3),Vector3(2.05,0.18,1.0),Color("#a3a99b"))
	for i in range(14):
		var x := rng.randf_range(-5,5)
		var z := rng.randf_range(6,10)
		_box(self,h+Vector3(x,0.32,z),Vector3(0.3,0.2,0.5),Color("#847665"))
	_sign(h+Vector3(0,3.45,5.1),"ДОМ")
	for i in range(3):
		var model := _make_hero_model(i)
		model.position = h+Vector3(-3.7+i*3.7,0.35,-1.2)
		hero_models.append(model)
	# Mining district. Opening faces south; the tunnel can be explored on foot.
	var m := Vector3(147,0,-147)
	var rock := Color("#666564")
	var timber := Color("#56483d")
	_box(self,m+Vector3(0,0.2,0),Vector3(12,0.25,24),Color("#504942"),true)
	for side in [-1,1]:
		_box(self,m+Vector3(side*4.7,2.1,0),Vector3(4.5,4,22),rock,true)
		_box(self,m+Vector3(side*2.35,1.9,11.1),Vector3(0.42,3.8,0.5),timber,true)
		_box(self,m+Vector3(side*0.65,0.4,0),Vector3(0.12,0.08,23),Color("#81756a"))
	_box(self,m+Vector3(0,4.3,0),Vector3(14,1,23),rock,true)
	_box(self,m+Vector3(0,2.1,-11),Vector3(6,4.0,0.4),rock,true)
	_box(self,m+Vector3(0,3.75,11.1),Vector3(5.2,0.48,0.65),timber,true)
	for i in range(7):
		_box(self,m+Vector3(0,0.36,-9+i*3),Vector3(2,0.10,0.32),timber)
	for i in range(5):
		_sphere(self,m+Vector3(-6.5+i*3.2,4.1,-2+i%2*4),Vector3(4.0,4.4,5.0),rock)
	_sign(m+Vector3(0,4.2,11.5),"ШАХТА • 1947")
	_sign(m+Vector3(0,1.7,-10.65),"ЗАКРЫТО")
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("#f3c58b")
	lamp.light_energy = 0.7
	lamp.omni_range = 9.0
	add_child(lamp)
	lamp.position = m+Vector3(0,2.8,7)
	# Mine hoist and coastal industrial relics.
	for side in [-1,1]:
		_box(self,m+Vector3(side*10,4.5,0),Vector3(0.5,9,0.5),timber,true)
	_box(self,m+Vector3(0,9,0),Vector3(20.5,0.6,0.6),timber,true)
	_box(self,m+Vector3(10,0.8,6),Vector3(3,1.6,2),Color("#8d5a41"),true)

func _hero_color(i: int) -> Color:
	return [Color("#ae5639"),Color("#e9e9df"),Color("#8bb8d6")][i]

func _update_hero() -> void:
	hero_sleeve.material_override = _material(_hero_color(hero))
	for part in hero_hand_skin:
		part.material_override = _material(_hero_skin(hero))
	for i in range(hero_models.size()):
		hero_models[i].visible = i != hero
	if is_instance_valid(hero_button):
		hero_button.text = HEROES[hero]

func _cycle_hero() -> void:
	if active_car >= 0:
		return
	hero = (hero+1)%HEROES.size()
	_update_hero()
	_save_game()

# Character meshes are built from original tapered and faceted geometry.
# Design references: Miku Nakano, real-world Sunny (OMORI); Niko is original.
func _hero_skin(i: int) -> Color:
	return [Color("#cf9b75"),Color("#efd6bc"),Color("#f0cbb6")][i]

func _hero_oval(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 12
	mesh.rings = 7
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = _material(color)
	parent.add_child(inst)
	inst.position = at
	inst.scale = size
	return inst

func _hero_limb(parent: Node3D, a: Vector3, b: Vector3, r0: float, r1: float, color: Color, sides: int = 9) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.height = a.distance_to(b)
	mesh.bottom_radius = r0
	mesh.top_radius = r1
	mesh.radial_segments = sides
	mesh.rings = 0
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = _material(color)
	parent.add_child(inst)
	inst.position = (a+b)*0.5
	inst.basis = Basis(Quaternion(Vector3.UP,(b-a).normalized()))
	return inst

func _hero_wedge(parent: Node3D, points: PackedVector3Array, color: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in [0,2,1,0,1,3,1,2,3,2,0,3]:
		st.add_vertex(points[i])
	st.generate_normals()
	var inst := MeshInstance3D.new()
	inst.mesh = st.commit()
	inst.material_override = _material(color)
	parent.add_child(inst)

func _make_hero_model(i: int) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var skin := _hero_skin(i)
	var hair: Color = [Color("#584136"),Color("#17191e"),Color("#9a5c51")][i]
	var dark := Color("#272a32")
	var top := _hero_color(i)
	var pants: Color = [Color("#455764"),Color("#c1aa82"),Color("#436954")][i]
	var shoulder: float = [0.245,0.202,0.218][i]
	var height: float = [1.84,1.72,1.78][i]
	var body_top := 1.29
	var waist := 0.83
	var hip := 0.73
	var leg_color := dark if i == 2 else pants
	for side in [-1,1]:
		var x: float = side*0.115
		if i == 0:
			_hero_limb(root,Vector3(x,0.17,0),Vector3(x,hip,0),0.086,0.112,pants)
		elif i == 1:
			_hero_limb(root,Vector3(x,0.16,0),Vector3(x,0.30,0),0.069,0.073,Color("#f0efea"))
			_hero_limb(root,Vector3(x,0.30,0),Vector3(x,0.54,0),0.073,0.088,skin)
			_hero_limb(root,Vector3(x,0.53,0),Vector3(x,hip,0),0.112,0.115,pants)
		else:
			_hero_limb(root,Vector3(x,0.17,0),Vector3(x,hip,0),0.072,0.094,leg_color)
		_hero_oval(root,Vector3(x,0.095,0.065),Vector3(0.205,0.16,0.34),dark)
		_hero_oval(root,Vector3(x,0.055,0.065),Vector3(0.208,0.07,0.34),Color("#b6b7b0") if i == 0 else dark)
	if i == 2:
		_hero_limb(root,Vector3(0,0.58,0),Vector3(0,0.87,0),0.265,0.18,pants,14)
		for k in range(12):
			var angle := k*TAU/12
			var out := Vector3(sin(angle),0,cos(angle))
			_hero_limb(root,out*0.251+Vector3(0,0.59,0),out*0.177+Vector3(0,0.85,0),0.014,0.010,Color("#345746"),5)
	else:
		_hero_oval(root,Vector3(0,0.81,0),Vector3(0.43,0.25,0.30),pants)
	# Torso tapers toward waist, with shoulders, collar, and distinct outfits.
	_hero_limb(root,Vector3(0,waist,0),Vector3(0,body_top-0.09,0),0.18,shoulder,Color("#252937") if i==1 else top,12)
	_hero_oval(root,Vector3(0,body_top-0.06,0),Vector3(shoulder*2,0.20,0.31),Color("#252937") if i==1 else top)
	_hero_limb(root,Vector3(0,1.25,0),Vector3(0,1.43,0),0.092,0.087,skin)
	for side in [-1,1]:
		var sx: float = side*shoulder
		var elbow := Vector3(side*(shoulder+0.075),0.96,0.015)
		var wrist := Vector3(side*(shoulder+0.09),0.72,0.08)
		if i == 1:
			_hero_limb(root,Vector3(sx,1.21,0),Vector3(side*(shoulder+0.055),1.08,0),0.086,0.070,top)
			_hero_limb(root,Vector3(side*(shoulder+0.055),1.08,0),elbow,0.069,0.057,skin)
			_hero_limb(root,elbow,wrist,0.057,0.044,skin)
		else:
			_hero_limb(root,Vector3(sx,1.21,0),elbow,0.095,0.074,top)
			_hero_limb(root,elbow,wrist,0.074,0.055,top)
		_hero_oval(root,wrist+Vector3(0,-0.055,0.012),Vector3(0.105,0.15,0.105),skin)
	# Small lapels, front panel, seams and buttons.
	if i == 0:
		_box(root,Vector3(0,1.065,0.19),Vector3(0.105,0.36,0.025),Color("#d6c6a9"))
		for side in [-1,1]:
			_box(root,Vector3(side*0.12,0.99,0.163),Vector3(0.105,0.045,0.024),Color("#754333"))
		_box(root,Vector3(0,0.86,0.16),Vector3(0.36,0.055,0.05),Color("#71453a"))
	else:
		for side in [-1,1]:
			var collar := _box(root,Vector3(side*0.055,1.25,0.16),Vector3(0.10,0.13,0.025),Color("#f2f1e9"))
			collar.rotation.z = side*0.48
		if i == 2:
			for k in range(4):
				_hero_oval(root,Vector3(0,0.93+k*0.079,0.185),Vector3(0.031,0.031,0.022),Color("#5b7994"))
	# Head: a modeled jaw, ears, cheeks, eyes, nose, eyebrows and mouth.
	var y := 1.58
	var head_w: float = [0.39,0.35,0.38][i]
	_hero_oval(root,Vector3(0,y,0),Vector3(head_w,0.48,0.39),skin)
	_hero_oval(root,Vector3(0,y-0.12,0.018),Vector3(head_w*0.87,0.25,0.34),skin)
	for side in [-1,1]:
		_hero_oval(root,Vector3(side*head_w*0.49,y-0.005,0),Vector3(0.080,0.13,0.085),skin)
		var ex: float = side*0.074
		if i != 2 or side == 1:
			_hero_oval(root,Vector3(ex,y+0.015,0.179),Vector3(0.093,0.067,0.037),Color("#fff6e8") if i != 1 else Color("#ddd6ca"))
			_hero_oval(root,Vector3(ex,y+0.016,0.195),Vector3(0.048,0.053,0.023),Color("#5b83b9") if i==2 else dark)
			_hero_oval(root,Vector3(ex-0.008,y+0.030,0.206),Vector3(0.015,0.015,0.009),Color("#ffffff"))
		var brow := _box(root,Vector3(ex,y+0.078,0.174),Vector3(0.085,0.018,0.021),hair)
		brow.rotation.z = -side*0.10
	_hero_oval(root,Vector3(0,y-0.051,0.185),Vector3(0.066,0.075,0.085),skin.darkened(0.07))
	_hero_oval(root,Vector3(0,y-0.126,0.175),Vector3(0.092,0.019,0.022),Color("#825b51"))
	# Hair shell, then tapered locks. Hair on Miku covers one eye.
	_hero_oval(root,Vector3(0,y+0.13,-0.035),Vector3(head_w+0.045,0.30,0.42),hair)
	if i == 0:
		for k in range(5):
			var xx := -0.14+k*0.067
			var lock := _hero_oval(root,Vector3(xx,y+0.19+(k%2)*0.035,0.095),Vector3(0.12,0.17,0.22),hair)
			lock.rotation.z = -0.30
		# Niko's original rust work jacket and side-swept brown hair.
	elif i == 1:
		for k in range(5):
			var xx := -0.14+k*0.065
			_hero_wedge(root,PackedVector3Array([Vector3(xx-0.045,y+0.20,0.14),Vector3(xx+0.055,y+0.19,0.16),Vector3(xx+0.018,y+0.012+(k%2)*0.036,0.205),Vector3(xx,y+0.11,0.09)]),hair)
		for side in [-1,1]:
			_hero_oval(root,Vector3(side*0.16,y+0.045,-0.04),Vector3(0.11,0.23,0.30),hair)
	else:
		_hero_oval(root,Vector3(0,y-0.10,-0.13),Vector3(0.42,0.64,0.23),hair)
		for side in [-1,1]:
			var lock := _hero_oval(root,Vector3(side*0.184,y-0.07,-0.015),Vector3(0.14,0.55,0.22),hair)
			lock.rotation.z = side*0.10
		var fringe := _hero_oval(root,Vector3(-0.082,y+0.06,0.177),Vector3(0.17,0.31,0.115),hair)
		fringe.rotation.z = -0.45
		_hero_oval(root,Vector3(0.087,y+0.16,0.14),Vector3(0.19,0.12,0.18),hair)
		# Signature blue headphones rest around her neck.
		var band := TorusMesh.new()
		band.inner_radius = 0.105
		band.outer_radius = 0.13
		band.rings = 20
		band.ring_segments = 8
		var bm := MeshInstance3D.new()
		bm.mesh = band
		bm.material_override = _material(Color("#36547c"))
		root.add_child(bm)
		bm.position = Vector3(0,1.30,0.015)
		for side in [-1,1]:
			_hero_oval(root,Vector3(side*0.13,1.235,0.108),Vector3(0.105,0.145,0.12),Color("#346ab0"))
			_hero_oval(root,Vector3(side*0.15,1.235,0.17),Vector3(0.062,0.095,0.025),Color("#85b6df"))
	root.scale = Vector3.ONE*(height/1.82)
	var tag := Label3D.new()
	tag.text = HEROES[i]
	tag.position = Vector3(0,2.0,0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.add_child(tag)
	return root
