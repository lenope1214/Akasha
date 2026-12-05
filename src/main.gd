extends Node2D
## Game view. Draws the Sim, runs HUD / card UI, and owns the play mode.
## The main screen is the endless idle run (Sim with an Idle); normal mode is a
## 10-minute challenge started from it. The view never changes game state except
## through step/choose/reroll and the Idle's buy/prestige/engrave.

const SAVE_PATH := "user://save.cfg"
const BG := Color("#0d0b1a")
const CAP_EN := 1300
const CAP_BUL := 1000
const CAP_PART := 1500
const CAP_GEM := 400

var sim: Sim
var sfx := Sfx.new()
var muted := false
# meta (plan B): shards earned per run, permanent upgrades, auto-pick preference
var shards := 0
var upg := {}
var pref := ""
const PREFS := ["", "proj", "fire", "bolt", "frost", "orbit"]
var idle := Idle.new()
var away_from := 0.0  ## unix time we left the idle run (normal mode / app closed)
var save_t := 0.0
var panel_t := 0.0
var auto_pick := false
var speed := 1
var best := {}
var clock := 0.0  # real seconds, for UI animation

# presentation state (never read by the sim)
var zoom_z := 1.0
var cam_pos := Vector2.ZERO
var shake := 0.0
var flash_a := 0.0
var flash_c := Color.WHITE
var parts: Array = []  # [x, y, vx, vy, life, max, size, Color]
var texts: Array = []  # [x, y, vy, life, max, text, Color, size]
var fxs: Array = []    # fx event dicts + "t"
var colors := {}

var font: Font = preload("res://assets/fonts/Pretendard-SemiBold.otf")
var font_bold: Font = preload("res://assets/fonts/Pretendard-Black.otf")
var cam := Camera2D.new()
var under := Node2D.new()
var mid := Node2D.new()
var fxn := Node2D.new()
var txt := Node2D.new()
var add_mat := CanvasItemMaterial.new()
var mm_en: Array = []
var mm_eye: MultiMeshInstance2D
var mm_gem: MultiMeshInstance2D
var mm_glow: MultiMeshInstance2D
var mm_bul: MultiMeshInstance2D
var mm_part: MultiMeshInstance2D

# UI
var ui := Control.new()
var hud := Control.new()
var xp_fill := ColorRect.new()
var lv_label: Label
var hp_label: Label
var clock_label: Label
var next_label: Label
var kills_label: Label
var spd_btn: Button
var auto_btn: Button
var syn_box := VBoxContainer.new()
var combo_label: Label
var banner_box := VBoxContainer.new()
var banner_title: Label
var banner_sub: Label
var banner_tw: Tween
var boss_box := VBoxContainer.new()
var boss_name: Label
var boss_bar := ProgressBar.new()
var flash_rect := ColorRect.new()
var vignette := TextureRect.new()
var pick := Control.new()
var pick_title: Label
var pick_sub: Label
var cards_box := HBoxContainer.new()
var reroll_btn: Button
var pick_auto_btn: Button
var card_styles: Array = []  # legendary StyleBoxFlats to animate
var pick_ready := 0.0
var pick_busy := false
var auto_timer := -1.0
var menu := Control.new()
var best_label: Label
var shards_label: Label
var shop := GridContainer.new()
var pref_btn: Button
var mute_btn: Button
var over_reward: Label
var over := Control.new()
var over_title: Label
var over_sub: Label
var over_stats: Label
var over_build: Label
var over_next: Label
var engr_box := HBoxContainer.new()
var last_syn := ""
var idle_panel := VBoxContainer.new()
var gold_label: Label
var idle_info: Label
var gup_btns: Array = []
var auto_buy_btn: Button
var prestige_btn: Button
var auto_pre_btn: Button


func _ready() -> void:
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	RenderingServer.set_default_clear_color(BG)
	_load()
	add_child(sfx)
	AudioServer.set_bus_mute(0, muted)
	_build_world()
	_build_ui()
	_start_idle()
	if away_from > 0:
		_grant_away("자리를 비운 동안")
	if OS.get_environment("AKASHA_SHOT") != "":
		_shot_mode(OS.get_environment("AKASHA_SHOT"))


# ---------- world nodes ----------
func _build_world() -> void:
	add_child(cam)
	under.draw.connect(_draw_under)
	add_child(under)
	mm_gem = _mmi(_poly_mesh(PackedVector2Array([Vector2(0, -1), Vector2(0.7, 0), Vector2(0, 1), Vector2(-0.7, 0)])), CAP_GEM, false)
	mm_en.append(_mmi(_poly_mesh(_ngon(20, 1)), CAP_EN, false))
	mm_en.append(_mmi(_poly_mesh(_ngon(3, 1.25)), CAP_EN, false))
	mm_en.append(_mmi(_poly_mesh(_ngon(4, 1.2)), CAP_EN, false))
	mm_en.append(_mmi(_poly_mesh(_ngon(6, 1)), CAP_EN, false))
	mm_eye = _mmi(_poly_mesh(_ngon(12, 1)), CAP_EN, false)
	mid.draw.connect(_draw_mid)
	add_child(mid)
	fxn.material = add_mat
	fxn.draw.connect(_draw_fx)
	add_child(fxn)
	mm_glow = _mmi(_poly_mesh(_ngon(12, 1)), CAP_BUL, true)
	mm_bul = _mmi(_poly_mesh(_ngon(10, 1)), CAP_BUL, true)
	mm_part = _mmi(_poly_mesh(_ngon(4, 0.7071)), CAP_PART, true)
	txt.draw.connect(_draw_text)
	add_child(txt)


func _mmi(mesh: Mesh, cap: int, additive: bool) -> MultiMeshInstance2D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = cap
	mm.visible_instance_count = 0
	var n := MultiMeshInstance2D.new()
	n.multimesh = mm
	if additive:
		n.material = add_mat
	add_child(n)
	return n


