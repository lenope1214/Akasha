class_name Sim
extends RefCounted
## Headless game logic, ported from the HTML prototype. No nodes, no input.
## A driver (the game view, or tools/check.gd) calls step() every frame and
## choose() when mode == "pick". Presentation-only things (particles, numbers,
## banners, shake, sounds) go out through `events` and never feed back in.

const FINAL_T := 480.0
const LIMIT_T := 600.0
const CELL := 64.0


class Player:
	var x := 0.0
	var y := 0.0
	var r := 12.0
	var hp := 100.0
	var max_hp := 100.0
	var inv := 0.0
	var fx := 1.0
	var fy := 0.0


class Enemy:
	var id := 0
	var type := ""
	var x := 0.0
	var y := 0.0
	var r := 0.0
	var hp := 0.0
	var max_hp := 0.0
	var spd := 0.0
	var dmg := 0.0
	var xp := 0
	var col := ""
	var sh := 0
	var big := false
	var flash := 0.0
	var burn := 0.0
	var burn_dps := 0.0
	var slow_t := 0.0
	var frozen := 0.0
	var orb_cd := 0.0
	var kx := 0.0
	var ky := 0.0
	var shoot_t := 2.0
	var dash_t := 0.0
	var dash_cd := 3.0
	var ang := 0.0
	var dead := false
	var boss_name := ""
	var is_final := false


class Bullet:
	var x := 0.0
	var y := 0.0
	var vx := 0.0
	var vy := 0.0
	var r := 0.0
	var dmg := 0.0
	var pierce := 0
	var bounce := 0
	var hits: Array = []
	var life := 0.0
	var kind := 0  # 0 main, 1 shard, 2 split
	var split := false
	var gen := 0
	var dead := false


class Shot:
	var x := 0.0
	var y := 0.0
	var vx := 0.0
	var vy := 0.0
	var r := 7.0
	var life := 6.0
	var dmg := 0.0
	var dead := false


class Gem:
	var x := 0.0
	var y := 0.0
	var v := 0
	var mag := false
	var s := 0.0
	var dead := false


class Item:
	var k := ""
	var x := 0.0
	var y := 0.0
	var t := 0.0
	var dead := false


class Stats:
	var dmg := 1.0
	var count := 1
	var pierce := 0
	var fire_cd := 0.5
	var crit := 0.05
	var crit_m := 2.0
	var bspd := 540.0
	var bsize := 5.0
	var bounce := 0
	var ignite := 0
	var burn_mul := 1.0
	var blast := 0
	var blast_r := 38.0
	var blast_burn := false
	var pyre := 0
	var chain := 0
	var bolt_mul := 1.0
	var storm := 0
	var aura := 0
	var aura_r := 70.0
	var slow := 0.25
	var freeze := false
	var shard := 0
	var orbit := 0
	var orb_size := 1.0
	var orb_spd := 2.8
	var saw := 0
	var blade_mul := 1.0
	var vamp := 0.0
	var spd := 195.0
	var magnet := 110.0
	var xp_mul := 1.0


var rng := RandomNumberGenerator.new()
var fx_on := true  ## false = skip presentation events (headless / fast sim)
var events: Array = []
var view_half := Vector2(640, 360)  ## half the visible world area, set by the view

var t := 0.0
var mode := "play"  # play | pick | dying | over
var p := Player.new()
var L := {}
var st := Stats.new()
var syn := {}
var tier := {}
var en: Array = []
var bul: Array = []
var es: Array = []
var gems: Array = []
var items: Array = []
var exq: Array = []
var novas: Array = []
var holes: Array = []
var lvl := 1
var xp := 0.0
var xp_n := 0
var pend := 0
var chest_pend := 0
var kills := 0
var combo := 0
var combo_t := 0.0
var max_combo := 0
var dmg_done := 0.0
var hitstop := 0.0
var lv_t := 0.0
var dead_t := 0.0
var sp_acc := 0.0
var fire_t := 0.0
var storm_t := 2.0
var nova_t := 3.0
var glac_t := 5.0
var tick_acc := 0.0
var orb_a := 0.0
var rerolls := 2
var ph_cd := 0.0
var next_id := 1
var next_elite := 70.0
var boss_idx := 0
var next_swarm := 50.0
var last_mile := 0
var boss: Enemy = null
var won := false
var warned := false
var hand: Array = []
var hand_rar := 1
var pick_chest := false
var grid := {}
## Chain-reaction depth. A kill caused by a chain reaction (corpse explosion,
## shard) may start at most MAX_GEN-1 more links, each weaker by GEN_DECAY,
## so one hit can't keep the screen exploding forever.
const MAX_GEN := 2
const GEN_DECAY := 0.6
var _gen := 0  # generation of the damage being dealt right now
var up := {}  ## permanent upgrade levels from Meta (plan B)
var pref := ""  ## auto-pick preferred tag, "" = balanced
var bosses_killed := 0
## Endless idle rules when set: stages instead of the 10-minute timeline, gold
## instead of XP and cards, death falls back two stages instead of ending.
var idle: Idle = null
var stage := 1
var stage_t := 0.0
var guard: Enemy = null  ## the enemy whose death clears the stage
var _ver := -1


func _init(seed_: int = 0, upgrades := {}, pref_tag := "", idle_: Idle = null) -> void:
	if seed_ != 0:
		rng.seed = seed_
	else:
		rng.randomize()
	up = upgrades
	pref = pref_tag
	rerolls = 2 + up.get("reroll", 0)
	chest_pend = up.get("start", 0)
	idle = idle_
	if idle:
		chest_pend = 0
		stage = idle.stage
		L = idle.engr.duplicate()
	xp_n = xp_next(1)
	recalc()
	p.hp = p.max_hp


## Shards earned by this run. Kept on the time curve, not on run count.
func reward() -> int:
	return kills / 20 + int(t) / 5 + bosses_killed * 40 + (150 if won else 0)


static func xp_next(l: int) -> int:
	return int(3 + l * 4 + l * l * 0.9)


func lv(id: String) -> int:
	return L.get(id, 0)


