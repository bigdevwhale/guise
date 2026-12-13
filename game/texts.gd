extends RefCounted
## Builds card and intent texts from the effect lists, so the words always match the rules.

const UI = preload("res://game/ui.gd")
const D = preload("res://game/data.gd")

const POWERS := {
	"mask_block": ["Каждая сыгранная Маска даёт %d защиты.", "Each Mask you play gives %d Guard."],
	"face_dmg": ["Каждое сыгранное Лицо наносит %d урона случайному врагу.", "Each Face you play deals %d damage to a random foe."],
	"start_cour": ["В начале хода: Кураж +%d.", "At the start of your turn: +%d Flair."],
	"keep_cour": ["В конце хода Кураж не сбрасывается, а уменьшается вдвое.", "At the end of your turn Flair is halved instead of lost."],
	"flip_dmg": ["Каждый переворот в руке наносит %d урона случайному врагу.", "Each flip in your hand deals %d damage to a random foe."],
	"flip_block": ["Каждый переворот в руке даёт %d защиты.", "Each flip in your hand gives %d Guard."],
	"end_ail": ["В конце хода все враги получают %d Хвори.", "At the end of your turn every foe gets %d Blight."],
	"ail_plus": ["Вы накладываете на %d Хвори больше.", "You apply %d more Blight."],
	"masked_ail": ["В начале хода враги в личине получают %d Хвори.", "At the start of your turn masked foes get %d Blight."],
	"thorns": ["Ударивший вас враг получает %d урона.", "A foe that hits you takes %d damage."],
	"cour_block": ["Получая Кураж, получайте %d защиты.", "Whenever you gain Flair, gain %d Guard."],
	"shard_dmg": ["Осколки бьют и сбивают спесь на %d больше.", "Shards deal and break %d more."],
	"shard_start": ["В начале хода: %d осколок в руку.", "At the start of your turn: %d Shard into your hand."],
	"shard_cour": ["Сыгранный осколок: Кураж +%d.", "Playing a Shard: +%d Flair."],
	"mirror_face": ["Первое Лицо за ход возвращается в руку зеркальной копией.", "The first Face each turn comes back to your hand as a mirror copy."],
	"keep_block": ["Защита не сгорает в начале хода (до %d0).", "Guard is not lost at the start of your turn (up to %d0)."],
	"end_block_dmg": ["В конце хода половина вашей защиты бьёт случайного врага (×%d).", "At the end of your turn half your Guard hits a random foe (×%d)."],
	"retal_turn": ["Каждый ход: ответный удар %d.", "Every turn: Riposte %d."],
	"crew_plus": ["Куклы свиты действуют на %d сильнее.", "Your troupe acts %d stronger."],
	"sac_energy": ["Пожертвовав куклой, получите %d такт.", "Sacrificing a puppet gives %d beat."],
	"crew_speed": ["В начале хода счётчики свиты убывают на %d.", "At the start of your turn the troupe's counters drop by %d."],
	"dn_luck": ["Ставки «пан или пропал» выигрывают в 3 случаях из 4.", "Double-or-nothing bets win 3 times in 4."],
	"sleeve_cour": ["Каждая карта, вернувшаяся из рукава: Кураж +%d.", "Each card back from your sleeve: +%d Flair."],
	"sleeve_cap": ["В рукав помещается на %d карту больше.", "Your sleeve holds %d more card."],
	"tuck_draw": ["Спрятав карту в рукав, возьмите %d.", "Tucking a card into your sleeve draws %d."],
	"draw_turn": ["Каждый ход берите на %d карту больше.", "Draw %d more card each turn."],
	"comp_block": ["Каждая Выдержка даёт %d защиты.", "Each point of Composure gives %d Guard."],
	"comp_draw": ["Когда Выдержка в первый раз за ход дойдёт до 3, возьмите %d.", "The first time each turn Composure reaches 3, draw %d."],
	"comp_energy": ["Когда Выдержка в первый раз за ход дойдёт до 3: +%d такт.", "The first time each turn Composure reaches 3: +%d beat."],
}

## The emblem of each Manner in play, from the icons the cards already use.
const POWER_ICON := {
	"mask_block": "seal_mask", "face_dmg": "seal_face", "start_cour": "cour", "keep_cour": "cour", "flip_dmg": "flip", "flip_block": "flip",
	"end_ail": "ail", "ail_plus": "ail", "masked_ail": "ail", "thorns": "retal", "cour_block": "cour", "shard_dmg": "shard",
	"shard_start": "shard", "shard_cour": "shard", "mirror_face": "mirror", "keep_block": "anchor", "end_block_dmg": "shield",
	"retal_turn": "retal", "crew_plus": "crew", "sac_energy": "crew", "crew_speed": "hourglass", "dn_luck": "dn",
	"sleeve_cour": "sleeve", "sleeve_cap": "sleeve", "tuck_draw": "sleeve", "draw_turn": "deck",
	"comp_block": "comp", "comp_draw": "comp", "comp_energy": "comp",
}