static func _ngon(n: int, r: float, r2 := -1.0, rot := -PI / 2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var m := n * 2 if r2 > 0 else n
	for i in m:
		var a := rot + i * TAU / m
		var rr := r2 if r2 > 0 and i % 2 == 1 else r
		pts.append(Vector2(cos(a), sin(a)) * rr)
	return pts


static func _poly_mesh(pts: PackedVector2Array) -> ArrayMesh:
	var v := PackedVector2Array()
	for i in pts.size():
		v.append(Vector2.ZERO)
		v.append(pts[i])
		v.append(pts[(i + 1) % pts.size()])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _c(s: String) -> Color:
	if not colors.has(s):
		colors[s] = Color.html(s)
	return colors[s]


func _view_half() -> Vector2:
	return get_viewport_rect().size / 2.0 / zoom_z


# ---------- loop ----------
func _process(delta: float) -> void:
	var real := minf(0.05, delta)
	clock += real
	var vs := get_viewport_rect().size
	zoom_z = clampf(minf(vs.x, vs.y) / 720.0, 0.6, 1.0)
	if sim and (sim.mode == "play" or sim.mode == "dying"):
		sim.view_half = _view_half()
		sim.step(real, speed)
	if sim and sim.idle:
		var got := idle.take_shards()
		if got > 0:
			shards += got
		save_t += real
		if save_t >= 5:
			save_t = 0
			_save()
	if sim:
		_drain()
		_present(real)
		_render()
		_hud()
	_ui_timers(real)


func _drain() -> void:
	for ev in sim.events:
		match ev.k:
			"burst":
				var n: int = ev.n
				if parts.size() > 1400:
					n = mini(n, 3)
				var c := _c(ev.c)
				for i in n:
					var a := randf() * TAU
					var v: float = randf_range(0.2, 1.0) * ev.sp
					var life := randf_range(0.25, 0.6)
					parts.append([ev.x, ev.y, cos(a) * v, sin(a) * v, life, 0.6, randf_range(2, 4.5), c])
			"num":
				if ev.v < 1 or (texts.size() > 150 and not ev.crit):
					continue
				var c := Color("#ffe14d") if ev.crit else (_c(ev.c) if ev.c != "" else Color.WHITE)
				var s := 22 if ev.crit else (18 if ev.get("hurt", false) else 13)
				var label := ("-" if ev.get("hurt", false) else "") + str(roundi(ev.v)) + ("!" if ev.crit else "")
				texts.append([ev.x + randf_range(-6, 6), ev.y, -70.0, 0.75, 0.75, label, c, s])
			"label":
				texts.append([ev.x, ev.y, -40.0, 1.0, 1.0, ev.t, _c(ev.c), 24])
			"fx":
				ev["t"] = 0.0
				fxs.append(ev)
			"banner":
				_banner(ev.t, ev.s, _c(ev.c))
			"shake":
				shake = minf(5, shake + ev.v * 0.3)  # kept weak on purpose
			"flash":
				flash_c = _c(ev.c)
				flash_a = maxf(flash_a, ev.a)
			"sfx":
				sfx.play(ev.n)
			"pick":
				_show_pick()
			"over":
				_game_over()
	sim.events.clear()


func _present(real: float) -> void:
	# camera
	var p := Vector2(sim.p.x, sim.p.y)
	cam_pos += (p - cam_pos) * minf(1, real * 10)
	cam.position = cam_pos
	cam.zoom = Vector2(zoom_z, zoom_z)
	cam.offset = Vector2(randf() - 0.5, randf() - 0.5) * shake
	shake = maxf(0, shake - real * 28)
	flash_a = maxf(0, flash_a - real * 1.6)
	var paused := sim.mode == "pick"
	var dt := 0.0 if paused else real * (speed if sim.mode == "play" else 1)
	for q in parts:
		q[4] -= dt
		q[0] += q[2] * dt
		q[1] += q[3] * dt
		q[2] *= 1 - 3 * dt
		q[3] *= 1 - 3 * dt
	parts = parts.filter(func(q): return q[4] > 0)
	for t in texts:
		t[3] -= dt
		t[1] += t[2] * dt
		t[2] *= 1 - 2.5 * dt
	texts = texts.filter(func(t): return t[3] > 0)
	for f in fxs:
		f.t += dt
	fxs = fxs.filter(func(f): return f.t < f.life)


func _render() -> void:
	var hv := _view_half() + Vector2(60, 60)
	var counts := [0, 0, 0, 0]
	var eyes := 0
	var t := sim.t
	for e: Sim.Enemy in sim.en:
		if e.sh > 3 or absf(e.x - cam_pos.x) > hv.x + e.r or absf(e.y - cam_pos.y) > hv.y + e.r:
			continue
		var rot := 0.0
		match e.sh:
			1: rot = e.ang + PI / 2
			2: rot = t + e.id
			3: rot = t * 0.8
		var col := Color.WHITE if e.flash > 0 else (Color("#cfefff") if e.frozen > 0 else _c(e.col))
		var mm: MultiMesh = mm_en[e.sh].multimesh
		mm.set_instance_transform_2d(counts[e.sh], Transform2D(rot, Vector2(e.r, e.r), 0, Vector2(e.x, e.y)))
		mm.set_instance_color(counts[e.sh], col)
		counts[e.sh] += 1
		if e.flash <= 0:
			var er := maxf(2, e.r * 0.3)
			mm_eye.multimesh.set_instance_transform_2d(eyes, Transform2D(0, Vector2(er, er), 0, Vector2(e.x + cos(e.ang) * e.r * 0.35, e.y + sin(e.ang) * e.r * 0.35)))
			mm_eye.multimesh.set_instance_color(eyes, Color(0.04, 0.02, 0.09, 0.55))
			eyes += 1
	for i in 4:
		mm_en[i].multimesh.visible_instance_count = counts[i]
	mm_eye.multimesh.visible_instance_count = eyes
	# gems
	var gn := 0
	for g: Sim.Gem in sim.gems:
		if gn >= CAP_GEM:
			break
		var s := 7.0 if g.v >= 20 else (5.5 if g.v >= 4 else 4.0)
		mm_gem.multimesh.set_instance_transform_2d(gn, Transform2D(0, Vector2(s, s), 0, Vector2(g.x, g.y)))
		mm_gem.multimesh.set_instance_color(gn, Color("#ffd36b") if g.v >= 20 else (Color("#ff5fb4") if g.v >= 4 else Color("#7ef0ff")))
		gn += 1
	mm_gem.multimesh.visible_instance_count = gn
	# bullets: glow + core
	var bn := 0
	var ignite := sim.st.ignite > 0
	for b: Sim.Bullet in sim.bul:
		if bn >= CAP_BUL:
			break
		var c := Color(0.5, 0.85, 1.0) if b.kind == 1 else (Color(1.0, 0.59, 0.35) if ignite else Color(0.78, 0.75, 1.0))
		mm_glow.multimesh.set_instance_transform_2d(bn, Transform2D(atan2(b.vy, b.vx), Vector2(b.r * 3.4, b.r * 2.2), 0, Vector2(b.x, b.y) - Vector2(b.vx, b.vy) * 0.008))
		mm_glow.multimesh.set_instance_color(bn, Color(c, 0.35))
		mm_bul.multimesh.set_instance_transform_2d(bn, Transform2D(0, Vector2(b.r * 0.8, b.r * 0.8), 0, Vector2(b.x, b.y)))
		mm_bul.multimesh.set_instance_color(bn, Color.WHITE)
		bn += 1
	mm_glow.multimesh.visible_instance_count = bn
	mm_bul.multimesh.visible_instance_count = bn
	# particles
	var pn := 0
	for q in parts:
		if pn >= CAP_PART:
			break
		mm_part.multimesh.set_instance_transform_2d(pn, Transform2D(0, Vector2(q[6], q[6]), 0, Vector2(q[0], q[1])))
		mm_part.multimesh.set_instance_color(pn, Color(q[7], clampf(q[4] / q[5], 0, 1)))
		pn += 1
	mm_part.multimesh.visible_instance_count = pn
	under.queue_redraw()
	mid.queue_redraw()
	fxn.queue_redraw()
	txt.queue_redraw()


func _draw_under() -> void:
	if sim == null:
		return
	var hv := _view_half() + Vector2(60, 60)
	var g := 64.0
	var c := Color(0.51, 0.43, 0.9, 0.09)
	var x := floorf((cam_pos.x - hv.x) / g) * g
	while x < cam_pos.x + hv.x:
		under.draw_line(Vector2(x, cam_pos.y - hv.y), Vector2(x, cam_pos.y + hv.y), c, 1)
		x += g
	var y := floorf((cam_pos.y - hv.y) / g) * g
	while y < cam_pos.y + hv.y:
		under.draw_line(Vector2(cam_pos.x - hv.x, y), Vector2(cam_pos.x + hv.x, y), c, 1)
		y += g
	var p := Vector2(sim.p.x, sim.p.y)
	if sim.st.aura > 0:
		under.draw_circle(p, sim.st.aura_r, Color(0.5, 0.85, 1, 0.07))
		under.draw_arc(p, sim.st.aura_r, 0, TAU, 64, Color(0.5, 0.85, 1, 0.35), 2)
	for h in sim.holes:
		var a := minf(1, h.t)
		under.draw_circle(Vector2(h.x, h.y), 26, Color(0.08, 0, 0.16, 0.85 * a))
		under.draw_arc(Vector2(h.x, h.y), 30 + sin(clock * 20) * 3, 0, TAU, 32, Color(0.73, 0.55, 1, a), 3)
	for it: Sim.Item in sim.items:
		var pos := Vector2(it.x, it.y + sin(it.t * 4) * 3)
		match it.k:
			"chest":
				under.draw_rect(Rect2(pos - Vector2(12, 9), Vector2(24, 18)), Color("#ffb627"))
				under.draw_rect(Rect2(pos + Vector2(-12, -2), Vector2(24, 3)), Color("#7a3d00"))
				under.draw_rect(Rect2(pos + Vector2(-3, -4), Vector2(6, 7)), Color("#fff3c4"))
				under.draw_arc(pos, 22 + sin(it.t * 6) * 3, 0, TAU, 32, Color(1, 0.82, 0.4, 0.6), 2)
			"mag":
				under.draw_arc(pos, 9, PI, TAU, 16, Color("#7ef0ff"), 5)
				under.draw_rect(Rect2(pos + Vector2(-11.5, 0), Vector2(5, 6)), Color("#ff4d6d"))
				under.draw_rect(Rect2(pos + Vector2(6.5, 0), Vector2(5, 6)), Color("#ff4d6d"))
			_:
				under.draw_circle(pos + Vector2(-4, -2), 5, Color("#ff6b86"))
				under.draw_circle(pos + Vector2(4, -2), 5, Color("#ff6b86"))
				under.draw_colored_polygon(PackedVector2Array([pos + Vector2(-9, 0), pos + Vector2(0, 10), pos + Vector2(9, 0)]), Color("#ff6b86"))


func _draw_mid() -> void:
	if sim == null:
		return
	var hv := _view_half() + Vector2(60, 60)
	for e: Sim.Enemy in sim.en:
		var pos := Vector2(e.x, e.y)
		if e.burn > 0 and absf(e.x - cam_pos.x) < hv.x and absf(e.y - cam_pos.y) < hv.y:
			mid.draw_arc(pos, e.r + 3, 0, TAU, 16, Color(1, 0.48, 0.24, 0.8), 2)
		if e.type == "elite":
			mid.draw_rect(Rect2(pos + Vector2(-24, -e.r - 12), Vector2(48, 5)), Color("#2a1a06"))
			mid.draw_rect(Rect2(pos + Vector2(-24, -e.r - 12), Vector2(48 * maxf(0, e.hp / e.max_hp), 5)), Color("#ffb627"))
		elif e.sh == 4:
			var c := Color.WHITE if e.flash > 0 else _c(e.col)
			mid.draw_colored_polygon(_shift(_ngon(12 if e.is_final else 9, e.r * 1.15, e.r * 0.8, sim.t * 0.6), pos), c)
			mid.draw_circle(pos, e.r * 0.45, Color("#2a0612"))
			mid.draw_circle(pos + Vector2(cos(e.ang), sin(e.ang)) * e.r * 0.18, e.r * 0.18, Color("#ffd0d8"))
	for s: Sim.Shot in sim.es:
		mid.draw_circle(Vector2(s.x, s.y), s.r, Color("#ff3b5c"))
		mid.draw_circle(Vector2(s.x, s.y), s.r * 0.45, Color("#ffd0d8"))
	var p := sim.p
	var pp := Vector2(p.x, p.y)
	if sim.mode != "dying" or sim.won:
		if not (p.inv > 0 and int(p.inv * 20) % 2 == 0):
			mid.draw_circle(pp, p.r + 8, Color(0.5, 0.94, 1, 0.18))
			mid.draw_circle(pp, p.r, Color("#e9fbff"))
			mid.draw_arc(pp, p.r + 3, sim.t * 3, sim.t * 3 + 4.2, 24, Color("#7ef0ff"), 3)
			mid.draw_circle(pp + Vector2(p.fx, p.fy) * 5, 4, Color("#1a1340"))
		var r := maxf(0, p.hp / p.max_hp)
		mid.draw_rect(Rect2(pp + Vector2(-20, p.r + 9), Vector2(40, 5)), Color("#2a0f1c"))
		mid.draw_rect(Rect2(pp + Vector2(-20, p.r + 9), Vector2(40 * r, 5)), Color("#ff4d6d") if r < 0.3 else Color("#5cf2a0"))


static func _shift(pts: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	for i in pts.size():
		pts[i] += by
	return pts


func _draw_fx() -> void:
	if sim == null:
		return
	for bl in sim.blade_positions():
		var c := Color(1, 0.37, 0.7, 0.9)
		var pos := Vector2(bl.x, bl.y)
		if bl.k == 1:
			fxn.draw_colored_polygon(_shift(_ngon(8, bl.r, bl.r * 0.6, bl.a), pos), c)
		else:
			var d := Vector2(cos(bl.a), sin(bl.a))
			var n := Vector2(-d.y, d.x)
			fxn.draw_colored_polygon(PackedVector2Array([pos + d * bl.r * 1.4, pos + n * bl.r * 0.55, pos - d * bl.r * 1.4, pos - n * bl.r * 0.55]), c)
		fxn.draw_circle(pos, bl.r * 1.6, Color(1, 0.7, 0.86, 0.25))
	for f in fxs:
		var k: float = f.t / f.life
		match f.kind:
			"boom":
				fxn.draw_circle(Vector2(f.x, f.y), f.r * (0.5 + 0.6 * k), Color(1, (150 - 80 * k) / 255.0, 0.24, 0.55 * (1 - k)))
				fxn.draw_arc(Vector2(f.x, f.y), f.r * (0.6 + 0.5 * k), 0, TAU, 32, Color(1, 0.9, 0.67, 1 - k), 4 * (1 - k) + 1)
			"zap":
				var pts := PackedVector2Array()
				for i in f.pts.size() - 1:
					var a: Vector2 = f.pts[i]
					var b: Vector2 = f.pts[i + 1]
					pts.append(a)
					for s in range(1, 5):
						pts.append(a.lerp(b, s / 5.0) + Vector2(randf_range(-9, 9), randf_range(-9, 9)))
				pts.append(f.pts[-1])
				fxn.draw_polyline(pts, Color(1, 0.94, 0.47, 1 - k), 3)
				fxn.draw_polyline(pts, Color(1, 1, 1, 1 - k), 1)
			"strike":
				var pts := PackedVector2Array()
				var y: float = f.y - 420
				pts.append(Vector2(f.x + randf_range(-20, 20), y))
				while y < f.y:
					y += 50
					pts.append(Vector2(f.x + randf_range(-18, 18) * (f.y - y) / 420, minf(y, f.y)))
				fxn.draw_polyline(pts, Color(1, 0.94, 0.47, 1 - k), 6 * (1 - k) + 1)
				fxn.draw_circle(Vector2(f.x, f.y), 44 * (0.6 + k), Color(1, 0.98, 0.78, 0.6 * (1 - k)))
			"lvl":
				fxn.draw_arc(Vector2(f.x, f.y), 40 + 150 * k, 0, TAU, 48, Color(0.5, 0.94, 1, 1 - k), 8 * (1 - k) + 1)
			"ice":
				var hv := _view_half()
				fxn.draw_rect(Rect2(cam_pos - hv, hv * 2), Color(0.75, 0.94, 1, 0.35 * (1 - k)))
	for nv in sim.novas:
		var k: float = nv.r / nv.max
		fxn.draw_arc(Vector2(nv.x, nv.y), nv.r, 0, TAU, 96, Color(0.75, 0.94, 1, 1 - k), 26 * (1 - k) + 2)
		fxn.draw_arc(Vector2(nv.x, nv.y), nv.r, 0, TAU, 96, Color(1, 1, 1, 1 - k), 3)


func _draw_text() -> void:
	for t in texts:
		var k: float = 1 - t[3] / t[4]
		var pop := 1 + (0.15 - k) * 4 if k < 0.15 else 1.0
		var a := minf(1, t[3] / t[4] * 2.2)
		var size := int(t[7] * pop)
		var pos := Vector2(t[0] - 100, t[1] + size * 0.35)
		txt.draw_string_outline(font_bold, pos, t[5], HORIZONTAL_ALIGNMENT_CENTER, 200, size, 4, Color(0.04, 0.02, 0.09, 0.85 * a))
		txt.draw_string(font_bold, pos, t[5], HORIZONTAL_ALIGNMENT_CENTER, 200, size, Color(t[6], a))


# ---------- UI ----------
func _label(text: String, size: int, col: Color, parent: Node, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if bold:
		l.add_theme_font_override("font", font_bold)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _button(text: String, parent: Node, main := false) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 34 if main else 14
	sb.content_margin_right = sb.content_margin_left
	sb.content_margin_top = 12 if main else 6
	sb.content_margin_bottom = sb.content_margin_top
	sb.bg_color = Color("#ffb627") if main else Color("#221b44")
	sb.border_color = Color("#3b3270")
	sb.set_border_width_all(0 if main else 1)
	var hov := sb.duplicate()
	hov.bg_color = Color("#ffc94d") if main else Color("#2c2458")
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_stylebox_override("disabled", sb)
	b.add_theme_color_override("font_color", Color("#1c1000") if main else Color("#efeaff"))
	b.add_theme_color_override("font_hover_color", Color("#1c1000") if main else Color("#ffffff"))
	b.add_theme_font_size_override("font_size", 20 if main else 13)
	if main:
		b.add_theme_font_override("font", font_bold)
	parent.add_child(b)
	return b


func _overlay(node: Control, bg: Color) -> VBoxContainer:
	node.set_anchors_preset(Control.PRESET_FULL_RECT)
	var r := ColorRect.new()
	r.color = bg
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	node.add_child(r)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 18)
	node.add_child(v)
	ui.add_child(node)
	return v


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 16
	ui.theme = theme
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)

	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(flash_rect)
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 0, 0.16, 0))
	gr.set_color(1, Color(1, 0, 0.16, 1))
	gr.set_offset(0, 0.45)
	gt.gradient = gr
	vignette.texture = gt
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(vignette)

	# HUD
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(hud)
	var xpbg := ColorRect.new()
	xpbg.color = Color("#1a1533")
	xpbg.set_anchors_preset(Control.PRESET_TOP_WIDE)
	xpbg.offset_bottom = 8
	xpbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(xpbg)
	xp_fill.color = Color("#7ef0ff")
	xp_fill.size = Vector2(0, 8)
	xp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(xp_fill)
	var left := VBoxContainer.new()
	left.position = Vector2(16, 20)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(left)
	lv_label = _label("Lv 1", 28, Color("#efeaff"), left, true)
	hp_label = _label("", 12, Color("#8f88b3"), left)
	syn_box.add_theme_constant_override("separation", 6)
	syn_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(syn_box)
	var center := VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER_TOP)
	center.offset_top = 18
	center.grow_horizontal = Control.GROW_DIRECTION_BOTH
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(center)
	clock_label = _label("00:00", 30, Color("#efeaff"), center, true)
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	next_label = _label("", 11, Color("#8f88b3"), center)
	next_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var right := VBoxContainer.new()
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.offset_left = -170
	right.offset_right = -16
	right.offset_top = 20
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.alignment = BoxContainer.ALIGNMENT_BEGIN
	right.add_theme_constant_override("separation", 6)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(right)
	kills_label = _label("0 처치", 15, Color("#efeaff"), right, true)
	kills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	spd_btn = _button("1배속 (F)", right)
	spd_btn.pressed.connect(_toggle_speed)
	auto_btn = _button("", right)
	auto_btn.pressed.connect(_toggle_auto)
	mute_btn = _button("", right)
	mute_btn.pressed.connect(_toggle_mute)
	combo_label = _label("", 44, Color.WHITE, right, true)
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	combo_label.pivot_offset = Vector2(150, 30)

	banner_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	banner_box.anchor_top = 0.22
	banner_box.anchor_bottom = 0.22
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_box.modulate.a = 0
	hud.add_child(banner_box)
	banner_title = _label("", 58, Color.WHITE, banner_box, true)
	banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_title.add_theme_constant_override("outline_size", 10)
	banner_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.45))
	banner_sub = _label("", 17, Color("#efeaff"), banner_box)
	banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	boss_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	boss_box.offset_left = -280
	boss_box.offset_right = 280
	boss_box.offset_top = -64
	boss_box.offset_bottom = -22
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(boss_box)
	boss_name = _label("", 18, Color("#ffd0d8"), boss_box, true)
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#2a0f1c")
	bg.border_color = Color("#5a1f34")
	bg.set_border_width_all(1)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#ff3b5c")
	boss_bar.add_theme_stylebox_override("background", bg)
	boss_bar.add_theme_stylebox_override("fill", fill)
	boss_bar.custom_minimum_size = Vector2(0, 10)
	boss_bar.show_percentage = false
	boss_bar.max_value = 1
	boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_box.add_child(boss_bar)

	# card pick
	var pv := _overlay(pick, Color(0.06, 0.03, 0.15, 0.82))
	pick_title = _label("레벨 업!", 52, Color.WHITE, pv, true)
	pick_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pick_sub = _label("", 16, Color("#8f88b3"), pv, true)
	pick_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	cards_box.add_theme_constant_override("separation", 20)
	pv.add_child(cards_box)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 10)
	pv.add_child(foot)
	reroll_btn = _button("", foot)
	reroll_btn.pressed.connect(_reroll)
	pick_auto_btn = _button("", foot)
	pick_auto_btn.pressed.connect(_toggle_auto)

	# menu
	var mv := _overlay(menu, Color(0.06, 0.04, 0.14, 0.96))
	var logo := _label("AKASHA", 104, Color("#ffd36b"), mv, true)
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_constant_override("outline_size", 14)
	logo.add_theme_color_override("font_outline_color", Color("#3b1660"))
	var tag := _label("일반 모드 도전: 레벨이 오를 때마다 증강 카드 중 하나를 고릅니다. 같은 계열을 모으면 시너지가 열리고,\n8분에 나타나는 최종 보스를 쓰러뜨리면 승리. 끝나면 고른 증강 하나를 방치 영웅에게 각인할 수 있습니다.", 16, Color("#d8d0f5"), mv)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	mv.add_child(row)
	_button("일반 모드 도전", row, true).pressed.connect(_start_normal)
	_button("닫기", row).pressed.connect(func(): menu.visible = false)
	var how := _label("상점의 영구 강화는 일반 모드와 방치 모두에 적용됩니다", 13, Color("#8f88b3"), mv)
	how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	best_label = _label("", 13, Color("#8f88b3"), mv, true)
	best_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shards_label = _label("", 18, Color("#7ef0ff"), mv, true)
	shards_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop.columns = 4
	shop.add_theme_constant_override("h_separation", 10)
	shop.add_theme_constant_override("v_separation", 10)
	shop.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mv.add_child(shop)
	var prow := HBoxContainer.new()
	prow.alignment = BoxContainer.ALIGNMENT_CENTER
	mv.add_child(prow)
	pref_btn = _button("", prow)
	pref_btn.pressed.connect(_cycle_pref)

	# game over
	var ov := _overlay(over, Color(0.06, 0.04, 0.14, 0.94))
	over_title = _label("", 84, Color("#ff6b86"), ov, true)
	over_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	over_sub = _label("", 16, Color("#d8d0f5"), ov)
	over_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	over_stats = _label("", 22, Color("#efeaff"), ov, true)
	over_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	over_reward = _label("", 22, Color("#7ef0ff"), ov, true)
	over_reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	over_build = _label("", 14, Color("#cfc8ea"), ov)
	over_build.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	over_build.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	over_build.custom_minimum_size = Vector2(640, 0)
	over_build.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	engr_box.alignment = BoxContainer.ALIGNMENT_CENTER
	engr_box.add_theme_constant_override("separation", 8)
	ov.add_child(engr_box)
	var orow := HBoxContainer.new()
	orow.alignment = BoxContainer.ALIGNMENT_CENTER
	orow.add_theme_constant_override("separation", 14)
	ov.add_child(orow)
	_button("방치로 돌아가기", orow, true).pressed.connect(_back_to_idle)
	_button("다시 도전", orow).pressed.connect(_start_normal)

	# idle panel (main screen)
	idle_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	idle_panel.offset_left = 16
	idle_panel.offset_bottom = -16
	idle_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	idle_panel.add_theme_constant_override("separation", 6)
	hud.add_child(idle_panel)
	gold_label = _label("", 22, Color("#ffd36b"), idle_panel, true)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	idle_panel.add_child(grid)
	for u in Data.GUP:
		var b := _button("", grid)
		b.custom_minimum_size = Vector2(150, 0)
		b.pressed.connect(func():
			if idle.buy(u):
				sfx.play("pick")
				_refresh_idle())
		gup_btns.append(b)
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 6)
	idle_panel.add_child(r1)
	auto_buy_btn = _button("", r1)
	auto_buy_btn.pressed.connect(func():
		idle.auto_buy = not idle.auto_buy
		_refresh_idle())
	prestige_btn = _button("", r1)
	prestige_btn.pressed.connect(_prestige)
	auto_pre_btn = _button("", r1)
	auto_pre_btn.pressed.connect(func():
		idle.auto_prestige = not idle.auto_prestige
		_refresh_idle())
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 6)
	idle_panel.add_child(r2)
	_button("일반 모드 도전", r2, true).pressed.connect(_start_normal)
	_button("조각 상점", r2).pressed.connect(_show_menu)
	idle_info = _label("", 12, Color("#a59fc8"), idle_panel)
	over_next = _label("", 13, Color("#8f88b3"), ov)
	over_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## Shard shop + normal-mode entry, over the running idle screen.