func reach() -> float:
	return maxf(view_half.x, view_half.y) * 2.0


func _ev(d: Dictionary) -> void:
	if fx_on:
		events.append(d)


func _banner(txt: String, sub: String, col: String) -> void:
	_ev({"k": "banner", "t": txt, "s": sub, "c": col})


func _shake(v: float) -> void:
	_ev({"k": "shake", "v": v})


func _flash(c: String, a: float) -> void:
	_ev({"k": "flash", "c": c, "a": a})


func _sfx(n: String) -> void:
	_ev({"k": "sfx", "n": n})


func _burst(x: float, y: float, c: String, n: int, sp: float) -> void:
	_ev({"k": "burst", "x": x, "y": y, "c": c, "n": n, "sp": sp})


func _fx(kind: String, d: Dictionary) -> void:
	d["k"] = "fx"
	d["kind"] = kind
	_ev(d)


func recalc() -> void:
	for k in Data.TAG:
		syn[k] = 0
	for a in Data.AUG:
		var l := lv(a["id"])
		if l > 0:
			syn[a["tag"]] += l
	for k in Data.TAG:
		var th: Array = Data.TAG[k]["t"]
		tier[k] = 0 if th.is_empty() else (2 if syn[k] >= th[1] else (1 if syn[k] >= th[0] else 0))
	st.dmg = (1 + 0.18 * lv("power")) * (1 + 0.05 * up.get("might", 0))
	st.count = 1 + lv("multi")
	st.pierce = lv("pierce")
	st.fire_cd = 0.5 / (1 + 0.18 * lv("haste"))
	st.crit = 0.05 + 0.08 * lv("crit")
	st.crit_m = 2 + 0.2 * lv("crit")
	st.bspd = 540.0 * (1.3 if tier["proj"] > 0 else 1.0)
	st.bsize = 5.0 * (1.3 if tier["proj"] > 0 else 1.0)
	st.bounce = 2 if tier["proj"] >= 2 else 0
	st.ignite = lv("ignite")
	st.burn_mul = 1.6 if tier["fire"] > 0 else 1.0
	st.blast = lv("blast")
	st.blast_r = (38 + 8 * lv("blast")) * (1.4 if tier["fire"] >= 2 else 1.0)
	st.blast_burn = tier["fire"] >= 2
	st.pyre = lv("pyre")
	st.chain = (lv("chain") + 1 + (2 if tier["bolt"] > 0 else 0)) if lv("chain") > 0 else 0
	st.bolt_mul = 1.8 if tier["bolt"] >= 2 else 1.0
	st.storm = lv("storm")
	st.aura = lv("aura")
	st.aura_r = (70 + 16 * st.aura) * (1.25 if tier["frost"] > 0 else 1.0)
	st.slow = minf(0.75, 0.25 + 0.06 * st.aura + (0.15 if tier["frost"] > 0 else 0.0))
	st.freeze = tier["frost"] >= 2
	st.shard = lv("shard")
	st.orbit = (lv("orbit") + 1 + (1 if tier["orbit"] > 0 else 0)) if lv("orbit") > 0 else 0
	st.orb_size = 2.0 if tier["orbit"] >= 2 else 1.0
	st.orb_spd = 2.8 * (1.5 if tier["orbit"] >= 2 else 1.0)
	st.saw = ceili(lv("saw") / 2.0)
	st.blade_mul = 1 + 0.15 * lv("saw")
	st.vamp = 0.4 * lv("vamp")
	var old_max := p.max_hp
	p.max_hp = 100.0 + 10 * up.get("vit", 0) + 25 * lv("vital")
	if p.max_hp > old_max:
		p.hp += p.max_hp - old_max
	p.hp = minf(p.hp, p.max_hp)
	st.spd = 195.0 * (1 + 0.1 * lv("swift"))
	st.magnet = 110.0 * (1 + 0.4 * lv("swift")) * (1 + 0.15 * up.get("magnet", 0))
	st.xp_mul = (1 + 0.15 * lv("greed")) * (1 + 0.06 * up.get("wis", 0))
	if idle:
		_ver = idle.ver
		st.dmg *= (1 + 0.1 * idle.gu_lv("atk")) * idle.mem_mul()
		st.fire_cd /= 1 + 0.04 * idle.gu_lv("rate")
		st.count += idle.gu_lv("multi")
		st.pierce += idle.gu_lv("pierce")
		st.crit += 0.01 * idle.gu_lv("crit")
		p.max_hp += 15 * idle.gu_lv("hp")
		p.hp = minf(p.hp, p.max_hp)


# ---------- spatial grid ----------
static func _hk(gx: int, gy: int) -> int:
	return (gx * 73856093) ^ (gy * 19349663)


func build_grid() -> void:
	grid.clear()
	for e: Enemy in en:
		if e.dead:
			continue
		var k := _hk(floori(e.x / CELL), floori(e.y / CELL))
		var a = grid.get(k)
		if a == null:
			grid[k] = [e]
		else:
			a.append(e)


## Enemies whose circle overlaps (x, y, r). Grid is rebuilt once per update,
## so enemies spawned this frame are not in it (same as the prototype).
func near(x: float, y: float, r: float) -> Array:
	var out := []
	var x0 := floori((x - r - 30) / CELL)
	var x1 := floori((x + r + 30) / CELL)
	var y0 := floori((y - r - 30) / CELL)
	var y1 := floori((y + r + 30) / CELL)
	for gx in range(x0, x1 + 1):
		for gy in range(y0, y1 + 1):
			var a = grid.get(_hk(gx, gy))
			if a == null:
				continue
			for e: Enemy in a:
				if e.dead:
					continue
				var dx := e.x - x
				var dy := e.y - y
				var rr := r + e.r
				if dx * dx + dy * dy <= rr * rr:
					out.append(e)
	return out


static func _alive(a: Array) -> Array:
	var out := []
	for o in a:
		if not o.dead:
			out.append(o)
	return out