## A Manner's rule with its stacked strength, as the cards word it.
static func power_text(name: String, n: int) -> String:
	var tpl: String = POWERS[name][0 if UI.lang == "ru" else 1]
	return tpl % n if "%d" in tpl else tpl

## Whether a Manner has a strength worth a number on its emblem (some only switch a rule on).
static func power_counts(name: String) -> bool:
	return "%d" in POWERS[name][0]

const GLOSS := {
	"cour": ["Кураж", "Flair", "Растёт на 1, когда вы играете Маску после Лица или Лицо после Маски. Каждый Кураж: +25% к урону, защите и сбитой спеси. В конце хода сбрасывается.",
		"Rises by 1 when you play a Mask after a Face or a Face after a Mask. Each Flair: +25% damage, Guard and Poise broken. Lost at the end of the turn."],	"poise": ["Спесь", "Poise", "Прочность личины врага. Собьёте до нуля – личина слетит: враг пропустит ход и будет получать на 50% больше урона, но начнёт бить сильнее.",
		"How firmly a foe's guise sits. Break it to zero and the guise comes off: the foe loses its turn and takes 50% more damage, but hits harder afterwards."],
	"ail": ["Хворь", "Blight", "В конце своего хода враг теряет столько здоровья. У врага в личине Хворь убывает на 1, без личины – вдвое.",
		"At the end of its turn the foe loses this much health. On a masked foe Blight drops by 1; on an unmasked foe it halves."],
	"weak": ["Слабость", "Weakness", "Ослабленный наносит на 25% меньше урона.", "The weakened deal 25% less damage."],
	"exh": ["Разовая", "Once", "После розыгрыша карта выходит из боя.", "After it is played the card leaves the duel."],
	"flip": ["Переворот", "Flip", "Карта в руке ложится другой стороной.", "A card in your hand turns to its other side."],
	"str": ["Напор", "Drive", "Каждый удар наносит на столько урона больше.", "Each hit deals this much more damage."],
	"block": ["Защита", "Guard", "Поглощает урон до начала вашего следующего хода.", "Absorbs damage until your next turn starts."],
	"frail": ["Одышка", "Short of breath", "Вы получаете на 25% меньше защиты.", "You gain 25% less Guard."],
	"shard": ["Осколок", "Shard", "Карта на один бой за 0 тактов: Маской бьёт на 2, Лицом сбивает 3 спеси. В конце хода исчезает.",
		"A one-duel card for 0 beats: as a Mask it hits for 2, as a Face it breaks 3 Poise. Vanishes at the end of the turn."],
	"mirror": ["Зеркальная копия", "Mirror copy", "Копия карты в руке на этот бой, той же стороной. С копии новую копию не снять.", "A copy of a card in your hand for this duel, on the same side. A copy cannot be copied again."],
	"crew": ["Свита", "Troupe", "До трёх кукол на нитях. Каждая сама действует, когда её счётчик дойдёт до нуля; счётчик убывает в конце вашего хода.",
		"Up to three puppets on strings. Each acts on its own when its counter reaches zero; counters drop at the end of your turn."],
	"retal": ["Ответный удар", "Riposte", "Ударивший вас враг получает столько урона. Сгорает в начале хода.", "A foe that hits you takes this much damage. Lost when your turn starts."],
	"dn": ["Пан или пропал", "Double or nothing", "Монетка: всё, что делает карта, удваивается – или срабатывает лишь наполовину.", "A coin toss: everything the card does is doubled – or only half of it happens."],
	"comp": ["Выдержка", "Composure", "Сколько карт подряд за ход вы сыграли одной стороной, считая последнюю. Смена стороны начинает счёт заново, зато даёт Кураж. Раз в ход третья подряд карта одной стороны (Выдержка 2 → 3) стоит на 1 такт меньше: карта за 1 такт выходит бесплатной. Некоторые карты бьют и защищают за каждую Выдержку.",
		"How many cards in a row this turn you have played on the same side, the last one included. Switching sides starts the count again but gives Flair. Once a turn the third card in a row on one side (Composure 2 → 3) costs 1 beat less: a 1-beat card comes free. Some cards strike and guard for each point of Composure."],
	"seek": ["Подтасовка", "Stack", "Посмотрите верхние карты колоды и возьмите одну.", "Look at the top cards of your deck and take one."],
	"steal": ["Чужой ход", "Stolen turn", "Враг пропускает свой следующий ход.", "The foe skips its next turn."],
	"tuck": ["Рукав", "Sleeve", "Спрятанная в рукав карта вернётся в руку в начале следующего хода.", "A card tucked into your sleeve comes back to your hand next turn."],
	"nf": ["Без оборота", "No reverse", "У карты одна сторона; сыгранная, она считается той стороной, что продолжает чередование.",
		"The card has one side; when played it counts as whichever side continues the alternation."],
	"burn": ["Ожог", "Burn", "Пока карта в руке в конце хода, вы теряете здоровье.", "While the card is in your hand at the end of the turn, you lose health."],
}

