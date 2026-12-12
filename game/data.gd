extends RefCounted
## Loads cards, foes, crew, relics, events and story from data/*.json and parses the effect strings.
## A card side is written as "cost TYPE target: fx, fx" (see data/cards.json).

const SCALED := ["dmg", "poise", "block", "ail", "heal", "dmg_per", "block_per", "dmg_cour", "pow", "retal", "sac_all", "dmg_hand", "gold", "dmg_comp", "block_comp", "poise_comp"]
## Houses in the order they are shown. z (the Faceless) is the secret one.
const HOUSES := ["h", "d", "g", "f", "p", "s", "z"]
const LEVEL_XP := [0, 60, 150, 280, 450]

const HOUSE := {
	"h": {"ru": "Арлекин", "en": "Harlequin", "hru": "Дом Арлекинов", "hen": "House of Harlequins", "art": "hero_h", "hp": 76,
		"dru": "Темп и комбо: дешёвые карты, добор и Кураж от чередования.", "den": "Tempo and combos: cheap cards, draw and Flair from alternating.", "pru": "Много дешёвых карт: за ход успеваете сыграть больше и чаще менять сторону, а значит, копить Кураж. Лучший Дом для первой ночи.", "pen": "Lots of cheap cards: you play more each turn and switch sides more often, so Flair piles up. The best House for a first night.", "lvl": 1, "mru": "«Кто чаще меняет лицо, того не поймать.»", "men": "“Change faces often enough and no one can catch you.”", "traits": [["beat", "Дешёвые карты – за ход играете больше", "Cheap cards – you play more each turn"], ["deck", "Много добора", "Plenty of draw"], ["cour", "Кураж копится от смены сторон", "Flair grows as you switch sides"]]},
	"d": {"ru": "Чумной доктор", "en": "Plague Doctor", "hru": "Дом Чумных докторов", "hen": "House of Plague Doctors", "art": "hero_d", "hp": 74,
		"dru": "Хворь точит врага, пока он в личине. Маски лечат.", "den": "Blight wears down a masked foe. Masks heal.", "pru": "Насылают хворь: пока гость в личине, она каждый ход сама отнимает у него здоровье. Маски подлечивают вас. Бой медленный, но надёжный.", "pen": "They spread blight: while a guest keeps the guise, it loses health every turn by itself. Masks heal you. Slow but steady.", "lvl": 1, "mru": "«Терпение – тоже лекарство.»", "men": "“Patience is a medicine too.”", "traits": [["ail", "Хворь сама точит гостя каждый ход", "Blight wears the guest down every turn"], ["heart", "Маски подлечивают вас", "Masks heal you"], ["hourglass", "Бой долгий, но верный", "Slow fights, but sure ones"]]},
	"g": {"ru": "Стеклодув", "en": "Glassblower", "hru": "Дом Стеклодувов", "hen": "House of Glassblowers", "art": "hero_g", "hp": 70,
		"dru": "Лица бьют страшно и разбиваются на осколки. Зеркальные копии.", "den": "Faces strike hard and shatter into shards. Mirror copies.", "pru": "Лица бьют очень сильно, но после удара разбиваются на осколки – мелкие карты, которые можно доиграть. Мало здоровья, много урона.", "pen": "Faces hit very hard, then shatter into shards – small cards you can play out. Little health, lots of damage.", "lvl": 2, "mru": "«Чем ярче блеск, тем звонче осколки.»", "men": "“The brighter the shine, the louder the shards.”", "traits": [["atk", "Лица бьют очень сильно", "Faces hit very hard"], ["shard", "После удара – осколки, их можно доиграть", "After a blow – shards you can play out"], ["mirror", "Карты делают зеркальные копии", "Cards make mirror copies"]]},
	"f": {"ru": "Гондольер", "en": "Gondolier", "hru": "Дом Перевозчиков", "hen": "House of Ferrymen", "art": "hero_f", "hp": 76,
		"dru": "Защита, ответный удар и урон защитой. Карты переправляются из сброса.", "den": "Guard, retaliation and striking with Guard. Cards ferried back from the discard.", "pru": "Держат оборону: копят защиту, отвечают на каждый удар гостя, а некоторые карты бьют силой вашей защиты. Нужные карты можно вернуть из сброса.", "pen": "They hold the line: build up Guard, strike back at every blow, and some cards hit as hard as your Guard. Useful cards come back from the discard.", "lvl": 2, "mru": "«Вода всё вернёт – дайте только время.»", "men": "“The water brings everything back – give it time.”", "traits": [["shield", "Копят защиту", "They build up Guard"], ["retal", "Отвечают ударом на каждый удар", "They strike back at every blow"], ["anchor", "Возвращают карты из сброса", "They bring cards back from the discard"]]},
	"p": {"ru": "Кукольник", "en": "Puppeteer", "hru": "Дом Кукольников", "hen": "House of Puppeteers", "art": "hero_p", "hp": 72,
		"dru": "Свита кукол на нитях действует сама по счётчику. Куклами можно жертвовать.", "den": "A troupe of puppets acts on its own counters. Puppets can be sacrificed.", "pru": "Призывают кукол на нитях: куклы сами действуют раз в несколько ходов. Чем больше свита, тем меньше приходится делать самому.", "pen": "They call puppets on strings: the puppets act by themselves every few turns. The bigger the troupe, the less you do by hand.", "lvl": 2, "mru": "«Ниточки держу я. Пока.»", "men": "“I hold the strings. For now.”", "traits": [["crew", "Свита кукол на нитях", "A troupe of puppets on strings"], ["hourglass", "Куклы действуют сами, по счётчику", "Puppets act on their own, by counter"], ["broken", "Куклой можно пожертвовать ради удара", "A puppet can be sacrificed for a blow"]]},
	"s": {"ru": "Шулер", "en": "Card Sharp", "hru": "Дом Шулеров", "hen": "House of Card Sharps", "art": "hero_s", "hp": 72,
		"dru": "Рукав, подтасовка, кража чужих ходов и ставки «пан или пропал».", "den": "The sleeve, stacking the deck, stealing turns and double-or-nothing bets.", "pru": "Хитрости: прячут карты в рукав, выбирают, что взять из колоды, крадут у гостей ходы и рискуют – «пан или пропал».", "pen": "Tricks: tucking cards into the sleeve, choosing what to draw, stealing guests' turns and double-or-nothing bets.", "lvl": 3, "mru": "«Карта не врёт. Врёт тот, кто сдаёт.»", "men": "“Cards never lie. The dealer does.”", "traits": [["sleeve", "Прячут карты в рукав", "They hide cards up the sleeve"], ["seek", "Выбирают, что взять из колоды", "They choose what to draw"], ["steal", "Крадут у гостей ходы и рискуют", "They steal turns and take risks"]]},
	"z": {"ru": "Безликий", "en": "Faceless", "hru": "Безликие", "hen": "The Faceless", "art": "hero_x", "hp": 72,
		"dru": "Карты без оборота: каждая продолжает чередование за вас.", "den": "Cards with no other side: each one continues the alternation for you.", "pru": "У их карт нет второй стороны: каждая сама продолжает чередование. Для тех, кто освоил остальные Дома.", "pen": "Their cards have no other side: each one carries on the alternation by itself. For those who have mastered the other Houses.", "lvl": 3, "mru": "«Лицо? Какое лицо?»", "men": "“A face? What face?”", "traits": [["mask", "У карт нет второй стороны", "Their cards have no other side"], ["cour", "Каждая карта сама продолжает чередование", "Each card carries on the alternation"], ["star", "Для тех, кто освоил другие Дома", "For those who have mastered the rest"]]},
}
## How each House opens: ["", ""] = from the start.
const UNLOCK := {
	"h": ["", ""], "d": ["", ""], "g": ["", ""],
	"f": ["Дожить до второй ночи", "Reach the second night"],
	"p": ["Дожить до третьей ночи", "Reach the third night"],
	"s": ["Дожить до утра", "Last until morning"],
	"z": ["Найти другой выход", "Find another way out"],
}

