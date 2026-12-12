extends RefCounted
## One run: three nights of the ball with a map each, the deck, rewards, the shop and events. No graphics.
## Everything here can be saved with to_dict() and restored with from_dict().

const D = preload("res://game/data.gd")
const B = preload("res://game/battle.gd")

const ROWS := 10
const COLS := 4
const NIGHTS := 3
const RELIC_PRICE := 130
const CREW_MAX := 3

var rng := RandomNumberGenerator.new()
var house := "h"
var ally := "d"
var night := 1
var hp := 70
var max_hp := 70
var gold := 60
var deck: Array = []
var relics: Array = []
var crew: Array = []
var map: Array = []          # rows of COLS entries: null or {kind, next: [cols], done}
var row := -1
var col := -1
var boss := ""
var circle := 0
var levels := {}
var mods: Array = []
var daily := ""
var seed_value := 0
var fights := 0
var fights_night := 0
var elites := 0
var seen_events: Array = []
var won := false
var dead := false
var killer := ""
var bosses_beaten: Array = []
var best_cour := 0
var best_hit := 0
var unmasked := 0
var log: Array = []

func start(h: String, a: String, seed_in: int, circle_n := 0, lv := {}, mod_list := [], memento := {}) -> void:
	D.load_all()
	house = h
	ally = a
	seed_value = seed_in
	rng.seed = seed_in
	circle = circle_n
	levels = lv
	mods = mod_list
	max_hp = D.HOUSE[h].hp
	if c(8): max_hp = int(max_hp * 0.9)
	if has_mod("glass"): max_hp = int(max_hp / 2)
	hp = max_hp
	gold = 60 + (150 if has_mod("rich") else 0)
	deck = D.starter(h, a)
	if not memento.is_empty() and D.cards.has(memento.get("id", "")):
		var m: Dictionary = memento.duplicate()
		m.face = false
		deck.append(m)
	if c(2): deck.append(D.new_card("blunder"))
	if c(12): deck.append(D.new_card("gossip"))
	if has_mod("inside"):
		for card in deck: card.face = true
	_new_night(1)

func c(n: int) -> bool:
	return circle >= n

func has_mod(m: String) -> bool:
	return m in mods

func has(relic: String) -> bool:
	return relic in relics

func houses() -> Array:
	return [house] if ally == house or ally == "" else [house, ally]

# ---------- nights and the map ----------

func _new_night(n: int) -> void:
	night = n
	row = -1
	col = -1
	fights_night = 0
	var bl: Array = D.nights[n - 1].boss
	boss = bl[rng.randi() % bl.size()][0]
	_gen_map()

## Moves on after the night's host is beaten; returns the health restored.
func next_night() -> int:
	var healed := 0
	if not c(15):
		healed = int(ceil((max_hp - hp) * 0.7))
		hp += healed
	_new_night(night + 1)
	return healed

func _gen_map() -> void:
	map = []
	for r in ROWS:
		var line := []
		line.resize(COLS)
		map.append(line)
	var starts := []
	for path in 4:
		var cc := rng.randi() % COLS
		if path == 1:
			while cc == starts[0]: cc = rng.randi() % COLS
		starts.append(cc)
		for r in ROWS:
			if map[r][cc] == null: map[r][cc] = {"kind": "", "next": [], "done": false}
			if r == ROWS - 1: break
			var nc := clampi(cc + rng.randi_range(-1, 1), 0, COLS - 1)
			if nc != cc and map[r][nc] != null and cc in map[r][nc].next: nc = cc
			if not nc in map[r][cc].next: map[r][cc].next.append(nc)
			cc = nc
	for r in ROWS:
		for cc in COLS:
			if map[r][cc] != null: map[r][cc].kind = _kind(r)

func _kind(r: int) -> String:
	if r <= 1: return "fight"
	if r == ROWS - 1: return "rest"
	if r == 4: return _shop_or_event(0.5)
	var x := rng.randf()
	if x < 0.42: return "fight"
	if x < 0.66: return "event"
	if r >= 3 and x < 0.80: return "elite"
	if r >= 3 and r != ROWS - 2 and x < 0.90: return "rest"
	if x < 0.96: return _shop_or_event(1.0)
	return "fight"

func _shop_or_event(chance: float) -> String:
	if has_mod("noshop"): return "event"
	return "shop" if rng.randf() < chance else "event"

