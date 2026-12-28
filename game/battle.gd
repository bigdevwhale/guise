extends RefCounted
## The duel rules, with no graphics. Cards are the run's deck dictionaries, so the side a card
## lies on (face = true for Face, false for Mask) carries over from duel to duel.
## Cards made during a duel (shards, mirror copies, junk) carry temp = true and never reach the deck.

const D = preload("res://game/data.gd")

const HAND_MAX := 10
const STEP := 0.25          # each point of Flair adds this much to card numbers
const CREW_MAX := 3

var rng := RandomNumberGenerator.new()
var opts := {}
var p := {}
var foes: Array = []
var crew: Array = []        # {id, left, cd, temp}
var draw_pile: Array = []
var hand: Array = []
var discard: Array = []
var gone: Array = []
var sleeve: Array = []
var relics: Array = []
var turn := 0
var last_side := -1
var last_card := {}         # the last card played this turn, with "sd" = the side it was played on
var flips_left := 0
var tucks_left := 0
var played := 0
var face_played := false
var mirror_face_done := false
var violin_done := false
var cameo_done := false
var veil_done := false
var shard_flip := false
var comp := 0               # Composure: cards played in a row on the same side this turn, the last one included
var comp3_done := false
var metro_done := false
var steady_done := false     # the once-a-turn discount for staying on one side has been used
var ev: Array = []
var pending := {}
var queue: Array = []
var current := {}
var result := ""
var flip_hand_next := false
var gold_won := 0
var last_hitter := ""
var stats := {"unmasked": 0, "best_cour": 0, "best_hit": 0}

func setup(deck: Array, hp: int, max_hp: int, relic_ids: Array, foe_ids: Array, o := {}) -> void:
	D.load_all()
	opts = o
	rng.seed = o.get("seed", randi())
	relics = relic_ids
	p = {"hp": hp, "max": max_hp, "block": 0, "energy": 0, "cour": 0, "str": 0, "weak": 0, "frail": 0, "pow": {},
		"retal": 0, "sleeve_extra": 0, "draw_next": 0, "crew_bonus": 0}
	for id in foe_ids: _add_foe(id)
	for id in o.get("crew", []): _summon(id, false)
	if has("spool"): _summon("jester", true)
	draw_pile = deck.duplicate()
	_shuffle(draw_pile)
	if has("needle"):
		for f in foes: _expose_raw(f, 3)
	if has("beak"):
		for f in foes: _ail(f, 2)
	_start_turn()
	if has("compact"): p.block += 6
	if has("marked"): _seek(3)

func _add_foe(id: String) -> Dictionary:
	var def: Dictionary = D.foes[id]
	var hp_mul: float = opts.get("hp_mul", 1.0)
	var poise_mul: float = opts.get("poise_mul", 1.0)
	if def.get("elite", false):
		hp_mul *= opts.get("elite_mul", 1.0)
		poise_mul *= opts.get("elite_poise", 1.0)
	if def.get("boss", false):
		hp_mul *= opts.get("boss_mul", 1.0)
		if has("logekey"): hp_mul *= 0.85
	var f := {"id": id, "def": def, "hp": int(def.hp * hp_mul), "block": 0, "poise": 0, "poise_max": 0,
		"masked": true, "stage": 0, "ail": 0, "weak": 0, "str": opts.get("foe_str", 0), "idx": 0, "intent": [], "stun": false,
		"alive": true, "pawn": [], "tax": 0, "ward": 1, "stolen": false}
	f.max = f.hp
	var base_poise: int = def.stages[0].poise if def.has("stages") else def.poise
	f.poise = int(ceil(base_poise * poise_mul))
	f.poise_max = f.poise
	foes.append(f)
	_roll(f)
	return f

func has(relic: String) -> bool:
	return relic in relics

func pw(name: String) -> int:
	return p.pow.get(name, 0)

func mult() -> float:
	return 1.0 + STEP * p.cour

func alive() -> Array:
	return foes.filter(func(f): return f.alive)

func first_alive() -> int:
	for i in foes.size():
		if foes[i].alive: return i
	return -1

func sleeve_cap() -> int:
	return (2 if has("glove") else 1) + pw("sleeve_cap") + p.sleeve_extra

func take() -> Array:
	var e := ev
	ev = []
	return e

## The first living masked foe whose special rule is this one.
func rule_on(rule: String) -> Dictionary:
	for f in foes:
		if f.alive and f.masked and f.def.get("rule", "") == rule: return f
	return {}

## How many cards may be played in a turn now (-1 = no limit).
func play_limit() -> int:
	var f := rule_on("limit")
	if f.is_empty(): return -1
	return int(f.def.rn)

# ---------- numbers shown on cards ----------

func dmg_value(base: int, foe = null, scaled := true) -> int:
	var v := float(base)
	if scaled:
		v = float(base + p.str) * mult()
		if p.weak > 0: v *= 0.75
	v *= float(opts.get("dmg_mul", 1.0))
	if foe != null and not foe.masked: v *= 1.5
	return int(floor(v))