const EDITIONS := {
	"gilt": ["Позолота", "Gilt", "При розыгрыше: Кураж +1.", "When played: +1 Flair."],
	"lace": ["Кружево", "Lace", "При розыгрыше: 3 защиты.", "When played: 3 Guard."],
	"seal": ["Сургуч", "Sealing wax", "Не уходит из руки в конце хода.", "Stays in your hand at the end of the turn."],
	"crack": ["Трещина", "Crack", "Сыгранная Лицом: 5 урона случайному врагу.", "Played as a Face: 5 damage to a random foe."],
}

const MUTATORS := {
	"inside": ["Наизнанку", "Inside Out", "Вся колода начинает Лицом вверх.", "The whole deck starts Face up."],
	"rich": ["Богатый наследник", "Rich Heir", "+150 дукатов на старте.", "+150 ducats at the start."],
	"glass": ["Хрустальная пушка", "Glass Cannon", "Вдвое меньше здоровья, но урон +50%.", "Half the health, but +50% damage."],
	"sleeve": ["Широкий рукав", "Wide Sleeve", "Каждый ход на 1 карту больше.", "Draw one more card each turn."],
	"noshop": ["Лавки закрыты", "Shops Closed", "Вместо лавок – случаи.", "Shops become encounters."],
	"proud": ["Гордецы", "The Proud", "У всех врагов вдвое больше спеси.", "Every foe has twice the Poise."],
}