## Columns the player may enter next (the host of the night is row ROWS, column 0).
func choices() -> Array:
	if row == -1:
		var out := []
		for cc in COLS:
			if map[0][cc] != null: out.append(cc)
		return out
	if row >= ROWS - 1: return [0]
	return map[row][col].next

func at_boss() -> bool:
	return row == ROWS

func enter(cc: int) -> String:
	row += 1
	col = cc
	if row == ROWS: return "boss"
	return map[row][col].kind

func finish_node() -> void:
	if row >= 0 and row < ROWS: map[row][col].done = true

# ---------- duels ----------

func encounter(kind: String) -> Array:
	if kind == "boss": return [boss]
	var key := kind
	if kind == "fight": key = "easy" if fights_night < 2 else "normal"
	var list: Array = D.nights[night - 1][key]
	return list[rng.randi() % list.size()]

func battle_opts() -> Dictionary:
	var poise_mul := 1.0
	if c(13): poise_mul *= 1.25
	if has_mod("proud"): poise_mul *= 2.0
	return {"seed": rng.randi(), "crew": crew.duplicate(),
		"hp_mul": 1.1 if c(3) else 1.0, "elite_mul": 1.2 if c(1) else 1.0, "boss_mul": 1.15 if c(4) else 1.0,
		"foe_str": (1 if c(6) else 0) + (1 if c(14) else 0), "poise_mul": poise_mul, "elite_poise": 1.5 if c(9) else 1.0,
		"dmg_mul": 1.5 if has_mod("glass") else 1.0, "draw": 1 if has_mod("sleeve") else 0}

func battle(kind: String) -> RefCounted:
	var b := B.new()
	b.setup(deck, hp, max_hp, relics, encounter(kind), battle_opts())
	return b

## Takes the outcome of a duel and returns the reward: {gold, cards, relic, relics (boss choice), boss}.
func after_battle(b: RefCounted, kind: String) -> Dictionary:
	hp = b.p.hp
	best_cour = maxi(best_cour, b.stats.best_cour)
	best_hit = maxi(best_hit, b.stats.best_hit)
	unmasked += b.stats.unmasked
	if b.result == "lose":
		dead = true
		killer = b.last_hitter
		return {}
	if has("salts"): hp = mini(max_hp, hp + 5)
	var mul := (1.0 + 0.25 * (night - 1)) * (0.75 if c(10) else 1.0) * (1.25 if has("purse") else 1.0)
	var reward := {"gold": 0, "cards": [], "relic": "", "relics": [], "boss": kind == "boss"}
	var n_cards := (4 if has("book") else 3) - (1 if c(11) else 0)
	if kind == "boss":
		bosses_beaten.append(boss)
		if night >= NIGHTS:
			won = true
			return reward
		reward.gold = int(rng.randi_range(70, 90) * mul)
		reward.cards = card_choices(n_cards, "r")
		var rel := []
		for k in 3:
			var r := random_relic(rel)
			if r != "": rel.append(r)
		reward.relics = rel
	elif kind == "elite":
		elites += 1
		reward.gold = int(rng.randi_range(28, 36) * mul)
		reward.cards = card_choices(n_cards)
		reward.relic = random_relic()
	else:
		fights += 1
		fights_night += 1
		reward.gold = int(rng.randi_range(12, 20) * mul)
		reward.cards = card_choices(n_cards)
	reward.gold += b.gold_won
	gold += reward.gold
	return reward

func pool(rar: String) -> Array:
	var out := []
	var hs := houses()
	for id in D.card_order:
		var cd: Dictionary = D.cards[id]
		if cd.rar != rar: continue
		var w := 0
		if cd.house == house: w = 3
		elif cd.house == ally: w = 2
		elif cd.house == "n": w = 1
		if w == 0: continue
		if cd.house in hs and cd.lvl > levels.get(cd.house, 1): continue
		for k in w: out.append(id)
	return out

func roll_rarity() -> String:
	var rare: float = [0.08, 0.13, 0.18][night - 1]
	var unc: float = [0.32, 0.38, 0.42][night - 1]
	var x := rng.randf()
	return "r" if x < rare else ("u" if x < rare + unc else "c")

func card_choices(n: int, rar := "") -> Array:
	var out := []
	var guard := 0
	while out.size() < n and guard < 300:
		guard += 1
		var r := rar if rar != "" else roll_rarity()
		var pl := pool(r)
		if pl.is_empty(): pl = pool("u")
		if pl.is_empty(): continue
		var id: String = pl[rng.randi() % pl.size()]
		if not id in out: out.append(id)
	return out

