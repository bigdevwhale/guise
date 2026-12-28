extends Control
## The duel screen: foes on the ballroom floor, your cards on the table.

signal finished(result: String)

const UI = preload("res://game/ui.gd")
const D = preload("res://game/data.gd")
const TX = preload("res://game/texts.gd")
const Card = preload("res://game/card.gd")


var b
var main
var kind := "fight"
var H := 960.0
var table_y := 576.0
var foe_nodes: Array = []
var hand_layer: Control
var strip: Control
var fx_layer: Control
var bottom: Control
var banner: Control
var host_line: Label
var busy := false
var target_i := -1
var drag := {}
var shown_hp := 0
var done := false
var crew_layer: Control
var manner_layer: Control
var rule_layer: Control
var seek_layer: Control
var night := 1
var HAND_K := 0.95
var foe_layer: Control
var lift_i := -1
var lift_node: Control
var lift_src: Control
var press_n := 0
# card motion: where a card entering the hand comes from, what was up the sleeve, when the hand settles
var came_from := []
var pre_sleeve := []
var hand_settle := 0.0
var well_n := {}

func setup(battle, main_ref, kind_name: String) -> void:
	b = battle
	main = main_ref
	kind = kind_name
	H = main.size.y
	size = main.size
	table_y = H * 0.6
	HAND_K = 1.22 if H >= 1100 else 0.95
	night = main.run.night if main.run != null else 1
	UI.backdrop(self, ["bg/bg_battle.jpg", "bg/bg_battle2.jpg", "bg/bg_battle3.jpg"][clampi(night - 1, 0, 2)], 0.12)
	foe_layer = Control.new()
	foe_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, foe_layer, Vector2.ZERO, size)
	_build_foes()
	crew_layer = Control.new()
	crew_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, crew_layer, Vector2(6, UI.top + 176), Vector2(70, 200))
	manner_layer = Control.new()
	manner_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, manner_layer, Vector2(540 - 6 - 52, UI.top + 176), Vector2(52, 260))
	rule_layer = Control.new()
	rule_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, rule_layer, Vector2(0, UI.top + 112), Vector2(540, 54))
	host_line = UI.label("", 15, UI.PAPER)
	host_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host_line.modulate.a = 0.0
	UI.place(self, host_line, Vector2(30, UI.top + 48), Vector2(480, 60))
	strip = Control.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, strip, Vector2(0, table_y + 14), Vector2(540, 80))
	banner = Control.new()
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, banner, Vector2(0, table_y + 84), Vector2(540, 40))
	# the prompt lies over the tops of the cards (their side tabs), never under them; taps pass through to the cards
	banner.z_index = 5
	hand_layer = Control.new()
	hand_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, hand_layer, Vector2.ZERO, size)
	bottom = Control.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, bottom, Vector2(0, H - 58), Vector2(540, 58))
	seek_layer = Control.new()
	seek_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, seek_layer, Vector2.ZERO, size)
	fx_layer = Control.new()
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, fx_layer, Vector2.ZERO, size)
	main.top_bar(self, false)
	shown_hp = b.p.hp
	b.take()
	refresh()
	if kind == "boss":
		var bf: Dictionary = b.foes[0]
		if bf.def.has("rru"): say(UI.t("Позвольте представить хозяина этой ночи. В его зале свои правила.", "Allow me to present the host of this night. His hall keeps its own rules."))
		else: say(UI.t("Позвольте представить хозяина этой ночи. У него три лица, и ни одно не ваше.", "Allow me to present the host of this night. He has three faces, and none of them is yours."))
	elif kind == "elite": say(UI.t("А вот этот гость танцует всерьёз.", "Now this guest dances in earnest."))

# ---------- foes ----------

func _build_foes() -> void:
	for nd in foe_nodes: nd.root.queue_free()
	foe_nodes = []
	var n: int = b.foes.size()
	var live := []
	for i in n:
		if b.foes[i].alive: live.append(i)
	var xs_for := {1: [270.0], 2: [150.0, 390.0], 3: [95.0, 270.0, 445.0]}
	var slots: Array = xs_for.get(clampi(live.size(), 1, 3), [270.0])
	for i in n:
		var f: Dictionary = b.foes[i]
		var li := live.find(i)
		var xs := {i: slots[li] if li >= 0 and li < slots.size() else -400.0}
		var hh := 250.0
		if f.def.get("elite", false): hh = 290.0
		if f.def.get("boss", false): hh = 330.0
		if live.size() >= 3: hh = 205.0
		var t := UI.tex("foes/%s.png" % f.id)
		var w := hh * t.get_width() / t.get_height() if t != null else hh * 0.5
		var feet := H * 0.565
		var root := Control.new()
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(foe_layer, root, Vector2(xs[i], feet))
		var shadow := UI.panel(Color(0, 0, 0, 0.32), Color.TRANSPARENT, 30)
		UI.place(root, shadow, Vector2(-w * 0.42, -12), Vector2(w * 0.84, 22))
		var spr := UI.image("foes/%s.png" % f.id, Vector2(w, hh))
		spr.mouse_filter = Control.MOUSE_FILTER_STOP
		spr.pivot_offset = Vector2(w / 2, hh)
		UI.place(root, spr, Vector2(-w / 2, -hh))
		spr.gui_input.connect(_foe_input.bind(i))
		var ring := UI.panel(Color.TRANSPARENT, UI.GOLD, 40, 3)
		ring.visible = false
		UI.place(root, ring, Vector2(-w * 0.5, -22), Vector2(w, 40))
		var info := Control.new()
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(root, info, Vector2(-75, -44))
		var intent := Control.new()
		intent.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(root, intent, Vector2(0, -hh - 36))
		if not f.alive: root.visible = false
		foe_nodes.append({"root": root, "spr": spr, "info": info, "intent": intent, "ring": ring, "hp": f.hp, "h": hh, "w": w, "x": xs[i], "gone": not f.alive, "art": "foes/%s.png" % f.id})

## Without the guise a guest shows what it really is: its own art if drawn, a flushed tint otherwise.
func _foe_art(f: Dictionary) -> String:
	if not f.masked and UI.tex("foes/%s_bare.png" % f.id) != null: return "foes/%s_bare.png" % f.id
	return "foes/%s.png" % f.id

func _foe_look(nd: Dictionary, f: Dictionary) -> void:
	var want := _foe_art(f)
	if nd.art != want:
		nd.art = want
		var t := UI.tex(want)
		var w: float = nd.h * t.get_width() / t.get_height()
		nd.spr.texture = t
		nd.spr.size = Vector2(w, nd.h)
		nd.spr.custom_minimum_size = nd.spr.size
		nd.spr.position.x = -w / 2
		nd.spr.pivot_offset = Vector2(w / 2, nd.h)
		nd.w = w
	var bare := want.ends_with("_bare.png")
	nd.spr.modulate = Color(1, 1, 1) if f.masked or bare else Color(1.0, 0.74, 0.72)

func _foe_input(e: InputEvent, i: int) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or busy: return
	var f: Dictionary = b.foes[i]
	if not f.alive: return
	if target_i >= 0:
		var hi := target_i
		_clear_target()
		_act(func(): b.play(hi, i))
	else:
		_foe_info(i)

func _foe_info(i: int) -> void:
	var f: Dictionary = b.foes[i]
	var attack: bool = f.intent.any(func(x): return x[0] == "atk")
	var rows := []
	rows.append(["hourglass" if f.stun or f.stolen else ("atk" if attack else "shield"), UI.t("[b]Задумал.[/b] ", "[b]Plans.[/b] ") + TX.intent_text(b, f)])
	rows.append(["heart", UI.t("[b]Здоровье[/b] %d из %d.", "[b]Health[/b] %d of %d.") % [f.hp, f.max] + ((UI.t(" Защита %d.", " Guard %d.") % f.block) if f.block > 0 else "")])
	if f.masked: rows.append(["mask", UI.t("[b]Спесь %d из %d.[/b] ", "[b]Poise %d of %d.[/b] ") % [f.poise, f.poise_max] + TX.gloss("poise").split("[/b] ", true, 1)[-1]])
	else: rows.append(["broken", UI.t("[b]Без личины.[/b] Получает на 50% больше урона.", "[b]Unmasked.[/b] Takes 50% more damage.")])
	if TX.rule_text(f) != "" and not f.def.has("rru") and (f.masked or f.def.get("rule", "") == "vengeful"): rows.append([TX.rule_icon(f),"[b]%s[/b] %s" % [UI.t("Правило зала.", "House rule."), TX.rule_text(f)]])
	if not f.pawn.is_empty(): rows.append(["chest", UI.t("[b]В закладе:[/b] %s.", "[b]Pawned:[/b] %s.") % ", ".join(f.pawn.map(func(c): return UI.name_of(D.cards[c.id])))])
	if f.ail > 0: rows.append(["ail", TX.gloss("ail")])
	if f.weak > 0: rows.append(["weak", TX.gloss("weak")])
	main.foe_card(f.id, rows, not f.masked)

