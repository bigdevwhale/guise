extends SceneTree
## Bots play whole runs (three nights): every duel must end, and the win rate per House shows the balance.
##   godot --headless --path . -s tests/rules.gd            (GUISE_N=runs per line, default 120)

const D = preload("res://game/data.gd")
const R = preload("res://game/run.gd")
const B = preload("res://game/battle.gd")

func _initialize() -> void:
	D.load_all()
	var failed := false
	# every card side plays without errors, with a troupe on stage
	for id in D.card_order:
		for face in [false, true]:
			for up in [false, true]:
				var b := B.new()
				var c := D.new_card(id)
				c.face = face
				c.up_m = up
				c.up_f = up
				c.ed = ["", "gilt", "lace", "seal", "crack"][D.cards[id].idx % 5]
				b.setup(D.starter("h", "p"), 70, 70, ["cameo", "dice"], ["page", "gossip"], {"seed": 1, "crew": ["woodknight", "raven"]})
				b.hand.append(c)
				b.p.energy = 9
				b.play(b.hand.size() - 1, 0)
				var g := 0
				while not b.pending.is_empty() and g < 5:
					b.pick(0)
					g += 1
				if not D.has_fx(D.side_of(c), "unplayable") and b.hand.any(func(h): return is_same(h, c)) and not "cameo" in b.relics:
					failed = true
					printerr("card stuck in hand: ", id)
				b.end_turn()
	# a killing blow ends the duel at once: no flip is asked for after the last foe falls
	var bk := B.new()
	bk.setup([], 70, 70, [], ["footman"], {"seed": 3})
	var tumble := D.new_card("tumble")
	tumble.face = true
	bk.hand = [tumble, D.new_card("candle")]
	bk.p.energy = 9
	bk.foes[0].hp = 1
	bk.play(0, 0)
	if bk.result != "win" or not bk.pending.is_empty():
		failed = true
		printerr("killing blow with a flip left: result '", bk.result, "' pending ", bk.pending)
	# Composure: same side in a row builds it, a switch resets it and gives Flair
	var bc := B.new()
	bc.setup([], 70, 70, [], ["footman"], {"seed": 5})
	bc.hand = []
	for id in ["candle", "candle", "candle", "g_annealing"]:
		var cc := D.new_card(id)
		bc.hand.append(cc)
	bc.hand[3].face = true
	bc.p.energy = 9
	bc.play(0, 0)
	bc.play(0, 0)
	bc.play(0, 0)
	if bc.comp != 3 or bc.p.cour != 0:
		failed = true
		printerr("composure after three Masks: ", bc.comp, " flair ", bc.p.cour)
	bc.play(0, 0)  # a Face: the switch resets Composure
	if bc.comp != 1 or bc.p.cour != 1:
		failed = true
		printerr("switch did not reset composure / give flair")
	var bc2 := B.new()
	bc2.setup([], 70, 70, [], ["footman"], {"seed": 5})
	bc2.hand = [D.new_card("candle"), D.new_card("candle"), D.new_card("g_annealing")]
	bc2.p.energy = 9
	bc2.play(0, 0)
	bc2.play(0, 0)
	bc2.hand[0].face = false
	bc2.play(0, 0)  # Annealing's Mask: shards 1, hold 1 -> Composure 3
	if bc2.comp != 4:
		failed = true
		printerr("hold did not add composure: ", bc2.comp)
	# the widow keeps Flair at 2
	var bw := B.new()
	bw.setup([], 70, 70, ["coin"], ["widow"], {"seed": 5})
	if bw.p.cour > 2:
		failed = true
		printerr("dampen let flair rise: ", bw.p.cour)
	# Manners: Flair from the start of the turn is gained (wakes cour_block); a foe's hand flip counts as flips
	var bm := B.new()
	bm.setup([], 70, 70, [], ["footman"], {"seed": 5})
	bm.hand = []
	bm.p.pow = {"start_cour": 1, "cour_block": 2}
	bm.end_turn()
	if bm.p.cour != 1 or bm.p.block < 2:
		failed = true
		printerr("start_cour did not wake cour_block: flair ", bm.p.cour, " guard ", bm.p.block)
	var bf := B.new()
	bf.setup([], 70, 70, [], ["footman"], {"seed": 5})
	bf.hand = [D.new_card("candle"), D.new_card("candle")]
	bf.discard = []
	bf.draw_pile = []
	bf.p.pow = {"flip_block": 2}
	bf.flip_hand_next = true
	bf.end_turn()
	if bf.p.block != 4:
		failed = true
		printerr("a foe's hand flip did not count for flip_block: guard ", bf.p.block)
	# the sleeve: one card a turn, two with the Spare Glove, one more with Ace up the Sleeve; all come back next turn
	for relic in [[], ["glove"]]:
		var bs := B.new()
		bs.setup([], 70, 70, relic, ["footman"], {"seed": 5})
		bs.discard = []
		bs.draw_pile = []
		var places: int = 1 + relic.size()
		for turn_n in 2:
			bs.hand = [D.new_card("candle"), D.new_card("candle"), D.new_card("candle"), D.new_card("candle")]
			var tucked := 0
			while bs.tuck(0): tucked += 1
			if tucked != places:
				failed = true
				printerr("sleeve took ", tucked, " cards of ", places, " with ", relic)
			bs.hand = []
			bs.discard = []
			bs.end_turn()
			if bs.hand.size() != places or not bs.sleeve.is_empty():
				failed = true
				printerr("sleeve gave back ", bs.hand.size(), " cards of ", places)
		var ace := D.new_card("s_ace")
		ace.face = true
		bs.hand = [ace, D.new_card("candle"), D.new_card("candle"), D.new_card("candle"), D.new_card("candle")]
		bs.p.energy = 9
		bs.play(0, 0)
		var more := 0
		while bs.tuck(0): more += 1
		if more != places + 1:
			failed = true
			printerr("Ace up the Sleeve: tucked ", more, " of ", places + 1)
	# every boss can be fought to the end
	for nt in D.nights:
		for enc in nt.boss + nt.elite:
			var b2 := B.new()
			b2.setup(D.starter("f", "s"), 300, 300, [], enc, {"seed": 3})
			var t := 0
			while b2.result == "" and t < 150:
				b2.bot_turn()
				t += 1
			if b2.result == "":
				failed = true
				printerr("endless duel vs ", enc)
	# save and load keep the run identical
	var r0 := R.new()
	r0.start("g", "s", 42, 3, {"g": 5, "s": 5}, ["inside"])
	var r1 := R.new()
	r1.from_dict(JSON.parse_string(JSON.stringify(r0.to_dict())))
	if r0.battle("fight").foes.map(func(f): return f.id) != r1.battle("fight").foes.map(func(f): return f.id) or r1.deck.size() != r0.deck.size():
		failed = true
		printerr("save/load changed the run")
	var n := int(OS.get_environment("GUISE_N")) if OS.has_environment("GUISE_N") else 120
	var mains := ["h", "d", "g", "f", "p", "s", "z"]
	var allies := ["d", "h", "f", "g", "s", "p", "h"]
	for hi in mains.size():
		for circle in [0, 5]:
			var wins := 0
			var nights := [0, 0, 0]
			var turns := []
			for s in n:
				var r := R.new()
				var lv := {}
				for h in mains: lv[h] = 1 if s % 2 == 0 else 5
				r.start(mains[hi], allies[(hi + s) % allies.size()] if s % 3 == 0 else allies[hi], s * 7 + 1, circle, lv)
				r.bot_run()
				if r.won: wins += 1
				nights[r.night - 1] += 1
				for l in r.log:
					turns.append(l[1])
					if l[1] >= 200:
						failed = true
						printerr("endless duel, seed ", s)
			var avg_t := 0.0
			for t in turns: avg_t += t
			print("%s circle %2d: wins %3d%%, died in night 1/2/3: %s, turns per duel %.1f" % [
				mains[hi], circle, wins * 100 / n, str(nights), avg_t / maxf(1, turns.size())])
	print("FAILED" if failed else "OK")
	quit(1 if failed else 0)