# ---------- combat ----------
func hurt(e: Enemy, d: float, can_crit := false, col := "") -> bool:
	if e.dead:
		return false
	if e.frozen > 0 and st.freeze:
		d *= 1.5
	var crit := false
	if can_crit and rng.randf() < st.crit:
		d *= st.crit_m
		crit = true
	e.hp -= d
	e.flash = 0.07
	dmg_done += d
	_ev({"k": "num", "x": e.x, "y": e.y - e.r, "v": d, "crit": crit, "c": col})
	if crit and L.has("hole") and rng.randf() < 0.12 and holes.size() < 6:
		holes.append({"x": e.x, "y": e.y, "t": 2.4})
	if can_crit and st.freeze and rng.randf() < 0.12:
		e.frozen = 1.5
	if e.hp <= 0:
		kill(e)
	return crit


func burn(e: Enemy, dps: float) -> void:
	e.burn = 3.0
	e.burn_dps = maxf(e.burn_dps, dps)


func knock(e: Enemy, dx: float, dy: float, f: float) -> void:
	if e.big:
		f *= 0.15
	var d := sqrt(dx * dx + dy * dy)
	if d == 0:
		d = 1
	e.kx += dx / d * f
	e.ky += dy / d * f


func explode(x: float, y: float, r: float, dmg: float, delayed: bool, gen := 0) -> void:
	if exq.size() > 260:
		return
	exq.append({"x": x, "y": y, "r": r, "dmg": dmg, "gen": gen, "t": rng.randf_range(0.06, 0.12) if delayed else 0.0})


func do_explode(q: Dictionary) -> void:
	_fx("boom", {"x": q.x, "y": q.y, "r": q.r, "life": 0.38})
	_burst(q.x, q.y, "#ff9a3d", 10, q.r * 4)
	_burst(q.x, q.y, "#ffe0a0", 4, q.r * 2)
	_shake(1.6)
	_sfx("boom")
	_gen = q.gen
	for e: Enemy in near(q.x, q.y, q.r):
		hurt(e, q.dmg, false, "#ffb36b")
		if not e.dead:
			knock(e, e.x - q.x, e.y - q.y, 220)
			if st.blast_burn:
				burn(e, 4 * st.dmg * st.burn_mul * (1 + st.ignite))
	if L.has("overload"):
		chain(null, 3, q.dmg * 0.7 * st.bolt_mul, q.x, q.y)
	_gen = 0


func chain(from: Enemy, n: int, dmg: float, x0 := 0.0, y0 := 0.0) -> void:
	var px := from.x if from else x0
	var py := from.y if from else y0
	var hit := [from.id] if from else []
	var pts := [Vector2(px, py)]
	for k in n:
		var best: Enemy = null
		var bd := 175.0 * 175.0
		for e: Enemy in near(px, py, 175):
			if hit.has(e.id):
				continue
			var d := (e.x - px) ** 2 + (e.y - py) ** 2
			if d < bd:
				bd = d
				best = e
		if best == null:
			break
		hit.append(best.id)
		pts.append(Vector2(best.x, best.y))
		px = best.x
		py = best.y
		hurt(best, dmg, false, "#fff27a")
	if pts.size() > 1:
		_fx("zap", {"pts": pts, "life": 0.2})
		_sfx("zap")


func heal(v: float) -> void:
	p.hp = minf(p.max_hp, p.hp + v)


func kill(e: Enemy) -> void:
	if e.dead:
		return
	e.dead = true
	kills += 1
	combo += 1
	combo_t = 2.6
	max_combo = maxi(max_combo, combo)
	for m in Data.MILES:
		if combo == m[0] and last_mile < m[0]:
			last_mile = m[0]
			_banner(m[1], "%d 콤보" % m[0], m[2])
			_sfx("combo")
			_flash(m[2], 0.12)
	if idle:
		idle.earn(3 * e.xp * pow(1.12, stage - 1) * idle.mem_mul(), 0.0)
	else:
		drop_gem(e.x, e.y, e.xp)
	_burst(e.x, e.y, e.col, 40 if e.big else 7, 360.0 if e.big else 170.0)
	_sfx("kill")
	if st.vamp > 0:
		heal(st.vamp)
	var g := _gen + 1
	var decay := pow(GEN_DECAY, _gen)
	if g <= MAX_GEN and st.pyre > 0 and rng.randf() < 0.2 + 0.1 * st.pyre:
		explode(e.x, e.y, st.blast_r * 1.15, (14 + 7 * st.pyre) * st.dmg * decay, true, g)
	if g <= MAX_GEN and st.shard > 0 and bul.size() < 900:
		var n := st.shard + 2
		var a0 := rng.randf() * TAU
		for i in n:
			var a := a0 + i * TAU / n
			var b := Bullet.new()
			b.x = e.x
			b.y = e.y
			b.vx = cos(a) * 430
			b.vy = sin(a) * 430
			b.r = 4
			b.dmg = (8 + 4 * st.shard) * st.dmg * decay
			b.gen = g
			b.pierce = 1
			b.hits = [e.id]
			b.life = 0.45
			b.kind = 1
			bul.append(b)
	if e == guard:
		_clear_stage(e)
	elif e.type == "elite" and not idle:
		_item("chest", e.x, e.y)
		_shake(8)
		_flash("#ffb627", 0.25)
	if e.type == "boss":
		bosses_killed += 1
		hitstop = 0.18
		_shake(18)
		_flash("#ffffff", 0.7)
		_sfx("nova")
		boss = null
		for i in 10:
			var a := rng.randf() * TAU
			var d := rng.randf_range(20, 140)
			explode(e.x + cos(a) * d, e.y + sin(a) * d, 90, 200 * st.dmg, true, MAX_GEN)
		if idle:
			pass
		elif e.is_final:
			won = true
			_banner("최종 보스 격파!", "승리", "#ffd36b")
			mode = "dying"
			dead_t = 2.2
		else:
			_item("chest", e.x, e.y)
			_banner("보스 격파!", "보물 상자를 챙기세요", "#ffd36b")
	if rng.randf() < 1 / 450.0 and not idle:
		_item("mag", e.x, e.y)
	if rng.randf() < 1 / 320.0:
		_item("heal", e.x, e.y)