static func num(base: int, shown: int, face: bool) -> String:
	if shown > base: return "[color=%s]%d[/color]" % ["#f4c95d" if face else "#2f6b35", shown]
	if shown < base: return "[color=%s]%d[/color]" % ["#ff9a8f" if face else "#a12a35", shown]
	return str(shown)

## Text of one side. With a battle the numbers are what the card would do if played now.
static func side_text(s: Dictionary, face: bool, b = null, c = null) -> String:
	var ru := UI.lang == "ru"
	var all: bool = s.target == "all"
	var cour := 0
	var strn := 0
	var weak := false
	var frail := false
	if b != null:
		cour = b.cour_after(c) if c != null else b.p.cour
		strn = b.p.str
		weak = b.p.weak > 0
		frail = b.p.frail > 0
	var m := 1.0 + 0.25 * cour
	var comp := -1
	if b != null and c != null: comp = b.comp_after(c) + (1 if b.has("corset") else 0)
	var to_all := (" всем" if ru else " to all") if all else ""
	var out: Array = []
	for fx in s.fx:
		var n: int = fx[1] if fx.size() > 1 and fx[1] is int else 0
		match fx[0]:
			"dmg":
				var v := int(floor((n + strn) * m * (0.75 if weak else 1.0)))
				var times := (" ×%d" % fx[2]) if fx.size() > 2 else ""
				out.append((("Урон %s%s%s." if ru else "Deal %s%s%s.") % [num(n, v, face), times, to_all]))
			"poise":
				out.append(("Спесь −%s%s." if ru else "Poise −%s%s.") % [num(n, int(floor(n * m)), face), to_all])
			"block":
				out.append(("Защита %s." if ru else "Guard %s.") % num(n, int(floor(n * m * (0.75 if frail else 1.0))), face))
			"draw":
				out.append(("Возьмите %d %s." % [n, UI.plural(n, "карту", "карты", "карт")]) if ru else ("Draw %d %s." % [n, "card" if n == 1 else "cards"]))
			"ail":
				var extra: int = b.pw("ail_plus") if b != null else 0
				out.append(("Хворь %s%s." if ru else "Blight %s%s.") % [num(n, n + extra, face), to_all])
			"weak": out.append(("Слабость %d%s." if ru else "Weakness %d%s.") % [n, to_all])
			"cour": out.append(("Кураж +%d." if ru else "Flair +%d.") % n)
			"energy": out.append(("+%d %s." % [n, UI.plural(n, "такт", "такта", "тактов")]) if ru else ("+%d %s." % [n, "beat" if n == 1 else "beats"]))
			"flip":
				if fx[1] is String: out.append("Переверните всю руку." if ru else "Flip your whole hand.")
				elif n == 1: out.append("Переверните карту в руке." if ru else "Flip a card in your hand.")
				else: out.append(("Переверните до %d карт в руке." if ru else "Flip up to %d cards in your hand.") % n)
			"flipdis": out.append("Переверните весь сброс." if ru else "Flip your whole discard pile.")
			"heal": out.append(("Лечение %d." if ru else "Heal %d.") % n)
			"exh": out.append("Разовая." if ru else "Once.")
			"str": out.append(("Напор +%d." if ru else "Drive +%d.") % n)
			"pow":
				out.append(power_text(fx[1], int(fx[2])))
			"dmg_per":
				var v2 := int(floor((int(fx[2]) + 0) * m * (0.75 if weak else 1.0)))
				var what: Array = {"face": ["каждое Лицо в руке", "each Face in your hand"], "mask": ["каждую Маску в руке", "each Mask in your hand"],
					"shard": ["каждый осколок в руке", "each Shard in your hand"], "crew": ["каждую куклу свиты", "each puppet in your troupe"],
					"dis": ["каждую карту в сбросе", "each card in your discard"], "hand": ["каждую карту в руке", "each card in your hand"]}[fx[1]]
				out.append(("Урон %s за %s%s." if ru else "Deal %s for %s%s.") % [num(fx[2], v2, face), what[0] if ru else what[1], to_all])
			"block_per":
				var v3 := int(floor(int(fx[2]) * m * (0.75 if frail else 1.0)))
				var what2: Array = {"face": ["каждое Лицо в руке", "each Face in your hand"], "mask": ["каждую Маску в руке", "each Mask in your hand"],
					"shard": ["каждый осколок в руке", "each Shard in your hand"], "crew": ["каждую куклу свиты", "each puppet in your troupe"]}[fx[1]]
				out.append(("Защита %s за %s." if ru else "Guard %s for %s.") % [num(fx[2], v3, face), what2[0] if ru else what2[1]])
			"dmg_cour": out.append(("И ещё %d урона за каждый Кураж." if ru else "Plus %d damage for each Flair.") % n)
			"ail_x2": out.append("Удвойте Хворь врага." if ru else "Double the foe's Blight.")
			"dmg_ail":
				if all: out.append("Каждый враг получает урон, равный его Хвори." if ru else "Each foe takes damage equal to its Blight.")
				else: out.append("Урон, равный Хвори врага." if ru else "Deal damage equal to the foe's Blight.")
			"self_dmg": out.append(("Вы теряете %d здоровья." if ru else "You lose %d health.") % n)
			"unplayable": out.append("Нельзя сыграть." if ru else "Cannot be played.")
			"burn": out.append(("В конце хода в руке: −%d здоровья." if ru else "In hand at the end of the turn: lose %d health.") % n)
			"shards":
				out.append(("%d %s в руку." % [n, UI.plural(n, "осколок", "осколка", "осколков")]) if ru else ("%d %s into your hand." % [n, "Shard" if n == 1 else "Shards"]))
			"mirror": out.append("Зеркальная копия предыдущей карты этого хода." if ru else "A mirror copy of the previous card this turn.")
			"dmg_block": out.append(("Урон, равный вашей защите%s." if ru else "Deal damage equal to your Guard%s.") % to_all)
			"fetch":
				out.append(("Верните из сброса в руку %d %s." % [n, UI.plural(n, "карту", "карты", "карт")]) if ru else ("Return %d %s from the discard to your hand." % [n, "card" if n == 1 else "cards"]))
			"retal": out.append(("Ответный удар %d." if ru else "Riposte %d.") % n)
			"summon":
				# one puppet is described in full; several are only named (the zoom shows each one)
				var dolls: Array = s.fx.filter(func(e): return e[0] == "summon").map(func(e): return e[1])
				if dolls.size() == 1: out.append(("В свиту: %s." if ru else "Troupe: %s.") % puppet_text(fx[1], b))
				elif fx[1] == dolls[0]: out.append(("В свиту: %s." if ru else "Troupe: %s.") % ", ".join(dolls.map(func(id): return UI.name_of(D.crew[id]))))
			"pull": out.append("Вся свита действует сейчас." if ru else "Your whole troupe acts now.")
			"speed": out.append(("Счётчики свиты −%d." if ru else "Troupe counters −%d.") % n)
			"sac": out.append("Пожертвуйте первой куклой свиты (без неё карта не действует)." if ru else "Sacrifice your first puppet (without one the card does nothing).")
			"sac_all":
				out.append(("Пожертвуйте всей свитой: каждому врагу по %d за куклу." if ru else "Sacrifice your whole troupe: %d to each foe per puppet.") % n)
			"crew_dmg": out.append(("Свита действует на %d сильнее до конца боя." if ru else "Your troupe acts %d stronger for the duel.") % n)
			"dn": out.append("Пан или пропал:" if ru else "Double or nothing:")
			"seek": out.append(("Подтасовка %d." if ru else "Stack %d.") % n)
			"steal": out.append("Враг пропускает ход." if ru else "The foe skips its turn.")
			"tuck": out.append(("Рукав +%d." if ru else "Sleeve +%d.") % n)
			"gold": out.append(("+%d дукатов." if ru else "+%d ducats.") % n)
			"dmg_hand":
				var vh := int(floor((n + strn) * m * (0.75 if weak else 1.0)))
				out.append(("Урон %s за каждую другую карту в руке%s." if ru else "Deal %s for each other card in your hand%s.") % [num(n, vh, face), to_all])
			"dmg_comp":
				var now := ""
				if comp >= 0: now = (" (сейчас %s)" if ru else " (now %s)") % num(0, int(floor((n * comp + strn) * m * (0.75 if weak else 1.0))) if comp > 0 else 0, face)
				out.append(("Урон %d за каждую Выдержку%s%s." if ru else "Deal %d per Composure%s%s.") % [n, to_all, now])
			"block_comp":
				var now2 := ""
				if comp >= 0: now2 = (" (сейчас %s)" if ru else " (now %s)") % num(0, int(floor(n * comp * m * (0.75 if frail else 1.0))), face)
				out.append(("Защита %d за каждую Выдержку%s." if ru else "Guard %d per Composure%s.") % [n, now2])
			"poise_comp":
				var now3 := ""
				if comp >= 0: now3 = (" (сейчас %s)" if ru else " (now %s)") % num(0, int(floor(n * comp * m)), face)
				out.append(("Спесь −%d за каждую Выдержку%s." if ru else "Poise −%d per Composure%s.") % [n, now3])
			"hold": out.append(("Выдержка +%d." if ru else "Composure +%d.") % n)
	if out.is_empty(): out.append("Пустой слух." if ru else "An empty rumour.")
	# the same effect several times in a row reads as one line: "… – дважды."
	var lines: Array = []
	var reps: Array = []
	for line in out:
		if not lines.is_empty() and lines[-1] == line: reps[-1] += 1
		else:
			lines.append(line)
			reps.append(1)
	for i in lines.size():
		if reps[i] < 2: continue
		var times: String = (["дважды", "трижды"][reps[i] - 2] if reps[i] <= 3 else "%d раза" % reps[i]) if ru else (["twice", "three times"][reps[i] - 2] if reps[i] <= 3 else "%d times" % reps[i])
		lines[i] = "%s – %s." % [lines[i].trim_suffix("."), times]
	return " ".join(lines)

