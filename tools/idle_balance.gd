extends SceneTree
func _init() -> void:
	var idle := Idle.new()
	var sim := Sim.new(3, {}, "", idle)
	sim.fx_on = false
	var deaths := 0
	var last_min := -1
	var gt := 0.0
	var t0 := Time.get_ticks_msec()
	while gt < 60 * 45:
		var was := sim.mode
		sim.step(1.0 / 30.0, 1)
		gt += 1.0 / 30.0
		if was == "dying" and sim.mode == "play":
			deaths += 1
		var m := int(gt / 60)
		if m != last_min and m % 3 == 0:
			last_min = m
			print("%2d min: stage %d best %d, gold %.0f, gu %s, deaths %d, shards %.1f, enemies %d, prestige gain %d" % [m, idle.stage, idle.best, idle.gold, idle.gu, deaths, idle.shard_acc, sim.en.size(), idle.prestige_gain()])
	print("wall %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	quit()