func _show_menu() -> void:
	_refresh_shop()
	best_label.text = ""
	if not best.is_empty():
		best_label.text = "일반 모드 최고 기록 %s%s · Lv %d · %d 처치" % ["승리 · " if best.won else "", _fmt(best.t), best.lvl, best.kills]
	menu.visible = true


func _clear_world() -> void:
	parts.clear()
	texts.clear()
	fxs.clear()
	for m in mm_en + [mm_eye, mm_gem, mm_glow, mm_bul, mm_part]:
		m.multimesh.visible_instance_count = 0
	for n in [under, mid, fxn, txt]:
		n.queue_redraw()


func _reset_view() -> void:
	_clear_world()
	cam_pos = Vector2.ZERO
	shake = 0
	flash_a = 0
	last_syn = ""
	menu.visible = false
	over.visible = false
	pick.visible = false
	hud.visible = true


func _start_idle() -> void:
	_reset_view()
	sim = Sim.new(0, upg.duplicate(), pref, idle)
	sim.view_half = _view_half()
	idle_panel.visible = true
	_refresh_buttons()
	_refresh_idle()
	_banner("스테이지 %d" % idle.stage, "손을 떼도 영웅은 계속 싸웁니다", Color("#7ef0ff"))


func _start_normal() -> void:
	if sim and sim.idle:
		away_from = Time.get_unix_time_from_system()
		_save()
	_reset_view()
	sim = Sim.new(0, upg.duplicate(), pref)
	sim.view_half = _view_half()
	idle_panel.visible = false
	_refresh_buttons()
	_banner("살아남으세요", "8:00 최종 보스", Color("#7ef0ff"))