## The main numbers of a side as [icon, text, boosted] rows, for the narrow strip of a card that lies under another in the hand.
static func digest(s: Dictionary, b = null, c = null) -> Array:
	var cour := 0
	var strn := 0
	var weak := false
	var frail := false
	var comp := 1
	if b != null:
		cour = b.cour_after(c) if c != null else b.p.cour
		strn = b.p.str
		weak = b.p.weak > 0
		frail = b.p.frail > 0
		if c != null: comp = b.comp_after(c) + (1 if b.has("corset") else 0)
	var m := 1.0 + 0.25 * cour
	var dm := m * (0.75 if weak else 1.0)
	var bm := m * (0.75 if frail else 1.0)
	var rows: Array = []
	var add := func(icon: String, base: int, shown: int, tail := ""):
		for r in rows:
			if r[0] == icon and tail == "" and r[3] == "":
				r[1] += shown
				r[2] = r[2] or shown > base
				return
		rows.append([icon, shown, shown > base, tail])
	for fx in s.fx:
		var n: int = fx[1] if fx.size() > 1 and fx[1] is int else 0
		match fx[0]:
			"dmg":
				var v := int(floor((n + strn) * dm))
				if fx.size() > 2: add.call("atk", n, v, "×%d" % fx[2])
				else: add.call("atk", n, v)
			"dmg_comp": add.call("atk", 0, int(floor((n * comp + strn) * dm)) if comp > 0 else 0)
			"dmg_cour": add.call("atk", 0, int(floor(n * cour * dm)))
			"block": add.call("shield", n, int(floor(n * bm)))
			"block_comp": add.call("shield", 0, int(floor(n * comp * bm)))
			"poise": add.call("mask", n, int(floor(n * m)))
			"poise_comp": add.call("mask", 0, int(floor(n * comp * m)))
			"ail": add.call("ail", n, n + (b.pw("ail_plus") if b != null else 0))
			"heal": add.call("heart", n, n)
			"draw": add.call("deck", n, n)
			"energy": add.call("beat", n, n)
			"cour": add.call("cour", n, n)
			"hold": add.call("comp", n, n)
			"shards": add.call("shard", n, n)
			"weak": add.call("weak", n, n)
			"retal": add.call("retal", n, n)
			"seek": add.call("seek", n, n)
	var out2: Array = []
	for r in rows: out2.append([r[0], "%d%s" % [r[1], r[3]], r[2]])
	if out2.is_empty():
		var ks := keywords(s)
		out2.append([kw_icon(ks[0]) if not ks.is_empty() else "star", "", false])
	return out2