func relic_ok(id: String) -> bool:
	var h: String = D.relics[id].get("house", "")
	return h == "" or h in houses()

func random_relic(exclude := []) -> String:
	var left := D.relic_order.filter(func(r): return not r in relics and not r in exclude and relic_ok(r))
	if left.is_empty(): return ""
	return left[rng.randi() % left.size()]

func add_card(id: String) -> void:
	deck.append(D.new_card(id))

func add_relic(id: String) -> void:
	if id == "" or id in relics: return
	relics.append(id)
	if id == "rose":
		max_hp += 8
		hp += 8

func add_crew(id: String) -> String:
	if crew.size() >= CREW_MAX: return ""
	if id == "any":
		var ids := D.crew_order.filter(func(x): return x != "giant")
		id = ids[rng.randi() % ids.size()]
	crew.append(id)
	return id

func price_mul() -> float:
	return (1.2 if c(7) else 1.0) * (0.75 if has("ticket") else 1.0)

func price(id: String) -> int:
	var cd: Dictionary = D.cards[id]
	return int(({"c": 45, "u": 70, "r": 115}.get(cd.rar, 50) + (cd.idx % 3) * 5) * price_mul())

func relic_price() -> int:
	return int(RELIC_PRICE * price_mul())

func service_price(base: int) -> int:
	return int(base * price_mul())

func shop() -> Dictionary:
	var rel := []
	for k in 2:
		var r := random_relic(rel)
		if r != "": rel.append(r)
	return {"cards": card_choices(5), "relics": rel, "remove": service_price(60), "edition": service_price(55)}

## Sides of deck cards that can still be improved: [[card, "m"|"f"], ...]
func upgradable() -> Array:
	var out := []
	for cd in deck:
		var def: Dictionary = D.cards[cd.id]
		if def.house == "x": continue
		if def.nf:
			if not cd.up_m: out.append([cd, "m"])
			continue
		if not cd.up_m: out.append([cd, "m"])
		if not cd.up_f: out.append([cd, "f"])
	return out

func upgrade_random(n: int) -> Array:
	var done := []
	for k in n:
		var u := upgradable()
		if u.is_empty(): break
		var pick: Array = u[rng.randi() % u.size()]
		pick[0]["up_" + pick[1]] = true
		done.append(pick)
	return done

func editable() -> Array:
	return deck.filter(func(cd): return D.cards[cd.id].house != "x" and cd.get("ed", "") == "")

func set_edition(cd: Dictionary, ed: String) -> void:
	if ed == "any": ed = D.EDITIONS.keys()[rng.randi() % D.EDITIONS.size()]
	cd.ed = ed

func transform(n: int) -> Array:
	var out := []
	for k in n:
		var cands := deck.filter(func(cd): return D.cards[cd.id].house != "x")
		if cands.is_empty(): break
		var cd: Dictionary = cands[rng.randi() % cands.size()]
		var rar: String = D.cards[cd.id].rar
		if rar == "s": rar = "c"
		var ids := card_choices(1, rar)
		if ids.is_empty(): break
		deck.erase(cd)
		add_card(ids[0])
		out.append([cd.id, ids[0]])
	return out

func heal_rate() -> float:
	return 0.2 if c(5) else 0.3

func rest_heal() -> int:
	var v := mini(int(max_hp * heal_rate()), max_hp - hp)
	hp += v
	return v

func next_event() -> Dictionary:
	var left := D.events.filter(func(e): return not e.id in seen_events and (not e.has("night") or night in e.night))
	if left.is_empty():
		seen_events = []
		left = D.events.filter(func(e): return not e.has("night") or night in e.night)
	var e: Dictionary = left[rng.randi() % left.size()]
	seen_events.append(e.id)
	return e

func can_take(opt: Dictionary) -> bool:
	for fx in opt.need:
		if fx[0] == "gold" and gold < fx[1]: return false
	for fx in opt.fx:
		if fx[0] == "crew" and crew.size() >= CREW_MAX: return false
		if fx[0] == "edition" and editable().is_empty(): return false
	return true