func _item(k: String, x: float, y: float) -> void:
	var it := Item.new()
	it.k = k
	it.x = x
	it.y = y
	items.append(it)


func drop_gem(x: float, y: float, v: int) -> void:
	if gems.size() > 380:
		gems[rng.randi() % gems.size()].v += v
		return
	var g := Gem.new()
	g.x = x + rng.randf_range(-4, 4)
	g.y = y + rng.randf_range(-4, 4)
	g.v = v
	gems.append(g)


func gain_xp(v: float) -> void:
	xp += v * st.xp_mul
	while xp >= xp_n:
		xp -= xp_n
		lvl += 1
		xp_n = xp_next(lvl)
		pend += 1


func hit_player(d: float) -> void:
	if p.inv > 0 or mode != "play":
		return
	d *= (pow(1.13, stage - 1) if idle else 1 + t / 600.0) * (1 - 0.04 * up.get("armor", 0))
	p.hp -= d
	p.inv = 0.6
	_shake(6)
	_flash("#ff2244", 0.25)
	_sfx("hurt")
	_ev({"k": "num", "x": p.x, "y": p.y - 20, "v": d, "crit": false, "c": "#ff6b86", "hurt": true})
	if p.hp <= 0:
		if L.has("phoenix") and ph_cd <= 0:
			p.hp = p.max_hp
			ph_cd = 60
			p.inv = 2
			nova(3)
			_banner("불사조 부활", "다시 일어섰습니다", "#ff9f1c")
			_sfx("leg")
		else:
			p.hp = 0
			mode = "dying"
			dead_t = 1.4
			_banner("쓰러짐", "", "#ff6b86")


func nova(mul: float) -> void:
	novas.append({"x": p.x, "y": p.y, "r": 0.0, "max": reach() * 0.8, "hit": {}, "dmg": (50 + lvl * 6) * st.dmg * mul})
	_sfx("nova")
	_shake(10)
	_flash("#bfefff", 0.3)


# ---------- spawning ----------
func spawn(type: String, x := NAN, y := NAN) -> Enemy:
	var d: Dictionary = Data.ET[type]
	var tm := t / 60.0
	var hp_m := 1 + tm * 0.75 + tm * tm * 0.16
	if idle:
		tm = 0
		hp_m = pow(1.15, stage - 1)
	if is_nan(x):
		var a := rng.randf() * TAU
		var R := view_half.length() + 40
		x = p.x + cos(a) * R
		y = p.y + sin(a) * R
	var e := Enemy.new()
	e.id = next_id
	next_id += 1
	e.type = type
	e.x = x
	e.y = y
	e.r = d.r
	e.big = d.get("big", false)
	e.hp = d.hp * (hp_m if idle or not e.big else 1.0)
	if type == "elite":
		e.hp = d.hp * hp_m * 0.6
	e.spd = d.spd * (1 + tm * 0.035) * rng.randf_range(0.9, 1.1)
	e.dmg = d.dmg
	e.xp = d.xp
	e.col = d.col
	e.sh = d.sh
	e.max_hp = e.hp
	en.append(e)
	return e


func spawner(dt: float) -> void:
	if idle:
		_stage_spawner(dt)
		return
	var rate := minf(320, (2.6 + t * 0.072) * (1 + maxi(0, lvl - 10) * 0.13))
	if t > FINAL_T + 90:
		rate *= 2.2
	sp_acc += rate * dt
	var cap := mini(1200, 380 + maxi(0, lvl - 9) * 55)
	while sp_acc >= 1:
		sp_acc -= 1
		if en.size() >= cap:
			break
		var r := rng.randf()
		spawn("runner" if t > 35 and r < 0.22 else ("tank" if t > 75 and r < 0.34 else "grunt"))
	if t >= next_elite:
		next_elite += 55
		spawn("elite")
		_banner("정예 출현", "쓰러뜨리면 보물 상자", "#ff9f1c")
	if t >= next_swarm:
		next_swarm += 45
		var n := mini(180, 30 + floori(t / 10) + maxi(0, lvl - 10) * 5)
		var R := reach() * 0.62
		for i in n:
			var a := i * TAU / n
			spawn("runner" if t > 200 else "grunt", p.x + cos(a) * R, p.y + sin(a) * R)
		_banner("포위!", "사방에서 몰려옵니다", "#e0457b")
	if boss_idx < Data.BOSSES.size() and t >= Data.BOSSES[boss_idx].t:
		var B: Dictionary = Data.BOSSES[boss_idx]
		boss_idx += 1
		var e := spawn("boss")
		e.hp = B.hp
		e.max_hp = B.hp
		e.boss_name = B.n
		e.is_final = B.get("final", false)
		if e.is_final:
			e.r = 70
			e.spd = 60
		boss = e
		_banner("최종 보스" if e.is_final else "보스 출현", B.n, "#ff3b5c")
		_sfx("boss")
		_shake(10)
	if t >= LIMIT_T - 30 and not warned:
		warned = true
		_banner("30초 남음", "최종 보스를 쓰러뜨리세요", "#ff3b5c")


# ---------- cards ----------
func rar_range(chest: bool) -> Array:
	var lo := 1 if t < 180 else (2 if t < 390 else 3)
	var hi := 2 if t < 60 else 3
	if chest:
		lo = mini(3, lo + 1)
	return [lo, maxi(lo, hi)]


func card_count() -> int:
	return mini(6, 3 + lv("insight") + (1 if L.has("akasha") else 0) + (1 if combo >= 300 else 0))


func req_ok(id: String) -> bool:
	match id:
		"nova": return lvl >= 6
		"split": return lv("multi") >= 2
		"hole": return lv("crit") >= 2
		"overload": return lv("blast") + lv("pyre") >= 1 and lv("chain") + lv("storm") >= 1
		"phoenix": return lvl >= 8
		"frenzy": return lvl >= 5
		"akasha": return lvl >= 12
		"glacier": return lv("aura") + lv("shard") >= 2
	return true