## Glossary keys that a side mentions.
static func keywords(s: Dictionary) -> Array:
	var out := []
	for fx in s.fx:
		var k: String = fx[0]
		if k in ["dmg_cour"]: k = "cour"
		if k in ["dmg_comp", "block_comp", "poise_comp", "hold"]: k = "comp"
		if k in ["summon", "pull", "speed", "sac", "sac_all", "crew_dmg"]: k = "crew"
		if k in ["shards"]: k = "shard"
		if k in ["dmg_per", "block_per"] and fx[1] in ["shard", "crew"]: k = fx[1]
		if k == "pow":
			if "comp" in fx[1]: k = "comp"
			elif "cour" in fx[1]: k = "cour"
			elif "ail" in fx[1]: k = "ail"
			elif "flip" in fx[1]: k = "flip"
			elif "shard" in fx[1]: k = "shard"
			elif "crew" in fx[1] or "sac" in fx[1]: k = "crew"
			elif "retal" in fx[1]: k = "retal"
			elif "sleeve" in fx[1] or "tuck" in fx[1]: k = "tuck"
			elif "mirror" in fx[1]: k = "mirror"
			elif "dn" in fx[1]: k = "dn"
		if GLOSS.has(k) and not k in out: out.append(k)
	return out

## The emblem drawn for each ability on cards and in the zoom.
const KW_ICON := {"cour": "cour", "poise": "mask", "ail": "ail", "weak": "weak", "exh": "candle", "flip": "flip", "str": "str",
	"block": "shield", "frail": "weak", "shard": "shard", "mirror": "mirror", "crew": "crew", "retal": "retal", "dn": "dn",
	"seek": "seek", "steal": "steal", "tuck": "sleeve", "nf": "seal_nf", "burn": "burn", "comp": "comp"}