func block_value(base: int) -> int:
	var v := float(base) * mult()
	if p.frail > 0: v *= 0.75
	return int(floor(v))

func poise_value(base: int) -> int:
	return int(floor(base * mult()))

## The side a card counts as when played now: a card without a reverse continues the alternation.
func side_played(c: Dictionary) -> int:
	if D.cards[c.id].nf: return (1 - last_side) if last_side != -1 else 0
	return 1 if c.face else 0

func cost_of(c: Dictionary) -> int:
	var s := D.side_of(c)
	if s.cost >= 9: return s.cost
	var cost := _full_cost(c)
	if cost > 0 and steady(c): cost -= 1
	return cost

func _full_cost(c: Dictionary) -> int:
	var cost: int = D.side_of(c).cost
	if cost >= 9: return cost
	var sd := side_played(c)
	if sd == 1 and has("domino") and not face_played: cost = 0
	var tax := rule_on("tax")
	if not tax.is_empty() and tax.tax == sd: cost += 1
	return cost

## Staying in character pays: once a turn, a card played at Composure 3 or more costs 1 beat less.
func steady(c: Dictionary) -> bool:
	return not steady_done and comp_after(c) >= 3

func can_play(c: Dictionary) -> bool:
	var s := D.side_of(c)
	if D.has_fx(s, "unplayable"): return false
	var lim := play_limit()
	if lim >= 0 and played >= lim: return false
	return cost_of(c) <= p.energy

## What Flair would be right after this card is played.
func cour_after(c: Dictionary) -> int:
	var sd := side_played(c)
	var n: int = p.cour + (1 if last_side != -1 and sd != last_side else 0)
	if c.get("ed", "") == "gilt": n += 1
	return mini(n, cour_cap())

## Flair may not rise above this (a widow's veil dampens it).
func cour_cap() -> int:
	return 2 if not rule_on("dampen").is_empty() else 999

## What Composure would be right after this card is played (before its own effects):
## how many cards in a row have been played on its side, itself included.
func comp_after(c: Dictionary) -> int:
	if last_side == -1 or side_played(c) == last_side: return comp + 1
	return comp if has("metronome") and not metro_done else 1

## Composure as the cards that count it see it.
func comp_eff() -> int:
	return comp + (1 if has("corset") else 0)

func count(what: String, skip = null) -> int:
	match what:
		"face": return hand.filter(func(h): return h.face and not is_same(h, skip)).size()
		"mask": return hand.filter(func(h): return not h.face and not is_same(h, skip)).size()
		"shard": return hand.filter(func(h): return h.id == "shard" and not is_same(h, skip)).size()
		"hand": return hand.filter(func(h): return not is_same(h, skip)).size()
		"dis": return discard.size()
		"crew": return crew.size()
	return 0

# ---------- player actions ----------

func play(i: int, target := -1) -> bool:
	if result != "" or not pending.is_empty() or i < 0 or i >= hand.size(): return false
	var c: Dictionary = hand[i]
	if not can_play(c): return false
	var s := D.side_of(c)
	var eased: bool = steady(c) and _full_cost(c) > 0
	p.energy -= cost_of(c)
	if eased:
		steady_done = true
		ev.append({"t": "steady"})
	hand.remove_at(i)
	var sd := side_played(c)
	if sd == 1: face_played = true
	if last_side == -1 or sd == last_side: _gain_comp(1)
	else:
		if has("spurs") and comp >= 3: _hit_random(5)
		if has("metronome") and not metro_done: metro_done = true
		else: comp = 1
		var mono := rule_on("monotone")
		if not mono.is_empty():
			p.hp -= 1
			last_hitter = mono.id
			ev.append({"t": "hurt", "n": 1, "rule": true})
		_gain_cour(1)
	last_side = sd
	played += 1
	ev.append({"t": "play", "card": c, "side": sd})
	match c.get("ed", ""):
		"gilt": _gain_cour(1)
		"lace": _block(3, false)
		"crack":
			if sd == 1: _hit_random(5)
	if sd == 0 and has("lantern"): _block(1, false)
	if sd == 0 and pw("mask_block") > 0: _block(pw("mask_block"), false)
	if sd == 1 and pw("face_dmg") > 0: _hit_random(pw("face_dmg"))
	if c.id == "shard" and pw("shard_cour") > 0: _gain_cour(pw("shard_cour"))
	if target < 0 or target >= foes.size() or not foes[target].alive: target = first_alive()
	current = {"card": c, "target": target, "side": s, "sd": sd}
	queue = s.fx.duplicate()
	_run_queue()
	return true

func free_flip(i: int) -> bool:
	if result != "" or not pending.is_empty() or flips_left <= 0 or i < 0 or i >= hand.size(): return false
	if D.cards[hand[i].id].nf: return false
	flips_left -= 1
	_flip(hand[i])
	if has("inkwell"): _draw(1)
	_check_end()
	return true