func roll_cards(chest: bool) -> Array:
	var pool := []
	for a in Data.AUG:
		if lv(a.id) < a.max and req_ok(a.id):
			pool.append(a)
	var rg := rar_range(chest)
	var lo: int = rg[0]
	var hi: int = rg[1]
	var ws := []
	var wt := 0.0
	for r in range(lo, hi + 1):
		var w := hi - r + 1 + (lvl * 0.04 if r == hi else 0.0)
		ws.append(w)
		wt += w
	var q0 := rng.randf() * wt
	hand_rar = lo
	for i in ws.size():
		q0 -= ws[i]
		if q0 <= 0:
			hand_rar = lo + i
			break
	var out := []
	var used := {}
	for k in card_count():
		var cand := []
		for a in pool:
			if not used.has(a.id):
				cand.append(a)
		if cand.is_empty():
			break
		var w := []
		var tot := 0.0
		for a in cand:
			var x := 10.0
			if a.get("leg", false):
				x = 4.0 if chest else 0.5 + lvl * 0.05 + (2.5 if t >= 390 else 0.0) + (2.0 if L.has("akasha") else 0.0)
				x *= 1 + 0.2 * up.get("luck", 0)
			elif lv(a.id) > 0:
				x *= 1.6
			w.append(x)
			tot += x
		var r := rng.randf() * tot
		var i := 0
		while i < cand.size() - 1:
			r -= w[i]
			if r <= 0:
				break
			i += 1
		var a: Dictionary = cand[i]
		used[a.id] = true
		var leg: bool = a.get("leg", false)
		var rar := 4 if leg else hand_rar
		out.append({"a": a, "rar": rar, "gain": 1 if leg else mini(rar, a.max - lv(a.id))})
	if out.is_empty():
		out.append({"a": Data.HEAL_CARD, "rar": 1, "gain": 0})
	return out


## Auto-pick heuristic: legendary first, then whatever opens a synergy tier.
func card_score(c: Dictionary) -> float:
	var a: Dictionary = c.a
	if a.id == "heal":
		return 0
	if a.get("leg", false):
		return 50
	var th: Array = Data.TAG[a.tag]["t"]
	var sc := lv(a.id) * 2 + rng.randf() + (15.0 if a.tag == pref else 0.0)
	if not th.is_empty():
		var now: int = syn[a.tag]
		sc += now * 1.5
		for x in th:
			if x > now:
				if now + c.gain >= x:
					sc += 20
				break
	else:
		sc += 6 if a.id == "power" or a.id == "insight" else 3
	return sc


func best_card() -> int:
	var bi := 0
	var bs := -1.0
	for i in hand.size():
		var v := card_score(hand[i])
		if v > bs:
			bs = v
			bi = i
	return bi


func open_pick(chest: bool) -> void:
	mode = "pick"
	pick_chest = chest
	hand = roll_cards(chest)
	_ev({"k": "pick"})


func choose(i: int) -> void:
	if mode != "pick" or i < 0 or i >= hand.size():
		return
	var c: Dictionary = hand[i]
	var id: String = c.a.id
	var before := tier.duplicate()
	if id == "heal":
		p.hp = p.max_hp
	else:
		L[id] = lv(id) + c.gain
	recalc()
	if id == "vital":
		heal(25 * c.gain)
	if pick_chest:
		chest_pend -= 1
	else:
		pend -= 1
	mode = "play"
	if c.rar == 4:
		_banner(c.a.n, "전설 증강 획득", "#ffb627")
		_flash("#ffb627", 0.45)
		_shake(8)
		_sfx("leg")
		_burst(p.x, p.y, "#ffd36b", 50, 420)
	for k in tier:
		if tier[k] > before[k]:
			var tg: Dictionary = Data.TAG[k]
			_banner("%s 시너지 %s" % [tg.n, "Ⅱ" if tier[k] == 2 else "Ⅰ"], tg.d[tier[k] - 1], tg.c)
			_flash(tg.c, 0.4)
			_shake(8)
			_sfx("leg")
			_burst(p.x, p.y, tg.c, 60, 460)
	lv_t = 0
	if chest_pend > 0:
		open_pick(true)
	elif pend > 0:
		open_pick(false)


func reroll() -> void:
	if mode != "pick" or rerolls <= 0:
		return
	rerolls -= 1
	hand = roll_cards(pick_chest)
	_ev({"k": "pick"})


# ---------- update ----------
## One frame. `real` is wall-clock seconds; `speed` is 1..3.
func step(real: float, speed: int) -> void:
	if mode != "play" and mode != "dying":
		return
	if hitstop > 0:
		hitstop -= real
	else:
		var ts := 0.3 if mode == "dying" else (0.2 if lv_t > 0 else 1.0)
		for k in (speed if mode == "play" else 1):
			if mode != "play" and k > 0:
				break
			update(real * ts, real)
	if mode == "dying":
		dead_t -= real
		if dead_t <= 0:
			if idle:
				_restage(maxi(1, stage - 2), "후퇴", "스테이지 %d부터 다시")
			else:
				mode = "over"
				_ev({"k": "over"})


func nearest(x: float, y: float, max_d: float) -> Enemy:
	var b: Enemy = null
	var bd := max_d * max_d
	for e: Enemy in en:
		if e.dead:
			continue
		var d := (e.x - x) ** 2 + (e.y - y) ** 2
		if d < bd:
			bd = d
			b = e
	return b


func auto_move() -> Vector2:
	var fx := 0.0
	var fy := 0.0
	for e: Enemy in en:
		if e.dead:
			continue
		var dx := p.x - e.x
		var dy := p.y - e.y
		var d2 := dx * dx + dy * dy + 1
		if d2 < 260 * 260:
			var w := (6.0 if e.big else 1.0) / d2
			fx += dx * w
			fy += dy * w
	for s: Shot in es:
		var dx := p.x - s.x
		var dy := p.y - s.y
		var d2 := dx * dx + dy * dy + 1
		if d2 < 130 * 130:
			fx += dx * 3 / d2
			fy += dy * 3 / d2
	var g = null
	var gd := 1e12
	for q: Item in items:
		var d := (q.x - p.x) ** 2 + (q.y - p.y) ** 2
		if d < gd:
			gd = d
			g = q
	if g == null:
		for q: Gem in gems:
			var d := (q.x - p.x) ** 2 + (q.y - p.y) ** 2
			if d < gd:
				gd = d
				g = q
	var fl := sqrt(fx * fx + fy * fy)
	if fl < 0.004:
		if g != null and gd > 16:
			var d := sqrt(gd)
			return Vector2((g.x - p.x) / d, (g.y - p.y) / d)
		return Vector2.ZERO
	var mv := Vector2(fx / fl, fy / fl)
	mv += Vector2(-mv.y, mv.x) * 0.6  # sidestep instead of backing straight off
	if g != null and fl < 0.02:
		var d := maxf(sqrt(gd), 1)
		mv += Vector2(g.x - p.x, g.y - p.y) / d * 0.5
	return mv.normalized()


