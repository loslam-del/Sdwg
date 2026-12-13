extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	if OS.get_environment("SV_TEST")!="1":
		quit(2)
		return
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	var ui = g.terminal
	for i in 3:
		ui.slots(true)
		ui.choose(i,true)
		while g.story.mode=="talk": g.story.primary()
		g.money = 200+i
		g.chapter.save_now()
		g._pause_game()
		assert(g.slot_data(i).money==200+i)
	for i in [1,2,0]:
		ui.slots(false)
		ui.choose(i,false)
		assert(g.playing and g.slot==i and g.money==200+i)
		g._pause_game()
	ui.slots(true)
	ui.choose(1,true)
	assert(not g.playing and g.slot_data(1).money==201)
	ui.begin(1)
	assert(g.money==250 and g.slot_data(0).money==200 and g.slot_data(2).money==202)
	g.free()
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	assert(g.slot==1 and g.money==250)
	print("PASS: three save slots, load, overwrite prompt, restart")
	quit()