func tuck(i: int) -> bool:
	if result != "" or not pending.is_empty() or tucks_left <= 0 or sleeve.size() >= sleeve_cap() or i < 0 or i >= hand.size(): return false
	tucks_left -= 1
	sleeve.append(hand[i])
	hand.remove_at(i)
	ev.append({"t": "tuck"})
	if pw("tuck_draw") > 0: _draw(pw("tuck_draw"))
	return true

## Answers a pending choice: a card in hand to flip, or one of the offered cards to take.
func pick(i: int) -> bool:
	if pending.is_empty(): return false
	if pending.kind == "seek":
		if i < 0 or i >= pending.opts.size(): return false
		var c: Dictionary = pending.opts[i]
		draw_pile.erase(c)
		if hand.size() < HAND_MAX: hand.append(c)
		else: discard.append(c)
		ev.append({"t": "seek", "card": c})
		pending = {}
	else:
		if i < 0 or i >= hand.size() or D.cards[hand[i].id].nf: return false
		_flip(hand[i])
		pending.n -= 1
		if pending.n <= 0: pending = {}
	_run_queue()
	return true

func skip_pick() -> void:
	if pending.is_empty(): return
	pending = {}
	_run_queue()

func end_turn() -> void:
	if result != "" or not pending.is_empty(): return
	var kept := []
	for c in hand:
		var s := D.side_of(c)
		for fx in s.fx:
			if fx[0] == "burn":
				p.hp -= fx[1]
				ev.append({"t": "hurt", "n": fx[1], "burn": true})
		if c.get("ed", "") == "seal": kept.append(c)
		elif c.get("temp", false) and (c.id == "shard" or c.get("mirrored", false)): gone.append(c)
		else: discard.append(c)
	hand = kept
	if p.weak > 0: p.weak -= 1
	if p.frail > 0: p.frail -= 1
	if pw("end_ail") > 0:
		for f in alive(): _ail(f, pw("end_ail"))
	if pw("end_block_dmg") > 0 and p.block > 0:
		_hit_random(int(p.block / 2) * pw("end_block_dmg"))
	_crew_tick()
	_check_end()
	if result != "": return
	ev.append({"t": "foes"})
	for f in foes.duplicate():
		if f.alive and result == "": _foe_act(f)
	_check_end()
	if result == "": _start_turn()

# ---------- internals ----------

func _start_turn() -> void:
	turn += 1
	var keep := 0
	if pw("keep_block") > 0: keep = mini(p.block, 10 * pw("keep_block"))
	if has("oar"): keep = maxi(keep, mini(p.block, 6))
	p.block = keep
	p.energy = 3 + (1 if turn == 1 and has("fan") else 0)
	var kc := 0
	if pw("keep_cour") > 0: kc = int(p.cour / 2)
	if has("thread"): kc = maxi(kc, mini(p.cour, 1))
	p.cour = mini(kc + (2 if turn == 1 and has("coin") else 0), cour_cap())
	comp = 1 if has("ribbon") else 0
	comp3_done = false
	metro_done = false
	steady_done = false
	p.retal = pw("retal_turn")
	p.sleeve_extra = 0
	last_side = -1
	last_card = {}
	played = 0
	face_played = false
	mirror_face_done = false
	violin_done = false
	flips_left = 2 if has("fork") else 1
	tucks_left = sleeve_cap()  # every place in the sleeve can be filled each turn (#3)
	var back := sleeve.size()
	for c in sleeve: hand.append(c)
	sleeve.clear()
	ev.append({"t": "turn", "n": turn})
	# a Manner's Flair is gained, not set: it wakes what reacts to gaining Flair
	if pw("start_cour") > 0: _gain_cour(pw("start_cour"))
	if back > 0 and pw("sleeve_cour") > 0: _gain_cour(pw("sleeve_cour") * back)
	var n: int = 5 + opts.get("draw", 0) + pw("draw_turn") + p.draw_next + (2 if turn == 1 and has("garter") else 0)
	p.draw_next = 0
	_draw(n)
	if pw("shard_start") > 0: _shards(pw("shard_start"))
	if pw("crew_speed") > 0: _crew_speed(pw("crew_speed"))
	if pw("masked_ail") > 0:
		for f in alive():
			if f.masked: _ail(f, pw("masked_ail"))
	if flip_hand_next:
		flip_hand_next = false
		var flipped := 0
		for c in hand:
			if not D.cards[c.id].nf:
				c.face = not c.face
				flipped += 1
		ev.append({"t": "handflip"})
		# a foe's flip is still a flip in your hand: the Manners that count flips answer it
		for k in flipped:
			if pw("flip_dmg") > 0: _hit_random(pw("flip_dmg"))
			if pw("flip_block") > 0: _block(pw("flip_block"), false)
		_check_end()

func _run_queue() -> void:
	while not queue.is_empty() and pending.is_empty() and result == "":
		_apply(queue.pop_front())
		# a choice left after the duel is decided is moot: the duel ends with the card
		if not pending.is_empty() and (alive().is_empty() or p.hp <= 0): pending = {}
	if pending.is_empty() and not current.is_empty(): _finish_card()