static func kw_icon(k: String) -> String:
	return KW_ICON.get(k, "star")

## Abilities worth a badge on a card side: everything but plain Guard.
static func badges(s: Dictionary, nf := false) -> Array:
	var out: Array = keywords(s).filter(func(k): return k != "block")
	if nf: out.push_front("nf")
	return out

static func gloss_name(k: String) -> String:
	return GLOSS[k][0] if UI.lang == "ru" else GLOSS[k][1]

static func gloss_body(k: String) -> String:
	return GLOSS[k][2] if UI.lang == "ru" else GLOSS[k][3]

static func gloss(k: String) -> String:
	var g: Array = GLOSS[k]
	return "[b]%s.[/b] %s" % [g[0] if UI.lang == "ru" else g[1], g[2] if UI.lang == "ru" else g[3]]

static func type_name(s: Dictionary) -> String:
	match s.type:
		"A": return UI.t("Выпад", "Attack")
		"P": return UI.t("Манера", "Manner")
	return UI.t("Приём", "Trick")

## What a foe is about to do, in words.
static func intent_text(b, f: Dictionary) -> String:
	return " ".join(intent_lines(b, f).map(func(x): return x[1]))

## The guest's plan for its turn, one [icon, sentence] per action.
static func intent_lines(b, f: Dictionary) -> Array:
	if f.stun: return [["hourglass", UI.t("Ошеломлён: пропустит этот ход.", "Stunned: loses this turn.")]]
	if f.stolen: return [["steal", UI.t("Ход украден: пропустит его.", "Turn stolen: skips it.")]]
	var ru := UI.lang == "ru"
	var out := []
	for fx in f.intent:
		var n: int = fx[1] if fx.size() > 1 and fx[1] is int else 0
		match fx[0]:
			"atk":
				var v: int = b.foe_atk(f, n)
				if fx.size() > 2: out.append(["atk", ("Ударит %d %s по %d – всего %d." % [fx[2], UI.plural(fx[2], "раз", "раза", "раз"), v, v * fx[2]]) if ru else ("Will hit %d times for %d – %d in all." % [fx[2], v, v * fx[2]])])
				else: out.append(["atk", ("Ударит на %d. Защита с ваших карт уменьшит удар." if ru else "Will hit for %d. Guard from your cards reduces the blow.") % v])
			"block": out.append(["shield", ("Закроется: защита %d. Сначала ваш урон снимет её, потом здоровье." if ru else "Will guard for %d. Your damage removes it before health.") % n])
			"str", "allstr": out.append(["str", ("Наберётся сил: удары станут сильнее на %d." if ru else "Will gather strength: blows grow by %d.") % n])
			"weak": out.append(["weak", "Ослабит вас: ваш урон станет на четверть меньше." if ru else "Will weaken you: your damage drops by a quarter."])
			"frail": out.append(["weak", "Собьёт вам дыхание: защита станет на четверть меньше." if ru else "Will wind you: your Guard drops by a quarter."])
			"junk": out.append(["letter", "Подбросит вам в колоду бесполезную карту." if ru else "Will slip a useless card into your deck."])
			"remask": out.append(["mask", "Наденет личину обратно: спесь вернётся." if ru else "Will put the guise back on: Poise returns."])
			"heal": out.append(["heart", ("Подлечится на %d." if ru else "Will heal %d.") % n])
			"flipyou": out.append(["flip", "Перевернёт все карты вашей следующей руки." if ru else "Will flip every card in your next hand."])
			"pawn": out.append(["chest", ("Заберёт в заклад %d %s из колоды – вернёт, когда слетит личина." % [n, UI.plural(n, "карту", "карты", "карт")]) if ru else ("Will pawn %d %s from your deck – returned when the guise comes off." % [n, "card" if n == 1 else "cards"])])
			"summon": out.append(["crew", "Позовёт на сцену помощника." if ru else "Will call a helper on stage."])
	return out

