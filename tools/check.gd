extends SceneTree
## Headless check: plays full runs with auto-pick, asserts each ends in win or
## loss within the time limit, prints per-frame sim cost.
## Run: godot --headless --path . -s tools/check.gd

func _init() -> void:
	var seeds := [2]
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
	# plan-B upgrades reach the run
	var up := Sim.new(4, {"vit": 10, "reroll": 3, "start": 1, "might": 2})
	assert(up.p.max_hp == 200 and up.p.hp == 200, "vit")
	assert(up.rerolls == 5, "reroll")
	assert(is_equal_approx(up.st.dmg, 1.1), "might")
	up.fx_on = false
	up.step(1.0 / 60.0, 1)
	assert(up.mode == "pick" and up.pick_chest and up.hand_rar >= 2, "start gift is a rare+ pick")
	print("upgrades OK")
	# idle: endless stages, gold, death falls back, prestige, offline, engrave
	var idl := Idle.new()
	var isim := Sim.new(5, {}, "", idl)
	isim.fx_on = false
	var it := 0.0
	while idl.stage < 3 and it < 600:
		isim.step(1.0 / 30.0, 1)
		it += 1.0 / 30.0
	assert(idl.stage >= 3 and idl.gold + idl.gu.size() > 0, "idle clears stages and earns gold")
	isim.p.hp = 0.1
	isim.p.inv = 0
	isim.hit_player(9999)
	for i in 120:
		isim.step(1.0 / 30.0, 1)
	assert(isim.mode == "play" and idl.stage == 1, "death falls back two stages and keeps going")
	idl.best = 26
	idl.gold = 5
	assert(idl.prestige() > 0 and idl.mem > 0 and idl.gold == 0 and idl.gu.is_empty() and idl.stage == 1, "prestige")
	idl.rate_gold = 2
	var off := idl.offline(1e9)
	assert(is_equal_approx(off[0], 2 * Idle.OFFLINE_CAP * 0.5), "offline 50%, 8 h cap")
	idl.engrave("multi", 4, 1)
	idl.engrave("chain", 2, 1)
	assert(idl.engr.keys() == ["chain"], "engrave keeps the newest within slots")
	assert(Sim.new(1, {}, "", idl).lv("chain") == 2, "idle hero carries engraves")
	print("idle OK (stage 3 in %.0f s)" % it)
	# stress: 1200 enemies on screen, 3x speed
	var sim := Sim.new(9)
	sim.fx_on = false
	sim.t = 420
	sim.lvl = 30
	sim.next_swarm = 1e9
	sim.next_elite = 1e9
	sim.boss_idx = 3
	for id in ["multi", "blast", "chain", "aura", "orbit", "pyre", "shard"]:
		sim.L[id] = 4
	sim.L["overload"] = 1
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
		for q in sim.exq:
			assert(q.gen <= Sim.MAX_GEN, "chain reaction went deeper than MAX_GEN")
	# a chain reaction dies out: stop new hits and the explosion queue drains
	sim.st.count = 0
	sim.st.aura = 0
	sim.st.orbit = 0
	sim.st.storm = 0
	sim.bul.clear()
	var drain := 0
	while not sim.exq.is_empty() and drain < 600:
		sim.update(1.0 / 60.0, 1.0 / 60.0)
		drain += 1
	assert(sim.exq.is_empty(), "explosions kept chaining")
	print("chain drained in %.2f s" % (drain / 60.0))
	print("stress: %d enemies at start, peak %d, %.2f ms per frame at 3x" % [1200, peak, (Time.get_ticks_usec() - t0) / 1000.0 / frames])
	print("CHECK OK")
	quit()