func _finish_card() -> void:
	var c: Dictionary = current.card
	var s: Dictionary = current.side
	var sd: int = current.sd
	current = {}
	queue = []
	if c.get("temp", false) or s.type == "P" or D.has_fx(s, "exh"):
		gone.append(c)
	else:
		if not D.cards[c.id].nf: c.face = not c.face
		if has("cameo") and not cameo_done and hand.size() < HAND_MAX:
			cameo_done = true
			hand.append(c)
			ev.append({"t": "cameo"})
		else: discard.append(c)
	if sd == 1 and pw("mirror_face") > 0 and not mirror_face_done and not c.get("mirrored", false):
		mirror_face_done = true
		_mirror_of(c, sd)
	var lc := c.duplicate()
	lc.sd = sd
	last_card = lc
	if has("bell") and played % 3 == 0: _draw(1)
	_check_end()

func _targets(side: Dictionary) -> Array:
	if side.target == "all": return alive()
	var t: int = current.get("target", -1)
	if t >= 0 and t < foes.size() and foes[t].alive: return [foes[t]]
	var a := alive()
	return [a[0]] if not a.is_empty() else []

func _apply(fx: Array) -> void:
	var s: Dictionary = current.side
	var n: int = fx[1] if fx.size() > 1 and fx[1] is int else 0
	if current.has("mul") and fx[0] in ["dmg", "poise", "block", "heal", "energy", "gold", "ail", "dmg_hand", "dmg_comp", "block_comp", "poise_comp"]:
		n = int(n * current.mul)
	var shard_bonus := 0
	if current.card.id == "shard": shard_bonus = pw("shard_dmg") + (2 if has("glasseye") else 0)
	match fx[0]:
		"dmg":
			var times: int = fx[2] if fx.size() > 2 else 1
			for k in times:
				for f in _targets(s): _hit(f, n + shard_bonus)
		"poise":
			for f in _targets(s): _expose(f, n + shard_bonus)
		"block": _block(n)
		"draw": _draw(n)
		"ail":
			for f in _targets(s): _ail(f, n + pw("ail_plus"))
		"weak":
			for f in _targets(s):
				f.weak += n
				ev.append({"t": "status", "foe": f, "what": "weak"})
		"cour": _gain_cour(n)
		"energy": p.energy += n
		"flip":
			if fx[1] is String:
				for c in hand:
					if not D.cards[c.id].nf: _flip(c)
			elif hand.any(func(c): return not D.cards[c.id].nf):
				pending = {"kind": "flip", "n": mini(n, hand.size())}
		"flipdis":
			for c in discard:
				if not D.cards[c.id].nf: c.face = not c.face
			ev.append({"t": "flipdis"})
		"heal": _heal(n)
		"str": p.str += n
		"pow":
			p.pow[fx[1]] = pw(fx[1]) + int(fx[2])
			if fx[1] == "retal_turn": p.retal += int(fx[2])
			if fx[1] == "sleeve_cap": tucks_left += int(fx[2])
		"dmg_per":
			var per: int = int(fx[2])
			if current.has("mul"): per = int(per * current.mul)
			var cnt := count(fx[1], current.card)
			for f in _targets(s): _hit(f, per * cnt)
		"block_per":
			_block(int(fx[2]) * count(fx[1], current.card))
		"dmg_cour":
			if p.cour > 0:
				for f in _targets(s): _hit(f, n * p.cour)
		"ail_x2":
			for f in _targets(s):
				f.ail *= 2
				ev.append({"t": "status", "foe": f, "what": "ail"})
		"dmg_ail":
			for f in _targets(s):
				if f.ail > 0: _hit(f, f.ail)
		"self_dmg":
			p.hp -= n
			ev.append({"t": "hurt", "n": n})
		"shards": _shards(n)
		"mirror":
			if not last_card.is_empty(): _mirror_of(last_card, last_card.sd)
		"dmg_block":
			for f in _targets(s): _hit(f, p.block, false)
		"fetch":
			for k in n:
				if discard.is_empty() or hand.size() >= HAND_MAX: break
				var c: Dictionary = discard.pop_at(rng.randi() % discard.size())
				hand.append(c)
				ev.append({"t": "fetch", "card": c})
		"retal": p.retal += n
		"summon": _summon(fx[1], true)
		"pull":
			for m in crew.duplicate(): _crew_act(m)
		"speed": _crew_speed(n)
		"sac":
			if crew.is_empty():
				queue.clear()
				ev.append({"t": "nosac"})
			else: _sacrifice(0)
		"sac_all":
			var k := crew.size()
			while not crew.is_empty(): _sacrifice(0)
			if k > 0:
				for f in alive(): _hit(f, n * k)
		"crew_dmg": p.crew_bonus += n
		"dn":
			var chance := 0.5
			if has("dice"): chance = 0.67
			if pw("dn_luck") > 0: chance = maxf(chance, 0.75)
			var won := rng.randf() < chance
			current.mul = 2.0 if won else 0.5
			ev.append({"t": "dn", "win": won})
		"seek": _seek(n)
		"steal":
			for f in _targets(s):
				f.intent = []
				f.stolen = true
				ev.append({"t": "steal", "foe": f})
		"tuck":
			tucks_left += n
			p.sleeve_extra += n
		"gold":
			gold_won += n
			if n > 0: ev.append({"t": "gold", "n": n})
		"dmg_hand":
			var cnt2 := count("hand", current.card)
			for f in _targets(s): _hit(f, n * cnt2)
		"dmg_comp":
			if n * comp_eff() > 0:
				for f in _targets(s): _hit(f, n * comp_eff())
		"block_comp":
			if n * comp_eff() > 0: _block(n * comp_eff())
		"poise_comp":
			for f in _targets(s): _expose(f, n * comp_eff())
		"hold": _gain_comp(n)