## A boss's standing rule, in words, while its guise is on.
static func rule_text(f: Dictionary) -> String:
	if not f.def.has("rru"): return ""
	return f.def.rru if UI.lang == "ru" else f.def.ren

static func rule_icon(f: Dictionary) -> String:
	var r: String = f.def.get("rule", "")
	if r in ["ward", "regrow", "vengeful", "dampen", "monotone"]: return r
	if r == "pocket": return "chest"
	return "seal"

static func crew_text(b, m: Dictionary) -> String:
	var cd: Dictionary = D.crew[m.id]
	var n: int = b.crew_power(m) if b != null else cd.act[1]
	var turns: String = UI.plural(m.left, "ход", "хода", "ходов") if UI.lang == "ru" else ("turn" if m.left == 1 else "turns")
	return "%s. %s %s" % [cd.ru if UI.lang == "ru" else cd.en, (cd.tru if UI.lang == "ru" else cd.ten) % n,
		UI.t("Через %d %s.", "In %d %s.") % [m.left, turns]]

## A puppet as a card names it: who it is, what it does and how often, so the card says what you get.
static func puppet_text(id: String, b = null) -> String:
	var cd: Dictionary = D.crew[id]
	var act := puppet_act(id, b)
	return "%s (%s)" % [cd.ru if UI.lang == "ru" else cd.en, act.left(1).to_lower() + act.substr(1)]

## What a puppet does and how often, as a sentence without the final stop: "Every 3 turns heals you for 4".
static func puppet_act(id: String, b = null) -> String:
	var cd: Dictionary = D.crew[id]
	var ru := UI.lang == "ru"
	var n: int = cd.act[1]
	var every: int = cd.cd
	if b != null:
		n = b.crew_power({"id": id})
		if b.has("sandglass"): every = maxi(1, every - 1)
	var act: String = ((cd.tru if ru else cd.ten) % n).trim_suffix(".")
	act = act.left(1).to_lower() + act.substr(1)
	var when: String
	if every == 1: when = "Каждый ход" if ru else "Every turn"
	else: when = ("Раз в %d %s" % [every, UI.plural(every, "ход", "хода", "ходов")]) if ru else ("Every %d turns" % every)
	return "%s %s" % [when, act]

static func edition_text(ed: String) -> String:
	var e: Array = D.EDITIONS[ed]
	return "[b]%s.[/b] %s" % [e[0] if UI.lang == "ru" else e[1], e[2] if UI.lang == "ru" else e[3]]

## Text without its bbcode tags, for measuring and for one-line summaries.
static func plain(bb: String) -> String:
	var re := RegEx.new()
	re.compile("\\[[^\\]]*\\]")
	return re.sub(bb, "", true)

## Card rules with emblems in place of the key words: «Урон 6» reads as crossed blades and a bold six.
## [pattern, icon, keep the word]
const ICON_WORDS := [
	["Урон[а]?|урон[а]?|Deal|damage", "atk", false],
	["Защит[аыеу]|защит[аыеу]|Guard", "shield", false],
	["Спесь|спеси|Poise", "mask", false],
	["Хвор[ьи]|хвор[ьи]|Blight", "ail", false],
	["Кураж[а]?|Flair", "cour", false],
	["Выдержк[аиу]|Composure", "comp", false],
	["Слабость|Weakness", "weak", false],
	["Напор|Drive", "str", false],
	["здоровья|health", "heart", false],
	["такт(?:а|ов)?|beats?", "beat", false],
	["осколк(?:а|ов)|осколок|Shards?", "shard", false],
	["Ответный удар|Riposte", "retal", false],
	["Рукав|Sleeve", "sleeve", false],
]
## Whole phrases that become an emblem and a signed number: «Возьмите 2 карты» → «+2 [колода]».
const N := "((?:\\[color=[^\\]]*\\])?\\d+(?:\\[/color\\])?)"
const ICON_PHRASES := [
	["Возьмите " + N + " карт[уы]?\\.?|Draw " + N + " cards?\\.?", "{deck} +$1$2"],
	["Лечение " + N + "\\.?|Heal " + N + "\\.?", "{heal} +$1$2"],
	["Вы теряете " + N + " здоровья\\.?|You lose " + N + " health\\.?", "{hurt} −$1$2"],
	["−" + N + " здоровья\\.?|lose " + N + " health\\.?", "{hurt} −$1$2"],
	["Переверните |Flip ", "{flip} "],
]
static var _icon_re: Array = []
static var _phrase_re: Array = []

static func _img(name: String, px: int) -> String:
	if not ResourceLoader.exists("res://art/icons/%s.png" % name):
		name = {"heal": "heart", "hurt": "heart"}.get(name, name)
	return "[img height=%d]res://art/icons/%s.png[/img]" % [px, name]