func blade_positions() -> Array:
	var out := []
	if st.orbit > 0:
		for i in st.orbit:
			var a := orb_a + i * TAU / st.orbit
			out.append({"x": p.x + cos(a) * 82, "y": p.y + sin(a) * 82, "r": 10 * st.orb_size, "a": a, "dmg": (10 + 5 * lv("orbit")) * st.dmg * st.blade_mul, "k": 0})
	if st.saw > 0:
		for i in st.saw:
			var a := -orb_a * 0.7 + i * TAU / st.saw
			out.append({"x": p.x + cos(a) * 150, "y": p.y + sin(a) * 150, "r": 20 * st.orb_size, "a": orb_a * 4, "dmg": (18 + 6 * lv("saw")) * st.dmg * st.blade_mul, "k": 1})
	return out


func _bullet(x: float, y: float, a: float, sp: float, r: float, dmg: float) -> Bullet:
	var b := Bullet.new()
	b.x = x
	b.y = y
	b.vx = cos(a) * sp
	b.vy = sin(a) * sp
	b.r = r
	b.dmg = dmg
	bul.append(b)
	return b


func on_hit(b: Bullet, e: Enemy) -> void:
	_gen = b.gen
	hurt(e, b.dmg, true)
	_gen = 0
	if not e.dead:
		knock(e, b.vx, b.vy, 90)
	_burst(b.x, b.y, "#bfefff" if b.kind == 1 else "#e9e4ff", 2, 140)
	_sfx("hit")
	if st.ignite > 0:
		burn(e, 7 * st.ignite * st.dmg * st.burn_mul)
	if b.kind != 1:
		if st.blast > 0:
			explode(e.x, e.y, st.blast_r, (8 + 5 * st.blast) * st.dmg, false)
		if st.chain > 0:
			chain(e, st.chain, b.dmg * 0.65 * st.bolt_mul)
		if b.split:
			b.split = false
			var a0 := atan2(b.vy, b.vx)
			var sp := sqrt(b.vx * b.vx + b.vy * b.vy)
			for da in [-0.55, 0.0, 0.55]:
				var nb := _bullet(b.x, b.y, a0 + da, sp, b.r * 0.8, b.dmg * 0.6)
				nb.bounce = b.bounce
				nb.hits = b.hits.duplicate()
				nb.life = 0.55
				nb.kind = 2


func level_burst() -> void:
	_fx("lvl", {"x": p.x, "y": p.y, "life": 0.5})
	for e: Enemy in near(p.x, p.y, 170):
		hurt(e, 25 * st.dmg, false, "#7ef0ff")
		if not e.dead:
			knock(e, e.x - p.x, e.y - p.y, 700)
	_burst(p.x, p.y, "#7ef0ff", 36, 420)
	_flash("#7ef0ff", 0.22)
	_shake(4)
	_sfx("lvl")
	_ev({"k": "label", "x": p.x, "y": p.y - 36, "t": "LEVEL UP", "c": "#7ef0ff"})


## Push out of overlapping neighbours; small ones yield to big ones.
# ponytail: looks at most SEP_CAP neighbours in the 3x3 cells, so a packed crowd
# overlaps a little. That cap is what keeps 1200 enemies affordable in GDScript;
# lift it only after moving this loop to C#/C++.
const SEP_CAP := 12

func _separate(e: Enemy) -> void:
	var gx := floori(e.x / CELL)
	var gy := floori(e.y / CELL)
	var seen := 0
	for cx in range(gx - 1, gx + 2):
		for cy in range(gy - 1, gy + 2):
			var a = grid.get(_hk(cx, cy))
			if a == null:
				continue
			for o: Enemy in a:
				if o == e or o.dead:
					continue
				var ox := e.x - o.x
				var oy := e.y - o.y
				var rr := e.r + o.r
				var d2 := ox * ox + oy * oy
				if d2 < rr * rr:
					var od := maxf(sqrt(d2), 0.01)
					var m := 0.9 if o.big and not e.big else (0.1 if e.big and not o.big else 0.5)
					e.x += ox / od * (rr - od) * m
					e.y += oy / od * (rr - od) * m
				seen += 1
				if seen >= SEP_CAP:
					return