func _gain_comp(n: int) -> void:
	comp += n
	ev.append({"t": "comp", "n": comp})
	if pw("comp_block") > 0: _block(pw("comp_block") * n, false)
	if comp >= 3 and not comp3_done:
		comp3_done = true
		if pw("comp_draw") > 0: _draw(pw("comp_draw"))
		if pw("comp_energy") > 0: p.energy += pw("comp_energy")
		if has("plumb"): _block(5, false)

func _shards(n: int) -> void:
	var made := 0
	for k in n:
		if hand.size() >= HAND_MAX: break
		var c := D.new_card("shard")
		c.temp = true
		c.face = shard_flip
		shard_flip = not shard_flip
		hand.append(c)
		made += 1
	if made > 0: ev.append({"t": "shards", "n": made})

func _mirror_of(src: Dictionary, sd: int) -> void:
	if src.is_empty() or hand.size() >= HAND_MAX or src.id == "shard": return
	# a reflection casts no reflection: otherwise two free mirror cards copy each other for ever
	if src.get("mirrored", false):
		ev.append({"t": "nomirror"})
		return
	var c: Dictionary = src.duplicate()
	c.erase("sd")
	c.temp = true
	c.mirrored = true
	c.face = sd == 1
	hand.append(c)
	ev.append({"t": "mirror", "card": c})

func _seek(n: int) -> void:
	if draw_pile.size() < n and not discard.is_empty():
		_shuffle(discard)
		draw_pile = discard + draw_pile
		discard = []
		ev.append({"t": "shuffle"})
	if draw_pile.is_empty(): return
	var top := []
	for k in mini(n, draw_pile.size()): top.append(draw_pile[draw_pile.size() - 1 - k])
	pending = {"kind": "seek", "opts": top}

func _summon(id: String, temp: bool) -> void:
	if crew.size() >= CREW_MAX:
		ev.append({"t": "crewfull"})
		return
	var cd: int = D.crew[id].cd
	if has("sandglass"): cd = maxi(1, cd - 1)
	crew.append({"id": id, "left": cd, "cd": cd, "temp": temp})
	ev.append({"t": "summon_crew", "id": id})

func _sacrifice(i: int) -> void:
	var m: Dictionary = crew[i]
	crew.remove_at(i)
	ev.append({"t": "sac", "id": m.id})
	if pw("sac_energy") > 0: p.energy += pw("sac_energy")

func _crew_speed(n: int) -> void:
	for m in crew.duplicate():
		m.left -= n
		if m.left <= 0: _crew_act(m)

func _crew_tick() -> void:
	for m in crew.duplicate():
		m.left -= 1
		if m.left <= 0: _crew_act(m)

func crew_power(m: Dictionary) -> int:
	var act: Array = D.crew[m.id].act
	var n: int = act[1]
	if act[0] in ["dmg", "dmg_all", "block", "heal", "ail", "poise"]: n += p.crew_bonus + pw("crew_plus")
	return n

func _crew_act(m: Dictionary) -> void:
	if result != "" or not crew.has(m): return
	m.left = m.cd
	var act: Array = D.crew[m.id].act
	var n := crew_power(m)
	ev.append({"t": "crew", "id": m.id, "i": crew.find(m)})
	match act[0]:
		"dmg":
			var a := alive()
			if not a.is_empty(): _hit(a[rng.randi() % a.size()], n, false)
		"dmg_all":
			for f in alive(): _hit(f, n, false)
		"heal": _heal(n)
		"block": _block(n, false)
		"poise":
			var masked := alive().filter(func(f): return f.masked)
			if not masked.is_empty(): _expose_raw(masked[rng.randi() % masked.size()], n)
		"ail":
			var a2 := alive()
			if not a2.is_empty(): _ail(a2[rng.randi() % a2.size()], n)
		"drawnext": p.draw_next += n
	_check_end()

func _gain_cour(n: int) -> void:
	if p.cour >= cour_cap(): return
	p.cour = mini(p.cour + n, cour_cap())
	stats.best_cour = maxi(stats.best_cour, p.cour)
	ev.append({"t": "cour", "n": p.cour})
	if pw("cour_block") > 0: _block(pw("cour_block"), false)
	if has("violin") and not violin_done and p.cour >= 3:
		violin_done = true
		p.energy += 1