static func iconize(text: String, px: int) -> String:
	if _icon_re.is_empty():
		for w in ICON_WORDS:
			var re := RegEx.new()
			re.compile("(?<![\\p{L}\\[=/])(" + w[0] + ")(?![\\p{L}\\]])")
			_icon_re.append(re)
		for ph in ICON_PHRASES:
			var re := RegEx.new()
			re.compile(ph[0])
			_phrase_re.append(re)
	var out := text
	for i in ICON_PHRASES.size():
		var rep: String = ICON_PHRASES[i][1]
		for k in ["deck", "heal", "hurt", "flip"]: rep = rep.replace("{%s}" % k, _img(k, px))
		out = _phrase_re[i].sub(out, rep, true)
	for i in ICON_WORDS.size():
		var w: Array = ICON_WORDS[i]
		out = _icon_re[i].sub(out, _img(w[1], px) + ("$1" if w[2] else ""), true)
	# «⚔ 6.» – a number after an emblem needs no full stop
	var dot := RegEx.new()
	dot.compile("(\\d(?:\\[/color\\])?)\\.(?=\\s|$|\\[/center\\])")
	out = dot.sub(out, "$1", true)
	# the numbers are what you read first: bold and a size larger, outside the tags
	var chunks := RegEx.new()
	chunks.compile("\\[[^\\]]*\\]|[^\\[]+")
	var numre := RegEx.new()
	numre.compile("[+−]?\\d+")
	var big := "[b][font_size=%d]$0[/font_size][/b]" % int(px * 0.9)
	var res := ""
	for m in chunks.search_all(out):
		var part := m.get_string()
		if part.begins_with("["):
			res += part
		else:
			res += numre.sub(part, big, true)
	return res

## The same text with every emblem counted as two letters, for measuring.
static func measure_text(bb: String) -> String:
	var re := RegEx.new()
	re.compile("\\[img[^\\]]*\\][^\\[]*\\[/img\\]")
	return plain(re.sub(bb, "ww", true))

## What each emblem on a card means: [ru name, en name, ru gloss, en gloss].
const ICON_GLOSS := {
	"atk": ["Урон", "Damage", "снимает здоровье врага (сперва его защиту)", "takes the foe's health (its guard first)"],
	"shield": ["Защита", "Guard", "принимает урон на себя до конца хода врага", "soaks damage until the foe's turn ends"],
	"mask": ["Спесь", "Poise", "собьёте спесь до нуля – враг теряет личину", "break it to zero and the foe loses its guise"],
	"ail": ["Хворь", "Blight", "яд: урон каждый ход, затем слабеет на 1", "poison: damage each turn, then fades by 1"],
	"cour": ["Кураж", "Flair", "запас дерзости, его тратят и считают карты", "a store of nerve that cards spend and count"],
	"comp": ["Выдержка", "Composure", "копится и усиливает карты, что её считают", "builds up and powers cards that count it"],
	"weak": ["Слабость", "Weakness", "враг бьёт слабее, пока она держится", "the foe hits softer while it lasts"],
	"str": ["Напор", "Drive", "каждый ваш удар сильнее на столько", "each of your hits is that much stronger"],
	"heart": ["Здоровье", "Health", "ваша жизнь на балу", "your life at the ball"],
	"heal": ["Лечение", "Healing", "+N – вы восстанавливаете столько здоровья", "+N – you win back that much health"],
	"hurt": ["Потеря здоровья", "Lost health", "−N – вы теряете столько здоровья", "−N – you lose that much health"],
	"beat": ["Такт", "Beat", "ход – это такты; карта стоит столько тактов", "a turn is beats; a card costs that many"],
	"shard": ["Осколок", "Shard", "маленькая карта-удар из зеркала", "a small mirror card that strikes"],
	"retal": ["Ответный удар", "Riposte", "бьёт врага каждый раз, когда он бьёт вас", "hits the foe each time it hits you"],
	"sleeve": ["Рукав", "Sleeve", "карты в рукаве не сбрасываются в конце хода", "cards up your sleeve stay at the end of a turn"],
	"flip": ["Переворот", "Flip", "перевернуть: Маска становится Лицом, Лицо – Маской", "turn over: a Mask becomes a Face, a Face a Mask"],
	"deck": ["Добор", "Draw", "+N – возьмите столько карт из колоды в руку", "+N – draw that many cards into your hand"],
}

## The emblems the rules text of a card would show, in order of first appearance.
static func icons_in(text: String) -> Array:
	var out := []
	var re := RegEx.new()
	re.compile("icons/([a-z_]+)\\.png")
	for m in re.search_all(iconize(text, 10)):
		var k := m.get_string(1)
		if not k in out: out.append(k)
	return out
