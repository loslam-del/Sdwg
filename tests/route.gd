extends SceneTree
var g
func _initialize():
	call_deferred("run")
func run():
	if OS.get_environment("SV_TEST")!="1":
		quit(2)
		return
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g._new_game()
	while g.story.mode=="talk":g.story.primary()
	var paths = [
		[1,[21,29],[21,42],[46,42]],
		[2,[21,29],[21,42],[-4,42]],
		[3,[-2,42],[21,42],[21,28]],
		[4,[21,23.6],[21,30],[35,39]],
		[5,[36,40],[42,42],[42,126]],
		[6,[42,124],[42,42],[21,42],[21,28]],
		[7,[21,29],[21,42],[0,42],[0,84],[4,84]],
		[8,[2,84],[0,84],[0,42],[31,42],[31,31]],
		[9,[21,29],[21,42],[46,42]],
		[10,[42,47],[42,126],[84,126],[84,146]],
		[11,[42,42],[17,42],[17,28]]]
	for route in paths:
		var step = route.pop_front()
		var start = route.pop_front()
		g.story.go(step,Vector3(start[0],.4,start[1]))
		for pt in route:
			for k in 1400:
				if not g.playing:break
				var diff = Vector3(pt[0],0,pt[1])-g.player.position
				diff.y=0
				if diff.length()<.24:break
				var local = g.player.basis.inverse()*diff.normalized()
				g.move_axis = Vector2(local.x,local.z)
				await physics_frame
		print("ROUTE ",step," ",g.player.position," ",g.story.mode)
		if g.playing: quit(1);return
	quit()