func _refresh_foe(i: int) -> void:
	var f: Dictionary = b.foes[i]
	var nd: Dictionary = foe_nodes[i]
	for ch in nd.info.get_children(): ch.queue_free()
	for ch in nd.intent.get_children(): ch.queue_free()
	if not f.alive:
		if not nd.gone:
			nd.gone = true
			var tw := create_tween()
			tw.tween_property(nd.root, "modulate:a", 0.0, 0.35)
		return
	nd.hp = f.hp
	_foe_look(nd, f)
	# name, health, poise
	var info: Control = nd.info
	UI.place(info, UI.panel(Color(0.03, 0.04, 0.05, 0.55), Color.TRANSPARENT, 8), Vector2(-6, -2), Vector2(162, 68))
	UI.place(info, UI.fit_label(UI.name_of(f.def), 15, 150, UI.IVORY, true), Vector2(0, 0), Vector2(150, 22))
	UI.place(info, UI.panel(Color(0, 0, 0, 0.6), UI.INK, 4, 1), Vector2(0, 23), Vector2(150, 19))
	UI.place(info, UI.panel(UI.CRIMSON, Color.TRANSPARENT, 3), Vector2(1, 24), Vector2(148.0 * f.hp / f.max, 17))
	if f.block > 0:
		UI.place(info, UI.panel(Color(0.45, 0.62, 0.7, 0.55), Color.TRANSPARENT, 3), Vector2(1, 24), Vector2(148, 17))
	UI.place(info, UI.label("%d/%d%s" % [f.hp, f.max, ("  +%d" % f.block) if f.block > 0 else ""], 12, UI.IVORY, true), Vector2(0, 22), Vector2(150, 20))
	UI.place(info, UI.icon("mask" if f.masked else "broken", 22), Vector2(-2, 43))
	if f.masked:
		UI.place(info, UI.panel(Color(0, 0, 0, 0.6), UI.INK, 3, 1), Vector2(24, 48), Vector2(86, 12))
		UI.place(info, UI.panel(UI.IVORY, Color.TRANSPARENT, 2), Vector2(25, 49), Vector2(84.0 * f.poise / maxf(1, f.poise_max), 10))
		var pl := UI.label(str(f.poise), 14, UI.IVORY, true)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		UI.place(info, pl, Vector2(116, 42), Vector2(40, 24))
	else:
		UI.place(info, UI.fit_label(UI.t("без личины", "unmasked"), 14, 126, UI.ROSE, true), Vector2(24, 42), Vector2(126, 24))
	var sts := [["ail", f.ail], ["weak", f.weak], ["str", f.str]].filter(func(st): return st[1] > 0)
	if not sts.is_empty():
		# afflictions as plain chips right above the name plate, centred
		var sx := 75.0 - sts.size() * 31.0 + 4
		for st in sts:
			UI.place(info, UI.panel(Color(0.03, 0.04, 0.05, 0.85), UI.GOLD_DARK, 10, 1), Vector2(sx - 4, -34), Vector2(58, 28))
			UI.place(info, UI.icon(st[0], 24), Vector2(sx, -32))
			var sl := _num(str(st[1]), 17, Color("b6e39a") if st[0] == "ail" else (UI.ROSE if st[0] == "weak" else UI.GOLD))
			sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			UI.place(info, sl, Vector2(sx + 26, -35), Vector2(30, 28))
			sx += 62
	# intent plate: icons and numbers; a tap explains them in words
	var parts := []
	if f.stun: parts.append(["hourglass", ""])
	elif f.stolen: parts.append(["steal", ""])
	else:
		for fx in f.intent:
			match fx[0]:
				"atk": parts.append(["atk", str(b.foe_atk(f, fx[1])) + (("×%d" % fx[2]) if fx.size() > 2 else "")])
				"block": parts.append(["shield", str(fx[1])])
				"str", "allstr": parts.append(["str", "+%d" % fx[1]])
				"weak", "frail": parts.append(["weak", ""])
				"junk": parts.append(["letter", ""])
				"remask": parts.append(["mask", ""])
				"flipyou": parts.append(["flip", ""])
				"pawn": parts.append(["chest", str(fx[1])])
				"summon": parts.append(["crew", ""])
				"heal": parts.append(["heart", "+%d" % fx[1]])
	var wsum := 26.0
	for pt in parts: wsum += 32 + (UI.bold.get_string_size(pt[1], HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(17)).x + 6 if pt[1] != "" else 2.0)
	var attack := parts.any(func(pt): return pt[0] == "atk")
	var plate := UI.oval()
	if attack: plate.modulate = Color(1.15, 0.86, 0.84)
	plate.mouse_filter = Control.MOUSE_FILTER_STOP
	UI.place(nd.intent, plate, Vector2(-wsum / 2, -10), Vector2(wsum, 48))
	plate.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not busy: _intent_bubble(i, plate))
	var px := -wsum / 2 + 14
	for pt in parts:
		var ic := UI.icon(pt[0], 30)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(nd.intent, ic, Vector2(px, -1))
		px += 32
		if pt[1] != "":
			var il := UI.label(pt[1], 17, UI.IVORY, true)
			il.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			il.mouse_filter = Control.MOUSE_FILTER_IGNORE
			UI.place(nd.intent, il, Vector2(px, -1), Vector2(90, 30))
			px += UI.bold.get_string_size(pt[1], HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(17)).x + 6
		else: px += 2

## A parchment bubble under the plate: what the guest will do on its turn, in words.
func _intent_bubble(i: int, plate: Control) -> void:
	var f: Dictionary = b.foes[i]
	var o: Control = main._overlay(0.35)
	var lines: Array = TX.intent_lines(b, f)
	var w := 380.0
	var rows_h := []
	var total := 56.0
	for ln in lines:
		var th: float = UI.regular.get_multiline_string_size(ln[1], HORIZONTAL_ALIGNMENT_LEFT, w - 84, UI.fs(15)).y * 1.1
		rows_h.append(maxf(34, th))
		total += maxf(34, th) + 8
	total += 26
	var gp: Vector2 = plate.global_position + Vector2(plate.size.x / 2, plate.size.y + 8)
	var x := clampf(gp.x - w / 2, 8, 540 - w - 8)
	var y := clampf(gp.y, UI.top + 8, H - total - 8)
	UI.place(o, UI.paper(), Vector2(x, y), Vector2(w, total))
	var tl := UI.fit_label(UI.t("%s в свой ход:", "%s on its turn:") % UI.name_of(f.def), 17, w - 48, UI.INK, true)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(o, tl, Vector2(x + 24, y + 20), Vector2(w - 48, 26))
	var ry := y + 56.0
	for k in lines.size():
		UI.place(o, UI.medal(false, 34), Vector2(x + 20, ry))
		UI.place(o, UI.icon(lines[k][0], 24), Vector2(x + 25, ry + 5))
		var l := UI.wrap_label(lines[k][1], 15, w - 84, UI.INK)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UI.place(o, l, Vector2(x + 64, ry), Vector2(w - 84, rows_h[k]))
		ry += rows_h[k] + 8

# ---------- whole screen ----------

func refresh() -> void:
	if foe_nodes.size() != b.foes.size(): _build_foes()
	for i in b.foes.size(): _refresh_foe(i)
	_refresh_strip()
	_refresh_hand()
	_refresh_bottom()
	_refresh_banner()
	_refresh_crew()
	_refresh_manners()
	_refresh_rule()
	_refresh_seek()
	if tut < 0 and not busy and b.result == "" and (b.comp >= 2 or b.hand.any(_counts_comp)):
		main.tip("comp", UI.t("Менять стороны выгодно: растёт Кураж. А можно держать роль: несколько карт одной стороны подряд растят Выдержку, и раз в ход третья такая карта стоит на 1 такт меньше.\n\nКураж или Выдержка – решать вам в каждый ход. Подробнее – в правилах, под шестерёнкой.",
			"Switching sides pays: Flair grows. Or stay in character: several cards on the same side in a row raise Composure, and once a turn the third such card costs 1 beat less.\n\nFlair or Composure – your call every turn. More in the rules, under the gear."))

func _counts_comp(c: Dictionary) -> bool:
	return "comp" in TX.keywords(D.side_of(c)) or (not D.cards[c.id].nf and "comp" in TX.keywords(D.other_side(c)))

func _refresh_crew() -> void:
	for ch in crew_layer.get_children(): ch.queue_free()
	for i in b.crew.size():
		var m: Dictionary = b.crew[i]
		var y: float = i * 66.0
		var medal := UI.medal(false, 60)
		medal.mouse_filter = Control.MOUSE_FILTER_STOP
		UI.place(crew_layer, medal, Vector2(0, y))
		var art := UI.image("crew/%s.png" % m.id, Vector2(44, 48))
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(crew_layer, art, Vector2(8, y + 5))
		var cnt := UI.medal(true, 24)
		cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(crew_layer, cnt, Vector2(40, y + 38))
		UI.place(crew_layer, UI.label(str(m.left), 13, UI.IVORY, true), Vector2(40, y + 39), Vector2(24, 22))
		medal.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				main.sheet(UI.name_of(D.crew[m.id]), [["hourglass", TX.crew_text(b, m)], ["crew", TX.gloss("crew")]], "crew/%s.png" % m.id))

## What lasts the whole duel: the Manners played, and the troupe's bonus. On the right edge, mirroring the troupe.
func _manners() -> Array:
	var out := []
	var pows: Dictionary = b.p.pow.duplicate()
	# «Stronger Strings» and the troupe Manners add up to the same thing: one emblem for both
	if b.p.crew_bonus > 0: pows["crew_plus"] = pows.get("crew_plus", 0) + b.p.crew_bonus
	for k in pows:
		if pows[k] > 0: out.append([TX.POWER_ICON.get(k, "seal_manner"), TX.power_text(k, pows[k]), pows[k] if TX.power_counts(k) else 0])
	return out

func _refresh_manners() -> void:
	for ch in manner_layer.get_children(): ch.queue_free()
	var list := _manners()
	if list.is_empty(): return
	const MAX := 5
	var shown := mini(list.size(), MAX)
	for i in shown:
		var y: float = i * 50.0
		var more := list.size() - MAX + 1 if i == MAX - 1 and list.size() > MAX else 0
		var medal := UI.medal(false, 46)
		medal.mouse_filter = Control.MOUSE_FILTER_STOP
		UI.place(manner_layer, medal, Vector2(0, y))
		if more > 0:
			UI.place(manner_layer, UI.label("+%d" % more, 17, UI.IVORY, true), Vector2(0, y + 10), Vector2(46, 26))
		else:
			var ic := UI.icon(list[i][0], 28)
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			UI.place(manner_layer, ic, Vector2(9, y + 9))
			# a small star says what kind of thing this is; the number is its strength
			var star := UI.icon("seal_manner", 16)
			star.mouse_filter = Control.MOUSE_FILTER_IGNORE
			UI.place(manner_layer, star, Vector2(-4, y - 2))
			if list[i][2] > 0:
				var cnt := UI.medal(true, 20)
				cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
				UI.place(manner_layer, cnt, Vector2(30, y + 28))
				UI.place(manner_layer, UI.label(str(list[i][2]), 11, UI.IVORY, true), Vector2(30, y + 28), Vector2(20, 19))
		medal.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: _manner_sheet())