func _block(n: int, scaled := true) -> void:
	var v := block_value(n) if scaled else n
	p.block += v
	ev.append({"t": "block", "n": v})

func _heal(n: int) -> void:
	var v := mini(n, p.max - p.hp)
	p.hp += v
	ev.append({"t": "heal", "n": v})

func _hit(f: Dictionary, base: int, scaled := true) -> void:
	if not f.alive or base <= 0: return
	var v := dmg_value(base, f, scaled)
	if scaled and warded(f): v = int(v / 2)
	var blocked := mini(f.block, v)
	f.block -= blocked
	f.hp -= v - blocked
	stats.best_hit = maxi(stats.best_hit, v - blocked)
	ev.append({"t": "dmg", "foe": f, "n": v - blocked, "blocked": blocked})
	if f.masked and f.def.get("rule", "") == "reflect" and v - blocked > 0:
		var back := int(floor((v - blocked) * 0.4))
		if back > 0:
			p.hp -= back
			last_hitter = f.id
			ev.append({"t": "hurt", "n": back, "reflect": true})
	if f.hp <= 0: _die(f)

## Janus halves the blows of cards played on the side he is watching.
func warded(f: Dictionary, sd := -1) -> bool:
	if not f.masked or f.def.get("rule", "") != "ward": return false
	if sd == -1: sd = current.get("sd", -1)
	return sd == f.ward

func _hit_random(n: int) -> void:
	var a := alive()
	if a.is_empty() or n <= 0: return
	_hit(a[rng.randi() % a.size()], n, false)

func _expose(f: Dictionary, base: int) -> void:
	_expose_raw(f, poise_value(base))

func _expose_raw(f: Dictionary, v: int) -> void:
	if not f.alive or not f.masked or v <= 0: return
	f.poise -= v
	ev.append({"t": "poise", "foe": f, "n": v})
	if f.poise <= 0:
		f.poise = 0
		f.masked = false
		f.stun = true
		f.idx = 0
		stats.unmasked += 1
		ev.append({"t": "unmask", "foe": f})
		if f.def.get("rule", "") == "crescendo": f.str = opts.get("foe_str", 0)
		_return_pawn(f)
		if has("snuffbox"): f.weak += 2
		if has("mirror"):
			p.energy += 1
			_draw(1)

func _return_pawn(f: Dictionary) -> void:
	if f.pawn.is_empty(): return
	for c in f.pawn: discard.append(c)
	ev.append({"t": "unpawn", "n": f.pawn.size()})
	f.pawn = []

func _ail(f: Dictionary, n: int) -> void:
	if not f.alive or n <= 0: return
	f.ail += n
	ev.append({"t": "status", "foe": f, "what": "ail"})

func _die(f: Dictionary) -> void:
	f.alive = false
	f.hp = 0
	_return_pawn(f)
	ev.append({"t": "die", "foe": f})
	for g in alive():
		if g.def.get("rule", "") == "vengeful":
			g.str += 4
			ev.append({"t": "status", "foe": g, "what": "str"})

func _flip(c: Dictionary) -> void:
	c.face = not c.face
	ev.append({"t": "flip", "card": c})
	if pw("flip_dmg") > 0: _hit_random(pw("flip_dmg"))
	if pw("flip_block") > 0: _block(pw("flip_block"), false)

func _draw(n: int) -> void:
	for k in n:
		if hand.size() >= HAND_MAX: return
		if draw_pile.is_empty():
			if discard.is_empty(): return
			draw_pile = discard
			discard = []
			_shuffle(draw_pile)
			ev.append({"t": "shuffle"})
		hand.append(draw_pile.pop_back())

func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

func _check_end() -> void:
	if result != "": return
	if p.hp <= 0:
		p.hp = 0
		result = "lose"
	elif alive().is_empty():
		result = "win"
	if result != "":
		pending = {}
		queue = []
		ev.append({"t": "end", "result": result})

func _pattern(f: Dictionary) -> Array:
	if not f.masked: return f.def.f
	if f.def.has("stages"): return f.def.stages[f.stage].m
	return f.def.m

func _roll(f: Dictionary) -> void:
	var pat := _pattern(f)
	f.intent = pat[f.idx % pat.size()]
	f.idx += 1
	f.stolen = false

## The damage one "atk" of this foe would deal before the player's Guard.
func foe_atk(f: Dictionary, n: int) -> int:
	var v: float = float(n + f.str) * opts.get("atk_mul", 1.0)
	if f.weak > 0: v *= 0.75
	if f.masked and f.def.get("rule", "") == "mirror_cour": v *= mult()
	return maxi(0, int(floor(v)))

func incoming() -> int:
	var total := 0
	for f in alive():
		if f.stun or f.stolen: continue
		for fx in f.intent:
			if fx[0] == "atk": total += foe_atk(f, fx[1]) * (fx[2] if fx.size() > 2 else 1)
	return total

