extends SceneTree
var game
var s
func _initialize():
	call_deferred("run")

func load_world():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	s = game.story

func advance():
	for i in 20:
		if s.mode!="talk": return
		s.primary()
	assert(false)

func run():
	if OS.get_environment("SV_TEST")!="1":
		quit(2)
		return
	load_world()
	game._new_game()
	assert(game.hero==1)
	assert(s.miku.get_surface_override_material(24)!=null)
	advance()
	for i in range(1,12):
		print("Checking ",i," ",s.objective()," balance ",game.money)
		assert(game.mission_index==i and game.playing and s.mode=="")
		assert(game.hero==s.STEPS[i][1])
		assert(game.chapter.time_left==1080)
		game.chapter.pay_rent()
		assert(not game.chapter.rent_paid)
		game.player.position = game.target.position + Vector3.UP*.1
		s.check_arrival()
		assert(not game.playing)
		advance()
		if i in [1,9]:
			assert(s.mode=="sort")
			s.sort_box(not s.glass())
			assert(s.count==0)
			for k in 5: s.sort_box(s.glass())
			assert(s.mode=="press")
		if i in [1,2,9]:
			s.primary()
			assert(s.count==0)
			for k in 3:
				for t in 150:
					s._process(.016)
					if s.tick.position.x>s.zone.position.x+20: break
				s.primary()
			advance()
		if i==2:
			assert(s.miku.get_surface_override_material(24)==null)
			game.free()
			load_world()
			game._start_game()
			assert(s.miku.get_surface_override_material(24)==null)
		if i==10:
			for t in 1100:
				if s.mode=="race": s.race_step(1./60)
			assert(s.mode=="talk" and game.money==550)
			advance()
			for t in 1100:
				if s.mode!="race": break
				s.race_step(1./60)
				if s.tick.position.x>650 and s.mode=="race": s.primary()
			advance()
			assert(game.money==1000)
	assert(game.mission_index==12 and game.money==1000)
	game.chapter.open_phone()
	game.chapter.pay_rent()
	game.chapter.pay_rent()
	assert(game.story_complete and game.money==0)
	game.free()
	load_world()
	assert(game.chapter.rent_paid and game.story_complete and game.money==0)
	game._new_game()
	assert(game.money==250 and not game.chapter.rent_paid and game.hero==1)
	print("PASS: story, minigames, retry, save/load, receipt, payment and reset")
	quit()