func update(dt: float, real: float) -> void:
	if mode == "play":
		t += dt
	build_grid()
	var hw := view_half.x
	var hh := view_half.y
	if mode == "play":
		var mv := auto_move()
		p.x += mv.x * st.spd * dt
		p.y += mv.y * st.spd * dt
		if mv.length() > 0.1:
			p.fx = mv.x
			p.fy = mv.y
	p.inv -= dt
	ph_cd -= dt
	if mode == "play":
		spawner(dt)
		if idle:
			idle.tick(dt)
			if idle.ver != _ver:
				recalc()
		elif t >= LIMIT_T and not won:
			p.hp = 0
			mode = "dying"
			dead_t = 1.4
			_banner("시간 초과", "심연이 모든 것을 삼켰습니다", "#ff3b5c")

	# shooting
	var frenzy := 1.0 + minf(1.5, floori(combo / 25.0) * 0.1) if L.has("frenzy") else 1.0
	fire_t -= dt * frenzy
	if fire_t <= 0 and mode == "play":
		var tg := nearest(p.x, p.y, reach() * 0.6)
		if tg:
			fire_t = st.fire_cd
			var base := atan2(tg.y - p.y, tg.x - p.x)
			var spr := 0.11 if st.count > 4 else 0.15
			if idle:  # few far targets: narrow the fan so an even count can't straddle one
				spr = minf(spr, 10.0 / maxf(1, Vector2(tg.x - p.x, tg.y - p.y).length()))
			for i in st.count:
				var b := _bullet(p.x, p.y, base + (i - (st.count - 1) / 2.0) * spr, st.bspd, st.bsize, 16 * st.dmg)
				b.pierce = st.pierce
				b.bounce = st.bounce
				b.life = 1.3
				b.split = L.has("split")
			_sfx("shoot")
		else:
			fire_t = 0.1

	# bullets (bullets added this frame move next frame)
	var nb := bul.size()
	for bi in nb:
		var b: Bullet = bul[bi]
		if b.dead:
			continue
		b.x += b.vx * dt
		b.y += b.vy * dt
		b.life -= dt
		if b.life <= 0:
			b.dead = true
			continue
		for e: Enemy in near(b.x, b.y, b.r):
			if e.dead or b.hits.has(e.id):
				continue
			b.hits.append(e.id)
			on_hit(b, e)
			if b.pierce > 0:
				b.pierce -= 1
				continue
			if b.bounce > 0:
				b.bounce -= 1
				var tgt: Enemy = null
				var bd := 260.0 * 260.0
				for o: Enemy in near(b.x, b.y, 260):
					if b.hits.has(o.id):
						continue
					var d := (o.x - b.x) ** 2 + (o.y - b.y) ** 2
					if d < bd:
						bd = d
						tgt = o
				if tgt:
					var sp := sqrt(b.vx * b.vx + b.vy * b.vy)
					var a := atan2(tgt.y - b.y, tgt.x - b.x)
					b.vx = cos(a) * sp
					b.vy = sin(a) * sp
					b.life = maxf(b.life, 0.6)
					break
			b.dead = true
			break
	bul = _alive(bul)

	# explosion queue, at most 29 per frame
	var n := 0
	var qi := exq.size() - 1
	while qi >= 0:
		if qi < exq.size():
			var q: Dictionary = exq[qi]
			q.t -= dt
			if q.t <= 0:
				exq.remove_at(qi)
				do_explode(q)
				n += 1
				if n > 28:
					break
		qi -= 1

	# ticks: burn / aura / holes
	tick_acc += dt
	var do_tick := tick_acc >= 0.33
	if do_tick:
		tick_acc -= 0.33
	if st.aura > 0:
		for e: Enemy in near(p.x, p.y, st.aura_r):
			e.slow_t = 0.2
			if do_tick:
				hurt(e, 6 * st.aura * st.dmg * 0.33, false, "#9fe4ff")
	for h in holes:
		h.t -= dt
		for e: Enemy in near(h.x, h.y, 190):
			if not e.big:
				e.x += (h.x - e.x) * dt * 3.2
				e.y += (h.y - e.y) * dt * 3.2
			if do_tick:
				hurt(e, 35 * st.dmg * 0.33, false, "#c9a6ff")
	holes = holes.filter(func(h): return h.t > 0)

	# storm
	if st.storm > 0:
		storm_t -= dt
		if storm_t <= 0:
			storm_t = (3.2 - 0.3 * st.storm) * (0.5 if tier["bolt"] >= 2 else 1.0)
			var vis := []
			for e: Enemy in en:
				if not e.dead and absf(e.x - p.x) < hw and absf(e.y - p.y) < hh:
					vis.append(e)
			for k in st.storm + 1:
				if vis.is_empty():
					break
				var e: Enemy = vis.pop_at(rng.randi() % vis.size())
				_fx("strike", {"x": e.x, "y": e.y, "life": 0.3})
				for o: Enemy in near(e.x, e.y, 42):
					hurt(o, (22 + 12 * st.storm) * st.dmg * st.bolt_mul, true, "#fff27a")
				_burst(e.x, e.y, "#fff27a", 8, 260)
			_sfx("zap")
			_shake(1.5)
	# nova
	if L.has("nova"):
		nova_t -= dt
		if nova_t <= 0:
			nova_t = 7
			nova(1)
	for nv in novas:
		nv.r += 1350 * dt
		for e: Enemy in en:
			if e.dead or nv.hit.has(e.id):
				continue
			if Vector2(e.x - nv.x, e.y - nv.y).length() < nv.r:
				nv.hit[e.id] = true
				hurt(e, nv.dmg, true, "#bfefff")
				if not e.dead:
					knock(e, e.x - nv.x, e.y - nv.y, 500)
	novas = novas.filter(func(nv): return nv.r < nv.max)
	# glacier
	if L.has("glacier"):
		glac_t -= dt
		if glac_t <= 0:
			glac_t = 5
			for e: Enemy in en:
				if not e.dead and absf(e.x - p.x) < hw and absf(e.y - p.y) < hh:
					e.frozen = 0.5 if e.big else 1.2
			_flash("#bfefff", 0.35)
			_shake(5)
			_fx("ice", {"x": p.x, "y": p.y, "life": 0.6})
			_sfx("nova")

	# orbit blades
	orb_a += dt * st.orb_spd
	for bl in blade_positions():
		for e: Enemy in near(bl.x, bl.y, bl.r):
			if e.orb_cd > 0:
				continue
			e.orb_cd = 0.3
			hurt(e, bl.dmg, true, "#ff9fd0")
			if not e.dead:
				knock(e, e.x - p.x, e.y - p.y, 260)
		for s: Shot in es:
			if not s.dead and (s.x - bl.x) ** 2 + (s.y - bl.y) ** 2 < (bl.r + s.r) ** 2:
				s.dead = true
				_burst(s.x, s.y, "#ff9fd0", 4, 120)

	# enemies
	var far := reach() * 1.3
	var ne := en.size()
	for ei in ne:
		var e: Enemy = en[ei]
		if e.dead:
			continue
		e.flash -= dt
		e.orb_cd -= dt
		e.slow_t -= dt
		if e.burn > 0:
			e.burn -= dt
			if do_tick:
				hurt(e, e.burn_dps * 0.33, false, "#ff8a4d")
			if e.dead:
				continue
		e.x += e.kx * dt
		e.y += e.ky * dt
		e.kx -= e.kx * 7 * dt
		e.ky -= e.ky * 7 * dt
		if e.frozen > 0:
			e.frozen -= dt
			continue
		var dx := p.x - e.x
		var dy := p.y - e.y
		var d := maxf(sqrt(dx * dx + dy * dy), 1)
		e.ang = atan2(dy, dx)
		var sp := e.spd * ((1 - st.slow * (0.4 if e.big else 1.0)) if e.slow_t > 0 else 1.0)
		if e.type == "elite":
			e.dash_cd -= dt
			if e.dash_cd <= 0:
				e.dash_cd = 3.5
				e.dash_t = 0.55
			if e.dash_t > 0:
				e.dash_t -= dt
				sp *= 3.4
		elif e.type == "boss":
			e.shoot_t -= dt
			if e.shoot_t <= 0:
				e.shoot_t = 1.6 if e.is_final else 2.4
				var k := 24 if e.is_final else 16
				var a0 := rng.randf()
				for i in k:
					var a := a0 + i * TAU / k
					var s := Shot.new()
					s.x = e.x
					s.y = e.y
					s.vx = cos(a) * 170
					s.vy = sin(a) * 170
					s.dmg = 14.0 if e.is_final else 11.0
					es.append(s)
				if e.is_final and rng.randf() < 0.5:
					for i in 8:
						spawn("runner", e.x + rng.randf_range(-60, 60), e.y + rng.randf_range(-60, 60))
		if mode == "play":
			e.x += dx / d * sp * dt
			e.y += dy / d * sp * dt
		_separate(e)
		if d < p.r + e.r:
			hit_player(e.dmg)
		if d > far and not e.big:
			e.dead = true
			sp_acc += 1  # recycled: respawn near the player
	en = _alive(en)

	# enemy shots
	for s: Shot in es:
		if s.dead:
			continue
		s.x += s.vx * dt
		s.y += s.vy * dt
		s.life -= dt
		if s.life <= 0:
			s.dead = true
		elif (s.x - p.x) ** 2 + (s.y - p.y) ** 2 < (s.r + p.r - 2) ** 2:
			s.dead = true
			hit_player(s.dmg)
	es = _alive(es)

	# gems & items
	for g: Gem in gems:
		var dx := p.x - g.x
		var dy := p.y - g.y
		var d := maxf(sqrt(dx * dx + dy * dy), 1)
		if not g.mag and d < st.magnet:
			g.mag = true
		if g.mag:
			g.s = minf(1500, g.s + 1600 * dt)
			g.x += dx / d * g.s * dt
			g.y += dy / d * g.s * dt
			if d < p.r + 10:
				g.dead = true
				gain_xp(g.v)
				_sfx("gem")
	gems = _alive(gems)
	for it: Item in items:
		it.t += dt
		if mode == "play" and Vector2(p.x - it.x, p.y - it.y).length() < p.r + 18:
			it.dead = true
			match it.k:
				"chest":
					chest_pend += 1
					_burst(it.x, it.y, "#ffd36b", 40, 380)
					_flash("#ffd36b", 0.3)
				"mag":
					for g: Gem in gems:
						g.mag = true
					_banner("자석", "모든 경험치 흡수", "#7ef0ff")
				"heal":
					heal(40)
					_burst(it.x, it.y, "#ff6b86", 20, 200)
	items = _alive(items)

	combo_t -= dt
	if combo_t <= 0 and combo > 0:
		combo = 0
		last_mile = 0

	# level-up: short slow-mo burst, then the card pick
	if mode == "play":
		if chest_pend > 0 and lv_t <= 0:
			open_pick(true)
		elif pend > 0:
			if lv_t <= 0:
				lv_t = 0.45
				level_burst()
			else:
				lv_t -= real
				if lv_t <= 0:
					lv_t = 0
					open_pick(false)