func _foe_act(f: Dictionary) -> void:
	f.block = 0
	if f.stun:
		f.stun = false
		ev.append({"t": "stunned", "foe": f})
	elif f.stolen:
		ev.append({"t": "stolen", "foe": f})
	else:
		ev.append({"t": "act", "foe": f})
		var was_bare: bool = not f.masked
		for fx in f.intent:
			if not f.alive or result != "": break
			var n: int = fx[1] if fx.size() > 1 and fx[1] is int else 0
			match fx[0]:
				"atk":
					for k in (fx[2] if fx.size() > 2 else 1):
						var v := foe_atk(f, n)
						if has("veil") and not veil_done:
							veil_done = true
							ev.append({"t": "veil"})
							continue
						var blocked := mini(p.block, v)
						p.block -= blocked
						p.hp -= v - blocked
						if v - blocked > 0: last_hitter = f.id
						ev.append({"t": "hurt", "n": v - blocked, "blocked": blocked, "foe": f})
						if pw("thorns") > 0: _hit(f, pw("thorns"), false)
						if p.retal > 0: _hit(f, p.retal, false)
						if p.hp <= 0 or not f.alive: break
				"block": f.block += n
				"str": f.str += n
				"allstr":
					for g in alive(): g.str += n
				"weak": p.weak += n
				"frail": p.frail += n
				"junk":
					for k in int(fx[2]):
						var c := D.new_card(fx[1])
						c.temp = true
						discard.append(c)
					ev.append({"t": "junk", "id": fx[1], "n": fx[2]})
				"remask":
					f.masked = true
					f.poise = f.poise_max
					f.idx = 0
					ev.append({"t": "remask", "foe": f})
				"heal": f.hp = mini(f.max, f.hp + n)
				"flipyou": flip_hand_next = true
				"pawn":
					for k in n:
						var src := draw_pile if not draw_pile.is_empty() else discard
						var pool := src.filter(func(c): return not c.get("temp", false))
						if pool.is_empty(): break
						var c2: Dictionary = pool[rng.randi() % pool.size()]
						src.erase(c2)
						f.pawn.append(c2)
						ev.append({"t": "pawn", "foe": f, "card": c2})
				"summon":
					if alive().size() < 3:
						var g := _add_foe(fx[1])
						g.stun = true
						ev.append({"t": "summon", "foe": g})
		if f.def.get("rule", "") == "tax": f.tax = 1 - f.tax
		if f.def.get("rule", "") == "ward": f.ward = 1 - f.ward
		if f.def.get("rule", "") == "regrow" and f.masked and f.alive and f.poise < f.poise_max:
			f.poise = mini(f.poise_max, f.poise + 4)
			ev.append({"t": "regrow", "foe": f})
		if f.def.get("rule", "") == "crescendo" and f.masked:
			f.str += 2
			ev.append({"t": "status", "foe": f, "what": "str"})
		# a foe with several guises puts the next one on after one bare-faced action
		if was_bare and f.alive and f.def.has("stages") and f.stage < f.def.stages.size() - 1:
			f.stage += 1
			f.masked = true
			f.poise_max = int(ceil(f.def.stages[f.stage].poise * opts.get("poise_mul", 1.0)))
			f.poise = f.poise_max
			f.idx = 0
			ev.append({"t": "remask", "foe": f})
	if f.alive and f.ail > 0:
		f.hp -= f.ail
		ev.append({"t": "ailtick", "foe": f, "n": f.ail})
		if f.masked or has("ring"): f.ail -= 1
		else: f.ail = int(f.ail / 2)
		if f.hp <= 0: _die(f)
	if f.weak > 0: f.weak -= 1
	if p.hp <= 0:
		_check_end()
		return
	if f.alive: _roll(f)

# ---------- a simple bot for balance runs ----------

func bot_turn() -> void:
	var guard := 0
	while result == "" and guard < 60:
		guard += 1
		if not pending.is_empty():
			_bot_pick()
			continue
		if flips_left > 0 and hand.size() >= 2:
			var same := true
			for c in hand:
				if c.face != hand[0].face: same = false
			if same or last_side != -1:
				var fi := _bot_flip_choice()
				if fi >= 0:
					free_flip(fi)
					continue
		var best := -1
		var best_t := -1
		var best_v := 0.5
		for i in hand.size():
			if not can_play(hand[i]): continue
			for t in foes.size():
				if not foes[t].alive: continue
				var v := _bot_value(hand[i], foes[t])
				if v > best_v:
					best_v = v
					best = i
					best_t = t
		if best < 0: break
		play(best, best_t)
	if result == "" and pending.is_empty():
		while tucks_left > 0 and sleeve.size() < sleeve_cap():
			var spare := -1
			for i in hand.size():
				if not can_play(hand[i]) and not D.has_fx(D.side_of(hand[i]), "unplayable"):
					spare = i
					break
			if spare < 0 or not tuck(spare): break
		end_turn()