func _manner_sheet() -> void:
	var rows := [["seal_manner", UI.t("[b]Манеры[/b] действуют с розыгрыша до конца боя. Сыгранная Манера уходит из колоды до следующего боя; одинаковые складываются.",
		"[b]Manners[/b] work from the moment they are played until the duel ends. A played Manner leaves the deck until the next duel; the same ones stack.")]]
	for m in _manners(): rows.append([m[0], m[1]])
	main.sheet(UI.t("До конца боя", "For the duel"), rows)

func _refresh_rule() -> void:
	for ch in rule_layer.get_children(): ch.queue_free()
	var texts := []
	for f in b.foes:
		var text := ""
		if f.alive and f.masked and f.def.has("rule"):
			text = TX.rule_text(f)
			if f.def.rule == "limit": text += UI.t(" Сыграно %d/%d.", " Played %d/%d.") % [b.played, b.play_limit()]
			if f.def.rule == "tax": text = UI.t("Пошлина: %s стоят на 1 такт больше.", "Toll: %s cost 1 more beat.") % (UI.t("Лица", "Faces") if f.tax == 1 else UI.t("Маски", "Masks"))
			if f.def.rule == "ward": text = UI.t("%s смотрит на %s: этот ход они бьют его вполовину.", "%s is watching %s: this turn they hit him for half.") % [UI.name_of(f.def), UI.t("Лица", "Faces") if f.ward == 1 else UI.t("Маски", "Masks")]
		if text != "": texts.append(text)
	# one parchment strip per guest with a house rule
	for i in mini(texts.size(), 2):
		UI.place(rule_layer, UI.paper(), Vector2(20, i * 58), Vector2(500, 54))
		var l := UI.wrap_label(texts[i], 14, 460, UI.INK)
		l.add_theme_font_override("font", UI.bold)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UI.place(rule_layer, l, Vector2(40, 4 + i * 58), Vector2(460, 46))

func _refresh_seek() -> void:
	for ch in seek_layer.get_children(): ch.queue_free()
	seek_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if b.pending.is_empty() or b.pending.kind != "seek": return
	seek_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.05, 0.07, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(seek_layer, dim, Vector2.ZERO, size)
	var opts: Array = b.pending.opts
	var k := 1.1 if opts.size() <= 3 else 0.84
	var w := Card.BASE.x * k
	var gap := 8.0
	var total := opts.size() * w + (opts.size() - 1) * gap
	var y := H * 0.36
	UI.place(seek_layer, UI.ribbon(), Vector2(70, y - 70), Vector2(400, 44))
	UI.place(seek_layer, UI.label(UI.t("Подтасовка: возьмите одну", "Stack: take one"), 18, UI.INK, true), Vector2(110, y - 64), Vector2(320, 30))
	for i in opts.size():
		var node := Card.make(opts[i], k, b)
		node.position = Vector2(270 - total / 2 + i * (w + gap), y)
		node.mouse_filter = Control.MOUSE_FILTER_STOP
		node.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not busy:
				came_from.append([opts[i], node.position + node.pivot_offset])
				_act(func(): b.pick(i)))
		seek_layer.add_child(node)
	var skip := UI.button(UI.t("Ничего не брать", "Take nothing"), func(): _act(func(): b.skip_pick()), "dark", 16)
	UI.place(seek_layer, skip, Vector2(170, y + Card.BASE.y * k + 24), Vector2(200, 44))

## The score board on the table: four brass-rimmed wells – health, guard, flair, beats.
## Every well is a button: a tap explains it in words, so the board itself carries only big icons and numbers.
const CELLS := {"hp": [8.0, 138.0], "guard": [150.0, 118.0], "flair": [272.0, 160.0], "beats": [436.0, 96.0]}

func _cell(id: String) -> Control:
	var c: Array = CELLS[id]
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(strip, root, Vector2(c[0], -4), Vector2(c[1], 72))
	UI.place(root, UI.panel(Color(0.03, 0.05, 0.06, 0.62), UI.GOLD_DARK, 9, 2), Vector2.ZERO, Vector2(c[1], 72))
	UI.place(root, UI.panel(Color.TRANSPARENT, Color(1, 0.9, 0.6, 0.10), 7, 1), Vector2(3, 3), Vector2(c[1] - 6, 66))
	# a small name tab on the upper rim, so a glance tells what the well holds
	var cap: String = {"hp": UI.t("здоровье", "health"), "guard": UI.t("защита", "guard"), "flair": UI.t("кураж · выдержка", "flair · composure"), "beats": UI.t("такты", "beats")}[id]
	var cw: float = UI.regular.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(10)).x + 14
	UI.place(root, UI.panel(Color(0.06, 0.05, 0.04), UI.GOLD_DARK, 6, 1), Vector2((c[1] - cw) / 2, -8), Vector2(cw, 15))
	var cl := UI.label(cap, 10, UI.GOLD)
	UI.place(root, cl, Vector2((c[1] - cw) / 2, -9), Vector2(cw, 16))
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	var clear := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus"]: btn.add_theme_stylebox_override(st, clear)
	btn.pressed.connect(func():
		if busy: return
		root.pivot_offset = root.size / 2
		var tw := root.create_tween()
		tw.tween_property(root, "scale", Vector2(0.94, 0.94), 0.05)
		tw.tween_property(root, "scale", Vector2.ONE, 0.08)
		_cell_info(id))
	root.set_meta("btn", btn)
	return root

func _num(text: String, fs: int, color: Color) -> Label:
	var l := UI.label(text, fs, color, true)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.04))
	l.add_theme_constant_override("outline_size", 5)
	return l

func _refresh_strip() -> void:
	for ch in strip.get_children(): ch.queue_free()
	var p: Dictionary = b.p
	UI.place(strip, UI.board(), Vector2(2, -12), Vector2(536, 90))
	var dimc := Color(1, 1, 1, 0.42)
	# health: a crimson seal with the heart and the count; own afflictions as small emblems below
	var hp := _cell("hp")
	UI.place(hp, UI.medal(true, 46), Vector2(6, 9))
	UI.place(hp, UI.icon("heart", 30), Vector2(14, 17))
	var hl := _num(str(maxi(0, shown_hp)), 28, UI.IVORY if shown_hp > p.max / 3 else Color("ff9a8f"))
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(hp, hl, Vector2(56, 6), Vector2(50, 38))
	var hm := UI.label("/%d" % p.max, 13, UI.PAPER, true)
	hm.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(hp, hm, Vector2(56 + UI.bold.get_string_size(str(maxi(0, shown_hp)), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(28)).x, 18), Vector2(44, 22))
	var sx := 0.0
	for st in [["weak", p.weak], ["weak", p.frail], ["str", p.str]]:
		if st[1] <= 0: continue
		UI.place(hp, UI.icon(st[0], 18), Vector2(58 + sx, 47))
		var sl := UI.label(str(st[1]), 12, UI.ROSE if st[0] != "str" else UI.GOLD, true)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		UI.place(hp, sl, Vector2(77 + sx, 45), Vector2(18, 20))
		sx += 28
	hp.add_child(hp.get_meta("btn"))
	hp.get_meta("btn").size = hp.size
	# guard, and in plain sight what the coming blow will cost you
	var gd := _cell("guard")
	UI.place(gd, UI.icon("shield", 30), Vector2(14, 7))
	var bl := _num(str(p.block), 28, UI.IVORY if p.block > 0 else dimc)
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(gd, bl, Vector2(54, 4), Vector2(60, 36))
	var inc: int = b.incoming()
	var net: int = maxi(0, inc - p.block)
	var line := ""
	var lc := UI.GREEN
	if inc <= 0: line = UI.t("не бьют", "no blow")
	elif net <= 0: line = UI.t("✓ отражено", "✓ all held")
	else: lc = Color("ff9a8f")
	if line != "":
		UI.place(gd, UI.label(line, 13, lc, true), Vector2(4, 44), Vector2(110, 22))
	else:
		# the blow and what gets through: ⚔ 6 → 💔 −1
		UI.place(gd, UI.icon("atk", 17), Vector2(6, 47))
		var il := UI.label(str(inc), 14, UI.IVORY, true)
		il.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		UI.place(gd, il, Vector2(24, 44), Vector2(28, 22))
		var aw: float = UI.bold.get_string_size(str(inc), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(14)).x
		UI.place(gd, UI.label("→", 13, UI.PAPER, true), Vector2(26 + aw, 44), Vector2(16, 22))
		UI.place(gd, UI.icon("hurt", 17), Vector2(44 + aw, 47))
		var nl := UI.label("−%d" % net, 15, lc, true)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		UI.place(gd, nl, Vector2(62 + aw, 43), Vector2(50, 24))
	gd.add_child(gd.get_meta("btn"))
	gd.get_meta("btn").size = gd.size
	# flair and composure side by side, equally loud; the multiplier is a small note under the flame
	var fl := _cell("flair")
	var cour: int = p.cour
	var fpx := 30.0 + mini(cour, 6) * 2.0
	var flame := UI.icon("cour", fpx)
	flame.modulate = Color(1, 1, 1, 1.0 if cour > 0 else 0.45)
	UI.place(fl, flame, Vector2(24 - fpx / 2, 25 - fpx / 2))
	flame.name = "flame"
	var cn1 := _num(str(cour), 26, UI.GOLD if cour > 0 else dimc)
	cn1.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(fl, cn1, Vector2(42, 5), Vector2(36, 36))
	var ml := UI.label("×%.2f" % b.mult(), 12, UI.GOLD if cour > 0 else dimc, true)
	UI.place(fl, ml, Vector2(4, 44), Vector2(74, 20))
	UI.place(fl, UI.panel(Color(UI.GOLD_DARK, 0.6), Color.TRANSPARENT, 1), Vector2(80, 10), Vector2(1, 52))
	var ci := UI.icon("comp", 30)
	ci.modulate = Color(1, 1, 1, 1.0 if b.comp > 0 else 0.4)
	UI.place(fl, ci, Vector2(92, 10))
	var cn := _num(str(b.comp), 26, UI.IVORY if b.comp > 0 else dimc)
	cn.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(fl, cn, Vector2(120, 5), Vector2(36, 36))
	var cmp := UI.label(UI.t("−1 такт", "−1 beat") if b.comp >= 2 and b.last_side != -1 and not b.steady_done else "", 11, UI.GREEN, true)
	UI.place(fl, cmp, Vector2(82, 44), Vector2(76, 20))
	# which side keeps the streak: a small seal on the divider, light for Mask, dark for Face
	if b.last_side != -1:
		var want_face: bool = b.last_side == 0
		UI.place(fl, UI.medal(want_face, 18), Vector2(72, 46))
		UI.place(fl, UI.icon("flip", 14), Vector2(74, 48))
	fl.add_child(fl.get_meta("btn"))
	fl.get_meta("btn").size = fl.size
	# beats: the metronome and one brass stud per beat
	var bt := _cell("beats")
	UI.place(bt, UI.icon("beat", 34), Vector2(6, 6))
	var el := _num(str(p.energy), 30, UI.IVORY if p.energy > 0 else dimc)
	UI.place(bt, el, Vector2(40, 0), Vector2(52, 42))
	var studs := maxi(3, p.energy)
	var sw := minf(16.0, 84.0 / studs)
	for k in studs:
		var on: bool = k < p.energy
		var stud := UI.panel(UI.GOLD if on else Color(0, 0, 0, 0.5), UI.GOLD_DARK, 6, 1)
		UI.place(bt, stud, Vector2(48 - studs * sw / 2 + k * sw + 2, 50), Vector2(sw - 4, sw - 4))
	bt.add_child(bt.get_meta("btn"))
	bt.get_meta("btn").size = bt.size

