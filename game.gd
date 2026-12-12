extends Node3D
# Original procedural city, first-person controller and mobile HUD.
var rng := RandomNumberGenerator.new()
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
var checkpoints := [Vector3(0,0,42), Vector3(84,0,0), Vector3(-84,0,-42), Vector3(0,0,-126)]
var materials: Dictionary = {}
const ROAD := 42.0
const EDGE := 170.0

func _ready() -> void:
	rng.seed = 7056
	_make_environment()
	_make_city()
	_make_player()
	for i in range(24):
		_make_car(i)
	for i in range(34):
		_make_person(false, _street_position())
	target = Node3D.new()
	add_child(target)
	_box(target, Vector3(0,0.12,0), Vector3(3,0.15,3), Color("#f6c94a"))
	_set_target()
	_make_ui()
	_load_game()
	_update_weapon()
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
	_box(self, Vector3(0,-0.5,0), Vector3(390,1,390), Color("#83ae65"), true)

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
	player.position = Vector3(0,0.3,8)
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
	camera.far = 260
	hand = Node3D.new()
	camera.add_child(hand)
	hand.position = Vector3(0.36,-0.33,-0.63)
	var sleeve := _box(hand,Vector3(0,-0.06,0.15),Vector3(0.18,0.19,0.42),Color("#2b8a80"))
	sleeve.rotation_degrees.x = -20
	_box(hand,Vector3(0,0.015,-0.05),Vector3(0.16,0.14,0.24),Color("#e3b18a"))
	_box(hand,Vector3(-0.09,0.02,-0.07),Vector3(0.065,0.1,0.13),Color("#dca781"))
	for k in range(4):
		_box(hand,Vector3(-0.06+k*0.04,0.065,-0.15),Vector3(0.036,0.09,0.08),Color("#e9bb94"))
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
	var shirt := Color("#344b77") if police else Color.from_hsv(rng.randf(),0.55,0.85)
	_box(b,Vector3(0,0.99,0),Vector3(0.47,0.61,0.29),shirt)
	_sphere(b,Vector3(0,1.52,0),Vector3(0.38,0.43,0.38),Color("#dfad83"))
	_box(b,Vector3(0,1.67,0.02),Vector3(0.36,0.10,0.33),Color("#4a3c36"))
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
	people.append({"body":b,"left":left,"right":right,"hp":100,"police":police,"dir":rng.randf_range(-PI,PI),"turn":rng.randf_range(1,5),"phase":rng.randf()*TAU})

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
	var fire := _button(hud,"FIRE",Vector2(1115,470),Vector2(135,135),Callable())
	fire.button_down.connect(func(): firing=true)
	fire.button_up.connect(func(): firing=false)
	_button(hud,"JUMP",Vector2(1010,600),Vector2(108,85),_jump)
	_button(hud,"CAR",Vector2(1130,615),Vector2(120,72),_interact)
	_button(hud,"SWAP",Vector2(1010,398),Vector2(100,65),_swap)
	_button(hud,"RELOAD",Vector2(1010,475),Vector2(100,65),_reload)
	_button(hud,"II",Vector2(1180,20),Vector2(70,62),_pause_game)
	menu = Control.new()
	layer.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.03,0.10,0.14,0.81)
	menu.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label(menu,"SUNNY",Vector2(100,95),94)
	_label(menu,"BOROUGH",Vector2(100,188),94)
	_label(menu,"OPEN CITY  /  FREE ROAM",Vector2(108,307),27)
	_button(menu,"PLAY / CONTINUE",Vector2(110,390),Vector2(400,85),_start_game)
	_button(menu,"NEW GAME",Vector2(110,490),Vector2(400,75),_new_game)
	_label(menu,"WASD / touch joystick • swipe to look",Vector2(110,610),22)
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
	player.position = Vector3(0,0.3,8)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	pivot.rotation = Vector3.ZERO
	health = 100
	money = 250
	wanted = 0
	mission_index = 0
	weapon = 0
	ammo = capacity.duplicate()
	_set_target()
	_update_weapon()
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
			KEY_Q: _swap()
			KEY_R: _reload()
			KEY_E: _interact()
			KEY_ESCAPE: _pause_game()

func _unhandled_input(event: InputEvent) -> void:
	if playing and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		firing = event.pressed

func _look(delta: Vector2) -> void:
	player.rotation.y -= delta.x*0.004
	pivot.rotation.x = clampf(pivot.rotation.x-delta.y*0.004,-1.3,1.3)

func _jump() -> void:
	if playing and active_car < 0 and player.is_on_floor():
		player.velocity.y = 5.3

func _swap() -> void:
	weapon = (weapon+1)%weapon_names.size()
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
	var reach := 2.2 if weapon == 0 else 65.0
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
	player.position.z = clampf(player.position.z,-EDGE,EDGE)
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
	if player.position.distance_to(target.position) < 3.0:
		money += 100
		mission_index += 1
		_set_target()
		_save_game()
	if health <= 0:
		_exit_car()
		health = 100
		money = maxi(0,money-100)
		wanted = 0
		player.position = Vector3(0,0.3,8)
		_save_game()
	if player.position.y < -10:
		player.position = Vector3(0,0.5,8)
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
		p["left"].rotation.x = sin(p["phase"])*0.45
		p["right"].rotation.x = -sin(p["phase"])*0.45
		if absf(b.position.x)>EDGE or absf(b.position.z)>EDGE or b.position.y < -8:
			b.position = _street_position()

func _set_target() -> void:
	target.position = checkpoints[mission_index%checkpoints.size()]

func _refresh_hud() -> void:
	var rounds := "—" if weapon == 0 else str(ammo[weapon])+"/"+str(capacity[weapon])
	stats.text = "HP %d   $%d   %s\n%s  %s" % [int(health),money,"★".repeat(wanted)+"☆".repeat(5-wanted),weapon_names[weapon],rounds]
	mission_label.text = "Checkpoint %d • reward $100" % (mission_index+1)
	var delta := target.position-player.position
	map_label.text = "Target: %.0f m  •  X %.0f / Z %.0f" % [delta.length(),target.position.x,target.position.z]

func _save_game() -> void:
	var f := FileAccess.open("user://save.json",FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"money":money,"mission":mission_index,"weapon":weapon,"ammo":ammo}))

func _load_game() -> void:
	if not FileAccess.file_exists("user://save.json"):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))
	if data is Dictionary:
		money = maxi(0,int(data.get("money",250)))
		mission_index = maxi(0,int(data.get("mission",0)))
		weapon = clampi(int(data.get("weapon",0)),0,3)
		var saved = data.get("ammo",[])
		if saved is Array and saved.size()==4:
			for i in range(4):
				ammo[i] = clampi(int(saved[i]),0,capacity[i])
		_set_target()