func _back_to_idle() -> void:
	_start_idle()
	_grant_away("도전하는 동안")


## Offline reward for the time since away_from (app closed or normal mode).
func _grant_away(what: String) -> void:
	if away_from <= 0:
		return
	var secs := Time.get_unix_time_from_system() - away_from
	away_from = 0
	if secs < 30:
		return
	var r := idle.offline(secs)
	_banner("+%s 골드  ·  +%d 조각" % [_num(r[0]), floori(r[1])], "%s %s (최대 8시간, 50%%)" % [what, _fmt(r[2]) if r[2] < 3600 else "%d시간 %d분" % [int(r[2]) / 3600, int(r[2]) % 3600 / 60]], Color("#ffd36b"))
	_save()


func _prestige() -> void:
	var g := idle.prestige()
	if g > 0:
		sfx.play("leg")
		_start_idle()
		_banner("환생", "기억 +%d (총 %d, 피해·획득 ×%.2f)" % [g, idle.mem, idle.mem_mul()], Color("#c46bff"))
		_save()


func _refresh_idle() -> void:
	if sim == null or sim.idle == null:
		return
	gold_label.text = "골드 %s" % _num(idle.gold)
	for i in Data.GUP.size():
		var u: Dictionary = Data.GUP[i]
		var l := idle.gu_lv(u.id)
		var maxed: bool = l >= u.get("max", 1 << 30)
		var b: Button = gup_btns[i]
		b.text = "%s Lv %d\n%s\n%s" % [u.n, l, u.d, "최대" if maxed else _num(Data.gup_cost(u, l)) + " 골드"]
		b.disabled = not idle.can_buy(u)
	auto_buy_btn.text = "자동 강화 " + ("켜짐" if idle.auto_buy else "꺼짐")
	var g := idle.prestige_gain()
	prestige_btn.text = "환생 (기억 +%d)" % g if g > 0 else "환생: 스테이지 11부터"
	prestige_btn.disabled = g <= 0
	auto_pre_btn.text = "자동 환생 " + ("켜짐" if idle.auto_prestige else "꺼짐")
	var en := []
	for id in idle.engr_order:
		for a in Data.AUG:
			if a.id == id:
				en.append("%s Lv %d" % [a.n, idle.engr[id]])
	idle_info.text = "기억 %d (×%.2f)  ·  환생 %d회  ·  각인 %d/%d: %s" % [idle.mem, idle.mem_mul(), idle.prestiges, idle.engr.size(), _slots(), ", ".join(en) if en else "일반 모드를 끝내면 증강을 각인할 수 있습니다"]