## Applies an event option. Returns notes for the screen:
## {gold, hp, maxhp, cards, relic, upgraded, pick_rare, remove, win, crew, edition, note, transformed, fight}.
func apply_option(opt: Dictionary) -> Dictionary:
	var out := {"cards": [], "upgraded": []}
	for fx in opt.fx:
		match fx[0]:
			"gold":
				gold = maxi(0, gold + fx[1])
				out.gold = out.get("gold", 0) + fx[1]
			"hp":
				hp = clampi(hp + fx[1], 1, max_hp)
				out.hp = fx[1]
			"maxhp":
				max_hp += fx[1]
				hp += fx[1]
				out.maxhp = fx[1]
			"card":
				add_card(fx[1])
				out.cards.append(fx[1])
			"relic":
				var r := random_relic()
				add_relic(r)
				out.relic = r
			"upgrade": out.upgraded = upgrade_random(fx[1])
			"rare": out.pick_rare = card_choices(3, "r") if not pool("r").is_empty() else card_choices(3, "u")
			"remove": out.remove = fx[1]
			"gamble":
				var win := rng.randf() < 0.5
				gold += fx[1] if win else -fx[1]
				out.gold = fx[1] if win else -fx[1]
				out.win = win
			"crew": out.crew = add_crew(fx[1])
			"edition": out.edition = fx[1]
			"note": out.note = true
			"transform": out.transformed = transform(fx[1])
			"fight": out.fight = fx[1]
	return out

func xp_earned() -> int:
	return (night - 1) * 90 + maxi(0, row) * 8 + elites * 10 + bosses_beaten.size() * 20 + (60 if won else 0)

# ---------- saving ----------

const KEYS := ["house", "ally", "night", "hp", "max_hp", "gold", "deck", "relics", "crew", "map", "row", "col", "boss", "circle",
	"levels", "mods", "daily", "seed_value", "fights", "fights_night", "elites", "seen_events", "bosses_beaten", "best_cour", "best_hit", "unmasked"]

func to_dict() -> Dictionary:
	var d := {"rng": str(rng.state), "rng_seed": str(rng.seed)}
	for k in KEYS: d[k] = get(k)
	return d

func from_dict(d: Dictionary) -> void:
	D.load_all()
	for k in KEYS:
		if not d.has(k): continue
		var v = d[k]
		if typeof(get(k)) == TYPE_INT and typeof(v) == TYPE_FLOAT: v = int(v)
		set(k, v)
	for line in map:
		for nd in line:
			if nd != null: nd.next = nd.next.map(func(x): return int(x))
	rng.seed = d.get("rng_seed", "0").to_int()
	rng.state = d.get("rng", "0").to_int()

# ---------- a bot that plays a whole run (balance tests) ----------

func bot_run() -> void:
	while not dead and not won:
		var opts := choices()
		var kind := enter(opts[rng.randi() % opts.size()])
		match kind:
			"fight", "elite", "boss": _bot_duel(kind)
			"rest":
				if hp < max_hp * 0.6: rest_heal()
				else: upgrade_random(1)
			"shop":
				var s := shop()
				for r in s.relics:
					if gold >= relic_price():
						gold -= relic_price()
						add_relic(r)
				for id in s.cards:
					if gold >= price(id) + 40 and D.cards[id].rar != "c":
						gold -= price(id)
						add_card(id)
			"event":
				var e := next_event()
				var usable: Array = e.opts.filter(can_take)
				var note := apply_option(usable[rng.randi() % usable.size()])
				if note.has("pick_rare") and not note.pick_rare.is_empty(): add_card(note.pick_rare[0])
				if note.has("remove"): deck.remove_at(_weakest())
				if note.has("edition") and not editable().is_empty(): set_edition(editable()[0], note.edition)
				if note.has("fight"): _bot_duel("elite")
		finish_node()
		if not dead and not won and at_boss(): next_night()

func _bot_duel(kind: String) -> void:
	var b := battle(kind)
	var guard := 0
	while b.result == "" and guard < 200:
		b.bot_turn()
		guard += 1
	if b.result == "": b.result = "lose"
	log.append([kind, b.turn, b.p.hp, night])
	var reward := after_battle(b, kind)
	if reward.is_empty() or won: return
	add_relic(reward.relic)
	if not reward.relics.is_empty(): add_relic(reward.relics[0])
	if not reward.cards.is_empty() and deck.size() < 24: add_card(_bot_card(reward.cards))

func _bot_card(ids: Array) -> String:
	var best: String = ids[0]
	var score := func(id): return {"c": 0, "u": 1, "r": 2, "s": 0}[D.cards[id].rar] + (0.5 if D.cards[id].house == house else 0.0)
	for id in ids:
		if score.call(id) > score.call(best): best = id
	return best

func _weakest() -> int:
	for i in deck.size():
		if D.cards[deck[i].id].rar == "s" or D.cards[deck[i].id].house == "x": return i
	return 0