# ---------- endless idle stages ----------
func _stage_spawner(dt: float) -> void:
	stage_t += dt
	var rate := minf(320, 4 + stage * 1.2)
	if guard != null:
		rate = 0  # boss phase: no new mobs, so bullets can reach the guard
	sp_acc += rate * dt
	var cap := mini(1200, 150 + stage * 30)
	while sp_acc >= 1:
		sp_acc -= 1
		if en.size() >= cap:
			break
		var r := rng.randf()
		spawn("runner" if stage >= 2 and r < 0.22 else ("tank" if stage >= 3 and r < 0.34 else "grunt"))
	if stage_t >= Idle.STAGE_LEN and guard == null:
		var big := stage % 5 == 0
		var e := spawn("boss" if big else "elite")
		if big:
			e.hp = 1500 * pow(1.15, stage - 1) * (1.5 if stage % 10 == 0 else 1.0)
			e.max_hp = e.hp
			e.is_final = stage % 10 == 0
			if e.is_final:
				e.r = 70
		e.boss_name = "스테이지 %d %s" % [stage, "대보스" if e.is_final else ("보스" if big else "수호자")]
		guard = e
		boss = e
		_banner(e.boss_name, "쓰러뜨리면 다음 스테이지", "#ff3b5c" if big else "#ff9f1c")
		if big:
			_sfx("boss")


func _clear_stage(e: Enemy) -> void:
	guard = null
	boss = null
	if e.type == "boss":
		idle.earn(0, 5 + stage / 5)
	idle.clear_stage()
	stage = idle.stage
	stage_t = 0
	_banner("스테이지 %d" % stage, "최고 %d" % idle.best, "#7ef0ff")


## Death in idle: wipe the field, full heal, carry on from `s`.
func _restage(s: int, title: String, sub: String) -> void:
	idle.stage = s
	stage = s
	stage_t = 0
	for e: Enemy in en:
		e.dead = true
	en.clear()
	es.clear()
	bul.clear()
	exq.clear()
	holes.clear()
	novas.clear()
	guard = null
	boss = null
	p.hp = p.max_hp
	p.inv = 2
	mode = "play"
	_banner(title, sub % s, "#ff9f1c")