func _slots() -> int:
	return 1 + upg.get("slot", 0)


static func _num(v: float) -> String:
	if v < 10000:
		return str(floori(v))
	var u := ["", "K", "M", "B", "T", "Qa", "Qi"]
	var i := 0
	while v >= 1000 and i < u.size() - 1:
		v /= 1000
		i += 1
	return "%.1f%s" % [v, u[i]]


func _game_over() -> void:
	hud.visible = false
	pick.visible = false
	var won := sim.won
	over_title.text = "승리!" if won else "쓰러짐"
	over_title.add_theme_color_override("font_color", Color("#ffd36b") if won else Color("#ff6b86"))
	over_sub.text = "심연의 군주를 쓰러뜨렸습니다." if won else ("10분 안에 최종 보스를 쓰러뜨리지 못했습니다." if sim.t >= Sim.LIMIT_T else "다음 판에는 다른 시너지를 노려보세요.")
	over_stats.text = "%s 생존   ·   Lv %d   ·   %d 처치   ·   최대 콤보 %d" % [_fmt(sim.t), sim.lvl, sim.kills, sim.max_combo]
	var parts_b := []
	for a in Data.AUG:
		var l := sim.lv(a.id)
		if l > 0:
			parts_b.append("%s %s" % [a.n, "전설" if a.get("leg", false) else "Lv %d" % l])
	over_build.text = "  ·  ".join(parts_b)
	var got := sim.reward()
	shards += got
	over_reward.text = "+%d 조각  (보유 %d)" % [got, shards]
	_save()
	var score := {"t": int(sim.t), "lvl": sim.lvl, "kills": sim.kills, "won": won}
	if best.is_empty() or (won and not best.won) or (won == best.won and score.t > best.t):
		best = score
		_save()
	for c in engr_box.get_children():
		c.queue_free()
	_label("각인할 증강 (방치 영웅이 계속 사용, 칸 %d):" % _slots(), 14, Color("#c46bff"), engr_box, true)
	for a in Data.AUG:
		var l := sim.lv(a.id)
		if l > 0:
			var b := _button("%s %s" % [a.n, "전설" if a.get("leg", false) else "Lv %d" % l], engr_box)
			b.disabled = idle.engr.get(a.id, 0) >= l
			b.pressed.connect(func():
				idle.engrave(a.id, l, _slots())
				sfx.play("leg")
				_save()
				for c in engr_box.get_children():
					if c is Button:
						c.disabled = true
				b.text = "각인됨: " + a.n)
	over.visible = true