func _cell_info(id: String) -> void:
	var p: Dictionary = b.p
	match id:
		"hp":
			var rows := [["heart", UI.t("[b]Здоровье %d из %d.[/b] Кончится – бал для вас окончен. Между боями оно не восстанавливается само: лечат балкон, лавка и некоторые карты.", "[b]Health %d of %d.[/b] When it runs out the ball is over for you. It does not refill between duels by itself: the balcony, the shop and some cards heal.") % [p.hp, p.max]]]
			if p.weak > 0: rows.append(["weak", "%s %d. %s" % [TX.gloss_name("weak"), p.weak, TX.gloss_body("weak")]])
			if p.frail > 0: rows.append(["weak", "%s %d. %s" % [TX.gloss_name("frail"), p.frail, TX.gloss_body("frail")]])
			if p.str > 0: rows.append(["str", "%s %d. %s" % [TX.gloss_name("str"), p.str, TX.gloss_body("str")]])
			main.sheet(UI.t("Здоровье", "Health"), rows)
		"guard":
			var inc: int = b.incoming()
			var rows2 := [["shield", UI.t("[b]Защита %d.[/b] ", "[b]Guard %d.[/b] ") % p.block + TX.gloss_body("block")]]
			if inc > 0: rows2.append(["atk", UI.t("[b]Гости ударят на %d[/b], когда вы закончите ход. Пройдёт сквозь защиту: [b]%d[/b].", "[b]The guests will hit for %d[/b] when you end the turn. Through your guard: [b]%d[/b].") % [inc, maxi(0, inc - p.block)]])
			else: rows2.append(["atk", UI.t("В этот ход гости не бьют.", "No guest strikes this turn.")])
			main.sheet(UI.t("Защита и удар", "Guard and the blow"), rows2)
		"flair":
			var rows3 := [["cour", UI.t("[b]Кураж %d, множитель ×%.2f.[/b] ", "[b]Flair %d, multiplier ×%.2f.[/b] ") % [p.cour, b.mult()] + TX.gloss_body("cour")],
				["comp", UI.t("[b]Выдержка %d.[/b] ", "[b]Composure %d.[/b] ") % b.comp + TX.gloss_body("comp")]]
			if b.last_side != -1:
				var same := UI.t("Маска", "Mask") if b.last_side == 0 else UI.t("Лицо", "Face")
				var other := UI.t("Лицо", "Face") if b.last_side == 0 else UI.t("Маска", "Mask")
				rows3.append(["flip", UI.t("[b]Сейчас:[/b] сыграете %s – растёт Выдержка, сыграете %s – растёт Кураж.", "[b]Right now:[/b] play a %s and Composure grows, play a %s and Flair grows.") % [same, other]])
			main.sheet(UI.t("Кураж и Выдержка", "Flair and Composure"), rows3)
		"beats":
			main.sheet(UI.t("Такты", "Beats"), [["beat", UI.t("[b]Тактов: %d.[/b] Каждая карта стоит тактов – цифра в кружке в её углу. В начале каждого хода их снова 3; лишние сгорают.", "[b]Beats: %d.[/b] Every card costs beats – the number in its corner circle. Each turn starts with 3 again; leftovers burn out.") % p.energy]])

func _refresh_banner() -> void:
	for ch in banner.get_children(): ch.queue_free()
	var text := ""
	var btn: Button = null
	if not b.pending.is_empty() and b.pending.kind == "seek": return
	if not b.pending.is_empty():
		text = UI.t("Выберите карту, чтобы перевернуть", "Choose a card to flip")
		btn = UI.button(UI.t("Не надо", "Skip"), func(): _act(func(): b.skip_pick()), "dark", 15)
	elif target_i >= 0:
		text = UI.t("Выберите, кого ударить", "Choose a target")
		btn = UI.button(UI.t("Отмена", "Cancel"), func(): _clear_target(), "dark", 15)
	if text == "": return
	var pp := UI.paper()
	pp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(banner, pp, Vector2(14, -8), Vector2(512, 46))
	var l := UI.label(text, 16, UI.INK, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(banner, l, Vector2(34, 2), Vector2(340, 26))
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	UI.place(banner, btn, Vector2(400, -2), Vector2(112, 34))

func _hand_slot(i: int, n: int) -> Array:
	var w := Card.BASE.x * HAND_K
	var h := Card.BASE.y * HAND_K
	var step := minf(w + 4, (516.0 - w) / maxf(1, n - 1))
	var x0 := 270.0 - ((n - 1) * step + w) / 2
	var mid := (n - 1) / 2.0
	var off := i - mid
	return [Vector2(x0 + i * step, H - 64 - h + off * off * 2.2), off * 0.03]

## The hand is drawn anew, but a card that was already in it glides from where it lay to its new place
## (and turns over if its side changed); a new card is dealt from its pile; a card gone from the hand flies to its pile.
func _refresh_hand() -> void:
	_unlift()
	var was := []
	for ch in hand_layer.get_children():
		if ch.is_queued_for_deletion(): continue
		if ch.has_meta("card"): was.append(ch)
		else: ch.queue_free()
	var dealt := 0
	var n: int = b.hand.size()
	for i in n:
		var c: Dictionary = b.hand[i]
		var slot := _hand_slot(i, n)
		# a card lying under its neighbour shows only a strip: there the numbers are drawn as emblems
		var strip := 0.0
		if i < n - 1 and i != target_i:
			var gap: float = _hand_slot(i + 1, n)[0].x - slot[0].x
			if gap < Card.BASE.x * HAND_K * 0.8: strip = gap
		var node := Card.make(c, HAND_K, b, -1, strip)
		node.add_peek()
		node.position = slot[0]
		node.rotation = slot[1]
		if not b.can_play(c) and b.pending.is_empty(): node.modulate = Color(0.6, 0.6, 0.64)
		if i == target_i:
			node.position.y -= 34
			node.modulate = Color(1.15, 1.1, 0.95)
		node.mouse_filter = Control.MOUSE_FILTER_STOP
		node.gui_input.connect(_card_input.bind(i, node))
		if not OS.has_feature("mobile"):
			node.mouse_entered.connect(func(): if drag.is_empty() and not busy: _lift(i, node))
			node.mouse_exited.connect(func(): if lift_i == i and drag.is_empty(): _unlift())
		node.set_meta("card", c)
		node.set_meta("face", c.face)
		hand_layer.add_child(node)
		var old: Control = null
		for o in was:
			if is_same(o.get_meta("card"), c):
				old = o
				break
		if old == null:
			_deal(node, dealt)
			dealt += 1
			continue
		was.erase(old)
		var home := node.position
		var rot := node.rotation
		if old.position.distance_to(home) > 0.5 or absf(old.rotation - rot) > 0.002 or old.scale != Vector2.ONE:
			node.position = old.position
			node.rotation = old.rotation
			node.scale = old.scale
			var tw := node.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(node, "position", home, 0.22)
			tw.tween_property(node, "rotation", rot, 0.22)
			tw.tween_property(node, "scale", Vector2.ONE, 0.22)
		if old.get_meta("face") != c.face: _turn_over(node, old)
		else: old.queue_free()
	for o in was: _send(o, _pile_of(o.get_meta("card")))
	var now := Time.get_ticks_msec() / 1000.0
	hand_settle = maxf(hand_settle, now + (dealt * 0.07 + 0.3 if dealt > 0 else 0.22))

## Where a pile lies on the screen: the middle of its well under the table.
func _pile(which: String) -> Vector2:
	return Vector2({"deck": 62.0, "discard": 172.0, "sleeve": 287.0}[which], H - 30)

## The pile a card that left the hand went to; "" when it left the duel (a Manner, a spent copy).
func _pile_of(c: Dictionary) -> String:
	if b.gone.any(func(x): return is_same(x, c)): return ""
	if b.sleeve.any(func(x): return is_same(x, c)): return "sleeve"
	if b.draw_pile.any(func(x): return is_same(x, c)): return "deck"
	return "discard"

## Where a card coming into the hand starts: a spot an event left for it, the sleeve, or the deck.
func _origin(c: Dictionary) -> Vector2:
	for h in came_from:
		if is_same(h[0], c): return h[1]
	if pre_sleeve.any(func(x): return is_same(x, c)): return _pile("sleeve")
	return _pile("deck")

## A new card in the hand: it rises out of its pile small and tilted and opens out into its place, one after another.
func _deal(node: Control, k: int) -> void:
	var home := node.position
	var rot := node.rotation
	var a := node.modulate.a
	node.position = _origin(node.get_meta("card")) - node.pivot_offset
	node.scale = Vector2(0.3, 0.3)
	node.rotation = -0.45
	node.modulate.a = 0.0
	var d := k * 0.07
	var tw := node.create_tween().set_parallel()
	tw.tween_callback(main.sfx.bind("deal")).set_delay(d)
	tw.tween_property(node, "modulate:a", a, 0.08).set_delay(d)
	tw.tween_property(node, "position", home, 0.32).set_delay(d).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "scale", Vector2.ONE, 0.34).set_delay(d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "rotation", rot, 0.32).set_delay(d).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## A card turned over where it lies: the old side narrows to an edge, the new one opens out of it.
