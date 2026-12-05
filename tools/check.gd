extends SceneTree
## Headless check: plays full runs with auto-pick, asserts each ends in win or
## loss within the time limit, prints per-frame sim cost.
## Run: godot --headless --path . -s tools/check.gd

func _init() -> void:
	var seeds := [1, 2]
	for s in seeds:
		var sim := Sim.new(s)
		sim.fx_on = false
		var frames := 0
		var worst := 0.0
		var total := 0.0
		var peak := 0
		var picks := 0
		while sim.mode != "over" and frames < 60 * 700:
			if sim.mode == "pick":
				sim.choose(sim.best_card())
				picks += 1
				continue
			var t0 := Time.get_ticks_usec()
			sim.step(1.0 / 60.0, 1)
			var us := Time.get_ticks_usec() - t0
			total += us
			worst = maxf(worst, us)
			peak = maxi(peak, sim.en.size())
			frames += 1
		assert(sim.mode == "over", "run did not end")
		assert(sim.won or sim.t <= Sim.LIMIT_T + 1, "ran past limit")
		print("seed %d: %s at %s, Lv %d, kills %d, picks %d, peak enemies %d, avg %.2f ms, worst %.1f ms" % [
			s, "WIN" if sim.won else "LOSS", "%d:%02d" % [int(sim.t) / 60, int(sim.t) % 60], sim.lvl, sim.kills, picks, peak, total / frames / 1000.0, worst / 1000.0])
	# stress: 1200 enemies on screen, 3x speed
	var sim := Sim.new(9)
	sim.fx_on = false
	sim.t = 420
	sim.lvl = 30
	sim.next_swarm = 1e9
	sim.next_elite = 1e9
	sim.boss_idx = 3
	for id in ["multi", "blast", "chain", "aura", "orbit"]:
		sim.L[id] = 4
	sim.recalc()
	sim.p.max_hp = 1e9
	sim.p.hp = 1e9
	for i in 1200:
		var a := sim.rng.randf() * TAU
		var r := sim.rng.randf_range(120, 640)
		sim.spawn("grunt", cos(a) * r, sin(a) * r)
	var t0 := Time.get_ticks_usec()
	var frames := 120
	var peak := 0
	for f in frames:
		if sim.mode == "pick":
			sim.choose(sim.best_card())
		sim.step(1.0 / 60.0, 3)
		peak = maxi(peak, sim.en.size())
	print("stress: %d enemies at start, peak %d, %.2f ms per frame at 3x" % [1200, peak, (Time.get_ticks_usec() - t0) / 1000.0 / frames])
	print("CHECK OK")
	quit()