func _ui_timers(real: float) -> void:
	if auto_timer > 0:
		auto_timer -= real
		if auto_timer <= 0 and sim and sim.mode == "pick" and auto_pick:
			_choose(sim.best_card(), true)
	for sb in card_styles:
		sb.border_color = Color.from_hsv(fmod(clock * 0.4, 1.0), 0.65, 1.0)
	flash_rect.color = Color(flash_c, minf(0.6, flash_a))
	var low := sim != null and sim.mode == "play" and sim.p.hp / sim.p.max_hp < 0.3
	vignette.modulate.a = (0.25 + 0.12 * sin(clock * 8)) if low else 0.0


func _hud() -> void:
	if not hud.visible:
		return
	if sim.idle:
		xp_fill.size.x = get_viewport_rect().size.x * minf(1, sim.stage_t / Idle.STAGE_LEN)
		lv_label.text = "스테이지 %d" % sim.stage
		hp_label.text = "체력 %d / %d" % [ceili(sim.p.hp), sim.p.max_hp]
		clock_label.text = "보스전" if sim.guard else _fmt(Idle.STAGE_LEN - sim.stage_t)
		next_label.text = "최고 %d  ·  역대 %d" % [idle.best, idle.top]
		kills_label.text = "%d 처치" % sim.kills
		combo_label.text = ""
		boss_box.visible = sim.boss != null and not sim.boss.dead
		if boss_box.visible:
			boss_name.text = sim.boss.boss_name
			boss_bar.value = maxf(0, sim.boss.hp / sim.boss.max_hp)
		panel_t -= get_process_delta_time()
		if panel_t <= 0:
			panel_t = 0.25
			_refresh_idle()
		return
	xp_fill.size.x = get_viewport_rect().size.x * sim.xp / sim.xp_n
	lv_label.text = "Lv %d" % sim.lvl
	hp_label.text = "체력 %d / %d" % [ceili(sim.p.hp), sim.p.max_hp]
	clock_label.text = _fmt(sim.t)
	if sim.won:
		next_label.text = "승리"
	elif sim.boss_idx < Data.BOSSES.size():
		var b: Dictionary = Data.BOSSES[sim.boss_idx]
		next_label.text = ("최종 보스 " if b.get("final", false) else "보스 ") + _fmt(b.t)
	else:
		next_label.text = "제한 " + _fmt(Sim.LIMIT_T)
	kills_label.text = "%d 처치" % sim.kills
	if sim.combo >= 5:
		var col := Color.WHITE
		for m in Data.MILES:
			if sim.combo >= m[0]:
				col = _c(m[2])
		if combo_label.text != "%d 콤보" % sim.combo:
			combo_label.scale = Vector2(1.25, 1.25)
		combo_label.text = "%d 콤보" % sim.combo
		combo_label.add_theme_color_override("font_color", col)
		combo_label.scale = combo_label.scale.lerp(Vector2.ONE, 0.25)
	else:
		combo_label.text = ""
	boss_box.visible = sim.boss != null and not sim.boss.dead
	if boss_box.visible:
		boss_name.text = sim.boss.boss_name
		boss_bar.value = maxf(0, sim.boss.hp / sim.boss.max_hp)
	var key := str(sim.syn)
	if key != last_syn:
		last_syn = key
		for c in syn_box.get_children():
			c.queue_free()
		for k in Data.TAG:
			var tg: Dictionary = Data.TAG[k]
			if tg.t.is_empty() or sim.syn[k] == 0:
				continue
			var pips := ("●" if sim.tier[k] >= 1 else "○") + ("●" if sim.tier[k] >= 2 else "○")
			_label("%s %d  %s" % [tg.n, sim.syn[k], pips], 13, _c(tg.c), syn_box, true)