func _turn_over(node: Control, old: Control) -> void:
	old.reparent(fx_layer)
	old.mouse_filter = Control.MOUSE_FILTER_IGNORE
	old.position = node.position
	old.rotation = node.rotation
	var to := old.create_tween()
	to.tween_property(old, "scale:x", 0.0, 0.09).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	to.tween_callback(old.queue_free)
	node.scale.x = 0.0
	var tn := node.create_tween()
	tn.tween_interval(0.09)
	tn.tween_property(node, "scale:x", 1.0, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

## A card leaving the table: it shrinks into the well of its pile and fades there, or rises and fades when it leaves the duel.
func _send(node: Control, to: String, delay := 0.0, dur := 0.3) -> void:
	if node.get_parent() != fx_layer: node.reparent(fx_layer)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := node.create_tween()
	if delay > 0: tw.tween_interval(delay)
	if to == "":
		tw.tween_property(node, "position:y", node.position.y - 70, dur).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(node, "modulate:a", 0.0, dur)
	else:
		tw.tween_property(node, "position", _pile(to) - node.pivot_offset, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.parallel().tween_property(node, "scale", Vector2(0.26, 0.26), dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(node, "rotation", randf_range(-0.3, 0.3), dur)
		tw.parallel().tween_property(node, "modulate:a", 0.0, dur * 0.35).set_delay(dur * 0.65)
	tw.tween_callback(node.queue_free)

## The card in the hand that shows this card, if it is still there.
func _hand_node(c: Dictionary) -> Control:
	for ch in hand_layer.get_children():
		if not ch.is_queued_for_deletion() and ch.has_meta("card") and is_same(ch.get_meta("card"), c): return ch
	return null

## A small card back, for the cards that move between the piles unseen.
func _back(k: float) -> Control:
	var r := Control.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size = Card.BASE * k
	r.pivot_offset = r.size / 2
	var f := UI.image("ui/card_face.png", r.size)
	f.stretch_mode = TextureRect.STRETCH_SCALE
	r.add_child(f)
	var px := 70.0 * k
	UI.place(r, UI.icon("seal_mask", px), (r.size - Vector2(px, px)) / 2)
	return r

## The discard shuffled back into the deck: a handful of backs arc from one well to the other.
func _shuffle_fx() -> void:
	main.sfx("shuffle")
	var from := _pile("discard")
	var to := _pile("deck")
	for k in 7:
		var bk := _back(0.3)
		fx_layer.add_child(bk)
		bk.position = from - bk.size / 2
		bk.rotation = randf_range(-0.3, 0.3)
		bk.modulate.a = 0.0
		var lift := randf_range(50, 80)
		var tw := bk.create_tween()
		tw.tween_interval(k * 0.04)
		tw.tween_property(bk, "modulate:a", 1.0, 0.04)
		tw.tween_method(func(t: float):
			bk.position = from.lerp(to, t) - bk.size / 2 + Vector2(0, -sin(t * PI) * lift)
			bk.rotation = lerpf(-0.3, 0.3, t), 0.0, 1.0, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(bk, "modulate:a", 0.0, 0.06)
		tw.tween_callback(bk.queue_free)
	await _wait(0.42)

func _refresh_bottom() -> void:
	for ch in bottom.get_children(): ch.queue_free()
	# three counters in dark wells, each with its name on the rim: what is left to draw, the discard, the sleeve
	_well(Vector2(10, 6), 104, "deck", str(b.draw_pile.size()), UI.t("колода", "to draw"), func(): main.card_list(UI.t("Колода: что ещё придёт", "Draw pile: what is still to come"), b.draw_pile, true))
	_well(Vector2(120, 6), 104, "discard", str(b.discard.size()), UI.t("сброс", "discard"), func(): main.card_list(UI.t("Сброс: карты лежат уже перевёрнутыми", "Discard: cards already lie flipped"), b.discard, false))
	_well(Vector2(230, 6), 114, "sleeve", "%d/%d" % [b.sleeve.size(), b.sleeve_cap()], UI.t("рукав", "sleeve"), func():
		if b.sleeve.is_empty() and b.sleeve_cap() > 1: main.note(UI.t("[b]Рукав.[/b] За ход в него можно спрятать несколько карт из руки, сейчас мест: %d. Они вернутся в начале следующего хода.", "[b]Sleeve.[/b] You may tuck several cards from your hand each turn, places now: %d. They come back at the start of your next turn.") % b.sleeve_cap())
		elif b.sleeve.is_empty(): main.note(UI.t("[b]Рукав.[/b] Раз в ход одну карту из руки можно спрятать в рукав: она вернётся в начале следующего хода.", "[b]Sleeve.[/b] Once a turn you may tuck one card from your hand into your sleeve: it comes back at the start of your next turn."))
		else: main.card_list(UI.t("В рукаве", "In your sleeve"), b.sleeve, false))
	var end_b := UI.button(UI.t("Конец хода", "End turn"), func(): _act(func(): b.end_turn()), "rose", 19)
	end_b.disabled = not b.pending.is_empty()
	UI.place(bottom, end_b, Vector2(352, 4), Vector2(178, 48))

## A counter in a dark wooden well: an emblem, a number and its name on the rim; a tap opens what it counts.
func _well(pos: Vector2, w: float, icon: String, value: String, cap: String, cb: Callable) -> void:
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	var clear := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus"]: btn.add_theme_stylebox_override(st, clear)
	UI.place(bottom, btn, pos, Vector2(w, 44))
	if UI.tex("ui/well.png") != null: UI.place(btn, UI.nine("ui/well.png", 20, 20, 20, 20), Vector2.ZERO, Vector2(w, 44))
	else: UI.place(btn, UI.panel(Color(0.05, 0.04, 0.03, 0.85), UI.GOLD_DARK, 8, 2), Vector2.ZERO, Vector2(w, 44))
	UI.place(btn, UI.icon(icon, 28), Vector2(10, 8))
	var vl := UI.label(value, 19, UI.IVORY, true)
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(btn, vl, Vector2(46, 4), Vector2(w - 50, 36))
	var cw: float = UI.regular.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(10)).x + 14
	UI.place(btn, UI.panel(Color(0.06, 0.05, 0.04), UI.GOLD_DARK, 6, 1), Vector2((w - cw) / 2, -8), Vector2(cw, 15))
	UI.place(btn, UI.label(cap, 10, UI.GOLD), Vector2((w - cw) / 2, -9), Vector2(cw, 16))
	for ch in btn.get_children(): ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.pressed.connect(cb)
	# a pile that grew or shrank gives a small bump, as the cards land in it
	if well_n.has(icon) and well_n[icon] != value:
		btn.pivot_offset = Vector2(w, 44) / 2
		var tw := btn.create_tween()
		tw.tween_property(btn, "scale", Vector2(1.12, 1.12), 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	well_n[icon] = value

# ---------- cards in hand ----------

func _card_input(e: InputEvent, i: int, node: Control) -> void:
	if busy: return
	# events keep coming to the card that was pressed (src); the card being shown or dragged may change (i)
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			press_n += 1
			var n := press_n
			drag = {"src": i, "i": i, "node": node, "start": e.global_position, "moved": false, "home": node.position, "held": false}
			# hold the finger on a card: it rises above the hand at full size
			get_tree().create_timer(0.3).timeout.connect(func():
				if press_n == n and not drag.is_empty() and drag.src == i and not drag.moved and not busy:
					drag.held = true
					_lift(i, node))
		elif not drag.is_empty() and drag.src == i:
			var d := drag
			drag = {}
			_ring(-1)
			if d.moved: _drop(d, e.global_position)
			elif d.held: _unlift()
			else: _tap_card(i)
	elif e is InputEventMouseMotion and not drag.is_empty() and drag.src == i:
		var gp: Vector2 = e.global_position
		if drag.held and not drag.moved:
			# holding: sliding along the hand leafs through the cards, pulling up takes the shown card to play
			if drag.start.y - gp.y > 90 and b.pending.is_empty() and lift_i >= 0:
				var k: int = lift_i
				var hn: Control = hand_layer.get_child(k)
				_unlift()
				drag.i = k
				drag.node = hn
				drag.home = hn.position
				drag.start = Vector2(hn.global_position.x + hn.size.x / 2, gp.y)
				drag.moved = true
				hn.rotation = 0
				hn.z_index = 50
			else:
				var k2 := _hand_at(gp.x)
				if k2 >= 0 and k2 != lift_i: _lift(k2, hand_layer.get_child(k2))
				return
		if not drag.moved and gp.distance_to(drag.start) > 14 and b.pending.is_empty():
			drag.moved = true
			_unlift()
			node.rotation = 0
			node.z_index = 50
		if drag.moved:
			var dn: Control = drag.node
			dn.position = drag.home + (gp - drag.start)
			var s := D.side_of(b.hand[drag.i])
			_ring(_nearest(gp.x) if gp.y < table_y and s.target == "foe" else -1)

## The card of the hand lying on top at this x.
func _hand_at(x: float) -> int:
	var n: int = b.hand.size()
	var best := -1
	for j in n:
		if _hand_slot(j, n)[0].x <= x: best = j
	return maxi(0, best) if n > 0 else -1

func _ring(i: int) -> void:
	for k in foe_nodes.size(): foe_nodes[k].ring.visible = k == i

func _nearest(x: float) -> int:
	var best := -1
	var bd := 1e9
	for k in foe_nodes.size():
		if not b.foes[k].alive: continue
		var d := absf(foe_nodes[k].x - x)
		if d < bd:
			bd = d
			best = k
	return best

func _drop(d: Dictionary, pos: Vector2) -> void:
	var c: Dictionary = b.hand[d.i]
	if pos.y < table_y + 30 and b.can_play(c):
		var t := _nearest(pos.x)
		_clear_target(false)
		_act(func(): b.play(d.i, t))
	else:
		if pos.y < table_y + 30: say(UI.t("На это не хватит тактов.", "Not enough beats for that."))
		refresh()

## The card under the finger (or the mouse) shown whole and large above the hand, with its other side's tab.
func _lift(i: int, node: Control) -> void:
	if i >= b.hand.size() or not is_instance_valid(node): return
	_unlift()
	lift_i = i
	var k := 1.55 if H < 1100 else 1.9
	var big := Card.make(b.hand[i], k, b)
	big.add_peek()
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w := Card.BASE.x * k
	var h := Card.BASE.y * k
	var cx: float = node.position.x + node.size.x / 2
	big.position = Vector2(clampf(cx - w / 2, 6, 534 - w), H - 60 - h)
	big.pivot_offset = Vector2(w / 2, h)
	if not b.can_play(b.hand[i]) and b.pending.is_empty(): big.modulate = Color(0.78, 0.78, 0.8)
	fx_layer.add_child(big)
	lift_node = big
	node.modulate.a = 0.0
	lift_src = node
	var tw := big.create_tween()
	tw.tween_property(big, "scale", Vector2.ONE, 0.12).from(Vector2(0.72, 0.72)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _unlift() -> void:
	if is_instance_valid(lift_node): lift_node.queue_free()
	if is_instance_valid(lift_src): lift_src.modulate.a = 1.0
	lift_node = null
	lift_src = null
	lift_i = -1

func _tap_card(i: int) -> void:
	_unlift()
	if not b.pending.is_empty():
		_act(func(): b.pick(i))
		return
	_clear_target(false)
	var c: Dictionary = b.hand[i]
	var s := D.side_of(c)
	var acts := []
	var need_target: bool = s.target == "foe" and b.alive().size() > 1
	acts.append([UI.t("Сыграть", "Play"), func():
		if need_target:
			target_i = i
			refresh()
		else: _act(func(): b.play(i, -1)), b.can_play(c), "gold"])
	if not D.cards[c.id].nf:
		acts.append([UI.t("Перевернуть", "Flip") + (" (%d)" % b.flips_left), func(): _act(func(): b.free_flip(i)), b.flips_left > 0, "dark"])
	acts.append([UI.t("В рукав", "To sleeve"), func(): _act(func(): b.tuck(i)), b.tucks_left > 0 and b.sleeve.size() < b.sleeve_cap(), "dark"])
	main.zoom(c, b, acts)

func _clear_target(redraw := true) -> void:
	target_i = -1
	_ring(-1)
	if redraw: refresh()

# ---------- the first lesson ----------
# Steps in the order they come: 0 guests, 2 two sides, 3 beats, 4 play a card, 5 discard, 6 play the other side,
# 7 flair, 8 the blow and guard, 11 end the turn, 9 tuck a card into the sleeve, 10 help. -1 = no lesson.
# Step 1, health and poise, waits for the first hit on a guest's poise and then returns to the step it interrupted.

var tut := -1
var tut_node: Control
var tut_resume := -1

func tutor_start() -> void:
	tut = 0
	_tutor()

func tutor_end() -> void:
	tut = -1
	if is_instance_valid(tut_node): tut_node.queue_free()
	main.Meta.d.lesson = true
	main.Meta.save()

func _tut_next(step: int) -> void:
	tut = step
	_tutor()

func _side_name(sd: int, acc := false) -> String:
	if sd == 1: return UI.t("Лицо", "a Face")
	return UI.t("Маску" if acc else "Маска", "a Mask")

func _hand_rect() -> Rect2:
	var h := Card.BASE.y * HAND_K
	return Rect2(4, H - 64 - h - 12, 532, h + 16)

func _foes_rect() -> Rect2:
	var l := 540.0
	var r := 0.0
	var top := H
	for nd in foe_nodes:
		if nd.gone or nd.x < 0: continue
		l = minf(l, nd.x - nd.w / 2)
		r = maxf(r, nd.x + nd.w / 2)
		top = minf(top, H * 0.565 - nd.h - 50)
	return Rect2(maxf(4, l - 10), top, minf(532, r - l + 20), H * 0.565 + 52 - top)

func _info_rect() -> Rect2:
	var i: int = b.first_alive()
	var nd: Dictionary = foe_nodes[maxi(0, i)]
	return Rect2(nd.x - 82, H * 0.565 - 48, 164, 98)

func _tutor() -> void:
	if is_instance_valid(tut_node): tut_node.queue_free()
	if tut < 0 or done: return
	var skip := tutor_end
	match tut:
		0: tut_node = main.coach(_foes_rect(), UI.t("Это гости бала. Табличка над головой – что гость сделает, когда вы закончите ход. Значки непонятны? Нажмите на табличку – там написано словами.", "These are the guests of the ball. The plate above each head shows what the guest will do when you end your turn. Icons unclear? Tap the plate – it is spelled out in words."), "tap", _tut_next.bind(2), skip)
		1: tut_node = main.coach(_info_rect(), UI.t("Видите, светлая полоса под здоровьем стала короче? Это спесь гостя. Пока она есть, гость держит личину. Собьёте её до нуля – личина слетит: гость пропустит ход, а урон по нему вырастет в полтора раза. Лучше всего спесь сбивают Лица.", "See the pale bar under the health get shorter? That is the guest's Poise. While it holds, the guest keeps the guise. Break it to zero and the guise flies off: the guest loses a turn and takes half as much damage again. Faces break Poise best."), "tap", _tut_next.bind(tut_resume), skip)
		2: tut_node = main.coach(_hand_rect(), UI.t("Это ваши карты. У каждой две стороны: светлая – Маска, тёмная – Лицо. Играется та, что сверху. Маска надёжнее, Лицо резче.", "These are your cards. Each has two sides: the light one is a Mask, the dark one a Face. The side on top is the one that plays. A Mask is steadier, a Face is sharper."), "tap", _tut_next.bind(3), skip)
		3: tut_node = main.coach(Rect2(436, table_y + 10, 96, 72), UI.t("Цифра в кружке на карте – её цена в тактах. Каждый ход у вас 3 такта.", "The number in the circle on a card is its cost in beats. Every turn you have 3 beats."), "tap", _tut_next.bind(4), skip)
		4: tut_node = main.coach(_hand_rect(), UI.t("Сыграйте карту: перетащите её на гостя или нажмите на неё и выберите «Сыграть».", "Play a card: drag it onto a guest, or tap it and choose «Play»."), "do", Callable(), skip)
		5: tut_node = main.coach(Rect2(120, H - 52, 104, 44), UI.t("Сыгранная карта легла в сброс – уже перевёрнутой. Когда колода кончится, сброс перемешается, и эта карта придёт другой стороной.", "The card you played went to the discard, already flipped. When the deck runs out the discard is shuffled in, and this card comes back on its other side."), "tap", _tut_next.bind(6), skip)
		6:
			var want: int = 1 - b.last_side
			var ready: bool = b.hand.any(func(c): return b.side_played(c) == want and b.can_play(c))
			var any_play: bool = b.hand.any(func(c): return b.can_play(c))
			if not any_play:
				_tut_next(8)
				return
			var text: String
			if ready: text = UI.t("Теперь сыграйте %s: смена стороны даёт Кураж.", "Now play %s: changing sides gives Flair.") % _side_name(want, true)
			elif b.flips_left > 0: text = UI.t("Нужно %s, а в руке таких нет. Нажмите на карту и выберите «Перевернуть» – раз в ход это даром. Потом сыграйте её.", "You need %s and there is none in hand. Tap a card and choose «Flip» – once a turn it is free. Then play it.") % _side_name(want)
			else:
				_tut_next(8)
				return
			tut_node = main.coach(_hand_rect(), text, "do", Callable(), skip)
		7: tut_node = main.coach(Rect2(272, table_y + 10, 160, 72), UI.t("Кураж! Все числа на картах выросли на четверть, и каждая новая смена стороны добавит ещё. В конце хода Кураж сгорает – чередуйте, пока есть такты.", "Flair! Every number on your cards grew by a quarter, and each new change of side adds more. Flair burns out at the end of the turn – keep alternating while you have beats."), "tap", _tut_next.bind(8), skip)
		8: tut_node = main.coach(Rect2(150, table_y + 10, 118, 72), UI.t("Здесь ваша защита, а под щитом – сколько ударят гости и сколько пройдёт сквозь защиту. Защиту дают карты; к следующему ходу она сгорает. Любую ячейку табло можно нажать – она объяснит себя.", "This is your guard, and under the shield: how hard the guests will hit and how much gets through. Cards give guard; it is gone by your next turn. Tap any well of the board and it explains itself."), "tap", _tut_next.bind(11), skip)
		11: tut_node = main.coach(Rect2(352, H - 54, 178, 48), UI.t("Когда такты кончатся или играть нечем – нажмите «Конец хода».", "When the beats run out or nothing is left to play, press «End turn»."), "do", Callable(), skip)
		9: tut_node = main.coach(_hand_rect(), UI.t("Новый ход – новые карты и снова 3 такта. Ещё приём: спрячьте любую карту в рукав – нажмите на неё и выберите «В рукав». Она дождётся следующего хода.", "A new turn: new cards and 3 beats again. One more trick: tuck any card into your sleeve – tap it and choose «To sleeve». It waits for your next turn."), "do", Callable(), skip)
		10:
			var kept := UI.t("Карта ждёт вас в рукаве. ", "The card waits in your sleeve. ") if not b.sleeve.is_empty() else ""
			tut_node = main.coach(Rect2(368, UI.top + 5, 36, 34), kept + UI.t("Нажмите на гостя – узнаете, что он задумал. Шестерёнка вверху – настройки и правила. Дальше – сами. Удачного бала!", "Tap a guest to learn what it is plotting. The gear up top holds the settings and the rules. The rest is yours. Enjoy the ball!"), "tap", tutor_end, Callable())

const POISE_TIP := ["Светлая полоса под здоровьем гостя – его спесь. Пока она есть, гость держит личину. Собьёте её до нуля – личина слетит: гость пропустит ход, а урон по нему вырастет в полтора раза. Лучше всего спесь сбивают Лица.",
	"The pale bar under a guest's health is its Poise. While it holds, the guest keeps the guise. Break it to zero and the guise flies off: the guest loses a turn and takes half as much damage again. Faces break Poise best."]

## Moves the lesson on after an action, and explains things the first time they happen.
func _after_events(evs: Array) -> void:
	var types := evs.map(func(e): return e.t)
	for e in evs:
		match e.t:
			"unmask": main.tip("unmask", UI.t("Личина слетела! Этот ход гость пропустит, а урон по нему – в полтора раза больше. Бейте, пока он открыт.", "The guise is off! The guest loses this turn and takes half as much damage again. Strike while it is open."))
			"summon_crew", "summon": if not b.crew.is_empty(): main.tip("crew", TX.gloss("crew"))
			"shards": main.tip("shard", TX.gloss("shard"))
	# Poise is explained when it first drops; during the lesson the host breaks off for it and then goes on
	var poise_new: bool = "poise" in types and not "unmask" in types and not "poise" in main.Meta.d.get("tips", [])
	if tut < 0 or done:
		if poise_new: main.tip("poise", UI.t(POISE_TIP[0], POISE_TIP[1]))
		return
	var nxt := -1
	match tut:
		4: if "play" in types: nxt = 5
		6: if "cour" in types: nxt = 7
		11: if "foes" in types: nxt = 9
		9: if "tuck" in types or "foes" in types: nxt = 10
	if poise_new and tut != 1:
		if not main.Meta.d.has("tips"): main.Meta.d.tips = []
		main.Meta.d.tips.append("poise")
		main.Meta.save()
		tut_resume = nxt if nxt >= 0 else tut
		_tut_next(1)
	elif nxt >= 0: _tut_next(nxt)
	elif tut == 6: _tutor()

# ---------- actions and their animation ----------

func _act(what: Callable) -> void:
	if busy or done: return
	busy = true
	pre_sleeve = b.sleeve.duplicate()
	what.call()
	var evs: Array = b.take()
	await _animate(evs)
	shown_hp = b.p.hp
	refresh()
	came_from = []
	pre_sleeve = []
	# let the dealt cards land before the hand takes taps again
	var left := hand_settle - Time.get_ticks_msec() / 1000.0
	if left > 0: await _wait(minf(left, 0.6))
	busy = false
	if b.result == "": _after_events(evs)
	if b.result != "" and not done:
		if tut >= 0: tutor_end()
		done = true
		await get_tree().create_timer(0.5).timeout
		finished.emit(b.result)

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _foe_i(f: Dictionary) -> int:
	for i in b.foes.size():
		if is_same(b.foes[i], f): return i
	return 0

func _animate(evs: Array) -> void:
	for e in evs:
		match e.t:
			"play":
				main.sfx("card")
				var src := _hand_node(e.card)
				if src != null:
					await _play_fx(src, e.card)
					continue
				var view: Dictionary = e.card.duplicate()
				view.face = e.side == 1
				var ghost := Card.make(view, 1.0)
				ghost.position = Vector2(270 - 75, H * 0.34)
				ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
				fx_layer.add_child(ghost)
				for ch in hand_layer.get_children(): ch.modulate.a = 0.55
				var tw := create_tween()
				tw.tween_property(ghost, "scale", Vector2(1.12, 1.12), 0.16).from(Vector2(0.7, 0.7)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_interval(0.16)
				tw.tween_property(ghost, "modulate:a", 0.0, 0.16)
				tw.tween_callback(ghost.queue_free)
				await _wait(0.22)
			"cour":
				main.sfx("cour")
				_pop(Vector2(270, table_y + 112), UI.t("Кураж %d!", "Flair %d!") % e.n, UI.GOLD, 22 + mini(e.n, 6) * 3)
				if e.n == 3: say(UI.t("Публика оживилась.", "The room is waking up."))
				elif e.n == 5: say(UI.t("Вот теперь это похоже на бал.", "Now this looks like a ball."))
				await _wait(0.1)
			"comp":
				if e.n < 2: continue
				main.sfx("flip")
				_pop(Vector2(270, table_y + 112), UI.t("Выдержка %d", "Composure %d") % e.n, UI.IVORY, 20 + mini(e.n, 6) * 2)
				if e.n == 3: say(UI.t("Держите роль. Публика это ценит.", "Stay in character. The room appreciates it."))
				await _wait(0.1)
			"steady":
				_pop(Vector2(470, table_y + 60), UI.t("−1 такт", "−1 beat"), Color("9fe08f"), 20)
			"nomirror":
				say(UI.t("С отражения отражение не снять.", "A reflection casts no reflection."))
			"regrow":
				var nr: Dictionary = foe_nodes[_foe_i(e.foe)]
				_pop(Vector2(nr.x - 40, H * 0.565 - nr.h * 0.35), UI.t("личина подмазана", "guise patched"), UI.IVORY, 17)
				await _wait(0.2)
			"dmg":
				var i := _foe_i(e.foe)
				var nd: Dictionary = foe_nodes[i]
				main.sfx("hit" if e.n > 0 else "block")
				if e.n > 0:
					_pop(Vector2(nd.x, H * 0.565 - nd.h * 0.6), "−%d" % e.n, UI.IVORY, 26 + mini(e.n, 30) / 2)
					_shake(nd.spr, 7 + mini(e.n, 20) * 0.4)
				else:
					_pop(Vector2(nd.x, H * 0.565 - nd.h * 0.6), UI.t("отбито", "blocked"), UI.PAPER, 18)
				await _wait(0.14)
			"poise":
				var nd2: Dictionary = foe_nodes[_foe_i(e.foe)]
				_pop(Vector2(nd2.x - 40, H * 0.565 - nd2.h * 0.35), UI.t("спесь −%d", "poise −%d") % e.n, UI.IVORY, 17)
				await _wait(0.1)
			"unmask":
				main.sfx("unmask")
				main.Meta.see("bare", e.foe.id)
				main.Meta.save()
				var nd3: Dictionary = foe_nodes[_foe_i(e.foe)]
				_shards(Vector2(nd3.x, H * 0.565 - nd3.h * 0.86))
				_pop(Vector2(nd3.x, H * 0.565 - nd3.h * 0.9), UI.t("ЛИЧИНА СОРВАНА", "UNMASKED"), UI.GOLD, 24)
				_flash(Color(1, 0.95, 0.85, 0.55))
				_foe_look(nd3, e.foe)
				_shake(nd3.spr, 16)
				_quake(6)
				if randf() < 0.6: say([UI.t("Какая бестактность. Продолжайте.", "How tactless. Do go on."), UI.t("Без личины все бьют больнее. И падают быстрее.", "Without a guise everyone hits harder. And falls faster."), UI.t("Лицо! Давно я их не видел.", "A face! I have not seen one in a while.")].pick_random())
				await _wait(0.45)
			"die":
				main.sfx("die")
				var nd4: Dictionary = foe_nodes[_foe_i(e.foe)]
				nd4.gone = true
				var twd := create_tween().set_parallel()
				twd.tween_property(nd4.root, "modulate:a", 0.0, 0.45)
				nd4.spr.pivot_offset = Vector2(nd4.w / 2, nd4.h)
				twd.tween_property(nd4.spr, "scale", Vector2(1.08, 0.82), 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
				await _wait(0.2)
			"block":
				if e.n > 0: _pop(Vector2(210, table_y + 34), "+%d" % e.n, Color(0.75, 0.88, 0.95), 20)
			"heal":
				if e.n > 0: _pop(Vector2(110, table_y + 34), "+%d" % e.n, UI.GREEN, 20)
			"hurt":
				if e.has("foe"):
					var nd5: Dictionary = foe_nodes[_foe_i(e.foe)]
					var twl := create_tween()
					twl.tween_property(nd5.spr, "position:y", nd5.spr.position.y + 26, 0.08)
					twl.tween_property(nd5.spr, "position:y", -nd5.h, 0.12)
				if e.has("reflect"):
					_pop(Vector2(270, table_y - 40), UI.t("зеркало вернуло удар", "the mirror strikes back"), UI.ROSE, 16)
				if e.has("rule"):
					_pop(Vector2(270, table_y - 40), UI.t("педант морщится: смена стороны", "the pedant frowns: a switch"), UI.ROSE, 16)
				if e.n > 0:
					main.sfx("hurt")
					shown_hp -= e.n
					_refresh_strip()
					_pop(Vector2(110, table_y + 4), "−%d" % e.n, Color(1.0, 0.55, 0.5), 26 + mini(e.n, 30) / 2)
					_quake(4 + mini(e.n, 20) * 0.5)
					_red()
				else:
					main.sfx("block")
					_pop(Vector2(215, table_y + 40), UI.t("отбито", "blocked"), UI.PAPER, 18)
				await _wait(0.26)
			"foes":
				# the hand goes to the discard, card after card; a sealed card stays
				var k := 0
				for ch in hand_layer.get_children():
					if ch.is_queued_for_deletion() or not ch.has_meta("card"): continue
					var hc: Dictionary = ch.get_meta("card")
					if hc.get("ed", "") == "seal" and b.hand.any(func(x): return is_same(x, hc)): continue
					_send(ch, "" if b.gone.any(func(x): return is_same(x, hc)) else "discard", k * 0.045, 0.28)
					k += 1
				if k > 0: main.sfx("card")
				await _wait(0.22 + k * 0.045)
			"act":
				await _wait(0.1)
			"stunned":
				var nd6: Dictionary = foe_nodes[_foe_i(e.foe)]
				_pop(Vector2(nd6.x, H * 0.565 - nd6.h * 0.7), UI.t("пропускает ход", "loses the turn"), UI.PAPER, 18)
				await _wait(0.3)
			"ailtick":
				var nd7: Dictionary = foe_nodes[_foe_i(e.foe)]
				_pop(Vector2(nd7.x + 20, H * 0.565 - nd7.h * 0.45), UI.t("хворь −%d", "blight −%d") % e.n, Color(0.72, 0.85, 0.6), 19)
				await _wait(0.18)
			"remask":
				var nd8: Dictionary = foe_nodes[_foe_i(e.foe)]
				_foe_look(nd8, e.foe)
				_pop(Vector2(nd8.x, H * 0.565 - nd8.h * 0.9), UI.t("новая личина", "a new guise"), UI.IVORY, 20)
				await _wait(0.3)
			"junk":
				_pop(Vector2(150, H - 90), UI.t("в сброс: %s", "to discard: %s") % UI.name_of(D.cards[e.id]), UI.ROSE, 17)
				await _wait(0.2)
			"handflip":
				_pop(Vector2(270, H - 260), UI.t("Рука перевёрнута!", "Your hand is flipped!"), UI.ROSE, 22)
				await _wait(0.3)
			"flip":
				main.sfx("flip")
			"summon":
				_build_foes()
				for i in b.foes.size(): _refresh_foe(i)
				var nds: Dictionary = foe_nodes[_foe_i(e.foe)]
				nds.root.modulate.a = 0.0
				create_tween().tween_property(nds.root, "modulate:a", 1.0, 0.35)
				_pop(Vector2(nds.x, H * 0.565 - nds.h * 0.8), UI.t("на сцену: %s", "on stage: %s") % UI.name_of(e.foe.def), UI.IVORY, 18)
				await _wait(0.4)
			"summon_crew":
				main.sfx("card")
				_refresh_crew()
				_pop(Vector2(130, UI.top + 200 + (b.crew.size() - 1) * 66), UI.t("в свиту: %s", "troupe: %s") % UI.name_of(D.crew[e.id]), UI.GOLD, 17)
				await _wait(0.2)
			"crewfull":
				_pop(Vector2(150, UI.top + 300), UI.t("в свите нет места", "no room in the troupe"), UI.PAPER, 16)
			"crew":
				var ci: int = e.i
				var cnode: Control = crew_layer.get_child(ci * 4) if crew_layer.get_child_count() > ci * 4 else null
				if cnode != null:
					cnode.pivot_offset = Vector2(30, 30)
					var tc := create_tween()
					tc.tween_property(cnode, "scale", Vector2(1.25, 1.25), 0.1)
					tc.tween_property(cnode, "scale", Vector2.ONE, 0.12)
				_pop(Vector2(90, UI.top + 180 + ci * 66), UI.name_of(D.crew[e.id]), UI.GOLD, 15)
				await _wait(0.2)
			"sac":
				main.sfx("die")
				_pop(Vector2(90, UI.top + 180), UI.t("жертва: %s", "sacrificed: %s") % UI.name_of(D.crew[e.id]), UI.ROSE, 17)
				_refresh_crew()
				await _wait(0.25)
			"nosac":
				say(UI.t("Пожертвовать некем. Карта сыграна впустую.", "No one to sacrifice. The card does nothing."))
			"shards":
				main.sfx("flip")
				_shards(Vector2(270, H - 220))
				_pop(Vector2(270, H - 250), UI.t("осколки +%d", "shards +%d") % e.n, Color(0.8, 0.92, 0.95), 19)
				await _wait(0.15)
			"mirror":
				main.sfx("flip")
				came_from.append([e.card, Vector2(270, H * 0.34 + Card.BASE.y)])
				_pop(Vector2(270, H - 250), UI.t("зеркальная копия", "a mirror copy"), Color(0.8, 0.92, 0.95), 19)
				await _wait(0.15)
			"cameo":
				_pop(Vector2(270, H - 250), UI.t("камея: карта осталась в руке", "cameo: the card stays in hand"), UI.GOLD, 16)
			"fetch":
				came_from.append([e.card, _pile("discard")])
				_pop(Vector2(150, H - 120), UI.t("из сброса: %s", "from discard: %s") % UI.name_of(D.cards[e.card.id]), UI.IVORY, 16)
				await _wait(0.12)
			"seek":
				main.sfx("card")
			"dn":
				main.sfx("coin")
				_pop(Vector2(270, H * 0.42), UI.t("ПАН!", "DOUBLE!") if e.win else UI.t("ВПОЛСИЛЫ", "ONLY HALF"), UI.GOLD if e.win else UI.ROSE, 34)
				await _wait(0.45)
			"steal", "stolen":
				var nst: Dictionary = foe_nodes[_foe_i(e.foe)]
				_pop(Vector2(nst.x, H * 0.565 - nst.h * 0.7), UI.t("ход украден", "turn stolen"), UI.GOLD if e.t == "steal" else UI.PAPER, 18)
				_refresh_foe(_foe_i(e.foe))
				await _wait(0.25)
			"gold":
				main.sfx("coin")
				_pop(Vector2(420, table_y - 20), "+%d" % e.n, UI.GOLD, 20)
			"pawn":
				var np: Dictionary = foe_nodes[_foe_i(e.foe)]
				_pop(Vector2(np.x, H * 0.565 - np.h * 0.5), UI.t("в заклад: %s", "pawned: %s") % UI.name_of(D.cards[e.card.id]), UI.ROSE, 16)
				await _wait(0.3)
			"unpawn":
				main.sfx("coin")
				_pop(Vector2(270, table_y - 30), UI.t("заклад вернулся: %d", "pawn returned: %d") % e.n, UI.GOLD, 18)
			"veil":
				_pop(Vector2(110, table_y + 4), UI.t("вуаль: удар мимо", "veil: the blow misses"), UI.IVORY, 18)
				await _wait(0.2)
			"status":
				if e.foe is Dictionary and e.foe.has("id"): _refresh_foe(_foe_i(e.foe))
			"shuffle":
				await _shuffle_fx()
			"turn":
				if e.n > 1:
					_turn_sign(e.n)
					await _wait(0.15)
			"end":
				if e.result == "win": main.sfx("win")

## A played card: from where it lay (or where the finger dropped it) it rises to the middle of the table at full size,
## holds there a beat while it works, then goes to its pile: the discard, or out of the duel.
func _play_fx(src: Control, c: Dictionary) -> void:
	_unlift()
	for ch in hand_layer.get_children():
		if ch != src: ch.modulate.a = 0.55
	src.reparent(fx_layer)
	src.mouse_filter = Control.MOUSE_FILTER_IGNORE
	src.z_index = 60
	src.modulate = Color.WHITE
	var stage := Vector2(270, H * 0.34 + Card.BASE.y)
	var k := 1.12 / HAND_K
	var to := _pile_of(c)
	if b.hand.any(func(x): return is_same(x, c)):
		# back to the hand at once (a cameo): it comes down from the middle of the table
		came_from.append([c, stage])
		to = ""
	var tw := src.create_tween()
	tw.tween_property(src, "position", stage - src.pivot_offset, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(src, "scale", Vector2(k, k), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(src, "rotation", 0.0, 0.2)
	tw.tween_interval(0.24)
	tw.tween_callback(func(): _send(src, to, 0.0, 0.3))
	await _wait(0.22)

## A new turn: its number on a ribbon over the table.
func _turn_sign(n: int) -> void:
	var r := Control.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size = Vector2(240, 46)
	r.pivot_offset = r.size / 2
	r.position = Vector2(150, table_y - 70)
	UI.place(r, UI.ribbon(), Vector2.ZERO, r.size)
	UI.place(r, UI.label(UI.t("Ход %d", "Turn %d") % n, 20, UI.INK, true), Vector2(0, 7), Vector2(240, 30))
	for ch in r.get_children(): ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.add_child(r)
	r.modulate.a = 0.0
	var tw := r.create_tween()
	tw.tween_property(r, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(r, "scale", Vector2.ONE, 0.2).from(Vector2(0.6, 0.6)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.6)
	tw.tween_property(r, "modulate:a", 0.0, 0.3)
	tw.tween_callback(r.queue_free)

func _pop(at: Vector2, text: String, color: Color, fs: int) -> void:
	var l := UI.label(text, fs, color, true)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.08))
	l.add_theme_constant_override("outline_size", 6)
	l.size = Vector2(300, 40)
	l.position = at - Vector2(150, 20) + Vector2(randf_range(-10, 10), 0)
	l.pivot_offset = Vector2(150, 20)
	fx_layer.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.14).from(Vector2(0.4, 0.4)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "position:y", l.position.y - 46, 0.9)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.55)
	tw.tween_callback(l.queue_free)

func _shake(node: Control, amp: float) -> void:
	var home := node.position
	var tw := create_tween()
	for k in 5:
		tw.tween_property(node, "position", home + Vector2(randf_range(-amp, amp), randf_range(-amp * 0.3, amp * 0.3)), 0.035)
	tw.tween_property(node, "position", home, 0.04)
	var tf := create_tween()
	tf.tween_property(node, "self_modulate", Color(2.2, 2.2, 2.2), 0.04)
	tf.tween_property(node, "self_modulate", Color(1, 1, 1), 0.14)

func _quake(amp: float) -> void:
	var tw := create_tween()
	for k in 5:
		tw.tween_property(self, "position", Vector2(randf_range(-amp, amp), randf_range(-amp, amp)), 0.03)
	tw.tween_property(self, "position", Vector2.ZERO, 0.04)

func _flash(c: Color) -> void:
	var r := ColorRect.new()
	r.color = c
	r.size = size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.add_child(r)
	var tw := create_tween()
	tw.tween_property(r, "modulate:a", 0.0, 0.45)
	tw.tween_callback(r.queue_free)

func _red() -> void:
	var r := ColorRect.new()
	r.color = Color(0.6, 0.05, 0.08, 0.28)
	r.size = size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.add_child(r)
	var tw := create_tween()
	tw.tween_property(r, "modulate:a", 0.0, 0.3)
	tw.tween_callback(r.queue_free)

func _shards(at: Vector2) -> void:
	for k in 12:
		var s := UI.panel(UI.IVORY, UI.GOLD_DARK, 1, 1)
		s.size = Vector2(randf_range(6, 14), randf_range(5, 11))
		s.position = at
		s.rotation = randf() * TAU
		fx_layer.add_child(s)
		var dir := Vector2(randf_range(-90, 90), randf_range(-70, 20))
		var tw := create_tween()
		tw.tween_property(s, "position", at + dir, 0.25).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(s, "rotation", s.rotation + randf_range(-4, 4), 0.7)
		tw.tween_property(s, "position", at + dir + Vector2(dir.x * 0.3, 150), 0.45).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(s, "modulate:a", 0.0, 0.45)
		tw.tween_callback(s.queue_free)

func say(text: String) -> void:
	host_line.text = "«" + text + "»" if UI.lang == "ru" else "“" + text + "”"
	var tw := create_tween()
	tw.tween_property(host_line, "modulate:a", 1.0, 0.25)
	tw.tween_interval(3.2)
	tw.tween_property(host_line, "modulate:a", 0.0, 0.6)