## The Circles of the ball: each adds one rule to all lower ones.
const CIRCLES := [
	["Обычный бал.", "An ordinary ball."],
	["Опасные гости крепче на 20%.", "Dangerous guests are 20% tougher."],
	["В колоде с начала лежит Конфуз.", "A Blunder sits in your deck from the start."],
	["Все гости крепче на 10%.", "All guests are 10% tougher."],
	["Хозяева ночей крепче на 15%.", "Hosts of the night are 15% tougher."],
	["Балкон лечит на 20%, а не на 30%.", "The balcony heals 20% instead of 30%."],
	["Гости бьют на 1 сильнее.", "Guests hit 1 harder."],
	["В лавке всё дороже на 20%.", "Everything in the shop costs 20% more."],
	["Запас здоровья меньше на 10%.", "10% less max health."],
	["Спесь опасных гостей больше на 50%.", "Dangerous guests have 50% more Poise."],
	["Дукатов за бой на четверть меньше.", "Duels pay a quarter fewer ducats."],
	["В наградах на одну карту меньше.", "Card rewards offer one card fewer."],
	["В колоде с начала лежит Сплетня.", "A Gossip sits in your deck from the start."],
	["Спесь всех гостей больше на 25%.", "All guests have 25% more Poise."],
	["Гости бьют ещё на 1 сильнее.", "Guests hit 1 harder again."],
	["Между ночами вы не отдыхаете.", "No rest between nights."],
]

static var cards := {}
static var card_order: Array = []
static var foes := {}
static var nights: Array = []
static var crew := {}
static var crew_order: Array = []
static var relics := {}
static var relic_order: Array = []
static var events: Array = []
static var story := {}
static var lore := {}
static var loaded := false

static func load_all() -> void:
	if loaded: return
	loaded = true
	var rare_n := {}
	for c in _json("cards"):
		c.nf = c.get("nf", false)
		c.m = side(c.m)
		c.f = side(c.f)
		c.m_up = upgraded(c.m)
		c.f_up = upgraded(c.f)
		c.idx = card_order.size()
		# rare cards of a house open one by one with its mastery level (2..5)
		c.lvl = 1
		if c.rar == "r" and c.house in HOUSES:
			rare_n[c.house] = rare_n.get(c.house, 0) + 1
			c.lvl = 1 + rare_n[c.house]
		cards[c.id] = c
		card_order.append(c.id)
	var fj: Dictionary = _json("foes")
	for f in fj.foes:
		f.m = f.m.map(fx_list)
		f.f = f.f.map(fx_list)
		if f.has("stages"):
			for s in f.stages: s.m = s.m.map(fx_list)
		foes[f.id] = f
	nights = fj.nights
	for c in _json("crew"):
		c.act = fx_list(c.act)[0]
		crew[c.id] = c
		crew_order.append(c.id)
	for r in _json("relics"):
		r.idx = relic_order.size()
		relics[r.id] = r
		relic_order.append(r.id)
	events = _json("events")
	for e in events:
		for o in e.opts:
			o.fx = fx_list(o.fx)
			o.need = fx_list(o.get("need", ""))
	story = _json("story")
	lore = _json("lore")