func _banner(title: String, sub: String, col: Color) -> void:
	banner_title.text = title
	banner_title.add_theme_color_override("font_color", col)
	banner_sub.text = sub
	banner_sub.visible = sub != ""
	banner_box.pivot_offset = Vector2(get_viewport_rect().size.x / 2, 40)
	if banner_tw:
		banner_tw.kill()
	banner_box.scale = Vector2(2.2, 2.2)
	banner_box.modulate.a = 0
	banner_tw = create_tween()
	banner_tw.tween_property(banner_box, "scale", Vector2.ONE, 0.23).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	banner_tw.parallel().tween_property(banner_box, "modulate:a", 1.0, 0.15)
	banner_tw.tween_interval(1.3)
	banner_tw.tween_property(banner_box, "modulate:a", 0.0, 0.35)


# ---------- cards ----------
func _show_pick() -> void:
	pick_busy = false
	card_styles.clear()
	for c in cards_box.get_children():
		c.queue_free()
	var n := sim.hand.size()
	var vw := get_viewport_rect().size.x
	var w := minf(300, (vw - 60 - 20 * (n - 1)) / n)
	var h := 400.0 if n <= 3 else 340.0
	for i in n:
		cards_box.add_child(_make_card(i, sim.hand[i], Vector2(w, h)))
	pick_title.text = "보물 상자!" if sim.pick_chest else "레벨 업!"
	var rg := sim.rar_range(sim.pick_chest)
	var left := sim.pend + sim.chest_pend - 1
	pick_sub.text = "%s · 이번 카드 모두 %s (+%d) · 등급 범위 %s~%s%s%s" % [
		"보물 상자" if sim.pick_chest else "Lv %d" % sim.lvl, Data.RAR[sim.hand_rar], sim.hand_rar,
		Data.RAR[rg[0]], Data.RAR[rg[1]],
		" · 선택지 %d장" % n if n > 3 else "", " · 남은 선택 %d" % left if left > 0 else ""]
	_refresh_buttons()
	pick.visible = true
	pick_ready = clock + 0.38
	sfx.play("leg" if sim.hand.any(func(c): return c.rar == 4) else "lvl")
	if auto_pick:
		auto_timer = 0.65


