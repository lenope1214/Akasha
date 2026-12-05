class_name Idle
extends RefCounted
## Endless idle progress (the main screen). Lives across runs and app restarts;
## the endless Sim reads it (stage, gold upgrades, engraves, memory) and pays
## gold and shards into it. No nodes: tools/check.gd drives it headless.

const STAGE_LEN := 60.0
const OFFLINE_CAP := 8 * 3600.0
const OFFLINE_RATE := 0.5
const PRESTIGE_WAIT := 600.0  ## auto-prestige after this many game seconds with no new best

var gold := 0.0
var gu := {}           ## gold upgrade levels (Data.GUP), reset on prestige
var stage := 1
var best := 1          ## best stage since the last prestige
var top := 1           ## best stage ever
var mem := 0           ## prestige currency, kept forever
var prestiges := 0
var engr := {}         ## engraved augments: id -> level, carried by the idle hero
var engr_order: Array = []
var auto_buy := true
var auto_prestige := false
var since_best := 0.0
var shard_acc := 0.0   ## shards earned here, not yet moved to the wallet
var rate_gold := 0.0   ## per second, smoothed; used for offline reward
var rate_shard := 0.0
var ver := 0           ## bumps when anything the Sim's stats depend on changes
var _win_gold := 0.0
var _win_shard := 0.0
var _win_t := 0.0


func mem_mul() -> float:
	return pow(1.05, mem)


func gu_lv(id: String) -> int:
	return gu.get(id, 0)


func can_buy(u: Dictionary) -> bool:
	var l := gu_lv(u.id)
	return l < u.get("max", 1 << 30) and gold >= Data.gup_cost(u, l)


func buy(u: Dictionary) -> bool:
	if not can_buy(u):
		return false
	gold -= Data.gup_cost(u, gu_lv(u.id))
	gu[u.id] = gu_lv(u.id) + 1
	ver += 1
	return true


## Buys the cheapest affordable upgrade until nothing is affordable.
func auto_buy_all() -> int:
	var n := 0
	while true:
		var pick: Dictionary = {}
		var pc := INF
		for u in Data.GUP:
			if can_buy(u):
				var c := Data.gup_cost(u, gu_lv(u.id))
				if c < pc:
					pc = c
					pick = u
		if pick.is_empty():
			break
		buy(pick)
		n += 1
	return n


func earn(g: float, s: float) -> void:
	gold += g
	shard_acc += s
	_win_gold += g
	_win_shard += s


## Called with game seconds; smooths earnings into per-second rates.
func tick(dt: float) -> void:
	since_best += dt
	_win_t += dt
	if _win_t >= 5.0:
		var k := 0.1 if rate_gold > 0 else 1.0
		rate_gold += (_win_gold / _win_t - rate_gold) * k
		rate_shard += (_win_shard / _win_t - rate_shard) * k
		_win_gold = 0
		_win_shard = 0
		_win_t = 0
	if auto_buy:
		auto_buy_all()
	if auto_prestige and since_best >= PRESTIGE_WAIT and prestige_gain() > 0:
		prestige()


func clear_stage() -> void:
	stage += 1
	if stage > best:
		best = stage
		since_best = 0
	top = maxi(top, stage)


func fall_back() -> void:
	stage = maxi(1, stage - 2)


func prestige_gain() -> int:
	return floori(pow(maxf(0, best - 10), 1.5) / 4.0)


func prestige() -> int:
	var g := prestige_gain()
	if g <= 0:
		return 0
	mem += g
	prestiges += 1
	gold = 0
	gu = {}
	stage = 1
	best = 1
	since_best = 0
	ver += 1
	return g


## Reward for `secs` spent away (app closed, or playing normal mode).
func offline(secs: float) -> Array:
	var s := clampf(secs, 0, OFFLINE_CAP)
	var g := rate_gold * s * OFFLINE_RATE
	var sh := rate_shard * s * OFFLINE_RATE
	earn(g, sh)
	return [g, sh, s]


## Engrave an augment from a finished normal run; drops the oldest when full.
func engrave(id: String, lvl: int, slots: int) -> void:
	engr_order.erase(id)
	engr_order.append(id)
	engr[id] = lvl
	while engr_order.size() > slots:
		engr.erase(engr_order.pop_front())
	ver += 1


## Moves whole shards out to the wallet.
func take_shards() -> int:
	var n := floori(shard_acc)
	shard_acc -= n
	return n


const KEYS := ["gold", "gu", "stage", "best", "top", "mem", "prestiges", "engr", "engr_order", "auto_buy", "auto_prestige", "since_best", "shard_acc", "rate_gold", "rate_shard"]


func to_dict() -> Dictionary:
	var d := {}
	for k in KEYS:
		d[k] = get(k)
	return d


func from_dict(d: Dictionary) -> void:
	for k in KEYS:
		if d.has(k):
			set(k, d[k])
	ver += 1