static func _json(name: String) -> Variant:
	var txt := FileAccess.get_file_as_string("res://data/%s.json" % name)
	var v = JSON.parse_string(txt)
	assert(v != null, "bad json " + name)
	return v

static func fx_list(s: String) -> Array:
	var out := []
	for part in s.split(", ", false):
		var fx := []
		for tok in part.strip_edges().split(" ", false):
			if tok.is_valid_int(): fx.append(int(tok))
			elif tok.begins_with("x") and tok.substr(1).is_valid_int(): fx.append(int(tok.substr(1)))
			else: fx.append(tok)
		out.append(fx)
	return out

static func side(s: String) -> Dictionary:
	var i := s.find(":")
	var head := s.substr(0, i).split(" ", false)
	return {"cost": int(head[0]), "type": head[1], "target": head[2], "fx": fx_list(s.substr(i + 1))}

static func has_fx(s: Dictionary, name: String) -> bool:
	for fx in s.fx:
		if fx[0] == name: return true
	return false

## An improved side: bigger numbers; a side without numbers becomes cheaper or draws more.
static func upgraded(s: Dictionary) -> Dictionary:
	var u: Dictionary = s.duplicate(true)
	var changed := false
	for fx in u.fx:
		if fx[0] in SCALED:
			var k: int = fx.size() - 1 if fx[0] in ["dmg_per", "block_per", "pow"] else 1
			if fx[0] == "pow" and fx[1] in ["keep_cour", "mirror_face", "dn_luck", "comp_energy"]: continue
			if not fx[k] is int: continue
			var n: int = fx[k]
			fx[k] = n + maxi(1, int(ceil(n * 0.4)))
			changed = true
	if not changed:
		if u.cost > 0 and u.cost < 9: u.cost -= 1
		else:
			for fx in u.fx:
				if fx[0] in ["draw", "energy", "cour", "speed", "seek", "shards", "fetch", "tuck", "hold"]:
					fx[1] += 1
					break
	return u

static func side_of(c: Dictionary) -> Dictionary:
	var def: Dictionary = cards[c.id]
	var key := "f" if c.face and not def.nf else "m"
	if c.get("up_" + key, false) or (def.nf and (c.get("up_m", false) or c.get("up_f", false))): return def[key + "_up"]
	return def[key]

static func other_side(c: Dictionary) -> Dictionary:
	var d := c.duplicate()
	d.face = not c.face
	return side_of(d)

static func new_card(id: String) -> Dictionary:
	return {"id": id, "face": false, "up_m": false, "up_f": false}

static func level(xp: int) -> int:
	var l := 1
	for i in LEVEL_XP.size():
		if xp >= LEVEL_XP[i]: l = i + 1
	return l

## The four starting cards of a House: attack, defence, two signatures.
static func basics(house: String) -> Array:
	return card_order.filter(func(id): return cards[id].house == house and cards[id].rar == "s")

## 4 attacks, 3 defences, both signatures of the main House and the first signature of the ally.
static func starter(main: String, ally: String) -> Array:
	var b := basics(main)
	var ids := [b[0], b[0], b[0], b[0], b[1], b[1], b[1], b[2], b[3]]
	if ally != "" and ally != main: ids.append(basics(ally)[2])
	else: ids.append(b[1])
	return ids.map(new_card)

static func t(arr: Array, lang: String) -> String:
	return arr[0] if lang == "ru" else arr[1]