func _make_card(i: int, c: Dictionary, size: Vector2) -> Button:
	var a: Dictionary = c.a
	var tg: Dictionary = Data.TAG[a.tag]
	var rar: int = c.rar
	var rc := _c(Data.RCOL[rar])
	var tc := _c(tg.c)
	var cur := sim.lv(a.id)
	var nl: int = cur + c.gain
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = size
	b.pivot_offset = size / 2
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#1a1433")
	sb.border_color = rc
	sb.set_border_width_all(3 if rar >= 2 else 2)
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(rc, 0.35)
	sb.shadow_size = 18 if rar >= 2 else 6
	var hov := sb.duplicate()
	hov.bg_color = Color("#241b48")
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	if rar == 4:
		card_styles.append(sb)
		card_styles.append(hov)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 18)
	b.add_child(m)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)
	var top := "%s%s      [%d]" % [Data.RAR[rar], "  고유" if a.get("leg", false) else ("  +%d" % c.gain if c.gain > 1 else ""), i + 1]
	_label(top, 12, rc, v, true)
	_label(a.n, 30 if size.x >= 260 else 24, Color.WHITE, v, true)
	var meta: String = tg.n
	if not a.get("leg", false) and a.id != "heal":
		meta += "   Lv %d → %d%s" % [cur, nl, " (최대)" if nl >= a.max else ""]
	_label(meta, 14, tc, v, true)
	var ds := _label(Data.desc(a.id, nl), 18 if size.x >= 260 else 15, Color.WHITE, v, true)
	ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ds.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sy := _label(_syn_text(a, c.gain), 13, Color("#a59fc8"), v)
	sy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.pressed.connect(_choose.bind(i, false))
	b.mouse_entered.connect(func(): create_tween().tween_property(b, "scale", Vector2(1.03, 1.03), 0.12))
	b.mouse_exited.connect(func(): create_tween().tween_property(b, "scale", Vector2.ONE, 0.12))
	b.scale = Vector2(0.7, 0.7)
	b.modulate.a = 0
	var tw := create_tween()
	tw.tween_interval(i * 0.09)
	tw.tween_property(b, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(b, "modulate:a", 1.0, 0.25)
	return b


func _syn_text(a: Dictionary, gain: int) -> String:
	if a.id == "heal":
		return "모든 증강을 최대로 올렸습니다"
	var tg: Dictionary = Data.TAG[a.tag]
	if tg.t.is_empty():
		return "모든 빌드에 어울리는 기본 증강"
	var now: int = sim.syn[a.tag]
	var aft := now + gain
	for i in tg.t.size():
		var nt: int = tg.t[i]
		if nt > now:
			if aft >= nt:
				return "%s %d → %d · 시너지 %s 발동: %s" % [tg.n, now, aft, "Ⅱ" if i else "Ⅰ", tg.d[i]]
			return "%s %d → %d · %d에서 시너지 %s" % [tg.n, now, aft, nt, "Ⅱ" if i else "Ⅰ"]
	return "%s %d · 시너지 최대" % [tg.n, aft]


func _choose(i: int, forced: bool) -> void:
	if pick_busy or sim == null or sim.mode != "pick" or i >= sim.hand.size():
		return
	if not forced and clock < pick_ready:
		return
	pick_busy = true
	auto_timer = -1
	sfx.play("pick")
	var cards := cards_box.get_children()
	for j in cards.size():
		var tw := create_tween()
		if j == i:
			tw.tween_property(cards[j], "scale", Vector2(1.1, 1.1), 0.2)
		else:
			tw.tween_property(cards[j], "modulate:a", 0.0, 0.2)
	await get_tree().create_timer(0.26).timeout
	if sim == null or sim.mode != "pick":
		return
	pick.visible = false
	sim.choose(i)  # may emit another "pick" -> _show_pick on next drain


func _reroll() -> void:
	if sim and sim.mode == "pick" and not pick_busy and clock >= pick_ready:
		sim.reroll()


func _toggle_auto() -> void:
	auto_pick = not auto_pick
	_refresh_buttons()
	if auto_pick and sim and sim.mode == "pick" and not pick_busy:
		_choose(sim.best_card(), true)


func _toggle_speed() -> void:
	speed = speed % 3 + 1
	_refresh_buttons()
	_save()


func _refresh_shop() -> void:
	shards_label.text = "아카샤 조각 %d" % shards
	for c in shop.get_children():
		c.queue_free()
	for u in Data.UPG:
		var l: int = upg.get(u.id, 0)
		var maxed: bool = l >= u.max
		var cost := Data.upg_cost(u, l)
		var b := _button("%s  Lv %d/%d\n%s\n%s" % [u.n, l, u.max, u.d, "최대" if maxed else "%d 조각" % cost], shop)
		b.custom_minimum_size = Vector2(200, 0)
		b.disabled = maxed or shards < cost
		b.pressed.connect(_buy.bind(u))
	pref_btn.text = "자동 선택 성향: " + ("균형" if pref == "" else Data.TAG[pref].n) + " (클릭해서 바꾸기)"


func _buy(u: Dictionary) -> void:
	var l: int = upg.get(u.id, 0)
	var cost := Data.upg_cost(u, l)
	if l >= u.max or shards < cost:
		return
	shards -= cost
	upg[u.id] = l + 1
	sfx.play("pick")
	_save()
	_refresh_shop()


func _cycle_pref() -> void:
	pref = PREFS[(PREFS.find(pref) + 1) % PREFS.size()]
	_save()
	_refresh_shop()


func _toggle_mute() -> void:
	muted = not muted
	AudioServer.set_bus_mute(0, muted)
	_refresh_buttons()
	_save()


func _refresh_buttons() -> void:
	mute_btn.text = "소리 " + ("꺼짐" if muted else "켜짐") + " (M)"
	var at := "자동 선택 " + ("켜짐" if auto_pick else "꺼짐") + " (A)"
	auto_btn.text = at
	auto_btn.visible = sim == null or sim.idle == null
	pick_auto_btn.text = at
	spd_btn.text = "%d배속 (F)" % speed
	if sim:
		reroll_btn.text = "다시 뽑기 (R) · %d" % sim.rerolls
		reroll_btn.disabled = sim.rerolls <= 0


func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	var k: int = ev.keycode
	if over.visible:
		if k == KEY_ENTER:
			_back_to_idle()
		return
	if menu.visible:
		if k == KEY_ENTER:
			_start_normal()
		elif k == KEY_ESCAPE:
			menu.visible = false
		return
	if sim and sim.mode == "pick":
		if k >= KEY_1 and k <= KEY_6:
			_choose(k - KEY_1, false)
		elif k == KEY_R:
			_reroll()
	if k == KEY_A:
		_toggle_auto()
	elif k == KEY_F:
		_toggle_speed()
	elif k == KEY_M:
		_toggle_mute()


static func _fmt(s: float) -> String:
	var n := maxi(0, int(s))
	return "%02d:%02d" % [n / 60, n % 60]


# ---------- save ----------
func _load() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		best = cf.get_value("run", "best", {})
		speed = cf.get_value("settings", "speed", 1)
		muted = cf.get_value("settings", "muted", false)
		shards = cf.get_value("meta", "shards", 0)
		upg = cf.get_value("meta", "upg", {})
		pref = cf.get_value("meta", "pref", "")
		idle.from_dict(cf.get_value("idle", "state", {}))
		away_from = cf.get_value("idle", "last_seen", 0.0)


func _save() -> void:
	if OS.get_environment("AKASHA_SHOT") != "":
		return  # screenshot runs use fake meta; never write them over the real save
	var cf := ConfigFile.new()
	cf.set_value("run", "best", best)
	cf.set_value("settings", "speed", speed)
	cf.set_value("settings", "muted", muted)
	cf.set_value("meta", "shards", shards)
	cf.set_value("meta", "upg", upg)
	cf.set_value("meta", "pref", pref)
	cf.set_value("idle", "state", idle.to_dict())
	# while in normal mode, keep the time we left the idle run
	cf.set_value("idle", "last_seen", away_from if away_from > 0 else Time.get_unix_time_from_system())
	cf.save(SAVE_PATH)


# ---------- screenshot hook for checks: AKASHA_SHOT=<out.png> ----------
func _shot_mode(out: String) -> void:
	var mode_t := OS.get_environment("AKASHA_SHOT_T")
	if mode_t == "menu" or mode_t.begins_with("idle"):
		shards = 1500
		upg = {"vit": 3, "might": 1}
		if mode_t == "menu":
			_show_menu()
		else:  # AKASHA_SHOT_T=idle<seconds>: fast-forward the idle run
			idle = Idle.new()
			_start_idle()
			var secs := float(mode_t.substr(4)) if mode_t.length() > 4 else 120.0
			sim.fx_on = false
			while sim.t < secs:
				sim.step(1.0 / 30.0, 1)
			sim.fx_on = true
		for i in 40:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out)
		get_tree().quit()
		return
	_start_normal()
	auto_pick = true
	sim.rng.seed = int(OS.get_environment("AKASHA_SHOT_SEED")) if OS.get_environment("AKASHA_SHOT_SEED") != "" else 7
	var target := float(OS.get_environment("AKASHA_SHOT_T")) if OS.get_environment("AKASHA_SHOT_T") != "" else 90.0
	while sim.t < target and sim.mode != "over":
		if sim.mode == "pick":
			sim.choose(sim.best_card())
		else:
			sim.view_half = _view_half()
			sim.step(1.0 / 60.0, 1)
		if sim.events.size() > 2000:
			sim.events.clear()
	sim.events.clear()
	var want_pick := OS.get_environment("AKASHA_SHOT_PICK") != ""
	if want_pick:
		auto_pick = false
		if sim.mode != "pick":
			sim.open_pick(false)
	for i in 40:
		if sim.mode == "pick" and not want_pick:
			sim.choose(sim.best_card())
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if idle and sim:
			_save()