func _bot_pick() -> void:
	if pending.kind == "seek":
		var best := 0
		var bv := -99.0
		for i in pending.opts.size():
			var v: float = 0.0
			var s := D.side_of(pending.opts[i])
			for fx in s.fx:
				if fx[0] in ["dmg", "block", "poise"] and fx.size() > 1 and fx[1] is int: v += fx[1]
			v -= s.cost * 3
			if v > bv:
				bv = v
				best = i
		pick(best)
		return
	for i in hand.size():
		if not D.cards[hand[i].id].nf and (1 if hand[i].face else 0) == last_side:
			pick(i)
			return
	skip_pick()

func _bot_flip_choice() -> int:
	for i in hand.size():
		if D.cards[hand[i].id].nf: continue
		var sd := 1 if hand[i].face else 0
		if last_side == -1 or sd == last_side:
			var others := hand.filter(func(c): return c.face == hand[i].face).size()
			if others >= 2: return i
	return -1

func _bot_value(c: Dictionary, f: Dictionary) -> float:
	var s := D.side_of(c)
	var cost := cost_of(c)
	var danger: int = incoming() - p.block
	var saved_cour: int = p.cour
	var saved_comp := comp
	comp = comp_after(c)
	p.cour = cour_after(c)
	var v := 0.0
	var foes_n := alive().size() if s.target == "all" else 1
	for fx in s.fx:
		var n: int = fx[1] if fx.size() > 1 and fx[1] is int else 0
		match fx[0]:
			"dmg": v += minf(dmg_value(n, f) * (fx[2] if fx.size() > 2 else 1), f.hp + f.block) * foes_n
			"poise":
				if f.masked:
					var pv := poise_value(n)
					v += minf(pv, f.poise) * 0.7 * foes_n
					if pv >= f.poise and not f.stun: v += 4.0 + _foe_threat(f)
			"block": v += minf(block_value(n), maxf(danger, 0)) * 1.3 + 0.2
			"draw": v += 3.0 * n
			"ail": v += (2.2 if f.masked else 1.4) * n * foes_n
			"weak": v += 2.0 * foes_n
			"cour": v += 2.5 * n
			"energy": v += 5.0 * n
			"heal": v += minf(n, p.max - p.hp) * 0.9
			"str": v += 5.0 * n
			"pow": v += 8.0 if turn <= 3 else 3.0
			"flip": v += 1.0
			"dmg_per": v += dmg_value(int(fx[2]) * count(fx[1], c), f) * foes_n
			"block_per": v += minf(block_value(int(fx[2]) * count(fx[1], c)), maxf(danger, 0)) * 1.3
			"dmg_cour": v += dmg_value(n * p.cour, f) * foes_n
			"dmg_ail": v += minf(dmg_value(f.ail, f), f.hp) * foes_n
			"ail_x2": v += f.ail * 2.0
			"self_dmg": v -= n
			"shards": v += 3.5 * n
			"mirror": v += 6.0 if not last_card.is_empty() else -2.0
			"dmg_block": v += minf(dmg_value(p.block, f, false), f.hp) * foes_n
			"fetch": v += 3.0 * mini(n, discard.size())
			"retal": v += n * 1.2 if danger > 0 else 0.5
			"summon": v += 9.0 if crew.size() < CREW_MAX else -1.0
			"pull": v += 5.0 * crew.size()
			"speed": v += 2.0 * n * crew.size()
			"sac": v += -3.0 if not crew.is_empty() else -20.0
			"sac_all": v += n * crew.size() * foes_n - 4.0 * crew.size()
			"crew_dmg": v += 2.0 * n * maxi(1, crew.size())
			"seek": v += 2.5
			"steal": v += _foe_threat(f) * 0.9 if not f.stun else 0.0
			"tuck": v += 1.0
			"gold": v += 0.3 * n
			"dmg_hand": v += dmg_value(n * count("hand", c), f) * foes_n
			"dmg_comp": v += minf(dmg_value(n * comp_eff(), f), f.hp + f.block) * foes_n
			"block_comp": v += minf(block_value(n * comp_eff()), maxf(danger, 0)) * 1.3
			"poise_comp":
				if f.masked: v += minf(poise_value(n * comp_eff()), f.poise) * 0.7
			"hold": v += 2.0 * n
	if p.cour > saved_cour: v += 1.5
	if comp > saved_comp:
		v += 0.8
		# staying on a side pays when a Composure card waits in hand on that side
		var sd := side_played(c)
		for h in hand:
			if is_same(h, c) or (1 if h.face else 0) != sd: continue
			if D.side_of(h).fx.any(func(x): return x[0] in ["dmg_comp", "block_comp", "poise_comp"]):
				v += 3.0
				break
	if not rule_on("monotone").is_empty() and last_side != -1 and side_played(c) != last_side: v -= 2.0
	p.cour = saved_cour
	comp = saved_comp
	return v / maxf(cost, 0.6)

func _foe_threat(f: Dictionary) -> float:
	var t := 0.0
	for fx in f.intent:
		if fx[0] == "atk": t += foe_atk(f, fx[1]) * (fx[2] if fx.size() > 2 else 1)
	return t
