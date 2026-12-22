extends Control
## Screen manager: title, the palazzo hub, House choice, the three night maps, duels, rewards,
## shop, balcony, events, the endings, the album and the library of notes.

const UI = preload("res://game/ui.gd")
const D = preload("res://game/data.gd")
const TX = preload("res://game/texts.gd")
const Card = preload("res://game/card.gd")
const R = preload("res://game/run.gd")
const BV = preload("res://game/battle_view.gd")
const Meta = preload("res://game/meta.gd")
const Music = preload("res://game/music.gd")

const KIND := {
	"fight": ["duel", "Дуэль", "Duel", "Обычный гость бала.", "An ordinary guest of the ball."],
	"elite": ["elite", "Опасный гость", "Dangerous guest", "Сильный противник. За победу – диковина.", "A strong foe. Victory brings a curio."],
	"event": ["event", "Случай", "Encounter", "Что-то происходит в коридорах.", "Something is going on in the corridors."],
	"shop": ["shop", "Лавка масочника", "Mask-maker's shop", "Карты, диковины, отделка, избавление от лишнего.", "Cards, curios, finishing and getting rid of the unwanted."],
	"rest": ["rest", "Балкон", "Balcony", "Перевести дух или поправить личину.", "Catch your breath or mend your guise."],
	"boss": ["boss", "Хозяин ночи", "Host of the night", "", ""],
}
const NIGHT_BG := ["bg/bg_map.jpg", "bg/bg_map2.jpg", "bg/bg_map3.jpg"]
const BOT := "https://t.me/ArcaneWhisperBot?start="
const NIGHT_MUSIC := ["night1", "night2", "night3"]

var run
var screen: Control
var overlays: Control
var circle := 0
var players := {}
var music: Music
var H := 960.0
var shop_stock := {}
var mode := "normal"          # normal | daily | custom
var pick := {"main": "", "ally": ""}
var custom := {"seed": "", "mods": []}
var album_tab := "cards"
var tip_queue: Array = []
var back_cb := Callable()     # where the system Back gesture leads from this screen

func _ready() -> void:
	D.load_all()
	Meta.load_meta()
	if OS.has_environment("GUISE_LANG"): Meta.d.lang = OS.get_environment("GUISE_LANG")
	UI.lang = Meta.d.lang
	UI.setup()
	circle = int(Meta.d.circle)
	music = Music.new()
	music.enabled = Meta.d.get("music", true) and not OS.has_environment("GUISE_MUTE")
	add_child(music)
	await get_tree().process_frame
	H = size.y
	overlays = Control.new()
	overlays.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlays.z_index = 100
	add_child(overlays)
	title()

func _swap() -> Control:
	H = size.y
	back_cb = Callable()
	tip_queue.clear()
	if screen != null: screen.queue_free()
	for o in overlays.get_children(): o.queue_free()
	screen = Control.new()
	screen.size = size
	add_child(screen)
	move_child(overlays, -1)
	return screen

## The system Back gesture: close the top window, else go to the previous screen, else ask before quitting.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: go_back()

func go_back() -> void:
	if overlays == null: return
	var tops := overlays.get_children().filter(func(o): return not o.is_queued_for_deletion())
	if not tops.is_empty():
		var top: Node = tops[-1]
		if top.get_meta("closable", false): top.queue_free()
		return
	if back_cb.is_valid():
		sfx("card")
		back_cb.call()
		return
	if run != null and not run.dead and not run.won and Meta.has_run():
		_ask(UI.t("Покинуть бал?", "Leave the ball?"), UI.t("Бал сохранён – его можно продолжить из главного меню. Начатый бой тогда пойдёт заново.", "The ball is saved – you can continue it from the main menu. A duel in progress will start over."), UI.t("В меню", "To the menu"), title)
		return
	_ask(UI.t("Выйти из игры?", "Quit the game?"), UI.t("Вы точно хотите уйти с бала?", "Are you sure you want to leave the ball?"), UI.t("Выйти", "Quit"), func(): get_tree().quit())

## A small yes/no window; Back closes it.
func _ask(head: String, body: String, yes_text: String, yes: Callable) -> void:
	var o := _overlay(0.8)
	var y := H / 2 - 110
	UI.place(o, UI.wood(), Vector2(40, y), Vector2(460, 220))
	UI.place(o, UI.label(head, 24, UI.GOLD, true), Vector2(40, y + 20), Vector2(460, 34))
	UI.place(o, UI.wrap_label(body, 16, 400, UI.PAPER), Vector2(70, y + 62), Vector2(400, 70))
	UI.place(o, UI.button(UI.t("Остаться", "Stay"), o.queue_free, "dark", 18), Vector2(70, y + 146), Vector2(190, 52))
	UI.place(o, UI.button(yes_text, func():
		o.queue_free()
		yes.call(), "rose", 18), Vector2(280, y + 146), Vector2(190, 52))

func levels() -> Dictionary:
	var out := {}
	for h in D.HOUSES: out[h] = D.level(Meta.xp(h))
	return out

func sfx(name: String) -> void:
	if OS.has_environment("GUISE_MUTE") or not Meta.d.get("sound", true): return
	if not players.has(name):
		var path := "res://audio/%s.wav" % name
		if not ResourceLoader.exists(path):
			players[name] = null
		else:
			var pl := AudioStreamPlayer.new()
			pl.stream = load(path)
			pl.volume_db = -6
			add_child(pl)
			players[name] = pl
	if players[name] != null: players[name].play()

func heading(parent: Control, text: String, y: float, fs := 30) -> Label:
	fs = mini(fs, 25)
	var l := UI.fit_label(text, fs, 380, UI.IVORY, true)
	var tw: float = UI.bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
	var w := clampf(tw + 170, 260, 530)
	UI.place(parent, UI.ribbon(), Vector2(270 - w / 2, y - 6), Vector2(w, 58))
	l.add_theme_color_override("font_outline_color", Color(0.25, 0.1, 0.12))
	l.add_theme_constant_override("outline_size", 5)
	UI.place(parent, l, Vector2(80, y - 4), Vector2(380, 44))
	return l

func shadow_label(text: String, fs: int, color := UI.PAPER, is_bold := false) -> Label:
	var l := UI.label(text, fs, color, is_bold)
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.07))
	l.add_theme_constant_override("outline_size", 5)
	return l

func house_name(h: String, long := false) -> String:
	var info: Dictionary = D.HOUSE[h]
	if long: return info.hru if UI.lang == "ru" else info.hen
	return UI.name_of(info)

func say_line(arr: Array) -> String:
	return arr[0] if UI.lang == "ru" else arr[1]

# ---------- title and the palazzo ----------

func title() -> void:
	var s := _swap()
	UI.backdrop(s, "bg/bg_title.jpg", 0.05)
	music.play("title")
	var t := UI.label(UI.t("ЛИЧИНА", "GUISE"), 76, UI.GOLD, true)
	t.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.07))
	t.add_theme_constant_override("outline_size", 10)
	UI.place(s, t, Vector2(0, H * 0.10), Vector2(540, 96))
	UI.place(s, UI.label(UI.t("карнавал, который не кончается", "the carnival that never ends"), 20, UI.PAPER), Vector2(0, H * 0.10 + 92), Vector2(540, 28))
	var y := H - 300.0
	if Meta.has_run():
		var snap := Meta.load_run()
		var sub := ""
		if snap.has("run"):
			sub = "%s · %s" % [house_name(snap.run.house), say_line([D.story.nights[int(snap.run.night) - 1].title_ru, D.story.nights[int(snap.run.night) - 1].title_en])]
		UI.place(s, UI.button(UI.t("Продолжить", "Continue"), resume, "grand", 26), Vector2(80, y - 10), Vector2(380, 76))
		UI.place(s, shadow_label(sub, 14), Vector2(0, y + 66), Vector2(540, 20))
		y += 104
	UI.place(s, UI.button(UI.t("На бал", "To the ball"), func():
		if Meta.d.get("prologue", false): palazzo()
		else: prologue(palazzo), "grand" if not Meta.has_run() else "grand_teal", 26 if not Meta.has_run() else 22), Vector2(80 if not Meta.has_run() else 110, y - 10), Vector2(380 if not Meta.has_run() else 320, 76 if not Meta.has_run() else 68))
	# the language as a small brass seal in the corner
	UI.place(s, UI.round_button("lang", "English" if UI.lang == "ru" else "Русский", func():
		UI.lang = "en" if UI.lang == "ru" else "ru"
		Meta.d.lang = UI.lang
		Meta.save()
		title(), 50), Vector2(540 - 92, UI.top + 12))
	if Meta.d.runs > 0:
		UI.place(s, shadow_label(UI.t("Ночей на балу: %d · дожили до утра: %d", "Nights at the ball: %d · seen the dawn: %d") % [Meta.d.runs, Meta.d.wins], 14), Vector2(0, H - 62), Vector2(540, 20))

# ---------- the prologue ----------

const PROLOGUE := [
	["bg/bg_story1.jpg", "Этот город стоит на воде, и карнавал в нём не кончается уже сто лет. Однажды часы на башне остановились на без пяти полночь – и музыканты решили не расходиться.",
		"This city stands on water, and its carnival has not ended for a hundred years. One night the tower clock stopped at five to midnight – and the musicians decided not to go home."],
	["bg/bg_story2.jpg", "У входа вас встретил Распорядитель. «Лицо сдаётся при входе – таков порядок», – сказал он, аккуратно снял с вас лицо и выдал взамен личину.",
		"The Master of Ceremonies met you at the door. “The face is surrendered on entry – that is the custom,” he said, took your face off with great care and gave you a guise instead."],
	["bg/bg_story3.jpg", "Теперь ваше лицо лежит в гардеробе, на полке, с номерком. Рядом – лица других гостей. Некоторые ждут хозяев уже сто лет.",
		"Now your face lies in the cloakroom, on a shelf, with a ticket. Next to it are the faces of other guests. Some have waited for their owners for a hundred years."],
	["bg/bg_story_guests.jpg", "Каждый пришёл сюда за своим. Ростовщик скупает чужие лица в залог. Вдова ждёт мужа, которого не видела сто лет. Дуэлянт ищет того, кто его наконец победит. А кто-то давно забыл, зачем пришёл, и просто танцует.",
		"Everyone came here for something. The usurer buys other people's faces as pledges. The widow waits for a husband she has not seen in a hundred years. The duellist looks for the one who will finally beat him. And some long ago forgot why they came, and simply dance."],
	["bg/bg_story_stakes.jpg", "Здесь всё решают партии, и на кону – лица. Собьёте с гостя спесь – личина слетит, и вы увидите, что он под ней прятал. Проиграете – ваше лицо пролежит на полке ещё сто лет.",
		"Here everything is settled at the card table, and faces are the stake. Break a guest's Poise and the guise flies off – you will see what it was hiding. Lose, and your face stays on the shelf another hundred years."],
	["bg/bg_story4.jpg", "Правило бала одно: кто доживёт до утра, получит лицо назад. До утра – три ночи, и у каждой свой хозяин. Хозяева не хотят, чтобы утро наступило.",
		"The ball has one rule: whoever lasts until morning gets their face back. Morning is three nights away, and each night has its own host. The hosts do not want the morning to come."],
	["bg/bg_story5.jpg", "Шпаги здесь не в чести – на балу сходятся в картах. У каждой карты две стороны: Маска и Лицо. Меняйте их, сбивайте с гостей спесь – и личины полетят.",
		"Swords are frowned upon here – at the ball, duels are fought with cards. Every card has two sides: a Mask and a Face. Switch between them, break the guests' Poise – and the guises will fly."],
	["bg/bg_story6.jpg", "Утро где-то там, за окном в конце коридора. Распорядитель обещал, что будет смотреть. Он всегда смотрит.",
		"The morning is out there, behind the window at the end of the corridor. The Master promised he would be watching. He always is."],
]

## A picture book: eight plates with captions. Tap or «Дальше» turns the page.
func prologue(then: Callable) -> void:
	Meta.d.prologue = true
	Meta.save()
	_prologue_page(0, then)

func _prologue_page(i: int, then: Callable) -> void:
	if i >= PROLOGUE.size():
		then.call()
		return
	var page: Array = PROLOGUE[i]
	var s := _swap()
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.04)
	UI.place(s, bg, Vector2.ZERO, size)
	var pic := UI.image(page[0], Vector2(540, H), true)
	pic.pivot_offset = Vector2(270, H * 0.4)
	pic.modulate.a = 0.0
	UI.place(s, pic, Vector2.ZERO)
	var tw := pic.create_tween()
	tw.tween_property(pic, "modulate:a", 1.0, 0.6)
	tw.parallel().tween_property(pic, "scale", Vector2(1.07, 1.07), 9.0).from(Vector2.ONE).set_trans(Tween.TRANS_SINE)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(s, shade, Vector2.ZERO, size)
	# caption on parchment
	var inner := 448.0
	var text: String = page[1] if UI.lang == "ru" else page[2]
	var th: float = UI.regular.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, inner, UI.fs(18)).y * 1.1
	var ph := th + 112
	var py := H - ph - 26
	var paper := UI.paper()
	paper.modulate.a = 0.0
	UI.place(s, paper, Vector2(20, py), Vector2(500, ph))
	var l := UI.wrap_label(text, 18, inner, UI.INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.modulate.a = 0.0
	UI.place(s, l, Vector2(46, py + 26), Vector2(inner, th))
	for k in PROLOGUE.size():
		var dot := UI.panel(UI.GOLD_DARK if k != i else UI.CRIMSON, Color.TRANSPARENT, 5)
		UI.place(s, dot, Vector2(46 + k * 18, py + ph - 52), Vector2(10, 10))
	var last := i == PROLOGUE.size() - 1
	var nx := UI.button(UI.t("Войти", "Enter") if last else UI.t("Дальше", "Next"), func(): _prologue_page(i + 1, then), "gold", 18)
	UI.place(s, nx, Vector2(360, py + ph - 66), Vector2(140, 44))
	if not last:
		# right beside «Next», under the thumb, and saying what it skips
		var sk := UI.button(UI.t("Пропустить всё", "Skip it all"), then, "dark", 15)
		UI.place(s, sk, Vector2(206, py + ph - 63), Vector2(146, 38))
	var tw2 := s.create_tween()
	tw2.tween_interval(0.35)
	tw2.tween_property(paper, "modulate:a", 1.0, 0.4)
	tw2.parallel().tween_property(l, "modulate:a", 1.0, 0.6)
	# a tap on the picture turns the page too
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	pic.mouse_filter = Control.MOUSE_FILTER_STOP
	pic.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: _prologue_page(i + 1, then))

## The hub between runs: the palazzo staircase with a door for each mode.
func palazzo() -> void:
	var s := _swap()
	back_cb = title
	s.set_meta("palazzo", true)
	UI.backdrop(s, "bg/bg_palazzo.jpg", 0.35)
	music.play("title")
	heading(s, UI.t("Палаццо", "The Palazzo"), UI.top + 24)
	var stats := UI.t("Ночей: %d · утро: %d · Круг: %d · записок: %d/12", "Nights: %d · dawns: %d · Circle: %d · notes: %d/12") % [Meta.d.runs, Meta.d.wins, Meta.d.circle, Meta.notes_count()]
	UI.place(s, shadow_label(stats, 15), Vector2(0, UI.top + 84), Vector2(540, 22))
	var today: String = Meta.today()
	var daily: Dictionary = Meta.d.daily.get(today, {})
	var rows := [
		["mask", UI.t("Новая ночь", "A new night"), UI.t("Выберите Дом и союзника", "Choose a House and an ally"), _new_night, true],
		["calendar", UI.t("Ночь дня", "Night of the day"), _daily_sub(daily), start_daily, daily.is_empty()],
		["letter", UI.t("Бал по приглашению", "Ball by invitation"), UI.t("Свой сид и правила-мутаторы", "Your own seed and mutator rules"), custom_ball, true],
		["album", UI.t("Альбом", "The Album"), UI.t("Карты: %d/%d · гости: %d/%d · диковины: %d/%d", "Cards: %d/%d · guests: %d/%d · curios: %d/%d") % [
			Meta.d.seen_cards.size(), _album_cards().size(), Meta.d.seen_foes.size(), _album_foes().size(), Meta.d.seen_relics.size(), D.relic_order.size()], album, true],
		["scroll", UI.t("Библиотека", "The Library"), UI.t("Найденные записки: %d из 12", "Notes found: %d of 12") % Meta.notes_count(), library, true],
	]
	var y: float = UI.top + 124
	var hh := minf(140.0, (H - UI.top - 250) / rows.size())
	for r in rows:
		_plaque(s, Vector2(24, y), Vector2(492, hh - 10), r[0], r[1], r[2], r[3], r[4])
		y += hh
	# before the first night the way in is marked: a gold frame breathes round «A new night»
	if Meta.d.runs == 0 and not Meta.has_run():
		var ring := UI.panel(Color(1.0, 0.85, 0.45, 0.10), Color(1.0, 0.86, 0.5), 14, 4)
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(s, ring, Vector2(14, UI.top + 114), Vector2(512, hh + 10))
		var tw := ring.create_tween().set_loops()
		tw.tween_property(ring, "modulate:a", 0.45, 0.7).set_trans(Tween.TRANS_SINE)
		tw.tween_property(ring, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	# back on the left, settings on the right: prologue, lesson, music, sound and language live there
	UI.place(s, UI.round_button("back", UI.t("Назад", "Back"), title, 62), Vector2(10, H - 96))
	UI.place(s, UI.round_button("gear", UI.t("Настройки", "Settings"), settings, 62), Vector2(540 - 10 - 98, H - 96))

## The settings window. In the Palazzo it also replays the prologue and the lesson and switches the language;
## during a ball it can take you back to the menu (the ball is saved).
func settings() -> void:
	var in_run: bool = run != null and not run.dead and not run.won and screen != null and not screen.get_meta("palazzo", false)
	var o := _overlay(0.75)
	var rows := []
	rows.append([UI.t("Музыка: ", "Music: ") + (UI.t("вкл", "on") if Meta.d.get("music", true) else UI.t("выкл", "off")), func():
		Meta.d.music = not Meta.d.get("music", true)
		Meta.save()
		music.set_enabled(Meta.d.music and not OS.has_environment("GUISE_MUTE"))
		o.queue_free()
		settings(), "gold" if Meta.d.get("music", true) else "dark"])
	rows.append([UI.t("Звуки: ", "Sounds: ") + (UI.t("вкл", "on") if Meta.d.get("sound", true) else UI.t("выкл", "off")), func():
		Meta.d.sound = not Meta.d.get("sound", true)
		Meta.save()
		o.queue_free()
		settings(), "gold" if Meta.d.get("sound", true) else "dark"])
	if in_run:
		rows.append([UI.t("Правила", "Rules"), func():
			o.queue_free()
			rules(), "dark"])
		rows.append([UI.t("Покинуть бал", "Leave the ball"), func():
			o.queue_free()
			_ask(UI.t("Покинуть бал?", "Leave the ball?"), UI.t("Бал сохранён – его можно продолжить из главного меню. Начатый бой тогда пойдёт заново.", "The ball is saved – you can continue it from the main menu. A duel in progress will start over."), UI.t("В меню", "To the menu"), title), "rose"])
	else:
		rows.append([UI.t("Язык: русский", "Language: English"), func():
			UI.lang = "en" if UI.lang == "ru" else "ru"
			Meta.d.lang = UI.lang
			Meta.save()
			palazzo()
			settings(), "dark"])
		rows.append([UI.t("Вступление", "Prologue"), func():
			o.queue_free()
			prologue(palazzo), "dark"])
		rows.append([UI.t("Пройти обучение заново", "Replay the lesson"), func():
			Meta.d.lesson = false
			Meta.d.tips = []
			Meta.save()
			o.queue_free()
			note(UI.t("Хорошо. В следующем бою Распорядитель снова всё покажет, а на карте, в лавке и на балконе подскажет заново.", "Very well. In your next duel the Master of Ceremonies will show you everything again, and the map, shop and balcony will get their hints back.")), "dark"])
		rows.append(["StillCraft", func():
			o.queue_free()
			stillcraft(), "dark"])
	_menu(o, UI.t("Настройки", "Settings"), rows)

## The StillCraft community: the bot's deep links (a bug, an idea, updates for this game), the chat, support, the code.
## The game itself never goes online: each link opens in Telegram or the browser.
func stillcraft() -> void:
	var o := _overlay(0.75)
	var rows := []
	var links := [
		[UI.t("Сообщить об ошибке", "Report a bug"), BOT + "bug_guise"],
		[UI.t("Предложить идею", "Suggest an idea"), BOT + "wish_guise"],
		[UI.t("Следить за обновлениями", "Follow updates"), BOT + "f_guise"],
		[UI.t("Сообщество в Telegram", "Telegram community"), "https://t.me/+Q4gFEDk8O842OGVi"],
		[UI.t("Поддержать проект", "Support the project"), "https://bigdevwhale.github.io/stillcraft/support/"],
		[UI.t("Исходный код", "Source code"), "https://github.com/bigdevwhale/guise"],
	]
	# Google Play restricts links to payments outside its billing: its build has the "play" feature (release.yml)
	if OS.has_feature("play"): links.remove_at(4)
	for l in links:
		rows.append([l[0], OS.shell_open.bind(l[1]), "dark"])
	_menu(o, "StillCraft", rows, UI.t("Ссылки открываются в Telegram или браузере, только когда вы на них нажмёте.", "Links open in Telegram or your browser, only when you tap them."))

## A wooden window with a column of buttons ([text, callback, style] each), an optional footnote and «Close».
func _menu(o: Control, heading: String, rows: Array, foot := "") -> void:
	var foot_h := 56.0 if foot != "" else 0.0
	var ph := 96.0 + rows.size() * 64 + foot_h + 70
	var y := (H - ph) / 2
	var panel := UI.wood()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	UI.place(o, panel, Vector2(50, y), Vector2(440, ph))
	UI.place(o, UI.label(heading, 26, UI.GOLD, true), Vector2(50, y + 24), Vector2(440, 36))
	var ry := y + 80
	for r in rows:
		UI.place(o, UI.button(r[0], r[1], r[2], 19), Vector2(90, ry), Vector2(360, 54))
		ry += 64
	if foot != "":
		UI.place(o, UI.wrap_label(foot, 15, 360, UI.PAPER), Vector2(90, ry), Vector2(360, 48))
		ry += foot_h
	UI.place(o, UI.button(UI.t("Закрыть", "Close"), o.queue_free, "dark", 17), Vector2(170, ry + 6), Vector2(200, 46))

func _new_night() -> void:
	mode = "normal"
	houses()

func _daily_sub(daily: Dictionary) -> String:
	if daily.is_empty():
		var dm := _daily_setup()
		return UI.t("%s и %s · %s · одна попытка", "%s and %s · %s · one try") % [house_name(dm.main), house_name(dm.ally), say_line(D.MUTATORS[dm.mod])]
	if daily.get("won", false): return UI.t("Сегодня: дожили до утра", "Today: you saw the dawn")
	return UI.t("Сегодня: ночь %d, зал %d. Завтра – новая", "Today: night %d, room %d. A new one tomorrow") % [int(daily.get("night", 1)), int(daily.get("row", 0)) + 1]

## A wooden plaque with an icon, a title and a line under it; the whole plaque is a button.
func _plaque(parent: Control, pos: Vector2, sz: Vector2, icon: String, title_text: String, sub: String, cb: Callable, enabled := true) -> void:
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	UI.place(parent, btn, pos, sz)
	var bd := UI.board()
	bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(btn, bd, Vector2.ZERO, sz)
	var md := UI.medal(false, sz.y - 22)
	md.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(btn, md, Vector2(14, 11))
	var ic := UI.icon(icon, sz.y - 46)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(btn, ic, Vector2(26, 23))
	var tl := UI.fit_label(title_text, 23, sz.x - sz.y - 30, UI.GOLD, true)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(btn, tl, Vector2(sz.y + 8, sz.y / 2 - 26), Vector2(sz.x - sz.y - 30, 28))
	var sl := UI.wrap_label(sub, 15, sz.x - sz.y - 30, UI.PAPER)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	sl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	sl.add_theme_constant_override("line_spacing", -4)
	UI.place(btn, sl, Vector2(sz.y + 8, sz.y / 2 + 2), Vector2(sz.x - sz.y - 30, sz.y / 2 - 8))
	for ch in btn.get_children(): ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if enabled: btn.pressed.connect(func():
		sfx("card")
		cb.call())
	else: btn.modulate = Color(0.6, 0.6, 0.62)

# ---------- House choice ----------

func houses() -> void:
	var s := _swap()
	back_cb = palazzo
	UI.backdrop(s, "bg/bg_event.jpg", 0.62)
	heading(s, UI.t("В чьей личине войдёте?", "Whose guise will you wear?"), UI.top + 18)
	if pick.main == "" or not Meta.unlocked(pick.main): pick.main = Meta.d.unlocked[0]
	if pick.ally == pick.main or (pick.ally != "" and not Meta.unlocked(pick.ally)): pick.ally = ""
	var lv := levels()
	# the choice so far, in two slots: the main House and the ally
	_house_slot(s, Vector2(10, UI.top + 72), pick.main, UI.t("главный Дом", "main House"), UI.GOLD, "")
	_house_slot(s, Vector2(274, UI.top + 72), pick.ally, UI.t("союзник", "ally"), Color("9cc3c0"), UI.t("нажмите на другой Дом", "tap another House"))
	tip("houses", UI.t("Дом – это ваша личина на эту ночь, как класс героя. От него зависят стартовая колода, здоровье и манера боя. Нажмите на Дом – внизу появится, как он играет.\n\nВторой Дом можно взять союзником: его карты тоже будут попадаться в наградах. Не знаете, с чего начать, – берите Арлекинов.", "A House is your guise for the night, like a hero class. It sets your starting deck, your health and how you fight. Tap a House to see below how it plays.\n\nYou can take a second House as an ally: its cards will turn up in rewards too. Not sure where to start? Take the Harlequins."))
	# three columns of plaques, as tall as the screen allows
	var extra := (56.0 if mode == "normal" and Meta.d.circle > 0 else 0.0) + (48.0 if not Meta.d.memento.is_empty() else 0.0)
	var avail: float = H - (UI.top + 150) - 306 - extra - 100
	var pw := 168.0
	var ph := clampf(avail / 3.0 - 8, 110, 250)
	for i in D.HOUSES.size():
		var h: String = D.HOUSES[i]
		var col := i % 3
		var row := i / 3
		var x := 10.0 + col * (pw + 8)
		if row == 2: x = 270 - pw / 2
		var y := UI.top + 150 + row * (ph + 8)
		_house_plaque(s, h, Vector2(x, y), Vector2(pw, ph), lv[h])
	var y2: float = UI.top + 150 + 3 * (ph + 8) + 2
	# the playbill of the chosen House
	var y3 := _playbill(s, pick.main, pick.ally, y2) + 10
	# circle
	if mode == "normal" and Meta.d.circle > 0:
		circle = clampi(circle, 0, int(Meta.d.circle))
		UI.place(s, UI.button("−", func():
			circle = maxi(0, circle - 1)
			houses(), "dark", 20), Vector2(20, y3), Vector2(44, 40))
		UI.place(s, UI.button("+", func():
			circle = mini(int(Meta.d.circle), circle + 1)
			houses(), "dark", 20), Vector2(476, y3), Vector2(44, 40))
		UI.place(s, shadow_label(UI.t("Круг бала %d", "Circle %d") % circle, 17, UI.IVORY, true), Vector2(70, y3 - 2), Vector2(400, 22))
		var ct := UI.fit_label(say_line(D.CIRCLES[circle]) if circle > 0 else UI.t("Обычный бал.", "An ordinary ball."), 13, 400, UI.PAPER)
		UI.place(s, ct, Vector2(70, y3 + 20), Vector2(400, 20))
		y3 += 50
	elif mode != "normal": circle = 0
	# memento
	if not Meta.d.memento.is_empty() and D.cards.has(Meta.d.memento.get("id", "")):
		var mm: Dictionary = Meta.d.memento
		# a tap shows the card itself; the choice to take it is made there
		var mb := UI.button((UI.t("Памятка: «%s» – %s", "Memento: \"%s\" – %s") % [UI.name_of(D.cards[mm.id]), UI.t("взять", "take") if Meta.d.use_memento else UI.t("не брать", "leave")]), func():
			var mc: Dictionary = mm.duplicate()
			if not mc.has("face"): mc.face = true
			zoom(mc, null, [[UI.t("Не брать на бал", "Leave it behind") if Meta.d.use_memento else UI.t("Взять на бал", "Take it to the ball"), func():
				Meta.d.use_memento = not Meta.d.use_memento
				Meta.save()
				houses(), true, "dark" if Meta.d.use_memento else "gold"]]), "dark", 15)
		UI.place(s, mb, Vector2(70, y3), Vector2(400, 40))
		y3 += 48
	if mode == "custom": back_cb = custom_ball
	UI.place(s, UI.round_button("back", UI.t("Назад", "Back"), palazzo if mode != "custom" else custom_ball, 56), Vector2(8, H - 90))
	UI.place(s, UI.button(UI.t("На бал", "To the ball"), func(): start_run(pick.main, pick.ally), "grand", 24), Vector2(110, H - 84), Vector2(420, 72))

## One of the two choice slots above the Houses: a small portrait in a frame, the House, what the slot is.
func _house_slot(s: Control, pos: Vector2, h: String, what: String, col: Color, empty_hint: String) -> void:
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	UI.place(s, btn, pos, Vector2(256, 66))
	UI.place(btn, UI.board(), Vector2.ZERO, Vector2(256, 66))
	UI.place(btn, UI.panel(Color(0.05, 0.06, 0.07), col, 6, 2), Vector2(10, 8), Vector2(46, 50))
	if h != "":
		UI.place(btn, UI.image("foes/%s.png" % D.HOUSE[h].art, Vector2(42, 46)), Vector2(12, 10))
	else:
		UI.place(btn, UI.label("+", 26, Color(col, 0.6), true), Vector2(10, 8), Vector2(46, 50))
	var wl := UI.label(what, 12, col, true)
	wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(btn, wl, Vector2(66, 8), Vector2(184, 18))
	var nl := UI.fit_label(house_name(h) if h != "" else empty_hint, 17 if h != "" else 13, 180, UI.IVORY if h != "" else Color(UI.PAPER, 0.7), h != "")
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(btn, nl, Vector2(66, 28), Vector2(180, 28))
	for ch in btn.get_children(): ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# a tap on the ally slot sends the ally away
	if what == UI.t("союзник", "ally") and h != "":
		btn.pressed.connect(func():
			pick.ally = ""
			sfx("flip")
			houses())

## The chosen House as a theatre playbill: portrait, motto, health, difficulty, three tricks, the ally.
## Returns the bottom edge.
func _playbill(s: Control, h: String, ally: String, y: float) -> float:
	var info: Dictionary = D.HOUSE[h]
	var hgt := 296.0
	UI.place(s, UI.paper(), Vector2(10, y), Vector2(520, hgt))
	UI.place(s, UI.panel(Color.TRANSPARENT, Color(0.42, 0.3, 0.16, 0.55), 6, 2), Vector2(22, y + 12), Vector2(496, hgt - 24))
	# portrait in a gilt frame
	UI.place(s, UI.panel(Color(0.12, 0.09, 0.07), Color.TRANSPARENT, 4), Vector2(32, y + 24), Vector2(86, 118))
	var art := UI.image("foes/%s.png" % info.art, Vector2(78, 106))
	UI.place(s, art, Vector2(36, y + 30))
	var fr := UI.image("ui/frame.png", Vector2(104, 136))
	fr.stretch_mode = TextureRect.STRETCH_SCALE
	UI.place(s, fr, Vector2(23, y + 15))
	# name, deck button, health and difficulty
	var hn := UI.fit_label(house_name(h, true), 21, 250, UI.INK, true)
	hn.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(s, hn, Vector2(136, y + 20), Vector2(250, 30))
	var deck_b := UI.button(UI.t("Колода", "Deck"), func():
		card_list(UI.t("С этими картами вы начнёте", "You start with these cards"), D.starter(h, ally), true), "dark", 15)
	deck_b.icon = UI.tex("icons/deck.png")
	deck_b.expand_icon = true
	deck_b.add_theme_constant_override("icon_max_width", 22)
	UI.place(s, deck_b, Vector2(392, y + 18), Vector2(118, 38))
	UI.place(s, UI.icon("heart", 24), Vector2(136, y + 56))
	var hl := UI.label(str(info.hp), 17, UI.INK, true)
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(s, hl, Vector2(164, y + 54), Vector2(40, 26))
	var lvl: int = info.get("lvl", 2)
	var marks: String = ["", UI.t("лёгкий", "easy"), UI.t("средний", "medium"), UI.t("трудный", "hard")][lvl]
	var dl := UI.label(UI.t("сложность:", "difficulty:"), 14, Color(0.36, 0.25, 0.14))
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(s, dl, Vector2(214, y + 56), Vector2(90, 24))
	for i in 3:
		var dot := UI.panel(Color(0.6, 0.2, 0.22) if i < lvl else Color(0.36, 0.25, 0.14, 0.25), Color(0.36, 0.25, 0.14), 6, 1)
		UI.place(s, dot, Vector2(300 + i * 16, y + 62), Vector2(12, 12))
	var ml := UI.label(marks, 15, Color(0.45, 0.16, 0.2), true)
	ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(s, ml, Vector2(354, y + 55), Vector2(150, 24))
	# motto
	var mo := UI.wrap_label(info.mru if UI.lang == "ru" else info.men, 15, 370, Color(0.45, 0.16, 0.2))
	mo.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(s, mo, Vector2(136, y + 84), Vector2(370, 50))
	# three tricks of the House
	var ty := y + 148.0
	for t in info.traits:
		var tx := 30.0
		UI.place(s, UI.medal(false, 30), Vector2(tx, ty))
		UI.place(s, UI.icon(t[0], 22), Vector2(tx + 4, ty + 4))
		var tl2 := UI.fit_label(t[1] if UI.lang == "ru" else t[2], 16, 440, UI.INK)
		tl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		UI.place(s, tl2, Vector2(tx + 38, ty + 1), Vector2(440, 28))
		ty += 30
	# the ally
	var ay := y + hgt - 56
	UI.place(s, UI.panel(Color(0.42, 0.3, 0.16, 0.35), Color.TRANSPARENT, 1), Vector2(40, ay - 4), Vector2(460, 1))
	var al := ""
	if ally == "": al = UI.t("Без союзника: в наградах только карты своего Дома и общие.", "No ally: rewards hold only your House's cards and common ones.")
	else:
		var sig: String = D.basics(ally)[2]
		al = UI.t("Союзник – %s: его карты в наградах, в колоде – «%s».", "Ally – %s: their cards in rewards, and \"%s\" in your deck.") % [house_name(ally, true), UI.name_of(D.cards[sig])]
		UI.place(s, UI.icon("seal", 30), Vector2(32, ay + 4))
	var all_ := UI.wrap_label(al, 14, 430, Color(0.45, 0.16, 0.2))
	all_.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	all_.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	all_.add_theme_constant_override("line_spacing", -3)
	UI.place(s, all_, Vector2(70, ay), Vector2(430, 44))
	return y + hgt

func _house_plaque(s: Control, h: String, pos: Vector2, sz: Vector2, lvl: int) -> void:
	var open := Meta.unlocked(h)
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	UI.place(s, btn, pos, sz)
	UI.place(btn, UI.wood(), Vector2.ZERO, sz)
	UI.place(btn, UI.panel(Color(0.05, 0.06, 0.07, 0.75), Color.TRANSPARENT, 6), Vector2(12, 12), sz - Vector2(24, 24))
	# the figure fills the plaque; the name rides on a ribbon at its feet
	var hero := UI.image("foes/%s.png" % D.HOUSE[h].art, Vector2(sz.x - 28, sz.y - 40))
	UI.place(btn, hero, Vector2(14, 10))
	if not open:
		hero.modulate = Color(0.05, 0.06, 0.08, 0.9)
		UI.place(btn, UI.icon("lock", 40), Vector2(sz.x / 2 - 20, sz.y / 2 - 44))
		var cond: String = say_line(D.UNLOCK[h])
		if h == "z": cond += UI.t(" · записки %d/9", " · notes %d/9") % Meta.notes_count()
		var cl := UI.wrap_label(cond, 12, sz.x - 30, UI.PAPER)
		cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UI.place(btn, UI.panel(Color(0.04, 0.05, 0.06, 0.8), Color.TRANSPARENT, 6), Vector2(12, sz.y - 62), Vector2(sz.x - 24, 50))
		UI.place(btn, cl, Vector2(15, sz.y - 62), Vector2(sz.x - 30, 50))
	else:
		UI.place(btn, UI.ribbon(), Vector2(-4, sz.y - 44), Vector2(sz.x + 8, 36))
		UI.place(btn, UI.fit_label(house_name(h), 14, sz.x - 70, UI.INK, true), Vector2(33, sz.y - 42), Vector2(sz.x - 66, 28))
		if lvl > 1:
			UI.place(btn, UI.medal(true, 30), Vector2(sz.x - 38, 8))
			UI.place(btn, UI.label(str(lvl), 14, UI.IVORY, true), Vector2(sz.x - 38, 8), Vector2(30, 30))
	for ch in btn.get_children(): ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if h == pick.main or h == pick.ally:
		var ring := UI.panel(Color.TRANSPARENT, UI.GOLD if h == pick.main else UI.TEAL_LIGHT, 8, 4)
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(btn, ring, Vector2(-3, -3), sz + Vector2(6, 6))
		var tag := UI.label(UI.t("главный", "main") if h == pick.main else UI.t("союзник", "ally"), 12, UI.INK, true)
		var tb := UI.panel(UI.GOLD if h == pick.main else Color("9cc3c0"), UI.INK, 6, 1)
		tb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(btn, tb, Vector2(8, 8), Vector2(80, 20))
		UI.place(btn, tag, Vector2(8, 8), Vector2(80, 20))
	if not open:
		btn.pressed.connect(func(): note("[b]%s[/b]\n%s" % [house_name(h, true), UI.t("Откроется: ", "Opens: ") + say_line(D.UNLOCK[h])]))
		return
	btn.pressed.connect(_house_tap.bind(h))

## A tap on another House makes it the ally; a tap on the ally swaps it with the main House.
func _house_tap(h: String) -> void:
	sfx("flip")
	if h == pick.ally:
		pick.ally = pick.main
		pick.main = h
	elif h != pick.main:
		pick.ally = h
	houses()

# ---------- custom ball ----------

func custom_ball() -> void:
	var s := _swap()
	back_cb = palazzo
	UI.backdrop(s, "bg/bg_event.jpg", 0.6)
	heading(s, UI.t("Бал по приглашению", "Ball by Invitation"), UI.top + 24)
	UI.place(s, UI.paper(), Vector2(20, UI.top + 90), Vector2(500, 110))
	UI.place(s, UI.label(UI.t("Сид бала (пусто – случайный)", "Seed of the ball (empty – random)"), 16, UI.INK, true), Vector2(40, UI.top + 106), Vector2(460, 22))
	var le := LineEdit.new()
	le.text = custom.seed
	le.placeholder_text = UI.t("например, ВЕНЕЦИЯ", "for example, VENICE")
	le.add_theme_font_override("font", UI.bold)
	le.add_theme_font_size_override("font_size", UI.fs(20))
	le.alignment = HORIZONTAL_ALIGNMENT_CENTER
	le.text_changed.connect(func(t): custom.seed = t)
	UI.place(s, le, Vector2(60, UI.top + 136), Vector2(420, 44))
	var y: float = UI.top + 216
	for m in D.MUTATORS:
		var on: bool = m in custom.mods
		var mt: Array = D.MUTATORS[m]
		var b := UI.button("", func():
			if m in custom.mods: custom.mods.erase(m)
			else: custom.mods.append(m)
			custom_ball(), "gold" if on else "dark", 16)
		UI.place(s, b, Vector2(20, y), Vector2(500, 66))
		var tl := UI.label(("✓ " if on else "") + say_line(mt), 18, UI.INK if on else UI.GOLD, true)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(b, tl, Vector2(26, 8), Vector2(450, 24))
		var dl := UI.fit_label(mt[2] if UI.lang == "ru" else mt[3], 14, 450, UI.INK if on else UI.PAPER)
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(b, dl, Vector2(26, 34), Vector2(450, 22))
		y += 72
	UI.place(s, shadow_label(UI.t("По приглашению мастерство не растёт и Круги не открываются.", "Invitation balls give no mastery and open no Circles."), 13), Vector2(0, y + 4), Vector2(540, 20))
	UI.place(s, UI.round_button("back", UI.t("Назад", "Back"), palazzo, 56), Vector2(8, H - 90))
	UI.place(s, UI.button(UI.t("Выбрать Дом", "Choose a House"), func():
		mode = "custom"
		houses(), "grand", 22), Vector2(110, H - 84), Vector2(420, 72))

# ---------- starting and resuming ----------

## Today's pair of Houses and mutator, the same for everyone on that day.
func _daily_setup() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(Meta.today())
	var pool := ["h", "d", "g", "f", "p", "s"]
	var main_h: String = pool[rng.randi() % pool.size()]
	pool.erase(main_h)
	var ally_h: String = pool[rng.randi() % pool.size()]
	var mods: Array = D.MUTATORS.keys()
	return {"main": main_h, "ally": ally_h, "mod": mods[rng.randi() % mods.size()], "seed": int(Meta.today())}

func start_daily() -> void:
	mode = "daily"
	var dm := _daily_setup()
	Meta.d.daily[Meta.today()] = {"night": 1, "row": 0, "won": false}
	_begin(dm.main, dm.ally, dm.seed, 0, [dm.mod])

func start_run(h: String, a: String) -> void:
	var seed_value := randi()
	var mods := []
	if mode == "custom":
		mods = custom.mods.duplicate()
		if custom.seed.strip_edges() != "": seed_value = absi(hash(custom.seed.strip_edges().to_upper()))
	if OS.has_environment("GUISE_SEED"): seed_value = int(OS.get_environment("GUISE_SEED"))
	_begin(h, a, seed_value, circle if mode == "normal" else 0, mods)

func _begin(h: String, a: String, seed_value: int, circle_n: int, mods: Array) -> void:
	run = R.new()
	var memento: Dictionary = Meta.d.memento if Meta.d.use_memento and mode == "normal" else {}
	run.start(h, a, seed_value, circle_n, levels(), mods, memento)
	run.daily = Meta.today() if mode == "daily" else ""
	Meta.d.runs += 1
	Meta.save()
	for c in run.deck: Meta.see("cards", c.id)
	var s := _swap()
	UI.backdrop(s, "bg/bg_event.jpg", 0.5)
	var pages := []
	if not Meta.d.intro:
		pages = D.story.intro.map(say_line)
		if Meta.d.get("prologue", false): pages = [say_line(D.story.intro[0]), UI.t("Вы ведь помните правило? Доживёте до утра – лицо ваше. Начнём с бального зала.", "You do remember the rule? Last until morning and the face is yours. We begin in the ballroom.")]
	else:
		pages.append(say_line(D.story.again[Meta.d.runs % D.story.again.size()]))
		if Meta.d.killer != "" and D.foes.has(Meta.d.killer) and not Meta.d.get("last_won", false):
			pages.append(say_line(D.story.after_death) % UI.name_of(D.foes[Meta.d.killer]))
	dialog(pages, func():
		Meta.d.intro = true
		Meta.save()
		night_intro())

func night_intro() -> void:
	var s := _swap()
	var n: int = run.night
	UI.backdrop(s, NIGHT_BG[n - 1], 0.5)
	music.play(NIGHT_MUSIC[n - 1])
	var nt: Dictionary = D.story.nights[n - 1]
	heading(s, say_line([nt.title_ru, nt.title_en]), H * 0.28)
	UI.place(s, shadow_label(say_line([nt.place_ru, nt.place_en]), 20, UI.IVORY, true), Vector2(0, H * 0.28 + 62), Vector2(540, 28))
	var b: Dictionary = D.foes[run.boss]
	UI.place(s, shadow_label(UI.t("Хозяин ночи: %s", "Host of the night: %s") % UI.name_of(b), 16), Vector2(0, H * 0.28 + 96), Vector2(540, 22))
	_save()
	dialog([say_line(D.story.night_start[n - 1])], show_map)

func _snapshot(entering := -1) -> Dictionary:
	return {"run": run.to_dict(), "mode": mode, "circle": circle, "entering": entering}

func _save(entering := -1) -> void:
	if run == null or run.dead or run.won: return
	Meta.save_run(_snapshot(entering))
	if run.daily != "":
		Meta.d.daily[run.daily] = {"night": run.night, "row": maxi(0, run.row), "won": false}
		Meta.save()

func resume() -> void:
	var snap := Meta.load_run()
	if not snap.has("run"):
		Meta.clear_run()
		title()
		return
	run = R.new()
	run.from_dict(snap.run)
	mode = snap.get("mode", "normal")
	circle = int(snap.get("circle", 0))
	var entering := int(snap.get("entering", -1))
	if entering >= 0: _enter(entering)
	else: show_map()

# ---------- overlays ----------

func _overlay(dim := 0.72, close_on_tap := true) -> Control:
	H = size.y
	var o := Control.new()
	o.size = size
	o.mouse_filter = Control.MOUSE_FILTER_STOP
	var c := ColorRect.new()
	c.color = Color(0.02, 0.04, 0.06, dim)
	c.size = size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.add_child(c)
	o.set_meta("closable", close_on_tap)
	if close_on_tap:
		o.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed: o.queue_free())
	overlays.add_child(o)
	return o

func rich(text: String, fs: int, width: float, color := UI.IVORY) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_override("normal_font", UI.regular)
	r.add_theme_font_override("bold_font", UI.bold)
	r.add_theme_font_size_override("normal_font_size", UI.fs(fs))
	r.add_theme_font_size_override("bold_font_size", UI.fs(fs))
	r.add_theme_color_override("default_color", color)
	r.custom_minimum_size = Vector2(width, 0)
	r.size = Vector2(width, 0)
	r.text = text
	return r

## A paper note in the middle of the screen; a tap closes it.
func note(bb: String, then := Callable()) -> void:
	var o := _overlay(0.6)
	if then.is_valid(): o.tree_exited.connect(then)
	var r := rich(bb, 17, 400, UI.INK)
	var holder := PanelContainer.new()
	var sb := UI.sbox("ui/parchment.png", 26, 34)
	holder.add_theme_stylebox_override("panel", sb)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(r)
	o.add_child(holder)
	await get_tree().process_frame
	if is_instance_valid(holder): holder.position = Vector2((540 - holder.size.x) / 2, (H - holder.size.y) / 2)

## One of the twelve notes, on parchment, with its title.
func story_note(i: int, then := Callable()) -> void:
	var n: Dictionary = D.story.notes[i]
	note("[center][b]%s[/b][/center]\n\n%s" % [UI.name_of(n), n.tru if UI.lang == "ru" else n.ten], then)

## The Master of Ceremonies speaks: pages of text with his portrait.
func dialog(pages: Array, then: Callable, who := "") -> void:
	if pages.is_empty():
		then.call()
		return
	var o := _overlay(0.45, false)
	var state := {"i": 0}
	# the box grows to the longest page; very long pages get a smaller hand
	var fsz := 18
	var th := 0.0
	while true:
		th = 0.0
		for pg in pages: th = maxf(th, text_h(pg, fsz, 460))
		if th <= 200 or fsz <= 14: break
		fsz -= 1
	var extra := maxf(0.0, th - 106)
	var y: float = H - 330.0 - extra
	UI.place(o, UI.wood(), Vector2(10, y - 6), Vector2(520, 252 + extra))
	var port := UI.image("bg/host.jpg", Vector2(120, 120), true)
	UI.place(o, port, Vector2(34, y - 62))
	var fr := UI.image("ui/frame.png", Vector2(156, 150))
	fr.stretch_mode = TextureRect.STRETCH_SCALE
	UI.place(o, fr, Vector2(16, y - 77))
	var nm := UI.label(who if who != "" else UI.t("Распорядитель", "Master of Ceremonies"), 17, UI.GOLD, true)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(o, nm, Vector2(184, y + 20), Vector2(320, 24))
	var text := UI.wrap_label(pages[0], fsz, 460, UI.IVORY)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	UI.place(o, text, Vector2(40, y + 78), Vector2(460, 110 + extra))
	var next := UI.button(UI.t("Дальше", "Next") if pages.size() > 1 else UI.t("Ясно", "Understood"), func(): pass, "gold", 18)
	next.pressed.connect(func():
		state.i += 1
		if state.i >= pages.size():
			o.queue_free()
			then.call()
		else:
			text.text = pages[state.i]
			if state.i == pages.size() - 1: next.text = UI.t("Ясно", "Understood"))
	UI.place(o, next, Vector2(356, y + 186 + extra), Vector2(144, 44))

## A teaching mark: a gold frame round one spot of the screen and the host's words beside it.
## "tap": the rest of the screen is dimmed and closed until «Дальше»; "do": nothing is blocked, the player acts.
func coach(rect: Rect2, text: String, mode: String, then := Callable(), skip := Callable()) -> Control:
	H = size.y
	var o := Control.new()
	o.size = size
	o.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlays.add_child(o)
	overlays.move_child(o, 0)
	var r := rect.grow(6)
	if mode == "tap":
		for part in [Rect2(0, 0, 540, r.position.y), Rect2(0, r.end.y, 540, H - r.end.y),
				Rect2(0, r.position.y, r.position.x, r.size.y), Rect2(r.end.x, r.position.y, 540 - r.end.x, r.size.y)]:
			var c := ColorRect.new()
			c.color = Color(0.02, 0.04, 0.06, 0.66)
			c.mouse_filter = Control.MOUSE_FILTER_STOP
			UI.place(o, c, part.position, part.size)
		var lid := Control.new()
		lid.mouse_filter = Control.MOUSE_FILTER_STOP
		UI.place(o, lid, r.position, r.size)
	var frame := UI.panel(Color.TRANSPARENT, UI.GOLD, 12, 3)
	UI.place(o, frame, r.position, r.size)
	var tw := frame.create_tween().set_loops()
	tw.tween_property(frame, "modulate:a", 0.35, 0.55).set_trans(Tween.TRANS_SINE)
	tw.tween_property(frame, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	var tw_w := 392.0
	var cfs := 16
	var th: float = text_h(text, cfs, tw_w)
	while th > H * 0.34 and cfs > 13:
		cfs -= 1
		th = text_h(text, cfs, tw_w)
	var bh := maxf(100.0, th + 84)
	var by: float
	if mode == "do": by = UI.top + 50
	elif r.get_center().y < H * 0.5: by = r.end.y + 14
	else: by = r.position.y - bh - 14
	by = clampf(by, UI.top + 8, H - bh - 8)
	var pp := UI.paper()
	pp.mouse_filter = Control.MOUSE_FILTER_STOP if mode == "tap" else Control.MOUSE_FILTER_IGNORE
	UI.place(o, pp, Vector2(12, by), Vector2(516, bh))
	var port := UI.image("bg/host.jpg", Vector2(70, 70), true)
	port.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(o, port, Vector2(30, by + 18))
	UI.place(o, UI.panel(Color.TRANSPARENT, UI.GOLD, 4, 2), Vector2(28, by + 16), Vector2(74, 74))
	var l := UI.wrap_label(text, cfs, tw_w, UI.INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	UI.place(o, l, Vector2(114, by + 16), Vector2(tw_w, th + 4))
	if skip.is_valid():
		var sk := UI.button(UI.t("Пропустить обучение", "Skip the lesson"), func():
			o.queue_free()
			skip.call(), "dark", 13)
		UI.place(o, sk, Vector2(114, by + bh - 50), Vector2(200, 38))
	if mode == "tap":
		var nx := UI.button(UI.t("Дальше", "Next"), func():
			o.queue_free()
			if then.is_valid(): then.call(), "gold", 17)
		UI.place(o, nx, Vector2(378, by + bh - 52), Vector2(134, 42))
	return o

## How tall a wrapped label of this text will be, measured the way Label lays it out.
func text_h(text: String, size: int, width: float) -> float:
	var para := TextParagraph.new()
	para.add_string(text, UI.regular, UI.fs(size))
	para.width = width
	para.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	return para.get_size().y + 6

## The host explains something the first time it turns up, and never again.
func tip(id: String, text: String) -> void:
	if OS.has_environment("GUISE_NOTIPS"): return
	if not Meta.d.has("tips"): Meta.d.tips = []
	if id in Meta.d.tips: return
	Meta.d.tips.append(id)
	Meta.save()
	tip_queue.append(Array(text.replace("[b]", "").replace("[/b]", "").split("\n\n")))
	if tip_queue.size() == 1: _next_tip()

## Tips that turn up together wait their turn instead of piling one on another.
func _next_tip() -> void:
	if tip_queue.is_empty(): return
	dialog(tip_queue[0], func():
		tip_queue.pop_front()
		_next_tip())

# ---------- small themed pieces ----------

## An oval plate with an icon and a short value: «+15», «−6», «записка». Returns its width.
func _chip(parent: Control, pos: Vector2, icon: String, text: String, good := true) -> float:
	var tw: float = UI.bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(15)).x if text != "" else 0.0
	var w := 46.0 + tw + (6.0 if text != "" else 0.0)
	var pl := UI.oval()
	pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not good: pl.modulate = Color(1.2, 0.82, 0.8)
	UI.place(parent, pl, pos, Vector2(w, 34))
	var ic := UI.icon(icon, 24)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(parent, ic, pos + Vector2(14, 5))
	if text != "":
		var l := UI.label(text, 15, UI.IVORY if good else Color("f2c9c4"), true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(parent, l, pos + Vector2(40, 3), Vector2(tw + 8, 28))
	return w

## A row of chips that wraps at the given width. Returns the height used.
func _chips(parent: Control, pos: Vector2, width: float, items: Array) -> float:
	var x := 0.0
	var y := 0.0
	for it in items:
		var tw: float = UI.bold.get_string_size(it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(15)).x
		if x > 0 and x + 52 + tw > width:
			x = 0
			y += 38
		x += _chip(parent, pos + Vector2(x, y), it[0], it[1], it[2]) + 6
	return y + 34 if not items.is_empty() else 0.0

func _signed(n: int) -> String:
	return ("+%d" % n) if n >= 0 else ("−%d" % -n)

## What an encounter choice will cost and give, as chips: [icon, text, good].
func _fx_chips(opt: Dictionary) -> Array:
	var out := []
	for fx in opt.fx:
		var n: int = fx[1] if fx.size() > 1 and fx[1] is int else 0
		var arg: String = str(fx[1]) if fx.size() > 1 else ""
		match fx[0]:
			"gold": out.append(["gold", _signed(n), n >= 0])
			"hp": out.append(["heart", _signed(n), n >= 0])
			"maxhp": out.append(["heart", UI.t("запас %s", "max %s") % _signed(n), n >= 0])
			"card":
				var bad: bool = D.cards[arg].rar == "x"
				out.append(["deck", UI.name_of(D.cards[arg]), not bad])
			"relic": out.append(["chest", UI.t("диковина", "curio"), true])
			"upgrade": out.append(["star", UI.t("улучшить %d", "improve %d") % n, true])
			"rare": out.append(["wreath", UI.t("редкая карта", "rare card"), true])
			"remove": out.append(["broken", UI.t("убрать карту", "remove a card"), true])
			"gamble": out.append(["gold", "±%d" % n, true])
			"crew": out.append(["crew", UI.name_of(D.crew[arg]) if D.crew.has(arg) else UI.t("кукла в свиту", "a puppet"), true])
			"edition":
				var ed: Array = D.EDITIONS[arg] if D.EDITIONS.has(arg) else ["", ""]
				out.append([arg if arg in ["gilt", "lace", "seal", "crack"] else "gilt", (ed[0] if UI.lang == "ru" else ed[1]).to_lower() if ed[0] != "" else UI.t("отделка", "finish"), true])
			"note": out.append(["letter", UI.t("записка", "a note"), true])
			"transform": out.append(["flip", UI.t("превратить %d", "transform %d") % n, true])
			"fight": out.append(["elite", UI.t("опасный гость", "dangerous guest"), false])
	return out

## What the gains of a choice actually do, in words: the chips name them, this explains them.
func _fx_words(opt: Dictionary) -> String:
	var out := []
	for fx in opt.fx:
		var arg: String = str(fx[1]) if fx.size() > 1 else ""
		match fx[0]:
			"card":
				var c := D.new_card(arg)
				var cd: Dictionary = D.cards[arg]
				var t := TX.plain(TX.side_text(D.side_of(c), false))
				if cd.rar == "x":
					var sd := D.side_of(c)
					var what := UI.t("сыграть нельзя", "cannot be played") if sd.cost >= 9 else UI.t("ничего не делает, но отнимает %d такт и место в руке", "does nothing but costs %d beat and a hand slot") % sd.cost
					var rest := t.replace(UI.t("Разовая.", "Once."), "").strip_edges()
					if rest != "": what += " · " + rest
					out.append(UI.t("[b]%s[/b] – проклятие в колоду: %s.", "[b]%s[/b] – a curse for your deck: %s.") % [UI.name_of(cd), what])
				elif cd.nf: out.append("[b]%s[/b]: %s" % [UI.name_of(cd), t])
				else:
					var c2 := c.duplicate()
					c2.face = true
					out.append(UI.t("[b]%s[/b]: Маска – %s Лицо – %s", "[b]%s[/b]: Mask – %s Face – %s") % [UI.name_of(cd), t, TX.plain(TX.side_text(D.side_of(c2), true))])
			"relic": out.append(UI.t("[b]Диковина[/b] – случайная, действует до конца забега.", "[b]Curio[/b] – a random one, works for the rest of the run."))
			"upgrade": out.append(UI.t("[b]Улучшение[/b]: %d случайных карт колоды станут сильнее.", "[b]Improve[/b]: %d random cards of your deck get stronger.") % int(fx[1]))
			"rare": out.append(UI.t("[b]Редкая карта[/b]: выбор одной из трёх.", "[b]Rare card[/b]: pick one of three."))
			"remove": out.append(UI.t("[b]Убрать карту[/b]: вы сами выберете, от какой избавиться.", "[b]Remove a card[/b]: you choose which one goes."))
			"gamble": out.append(UI.t("[b]Ставка[/b]: пополам – выиграете %d или потеряете %d.", "[b]Stake[/b]: even odds to win %d or lose %d.") % [int(fx[1]), int(fx[1])])
			"crew":
				if D.crew.has(arg): out.append(UI.t("[b]%s[/b] – в свиту: %s", "[b]%s[/b] joins the troupe: %s") % [UI.name_of(D.crew[arg]), TX.plain(TX.crew_text(null, {"id": arg, "left": D.crew[arg].cd}))])
				else: out.append(UI.t("[b]Кукла[/b] – случайная, встаёт в свиту и сама действует в бою.", "[b]Puppet[/b] – a random one, joins your troupe and acts on its own in duels."))
			"edition":
				if D.EDITIONS.has(arg): out.append(TX.edition_text(arg) + UI.t(" Карту выберете сами.", " You choose the card."))
			"note": out.append(UI.t("[b]Записка[/b] – кусочек тайны Распорядителя.", "[b]A note[/b] – a piece of the host's secret."))
			"transform": out.append(UI.t("[b]Превращение[/b]: %d случайных карт превратятся в другие случайные карты.", "[b]Transform[/b]: %d random cards turn into other random cards.") % int(fx[1]))
			"fight": out.append(UI.t("[b]Бой[/b] с опасным гостем – за победу награда как за опасного.", "[b]A duel[/b] with a dangerous guest – the reward is as for one."))
	return "  ".join(out)

## A guest's card: portrait in a gilded frame, its numbers, who they are and why they came, and side by side the guise and what is under it (shown once you have torn it off).
func foe_card(id: String, rows := [], bare_now := false) -> void:
	var f: Dictionary = D.foes[id]
	var lo: Dictionary = D.lore.get(id, {})
	var ru := UI.lang == "ru"
	var o := _overlay(0.9, false)
	o.set_meta("closable", true)
	var bare_known: bool = id in Meta.d.get("seen_bare", []) or bare_now
	var boss: bool = f.get("boss", false)
	var elite: bool = f.get("elite", false)
	UI.place(o, UI.wood(), Vector2(8, UI.top + 8), Vector2(524, H - UI.top - 16))
	# hosts of a night get a crimson inner rim, dangerous guests a gold one
	if boss or elite:
		UI.place(o, UI.panel(Color.TRANSPARENT, UI.CRIMSON if boss else UI.GOLD, 10, 3), Vector2(20, UI.top + 20), Vector2(500, H - UI.top - 40))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UI.place(o, sc, Vector2(28, UI.top + 30), Vector2(486, H - UI.top - 118))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	vb.custom_minimum_size.x = 478
	sc.add_child(vb)
	# head: a big portrait, the name, the epithet, the rank, health and poise as plaques
	var head := Control.new()
	head.custom_minimum_size = Vector2(478, 282)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(head)
	# the figure sits well inside the carved frame, so the ornament never covers it
	UI.place(head, UI.panel(Color(0.05, 0.08, 0.09), Color.TRANSPARENT, 4), Vector2(15, 15), Vector2(180, 250))
	var pic := UI.image("foes/%s%s.png" % [id, "_bare" if bare_now and UI.tex("foes/%s_bare.png" % id) != null else ""], Vector2(146, 214))
	UI.place(head, pic, Vector2(32, 33))
	var fr := UI.image("ui/frame.png", Vector2(210, 280))
	fr.stretch_mode = TextureRect.STRETCH_SCALE
	UI.place(head, fr, Vector2(0, 0))
	var nm := UI.wrap_label(UI.name_of(f), 25, 262, UI.GOLD)
	nm.add_theme_font_override("font", UI.bold)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(head, nm, Vector2(218, 6), Vector2(262, 66))
	if not lo.is_empty():
		var ep := UI.wrap_label(lo.tru if ru else lo.ten, 16, 258, UI.IVORY)
		ep.add_theme_font_override("font", UI.regular)
		ep.modulate = Color(1, 1, 1, 0.85)
		ep.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		ep.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		UI.place(head, ep, Vector2(218, 72), Vector2(258, 48))
	var rank := UI.t("Хозяин ночи", "Host of a night") if boss else (UI.t("Опасный гость", "Dangerous guest") if elite else UI.t("Гость бала", "Guest of the ball"))
	UI.place(head, UI.ribbon(), Vector2(212, 124), Vector2(240, 38))
	UI.place(head, UI.fit_label(rank, 14, 156, UI.INK, true), Vector2(254, 127), Vector2(156, 28))
	var poise: int = f.stages[0].poise if f.has("stages") else f.poise
	_stat_plaque(head, Vector2(218, 174), "heart", str(int(f.hp)), UI.t("здоровье", "health"))
	_stat_plaque(head, Vector2(350, 174), "mask", str(int(poise)), UI.t("спесь", "poise"))
	# in a duel: what it is doing right now comes first
	if not rows.is_empty(): _foe_rows(vb, rows)
	# who they are and why they came
	if not lo.is_empty():
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", UI.sbox("ui/parchment.png", 26, 24))
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(pc)
		pc.add_child(rich("%s\n\n[b]%s[/b] %s" % [lo.lru if ru else lo.len, UI.t("Зачем на балу.", "Why here."), lo.wru if ru else lo.wen], 16, 430, UI.INK))
	if f.has("rru"):
		var pr := PanelContainer.new()
		pr.add_theme_stylebox_override("panel", UI.sbox("ui/parchment.png", 26, 20))
		pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(pr)
		pr.add_child(rich("[b]%s[/b] %s" % [UI.t("Правило зала.", "House rule."), f.rru if ru else f.ren], 15, 430, UI.INK))
	# under the guise: the two of them side by side
	if not lo.is_empty():
		var utext: String = (lo.bru if ru else lo.ben) if bare_known else UI.t("Неизвестно. Сорвите с этого гостя личину – и узнаете, кто под ней.", "Unknown. Tear this guest's guise off and you will see what is under it.")
		var uh: float = text_h(utext, 15, 430) + 330
		var ub := Control.new()
		ub.custom_minimum_size = Vector2(478, uh)
		ub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(ub)
		UI.place(ub, UI.board(), Vector2.ZERO, Vector2(478, uh))
		var ul := UI.label(UI.t("Под личиной", "Under the guise"), 19, UI.GOLD, true)
		UI.place(ub, ul, Vector2(0, 12), Vector2(478, 28))
		for side in 2:
			var px := 24.0 + side * 222
			UI.place(ub, UI.panel(Color(0.02, 0.02, 0.03), UI.GOLD_DARK if side == 0 else UI.CRIMSON, 6, 2), Vector2(px, 46), Vector2(208, 236))
			var img := UI.image("foes/%s%s.png" % [id, "_bare" if side == 1 else ""], Vector2(196, 224))
			if side == 1 and not bare_known: img.modulate = Color(0, 0, 0, 1)
			UI.place(ub, img, Vector2(px + 6, 52))
			if side == 1 and not bare_known:
				UI.place(ub, UI.label("?", 64, UI.GOLD_DARK, true), Vector2(px, 120), Vector2(208, 80))
			var cap := UI.label(UI.t("в личине", "in the guise") if side == 0 else UI.t("без личины", "unmasked"), 14, UI.PAPER if side == 0 else UI.ROSE, true)
			UI.place(ub, cap, Vector2(px, 284), Vector2(208, 22))
		var ut := UI.wrap_label(utext, 15, 430, UI.PAPER if bare_known else Color(UI.PAPER, 0.6))
		ut.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		ut.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		UI.place(ub, ut, Vector2(24, 312), Vector2(430, uh - 316))
	UI.place(o, UI.button(UI.t("Закрыть", "Close"), o.queue_free, "dark", 18), Vector2(170, H - 76), Vector2(200, 50))

## A number on a plaque with its emblem and a small name under it.
func _stat_plaque(parent: Control, pos: Vector2, icon: String, value: String, name_text: String) -> void:
	UI.place(parent, UI.board(), pos, Vector2(122, 92))
	UI.place(parent, UI.icon(icon, 34), pos + Vector2(14, 16))
	var v := UI.label(value, 28, UI.IVORY, true)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(parent, v, pos + Vector2(54, 10), Vector2(66, 44))
	UI.place(parent, UI.label(name_text, 13, UI.GOLD), pos + Vector2(0, 58), Vector2(122, 22))

func _foe_rows(vb: Control, rows: Array) -> void:
	if true:
		var bp := PanelContainer.new()
		bp.add_theme_stylebox_override("panel", UI.sbox("ui/parchment.png", 26, 20))
		bp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(bp)
		var rv := VBoxContainer.new()
		rv.add_theme_constant_override("separation", 8)
		bp.add_child(rv)
		for r in rows:
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 10)
			rv.add_child(hb)
			var md := Control.new()
			md.custom_minimum_size = Vector2(36, 36)
			md.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(md)
			UI.place(md, UI.medal(false, 36), Vector2.ZERO)
			UI.place(md, UI.icon(r[0], 24), Vector2(6, 6))
			var rt := rich(r[1], 15, 380, UI.INK)
			rt.custom_minimum_size.x = 380
			hb.add_child(rt)

## A parchment sheet over the screen: an optional picture, a title and rows of [icon, bbcode].
func sheet(title_text: String, rows: Array, picture := "", then := Callable()) -> void:
	var o := _overlay(0.7)
	if then.is_valid(): o.tree_exited.connect(then)
	var holder := PanelContainer.new()
	holder.add_theme_stylebox_override("panel", UI.sbox("ui/parchment.png", 26, 30))
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.add_child(holder)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(head)
	if picture != "":
		var pic := UI.image(picture, Vector2(84, 110))
		pic.custom_minimum_size = Vector2(84, 110)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(pic)
	var tl := UI.wrap_label(title_text, 20, 330 if picture != "" else 420, UI.INK)
	tl.add_theme_font_override("font", UI.bold)
	tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.add_child(tl)
	for r in rows:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(hb)
		var md := Control.new()
		md.custom_minimum_size = Vector2(40, 40)
		md.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(md)
		UI.place(md, UI.medal(false, 40), Vector2.ZERO)
		UI.place(md, UI.icon(r[0], 28), Vector2(6, 6))
		var rt := rich(r[1], 15, 380, UI.INK)
		rt.custom_minimum_size.x = 380
		hb.add_child(rt)
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(holder): holder.position = Vector2((540 - holder.size.x) / 2, maxf(UI.top + 10, (H - holder.size.y) / 2))

## A card with both sides, word explanations and action buttons: acts = [[text, callable, enabled, kind], ...]
func zoom(c: Dictionary, b, acts: Array) -> void:
	var o := _overlay(0.82)
	var tall := H >= 1000
	var kb := 2.05 if tall else 1.6
	var ko := 1.12 if tall else 0.98
	var nf: bool = D.cards[c.id].nf
	# the abilities of both sides, measured first so the whole block can be centred
	var keys: Array = TX.badges(D.side_of(c), nf)
	if not nf:
		for k in TX.badges(D.other_side(c)):
			if not k in keys: keys.append(k)
	var rows := []
	if c.get("ed", "") != "": rows.append([c.ed, TX.edition_text(c.ed)])
	# every puppet the card calls gets its own plate with its portrait, so it is clear which doll comes
	var dolls := []
	for sd in ([D.side_of(c)] if nf else [D.side_of(c), D.other_side(c)]):
		for fx in sd.fx:
			if fx[0] == "summon" and not fx[1] in dolls: dolls.append(fx[1])
	for id in dolls:
		var cdd: Dictionary = D.crew[id]
		rows.append(["crew/" + id, "[b]%s.[/b] %s" % [UI.name_of(cdd), TX.puppet_act(id, b) + "."]])
	for k in keys.slice(0, 4 - dolls.size()): rows.append([TX.kw_icon(k), "[b]%s.[/b] %s" % [TX.gloss_name(k), TX.gloss_body(k)]])
	# the emblems on both sides, explained in a compact legend
	var icons: Array = TX.icons_in(TX.side_text(D.side_of(c), c.face, null, c))
	if not nf:
		for k in TX.icons_in(TX.side_text(D.other_side(c), not c.face, null, c)):
			if not k in icons: icons.append(k)
	# an emblem whose ability has its own plate below is not explained twice
	var row_icons := rows.map(func(r): return r[0])
	icons = icons.filter(func(k): return TX.ICON_GLOSS.has(k) and not k in row_icons)
	var leg_rows := []
	for k in icons:
		var g: Array = TX.ICON_GLOSS[k]
		var lt: String = (g[0] if UI.lang == "ru" else g[1]) + " – " + (g[2] if UI.lang == "ru" else g[3])
		leg_rows.append(maxf(30.0, text_h(lt, 14, 450) + 8))
	var legend_h := 0.0
	for h in leg_rows: legend_h += h
	if not icons.is_empty(): legend_h += 16.0
	var heights := []
	var rows_h := 0.0
	for r in rows:
		var plain: String = r[1].replace("[b]", "").replace("[/b]", "")
		var th: float = UI.regular.get_multiline_string_size(plain, HORIZONTAL_ALIGNMENT_LEFT, 410, UI.fs(15)).y * 1.08
		var rh := maxf(52.0, th + 20)
		heights.append(rh)
		rows_h += rh + 8
	var card_h := Card.BASE.y * kb
	var btn_y := H - 84.0
	var total := card_h + (20.0 + rows_h if not rows.is_empty() else 0.0) + legend_h
	var two := false
	if total > btn_y - UI.top - 32 and not icons.is_empty():
		# too tall: the legend keeps only the names, two to a line
		two = true
		legend_h = 16.0 + ceili(icons.size() / 2.0) * 30.0
		total = card_h + (20.0 + rows_h if not rows.is_empty() else 0.0) + legend_h
	var y: float = UI.top + 16 + maxf(0, (btn_y - 16 - UI.top - 16 - total) / 2)
	# the card and its other side
	var big := Card.make(c, kb, b)
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bw0 := Card.BASE.x * kb
	UI.place(o, big, Vector2(14 if not nf else 270 - bw0 / 2, y))
	var side_name := UI.t("Без оборота – у карты одна сторона", "No reverse – the card has one side") if nf else (UI.t("Сторона: Лицо", "Side: Face") if c.face else UI.t("Сторона: Маска", "Side: Mask"))
	if D.side_of(c).type == "P": side_name += UI.t(" · Манера: действует до конца боя", " · Manner: lasts the whole duel")
	var snl := UI.fit_label(side_name, 14, 520, UI.PAPER)
	UI.place(o, snl, Vector2(10, y + card_h + 2), Vector2(520, 18))
	if not nf:
		var other := Card.make(c, ko, b, 0 if c.face else 1)
		other.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ox := 540 - 12 - Card.BASE.x * ko
		var oy := y + (card_h - Card.BASE.y * ko) / 2 + 34
		UI.place(o, other, Vector2(ox, oy))
		UI.place(o, UI.icon("flip", 34), Vector2(14 + bw0 + (ox - 14 - bw0) / 2 - 17, oy + Card.BASE.y * ko / 2 - 17))
	# ability plates, like the tooltips beside a card
	var ry: float = y + card_h + 26
	if not icons.is_empty():
		var lp := UI.panel(Color(0.04, 0.05, 0.06, 0.82), Color(UI.GOLD, 0.45), 8, 1)
		lp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(o, lp, Vector2(16, ry - 6), Vector2(508, legend_h - 4))
		for i in icons.size():
			var g: Array = TX.ICON_GLOSS[icons[i]]
			var lx := 28.0 + (250.0 if two and i % 2 == 1 else 0.0)
			var ly := ry + 2 + (i / 2) * 30.0
			if not two:
				ly = ry + 2
				for j in i: ly += leg_rows[j]
			UI.place(o, UI.icon(icons[i], 24), Vector2(lx, ly))
			var txt := "[b][color=#%s]%s[/color][/b]" % [UI.GOLD.to_html(false), g[0] if UI.lang == "ru" else g[1]]
			if not two: txt += " – " + (g[2] if UI.lang == "ru" else g[3])
			var gl := rich(txt, 14, 220.0 if two else 450.0, UI.PAPER)
			UI.place(o, gl, Vector2(lx + 32, ly + 2))
		ry += legend_h + 4
	for i in rows.size():
		var r: Array = rows[i]
		var rh: float = heights[i]
		var plate := UI.board()
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(o, plate, Vector2(16, ry), Vector2(508, rh))
		if r[0].begins_with("crew/"):
			UI.place(o, UI.image(r[0] + ".png", Vector2(48, 52)), Vector2(22, ry + (rh - 52) / 2))
		else:
			UI.place(o, UI.medal(false, 40), Vector2(26, ry + (rh - 40) / 2))
			UI.place(o, UI.icon(r[0], 28), Vector2(32, ry + (rh - 40) / 2 + 6))
		var rt := rich(r[1], 15, 410, UI.PAPER)
		UI.place(o, rt, Vector2(80, ry + 10))
		ry += rh + 8
	if acts.is_empty():
		UI.place(o, shadow_label(UI.t("Нажмите в любом месте, чтобы закрыть", "Tap anywhere to close"), 14), Vector2(0, H - 56), Vector2(540, 22))
	var bx := 20.0
	var bw := (500.0 - (acts.size() - 1) * 10) / maxf(1, acts.size())
	for a in acts:
		# the label shrinks to its share of the row, so a long one never pushes into its neighbour
		var bfs := 19
		while bfs > 12 and UI.bold.get_string_size(a[0], HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(bfs)).x > bw - 22: bfs -= 1
		var btn := UI.button(a[0], func():
			o.queue_free()
			a[1].call(), a[3] if a.size() > 3 else "gold", bfs)
		btn.clip_text = true
		btn.disabled = not a[2]
		UI.place(o, btn, Vector2(bx, maxf(btn_y, ry + 8)), Vector2(bw, 60))
		bx += bw + 10

## A scrolling grid of cards. With on_pick, a tap opens the card with a "choose" button.
func card_list(title_text: String, cards: Array, sorted := false, on_pick := Callable(), pick_text := "", closable := true) -> Control:
	var o := _overlay(0.9, false)
	heading(o, title_text, UI.top + 14, 22)
	var list := cards.duplicate()
	if sorted: list.sort_custom(func(a, b): return D.cards[a.id].idx < D.cards[b.id].idx)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UI.place(o, sc, Vector2(14, UI.top + 62), Vector2(512, H - UI.top - 140))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	sc.add_child(grid)
	for c in list:
		var node := Card.make(c, 0.8)
		node.mouse_filter = Control.MOUSE_FILTER_PASS
		node.gui_input.connect(func(e):
			if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				if on_pick.is_valid():
					zoom(c, null, [[pick_text, func():
						o.queue_free()
						on_pick.call(c), true]])
				else: zoom(c, null, []))
		grid.add_child(node)
	if list.is_empty():
		UI.place(o, UI.label(UI.t("Здесь пусто", "Nothing here"), 18, UI.PAPER), Vector2(0, H * 0.4), Vector2(540, 30))
	if closable:
		o.set_meta("closable", true)
		UI.place(o, UI.button(UI.t("Закрыть", "Close"), o.queue_free, "dark", 18), Vector2(180, H - 64), Vector2(180, 46))
	return o

func top_bar(parent: Control, show_hp := true) -> void:
	var y: float = UI.top
	UI.place(parent, UI.board(), Vector2(-14, -24), Vector2(568, y + 72))
	var x := 10.0
	if show_hp:
		UI.place(parent, UI.icon("heart", 24), Vector2(x, y + 9))
		var hl := UI.label("%d/%d" % [run.hp, run.max_hp], 17, UI.IVORY, true)
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		UI.place(parent, hl, Vector2(x + 28, y + 8), Vector2(70, 26))
		x += 98
	UI.place(parent, UI.icon("gold", 24), Vector2(x, y + 9))
	var gl := UI.label(str(run.gold), 17, UI.GOLD, true)
	gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(parent, gl, Vector2(x + 28, y + 8), Vector2(50, 26))
	x += 72
	# the troupe that follows you between duels
	if show_hp and not run.crew.is_empty():
		var cb := UI.button("", func(): note("\n\n".join(run.crew.map(func(id): return TX.crew_text(null, {"id": id, "left": D.crew[id].cd})))), "dark", 14)
		UI.place(parent, cb, Vector2(x, y + 5), Vector2(34, 34))
		var ci := UI.icon("crew", 26)
		ci.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(cb, ci, Vector2(4, 4))
		var cn := UI.label(str(run.crew.size()), 12, UI.GOLD, true)
		cn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(cb, cn, Vector2(18, 18), Vector2(16, 16))
		x += 38
	var room := 540 - 176 - x
	var per := minf(32.0, room / maxf(1, run.relics.size()))
	for id in run.relics:
		var r: Dictionary = D.relics[id]
		var ic := UI.image("relics/%s.png" % id, Vector2(30, 30))
		ic.mouse_filter = Control.MOUSE_FILTER_STOP
		ic.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed: sheet(UI.name_of(r), [["chest", r.tru if UI.lang == "ru" else r.ten]], "relics/%s.png" % id))
		UI.place(parent, ic, Vector2(x, y + 6))
		x += per
	# the settings, the rules among them
	var gear := UI.button("", settings, "dark", 14)
	UI.place(parent, gear, Vector2(540 - 172, y + 5), Vector2(36, 34))
	var gi := UI.icon("gear", 24)
	gi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(gear, gi, Vector2(6, 5))
	var db := UI.button(UI.t(" вся колода %d", " deck %d") % run.deck.size(), func(): card_list(UI.t("Ваша колода", "Your deck"), run.deck, true), "dark", 14)
	db.icon = UI.tex("icons/deck.png")
	db.expand_icon = true
	db.add_theme_constant_override("icon_max_width", 22)
	UI.place(parent, db, Vector2(540 - 130, y + 5), Vector2(122, 34))

func rules() -> void:
	var rows := [
		["flip", UI.t("[b]Две стороны.[/b] Сыгранная карта уходит в сброс перевёрнутой: Маска вернётся Лицом, Лицо – Маской.", "[b]Two sides.[/b] A played card goes to the discard flipped: a Mask returns as a Face, a Face as a Mask.")],
		["cour", TX.gloss("cour")], ["comp", TX.gloss("comp")], ["mask", TX.gloss("poise")],
		["sleeve", UI.t("[b]Переворот и рукав.[/b] Раз в ход карту в руке можно перевернуть даром, а одну – спрятать в рукав до следующего хода.", "[b]Flip and sleeve.[/b] Once a turn you may flip a card in hand for free, and tuck one into your sleeve until next turn.")],
	]
	if run != null:
		if "d" in run.houses(): rows.append(["ail", TX.gloss("ail")])
		if "g" in run.houses(): rows.append(["shard", TX.gloss("shard")])
		if "f" in run.houses(): rows.append(["retal", TX.gloss("retal")])
		if "p" in run.houses(): rows.append(["crew", TX.gloss("crew")])
		if "s" in run.houses(): rows.append(["dn", TX.gloss("dn")])
		if "z" in run.houses(): rows.append(["seal_nf", TX.gloss("nf")])
		if not run.mods.is_empty(): rows.append(["seal", UI.t("[b]Правила бала:[/b] ", "[b]Ball rules:[/b] ") + ", ".join(run.mods.map(func(m): return say_line(D.MUTATORS[m])))])
		if run.circle > 0: rows.append(["wreath", UI.t("[b]Круг %d.[/b] ", "[b]Circle %d.[/b] ") % run.circle + say_line(D.CIRCLES[run.circle]) + UI.t(" И всё, что ниже.", " And all below.")])
	sheet(UI.t("Правила бала", "Rules of the ball"), rows)

# ---------- the night map ----------

func _node_pos(r: int, c: int) -> Vector2:
	var y0 := H - 86.0
	var step := (y0 - UI.top - 190.0) / (R.ROWS - 1)
	if r >= R.ROWS: return Vector2(270, UI.top + 112)
	return Vector2(84 + c * 124 + sin(r * 12.9 + c * 78.2) * 15, y0 - r * step)

func show_map() -> void:
	_save()
	var s := _swap()
	back_cb = func(): _ask(UI.t("Покинуть бал?", "Leave the ball?"), UI.t("Бал сохранён – его можно продолжить из главного меню.", "The ball is saved – you can continue it from the main menu."), UI.t("В меню", "To the menu"), title)
	UI.backdrop(s, NIGHT_BG[run.night - 1], 0.42)
	music.play(NIGHT_MUSIC[run.night - 1])
	var opts: Array = run.choices()
	var next_row: int = run.row + 1
	for r in R.ROWS:
		for c in R.COLS:
			var nd = run.map[r][c]
			if nd == null: continue
			var targets: Array = nd.next if r < R.ROWS - 1 else [0]
			for nc in targets:
				var ln := Line2D.new()
				ln.width = 3
				var active: bool = r == run.row and c == run.col
				ln.default_color = Color(0.82, 0.66, 0.34, 0.95) if active else Color(0.94, 0.89, 0.78, 0.3)
				ln.points = PackedVector2Array([_node_pos(r, c), _node_pos(r + 1, int(nc))])
				s.add_child(ln)
	var boss_def: Dictionary = D.foes[run.boss]
	for r in range(R.ROWS + 1):
		for c in (R.COLS if r < R.ROWS else 1):
			var kind := "boss"
			var done := false
			if r < R.ROWS:
				var nd2 = run.map[r][c]
				if nd2 == null: continue
				kind = nd2.kind
				done = nd2.done
			var open: bool = r == next_row and c in opts
			var here: bool = r == run.row and c == run.col
			var d := 72.0 if kind == "boss" else 52.0
			var pos := _node_pos(r, c) - Vector2(d, d) / 2
			var plate := UI.medal(here, d)
			UI.place(s, plate, pos)
			var ic := UI.icon(KIND[kind][0], d - 20)
			UI.place(s, ic, pos + Vector2(10, 10))
			var hit := Control.new()
			UI.place(s, hit, pos - Vector2(8, 8), Vector2(d + 16, d + 16))
			if not here and (done or r <= run.row):
				plate.modulate = Color(1, 1, 1, 0.45)
				ic.modulate = Color(1, 1, 1, 0.45)
			if open:
				plate.pivot_offset = Vector2(d, d) / 2
				var tw := plate.create_tween().set_loops()
				tw.tween_property(plate, "scale", Vector2(1.14, 1.14), 0.6).set_trans(Tween.TRANS_SINE)
				tw.tween_property(plate, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_SINE)
				hit.gui_input.connect(func(e):
					if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: _enter(c))
			else:
				var desc: String = UI.t(KIND[kind][3], KIND[kind][4])
				var nm: String = UI.t(KIND[kind][1], KIND[kind][2])
				if kind == "boss":
					nm = UI.name_of(boss_def)
					desc = TX.rule_text({"def": boss_def}) if boss_def.has("rru") else ""
				hit.gui_input.connect(func(e):
					if e is InputEventMouseButton and e.pressed: note("[b]%s[/b]\n%s" % [nm, desc]))
	UI.place(s, shadow_label(UI.name_of(boss_def), 14, UI.GOLD, true), Vector2(170, UI.top + 150), Vector2(200, 20))
	top_bar(s)
	var nt: Dictionary = D.story.nights[run.night - 1]
	heading(s, say_line([nt.title_ru, nt.title_en]), UI.top + 48, 24)
	var tip := shadow_label(UI.t("Выберите, куда идти дальше", "Choose where to go next"), 15)
	UI.place(s, tip, Vector2(0, H - 40), Vector2(540, 22))
	tip("map", UI.t("Это карта ночи. Путь идёт снизу вверх – к хозяину ночи. Пульсируют места, куда можно пойти сейчас. Нажмите на любой другой значок – узнаете, что там.", "This is the map of the night. The way runs upwards, to the host of the night. The pulsing spots are where you can go now. Tap any other mark to see what is there."))

func _enter(c: int) -> void:
	_save(c)
	sfx("card")
	var kind: String = run.enter(c)
	# A resumed duel goes straight from the title theme to combat.
	if kind in ["fight", "elite", "boss"]:
		duel(kind)
		return
	music.play(NIGHT_MUSIC[run.night - 1])
	match kind:
		"shop":
			shop_stock = run.shop()
			for id in shop_stock.cards: Meta.see("cards", id)
			for id in shop_stock.relics: Meta.see("relics", id)
			shop()
		"rest": rest()
		"event": event()

func _leave() -> void:
	run.finish_node()
	show_map()

# ---------- duel and reward ----------

func duel(kind: String) -> void:
	H = size.y
	var b = run.battle(kind)
	music.play(["boss"] if kind == "boss" else (["elite", "duel"] if kind == "elite" else ["duel"]))
	for f in b.foes: Meta.see("foes", f.id)
	Meta.save()
	if screen != null: screen.queue_free()
	for o in overlays.get_children(): o.queue_free()
	var v := BV.new()
	screen = v
	add_child(v)
	move_child(overlays, -1)
	v.setup(b, self, kind)
	v.finished.connect(func(_res): _after_duel(b, kind))
	if not Meta.d.lesson:
		v.tutor_start()
	elif false:
		dialog([
			UI.t("Правила у нас простые. У каждой карты две стороны: Маска и Лицо. Сыграли карту – она ушла в сброс другой стороной вверх.", "Our rules are simple. Every card has two sides: a Mask and a Face. Play a card and it goes to the discard with the other side up."),
			UI.t("Маска надёжна. Лицо резче: оно сбивает с гостя спесь. Собьёте до нуля – личина слетит, гость пропустит ход и станет уязвим. А потом рассердится.", "A Mask is dependable. A Face is sharper: it breaks a guest's Poise. Break it to zero and the guise flies off: the guest loses a turn and is exposed. And then gets angry."),
			UI.t("Чередуйте: Маска, Лицо, Маска. Каждая смена стороны даёт Кураж, а Кураж умножает всё, что написано на картах.", "Alternate: Mask, Face, Mask. Every change of side gives Flair, and Flair multiplies whatever the cards say."),
			UI.t("Раз в ход любую карту в руке можно перевернуть даром, а одну – спрятать в рукав. Нажмите на карту, чтобы рассмотреть обе стороны, или просто тащите её на гостя.", "Once a turn you may flip any card in hand for free and tuck one into your sleeve. Tap a card to see both sides, or just drag it onto a guest."),
		], func():
			Meta.d.lesson = true
			Meta.save())
	elif kind == "boss" and D.foes[run.boss].has("rru"):
		dialog([UI.t("Хозяин этой ночи – %s. %s", "The host of this night is %s. %s") % [UI.name_of(D.foes[run.boss]), TX.rule_text({"def": D.foes[run.boss]})]], func(): pass)

func _after_duel(b, kind: String) -> void:
	var reward: Dictionary = run.after_battle(b, kind)
	if run.dead or run.won:
		if run.won: ending()
		else: result()
		return
	music.play(NIGHT_MUSIC[run.night - 1])
	if reward.boss:
		_boss_reward(reward)
		return
	run.add_relic(reward.relic)
	if reward.relic != "": Meta.see("relics", reward.relic)
	for id in reward.cards: Meta.see("cards", id)
	Meta.save()
	_save()
	var s := _swap()
	UI.backdrop(s, ["bg/bg_battle.jpg", "bg/bg_battle2.jpg", "bg/bg_battle3.jpg"][run.night - 1], 0.66)
	top_bar(s)
	heading(s, UI.t("Гость откланялся", "The guest takes a bow"), UI.top + 70)
	sfx("coin")
	# the one who bowed out, as you last saw them
	var top_f: Dictionary = b.foes[0]
	for f in b.foes:
		if int(f.max) > int(top_f.max): top_f = f
	var py: float = UI.top + 124
	var bare: bool = not top_f.masked and UI.tex("foes/%s_bare.png" % top_f.id) != null
	UI.place(s, UI.panel(Color(0.05, 0.07, 0.08), Color.TRANSPARENT, 4), Vector2(42, py + 8), Vector2(80, 100))
	UI.place(s, UI.image("foes/%s%s.png" % [top_f.id, "_bare" if bare else ""], Vector2(74, 96)), Vector2(45, py + 10))
	var pf := UI.image("ui/frame.png", Vector2(104, 124))
	pf.stretch_mode = TextureRect.STRETCH_SCALE
	UI.place(s, pf, Vector2(30, py - 4))
	var fname := UI.fit_label(UI.name_of(top_f.def) + (UI.t(" – без личины", " – unmasked") if not top_f.masked else ""), 18, 370, UI.IVORY, true)
	fname.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(s, fname, Vector2(150, py + 10), Vector2(370, 26))
	var lo: Dictionary = D.lore.get(top_f.id, {})
	if not lo.is_empty():
		var ep := UI.fit_label(lo.tru if UI.lang == "ru" else lo.ten, 15, 370, UI.ROSE)
		ep.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		UI.place(s, ep, Vector2(150, py + 36), Vector2(370, 22))
	UI.place(s, UI.icon("gold", 34), Vector2(150, py + 66))
	var gl := UI.label("+%d %s" % [reward.gold, UI.plural(reward.gold, "дукат", "дуката", "дукатов") if UI.lang == "ru" else "ducats"], 22, UI.GOLD, true)
	gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(s, gl, Vector2(190, py + 66), Vector2(300, 34))
	var y: float = UI.top + 250
	if reward.relic != "":
		_relic_row(s, reward.relic, y, UI.t("Диковина: ", "Curio: "))
		y += 100
	UI.place(s, UI.label(UI.t("Возьмите одну карту в колоду", "Take one card into your deck"), 18, UI.IVORY, true), Vector2(0, y), Vector2(540, 26))
	_offer(s, reward.cards, y + 40, UI.t("Взять", "Take"), func(id):
		run.add_card(id)
		_leave())
	UI.place(s, UI.button(UI.t("Обойдусь", "No, thank you"), _leave, "dark", 18), Vector2(170, H - 80), Vector2(200, 46))
	if reward.relic != "": tip("relic", UI.t("Диковина работает сама, до конца бала. Забыли, что она делает, – нажмите на её значок вверху.", "A curio works by itself until the ball is over. Forgot what it does? Tap its mark at the top."))
	tip("reward", UI.t("Одну карту можно взять в колоду – или отказаться. Чем меньше колода, тем чаще приходят лучшие карты. Под каждой картой – её вторая сторона.", "You may take one card into your deck – or refuse. The smaller the deck, the more often your best cards come. Under each card is its other side."))

func _gold_line(s: Control, n: int, y: float) -> void:
	UI.place(s, UI.icon("gold", 30), Vector2(200, y))
	var gl := UI.label("+%d %s" % [n, UI.plural(n, "дукат", "дуката", "дукатов") if UI.lang == "ru" else "ducats"], 20, UI.GOLD, true)
	gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(s, gl, Vector2(236, y), Vector2(200, 30))

func _relic_row(s: Control, id: String, y: float, prefix := "") -> Button:
	var r: Dictionary = D.relics[id]
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	UI.place(s, btn, Vector2(34, y - 6), Vector2(472, 96))
	UI.place(btn, UI.board(), Vector2.ZERO, Vector2(472, 96))
	UI.place(btn, UI.image("relics/%s.png" % r.id, Vector2(60, 60)), Vector2(16, 14))
	var rn := UI.fit_label(prefix + UI.name_of(r), 18, 360, UI.GOLD, true)
	rn.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(btn, rn, Vector2(86, 8), Vector2(370, 26))
	var rt := UI.wrap_label(r.tru if UI.lang == "ru" else r.ten, 14, 370, UI.IVORY)
	rt.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	rt.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	rt.add_theme_constant_override("line_spacing", -3)
	UI.place(btn, rt, Vector2(86, 34), Vector2(370, 52))
	for ch in btn.get_children(): ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return btn

## After a host of the night: ducats, a found note, one of three curios, then a rare card.
func _boss_reward(reward: Dictionary) -> void:
	var note_i := Meta.add_note()
	for id in reward.relics: Meta.see("relics", id)
	for id in reward.cards: Meta.see("cards", id)
	Meta.save()
	var s := _swap()
	UI.backdrop(s, ["bg/bg_battle.jpg", "bg/bg_battle2.jpg", "bg/bg_battle3.jpg"][run.night - 1], 0.7)
	top_bar(s)
	heading(s, UI.t("Хозяин ночи повержен", "The host of the night falls"), UI.top + 70)
	sfx("win")
	_gold_line(s, reward.gold, UI.top + 126)
	var y: float = UI.top + 168
	if note_i >= 0:
		var nb := UI.button(UI.t("Он обронил записку: «%s»", "He dropped a note: \"%s\"") % UI.name_of(D.story.notes[note_i]), func(): story_note(note_i), "dark", 15)
		UI.place(s, nb, Vector2(40, y), Vector2(460, 44))
		y += 56
	UI.place(s, UI.label(UI.t("Выберите одну диковину", "Choose one curio"), 18, UI.IVORY, true), Vector2(0, y), Vector2(540, 26))
	y += 34
	for id in reward.relics:
		var rb := _relic_row(s, id, y)
		rb.pressed.connect(func():
			sfx("coin")
			run.add_relic(id)
			_boss_cards(reward))
		y += 102
	if reward.relics.is_empty():
		UI.place(s, UI.button(UI.t("Дальше", "Continue"), func(): _boss_cards(reward), "gold", 20), Vector2(170, H - 90), Vector2(200, 52))
	if note_i >= 0: story_note(note_i)

func _boss_cards(reward: Dictionary) -> void:
	var s := _swap()
	UI.backdrop(s, NIGHT_BG[run.night - 1], 0.7)
	top_bar(s)
	heading(s, UI.t("Редкая карта", "A rare card"), UI.top + 70)
	_offer(s, reward.cards, UI.top + 150, UI.t("Взять", "Take"), func(id):
		run.add_card(id)
		_next_night())
	UI.place(s, UI.button(UI.t("Обойдусь", "No, thank you"), _next_night, "dark", 18), Vector2(170, H - 80), Vector2(200, 46))

func _next_night() -> void:
	var healed: int = run.next_night()
	_save()
	var line := UI.t("Ночь кончается. До следующей вы успеваете отдохнуть: +%d здоровья.", "The night ends. You rest until the next: +%d health.") % healed
	if healed <= 0: line = UI.t("Ночь кончается. Отдыха не будет – следующая начинается сразу.", "The night ends. There is no rest – the next one starts at once.")
	dialog([line], night_intro)

## A row of new cards to choose from; tapping one opens it with the action button.
func _offer(parent: Control, ids: Array, y: float, act_text: String, on_take: Callable) -> void:
	var n := ids.size()
	var k := 1.12 if n <= 3 else 0.84
	var w := Card.BASE.x * k
	var gap := (540.0 - n * w) / (n + 1)
	for i in n:
		var c := D.new_card(ids[i])
		var node := Card.make(c, k)
		node.mouse_filter = Control.MOUSE_FILTER_STOP
		node.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				zoom(c, null, [[act_text, func(): on_take.call(ids[i]), true]]))
		UI.place(parent, node, Vector2(gap + i * (w + gap), y))
		if D.cards[ids[i]].nf: continue
		var bk := k * (0.85 if H >= 1100 else 0.66)
		var back := Card.make(c, bk, null, 1)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(parent, back, Vector2(gap + i * (w + gap) + (w - Card.BASE.x * bk) / 2, y + Card.BASE.y * k + 10))

# ---------- shop, balcony, events ----------

const SHOP_LINES := [
	["Лица не продаю. Только то, что поверх.", "I do not sell faces. Only what goes over them."],
	["Всё ручной работы. Кроме цен – их делает Распорядитель.", "All handmade. Except the prices – the Master sets those."],
	["Эту карту уже держали трое. Двое дожили до утра.", "Three people have held this card. Two lasted till morning."],
	["Торгуйтесь сколько угодно. Я глух на оба уха под этой маской.", "Haggle all you like. Under this mask I am deaf in both ears."],
	["Я леплю личины сто лет. Себе так и не слепил.", "I have moulded guises for a hundred years. Never managed one for myself."],
]

func shop() -> void:
	var s := _swap()
	UI.backdrop(s, "bg/bg_shop.jpg", 0.55)
	top_bar(s)
	# the mask-maker behind his counter, with a word for the customer
	var hy: float = UI.top + 54
	UI.place(s, UI.panel(Color(0.05, 0.07, 0.08), Color.TRANSPARENT, 4), Vector2(22, hy + 8), Vector2(80, 102))
	UI.place(s, UI.image("foes/moulder.png", Vector2(74, 98)), Vector2(25, hy + 10))
	var mf := UI.image("ui/frame.png", Vector2(104, 126))
	mf.stretch_mode = TextureRect.STRETCH_SCALE
	UI.place(s, mf, Vector2(10, hy - 4))
	UI.place(s, UI.paper(), Vector2(118, hy + 6), Vector2(406, 104))
	var who := UI.label(UI.t("Лавка масочника", "The Mask-Maker's Shop"), 17, UI.CRIMSON, true)
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(s, who, Vector2(142, hy + 18), Vector2(370, 24))
	var line: Array = SHOP_LINES[(run.row * 7 + run.night) % SHOP_LINES.size()]
	var ll := UI.wrap_label("«%s»" % say_line(line), 15, 366, UI.INK)
	ll.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	ll.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	UI.place(s, ll, Vector2(142, hy + 44), Vector2(366, 60))
	# cards on the baize counter, each with a price tag
	var ids: Array = shop_stock.cards
	var k := 0.92 if H >= 1000 else 0.8
	var w := Card.BASE.x * k
	var y0: float = hy + 128
	var row_h := Card.BASE.y * k + 34
	UI.place(s, UI.nine("ui/baize.png", 30, 30, 30, 30), Vector2(10, y0 - 10), Vector2(520, row_h * 2 + 14))
	for i in ids.size():
		var id: String = ids[i]
		var in_row := 3 if i < 3 else ids.size() - 3
		var gap := (540.0 - in_row * w) / (in_row + 1)
		var x := gap + (i % 3) * (w + gap)
		var cy := y0 + (i / 3) * row_h
		if id == "":
			var sold := UI.label(UI.t("продано", "sold"), 15, Color(UI.PAPER, 0.5), true)
			UI.place(s, sold, Vector2(x, cy + Card.BASE.y * k / 2 - 12), Vector2(w, 24))
			continue
		var c := D.new_card(id)
		var price: int = run.price(id)
		var node := Card.make(c, k)
		node.mouse_filter = Control.MOUSE_FILTER_STOP
		node.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				zoom(c, null, [[UI.t("Купить за %d", "Buy for %d") % price, func():
					run.gold -= price
					run.add_card(id)
					shop_stock.cards[i] = ""
					sfx("coin")
					shop(), run.gold >= price]]))
		UI.place(s, node, Vector2(x, cy))
		_price_tag(s, Vector2(x + w / 2 - 34, cy + Card.BASE.y * k + 4), price)
	# curios on the shelf
	var y: float = y0 + 2 * row_h + 16
	var rp: int = run.relic_price()
	for id in shop_stock.relics:
		var r: Dictionary = D.relics[id]
		var rbtn := Button.new()
		rbtn.flat = true
		rbtn.focus_mode = Control.FOCUS_NONE
		UI.place(s, rbtn, Vector2(14, y - 4), Vector2(512, 84))
		UI.place(rbtn, UI.board(), Vector2.ZERO, Vector2(512, 84))
		UI.place(rbtn, UI.medal(false, 66), Vector2(10, 9))
		UI.place(rbtn, UI.image("relics/%s.png" % id, Vector2(48, 48)), Vector2(19, 18))
		var rn := UI.fit_label(UI.name_of(r), 17, 290, UI.GOLD, true)
		rn.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		UI.place(rbtn, rn, Vector2(86, 6), Vector2(290, 24))
		var rt := UI.wrap_label(r.tru if UI.lang == "ru" else r.ten, 12, 300, UI.PAPER)
		rt.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		rt.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		rt.add_theme_constant_override("line_spacing", -3)
		UI.place(rbtn, rt, Vector2(86, 30), Vector2(300, 48))
		_price_tag(rbtn, Vector2(410, 24), rp)
		for ch in rbtn.get_children(): ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if run.gold >= rp:
			rbtn.pressed.connect(func():
				run.gold -= rp
				run.add_relic(id)
				shop_stock.relics.erase(id)
				sfx("coin")
				shop())
		else: rbtn.modulate = Color(0.62, 0.62, 0.65)
		y += 88
	# the master's services
	var sw := 248.0
	if shop_stock.remove > 0:
		_service(s, Vector2(16, y + 2), Vector2(sw, 62), "broken", UI.t("Убрать карту", "Remove a card"), shop_stock.remove, func():
			card_list(UI.t("Какую карту убрать?", "Which card to remove?"), run.deck, true, func(c):
				run.deck.erase(c)
				run.gold -= shop_stock.remove
				shop_stock.remove = 0
				shop(), UI.t("Убрать", "Remove")), run.gold >= shop_stock.remove)
	if shop_stock.edition > 0:
		_service(s, Vector2(276, y + 2), Vector2(sw, 62), "gilt", UI.t("Отделка карты", "Finish a card"), shop_stock.edition, func():
			_edition_flow("any_pick", func():
				run.gold -= shop_stock.edition
				shop_stock.edition = 0
				sfx("coin")
				shop()), run.gold >= shop_stock.edition and not run.editable().is_empty())
	UI.place(s, UI.button(UI.t("Уйти", "Leave"), _leave, "gold", 20), Vector2(170, H - 66), Vector2(200, 50))
	tip("shop", UI.t("Лавка масочника. Карты и диковины – за дукаты, нажмите, чтобы купить. «Убрать карту» избавит колоду от слабой, «Отделка карты» навсегда добавит ей свойство.", "The mask-maker's shop. Cards and curios cost ducats: tap to buy. «Remove a card» rids the deck of a weak one, «Finishing» gives a card a lasting extra."))

## A parchment price tag with a coin; rose when you cannot pay.
func _price_tag(parent: Control, pos: Vector2, price: int) -> void:
	UI.place(parent, UI.panel(Color("e8d9b5"), Color("8a6a2a"), 6, 2), pos, Vector2(68, 28))
	UI.place(parent, UI.icon("gold", 20), pos + Vector2(10, 5))
	var pl := UI.label(str(price), 16, UI.INK if run.gold >= price else UI.CRIMSON, true)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(parent, pl, pos + Vector2(32, 2), Vector2(40, 26))

## A service plaque: emblem, name, price.
func _service(parent: Control, pos: Vector2, sz: Vector2, icon: String, title_text: String, price: int, cb: Callable, enabled: bool) -> void:
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	UI.place(parent, btn, pos, sz)
	UI.place(btn, UI.board(), Vector2.ZERO, sz)
	UI.place(btn, UI.medal(true, sz.y - 14), Vector2(8, 7))
	UI.place(btn, UI.icon(icon, sz.y - 30), Vector2(16, 15))
	var tl := UI.fit_label(title_text, 16, sz.x - sz.y - 20, UI.GOLD, true)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(btn, tl, Vector2(sz.y + 2, 6), Vector2(sz.x - sz.y - 14, 24))
	UI.place(btn, UI.icon("gold", 18), Vector2(sz.y + 2, 34))
	var pl := UI.label(str(price), 15, UI.IVORY if enabled else UI.ROSE, true)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(btn, pl, Vector2(sz.y + 24, 31), Vector2(60, 24))
	for ch in btn.get_children(): ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if enabled: btn.pressed.connect(func():
		sfx("card")
		cb.call())
	else: btn.modulate = Color(0.6, 0.6, 0.62)

## Choose a card, then (for "any_pick") one of the four finishes; ed may also be a fixed finish or "any" (random).
func _edition_flow(ed: String, done: Callable) -> void:
	card_list(UI.t("Какую карту отделать?", "Which card to finish?"), run.editable(), true, func(c):
		if ed != "any_pick":
			run.set_edition(c, ed)
			note(TX.edition_text(c.ed), done)
			return
		var o := _overlay(0.92, false)
		heading(o, UI.t("Какая отделка?", "Which finish?"), UI.top + 20, 24)
		var y: float = UI.top + 90
		for e in D.EDITIONS:
			var et: Array = D.EDITIONS[e]
			var btn := UI.button("", func():
				o.queue_free()
				run.set_edition(c, e)
				done.call(), "dark", 16)
			UI.place(o, btn, Vector2(30, y), Vector2(480, 90))
			var ic := UI.icon(e, 60)
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			UI.place(btn, ic, Vector2(16, 15))
			var tl := UI.label(say_line(et), 19, UI.GOLD, true)
			tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			UI.place(btn, tl, Vector2(92, 14), Vector2(370, 26))
			var dl := UI.wrap_label(et[2] if UI.lang == "ru" else et[3], 14, 370, UI.PAPER)
			dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			UI.place(btn, dl, Vector2(92, 42), Vector2(370, 40))
			y += 100
		o.set_meta("closable", true)
		UI.place(o, UI.button(UI.t("Назад", "Back"), o.queue_free, "dark", 17), Vector2(190, H - 70), Vector2(160, 46)),
		UI.t("Выбрать", "Choose"))

func rest() -> void:
	var s := _swap()
	UI.backdrop(s, "bg/bg_balcony.jpg", 0.3)
	top_bar(s)
	heading(s, UI.t("Балкон", "The Balcony"), UI.top + 70)
	_story_paper(s, UI.t("Музыка сюда почти не долетает. Можно перевести дух – или заняться личиной, пока никто не видит.", "The music barely reaches here. You can catch your breath – or see to your guise while nobody is looking."), UI.top + 132)
	var heal := mini(int(run.max_hp * run.heal_rate()), run.max_hp - run.hp)
	var hs := UI.t("+%d здоровья: будет %d из %d", "+%d health: %d of %d") % [heal, run.hp + heal, run.max_hp] if heal > 0 else UI.t("Вы и так полны сил", "You are already at full strength")
	# a health bar: what you have and what the rest would bring
	var by: float = H - 352
	UI.place(s, UI.board(), Vector2(24, by - 10), Vector2(492, 46))
	UI.place(s, UI.icon("heart", 26), Vector2(40, by - 2))
	UI.place(s, UI.panel(Color(0, 0, 0, 0.65), UI.INK, 5, 1), Vector2(74, by), Vector2(330, 20))
	if heal > 0: UI.place(s, UI.panel(UI.GREEN, Color.TRANSPARENT, 4), Vector2(75, by + 1), Vector2(328.0 * (run.hp + heal) / run.max_hp, 18))
	UI.place(s, UI.panel(UI.CRIMSON, Color.TRANSPARENT, 4), Vector2(75, by + 1), Vector2(328.0 * run.hp / run.max_hp, 18))
	var hl := UI.label("%d → %d / %d" % [run.hp, run.hp + heal, run.max_hp] if heal > 0 else "%d / %d" % [run.hp, run.max_hp], 15, UI.IVORY, true)
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(s, hl, Vector2(414, by - 4), Vector2(100, 28))
	_plaque(s, Vector2(24, H - 300), Vector2(492, 116), "heart", UI.t("Перевести дух", "Catch your breath"), hs, func():
		run.rest_heal()
		_leave())
	_plaque(s, Vector2(24, H - 172), Vector2(492, 116), "star", UI.t("Поправить личину", "Mend the guise"), UI.t("Улучшить одну сторону карты – числа на ней вырастут", "Improve one side of a card – its numbers grow"), func():
		var cards: Array = []
		for u in run.upgradable():
			if not cards.any(func(x): return is_same(x, u[0])): cards.append(u[0])
		card_list(UI.t("Какую карту улучшить?", "Which card to improve?"), cards, true, _upgrade_pick, UI.t("Выбрать", "Choose")), not run.upgradable().is_empty())
	tip("rest", UI.t("Балкон: передышка. Можно вернуть часть здоровья или улучшить одну сторону карты – выберите что-то одно.", "The balcony: a breather. Win back some health or improve one side of a card – pick one."))

func _upgrade_pick(c: Dictionary) -> void:
	var o := _overlay(0.97, false)
	heading(o, UI.t("Какую сторону улучшить?", "Which side to improve?"), UI.top + 20, 24)
	var y: float = UI.top + 80
	var k := minf(0.95, (H - UI.top - 240) / 2 / Card.BASE.y)
	var keys := ["m"] if D.cards[c.id].nf else ["m", "f"]
	for key in keys:
		var side := 1 if key == "f" else 0
		var now := Card.make(c, k, null, side)
		UI.place(o, now, Vector2(60, y))
		var up_c := c.duplicate()
		up_c["up_" + key] = true
		var after := Card.make(up_c, k, null, side)
		UI.place(o, after, Vector2(540 - 60 - Card.BASE.x * k, y))
		UI.place(o, UI.label("→", 40, UI.GOLD, true), Vector2(240, y + Card.BASE.y * k / 2 - 30), Vector2(60, 50))
		var done: bool = c["up_" + key]
		var label := UI.t("Улучшить", "Improve") if D.cards[c.id].nf else (UI.t("Улучшить Лицо", "Improve the Face") if side == 1 else UI.t("Улучшить Маску", "Improve the Mask"))
		var bt := UI.button(UI.t("уже улучшена", "already improved") if done else label, func():
			c["up_" + key] = true
			o.queue_free()
			sfx("coin")
			_leave(), "gold", 16)
		bt.disabled = done
		UI.place(o, bt, Vector2(170, y + Card.BASE.y * k + 6), Vector2(200, 40))
		y += Card.BASE.y * k + 58
	o.set_meta("closable", true)
	UI.place(o, UI.button(UI.t("Назад", "Back"), o.queue_free, "dark", 17), Vector2(190, H - 60), Vector2(160, 42))

func event() -> void:
	var e: Dictionary = run.next_event()
	var s := _swap()
	UI.backdrop(s, "bg/bg_library.jpg" if e.id == "library" else "bg/bg_event.jpg", 0.55)
	top_bar(s)
	heading(s, UI.name_of(e), UI.top + 70)
	var story: String = e.tru if UI.lang == "ru" else e.ten
	# each choice: its title, chips with costs and gains, and under them in words what the less obvious gains do
	var plans := []
	var total := 0.0
	for opt in e.opts:
		var words := _fx_words(opt)
		var wh := 0.0
		if words != "":
			wh = UI.regular.get_multiline_string_size(TX.plain(words), HORIZONTAL_ALIGNMENT_LEFT, 444, UI.fs(13)).y * 1.12 + 6
		var items := _fx_chips(opt)
		for nd in opt.need:
			if nd[0] == "gold" and not opt.fx.any(func(f): return f[0] == "gold" and f[1] < 0) and not opt.fx.any(func(f): return f[0] == "gamble"):
				items.push_front(["gold", "−%d" % nd[1], false])
			elif nd[0] == "gold" and opt.fx.any(func(f): return f[0] == "gamble"):
				items.push_front(["gold", UI.t("ставка %d", "stake %d") % nd[1], false])
		if items.is_empty(): items = [["door", UI.t("ничего не будет", "nothing happens"), true]]
		var oh := 86.0 + wh
		plans.append([opt, items, words, oh])
		total += oh + 10
	# the vignette takes whatever room the story and the choices leave
	var paper_h: float = UI.regular.get_multiline_string_size(story, HORIZONTAL_ALIGNMENT_LEFT, 432, UI.fs(17)).y * 1.1 + 44
	var room: float = H - 30 - total - (UI.top + 128) - paper_h - 24
	var pic := clampf(room, 0, 280)
	var py: float = UI.top + 128
	if pic >= 130:
		_event_pic(s, e.id, Vector2(270 - pic / 2, py), pic)
		py += pic + 12
	py = _story_paper(s, story, py)
	var y: float = maxf(py + 18, H - 30 - total)
	if y + total > H - 10:
		y = maxf(UI.top + 120, H - 10 - total)
	for pl in plans:
		var opt: Dictionary = pl[0]
		var oh: float = pl[3]
		var ok: bool = run.can_take(opt)
		var btn := Button.new()
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		UI.place(s, btn, Vector2(24, y), Vector2(492, oh))
		var bd := UI.board()
		bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(btn, bd, Vector2.ZERO, Vector2(492, oh))
		var title_text: String = (opt.ru if UI.lang == "ru" else opt.en).split(" · ")[0]
		var tl := UI.fit_label(title_text, 19, 450, UI.GOLD, true)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(btn, tl, Vector2(24, 8), Vector2(450, 28))
		_chips(btn, Vector2(20, 42), 450, pl[1])
		if pl[2] != "":
			var wl := rich(pl[2], 13, 444, UI.PAPER)
			UI.place(btn, wl, Vector2(24, 80))
		for ch in btn.get_children(): ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ok: btn.pressed.connect(func():
			sfx("card")
			_event_result(e, opt))
		else:
			btn.modulate = Color(0.55, 0.55, 0.58)
			var lk := UI.label(UI.t("не по карману", "can't afford"), 13, UI.ROSE, true)
			lk.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			lk.mouse_filter = Control.MOUSE_FILTER_IGNORE
			UI.place(btn, lk, Vector2(300, 10), Vector2(170, 22))
		y += oh + 10
	tip("event", UI.t("Случай: в коридорах бала каждый выбор чего-то стоит или что-то даёт. Серые варианты сейчас не по карману.", "An encounter: in the corridors every choice costs or gives something. Greyed-out options are beyond you for now."))

## The vignette of an encounter in a gilded frame.
func _event_pic(s: Control, id: String, pos: Vector2, side: float) -> void:
	if UI.tex("events/%s.png" % id) == null: return
	UI.place(s, UI.panel(Color(0, 0, 0, 0.5), Color.TRANSPARENT, 6), pos + Vector2(4, 6), Vector2(side, side))
	UI.place(s, UI.image("events/%s.png" % id, Vector2(side - 28, side - 28), true), pos + Vector2(14, 14))
	var fr := UI.image("ui/frame.png", Vector2(side, side))
	fr.stretch_mode = TextureRect.STRETCH_SCALE
	UI.place(s, fr, pos)

## A story passage on a sheet of parchment with a drop cap. Returns the bottom edge.
func _story_paper(s: Control, text: String, y: float, width := 492.0) -> float:
	var inner := width - 60
	var th: float = UI.regular.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, inner, UI.fs(17)).y * 1.1
	var h := th + 44
	UI.place(s, UI.paper(), Vector2(270 - width / 2, y), Vector2(width, h))
	var l := UI.wrap_label(text, 17, inner, UI.INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	UI.place(s, l, Vector2(270 - inner / 2, y + 22), Vector2(inner, th))
	return y + h

func _event_result(e: Dictionary, opt: Dictionary) -> void:
	var out: Dictionary = run.apply_option(opt)
	if out.has("fight"):
		duel("elite")
		return
	var s := _swap()
	UI.backdrop(s, "bg/bg_library.jpg" if e.id == "library" else "bg/bg_event.jpg", 0.55)
	top_bar(s)
	heading(s, UI.name_of(e), UI.top + 70)
	var text: String = opt.rru if UI.lang == "ru" else opt.ren
	if out.has("win"):
		text = UI.t("Кости катятся долго. Чёт. Сова молча отсчитывает ваш выигрыш.", "The dice roll for a long time. Even. The owl counts out your winnings in silence.") if out.win \
			else UI.t("Нечет. «Приходите ещё», – говорит сова и прячет ваши дукаты.", "Odd. \"Do come again,\" says the owl, pocketing your ducats.")
	var bits := []
	if out.has("gold"): bits.append(["gold", UI.t("%s дукатов", "%s ducats") % _signed(out.gold), out.gold >= 0])
	if out.has("hp"): bits.append(["heart", UI.t("%s здоровья", "%s health") % _signed(out.hp), out.hp >= 0])
	if out.has("maxhp"): bits.append(["heart", UI.t("запас здоровья %s", "max health %s") % _signed(out.maxhp), out.maxhp >= 0])
	for id in out.cards:
		Meta.see("cards", id)
		bits.append(["deck", UI.name_of(D.cards[id]), D.cards[id].rar != "x"])
	if out.get("relic", "") != "":
		Meta.see("relics", out.relic)
		bits.append(["chest", UI.name_of(D.relics[out.relic]), true])
	for u in out.upgraded:
		bits.append(["star", "%s+ (%s)" % [UI.name_of(D.cards[u[0].id]), UI.t("Лицо", "Face") if u[1] == "f" else UI.t("Маска", "Mask")], true])
	if out.get("crew", "") != "": bits.append(["crew", UI.name_of(D.crew[out.crew]), true])
	for t in out.get("transformed", []):
		bits.append(["flip", "%s → %s" % [UI.name_of(D.cards[t[0]]), UI.name_of(D.cards[t[1]])], true])
		Meta.see("cards", t[1])
	Meta.save()
	var py: float = UI.top + 128
	var pside := clampf(H - 560 - UI.top, 0, 220)
	if pside >= 130 and UI.tex("events/%s.png" % e.id) != null:
		_event_pic(s, e.id, Vector2(270 - pside / 2, py), pside)
		py += pside + 12
	py = _story_paper(s, text, py)
	if not bits.is_empty():
		var bh := 40.0 + bits.size() * 0.0
		var tmp := Control.new()
		tmp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(s, tmp, Vector2(0, 0), Vector2(540, 10))
		bh = _chips(tmp, Vector2(44, py + 30), 452, bits)
		var bd := UI.board()
		bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(s, bd, Vector2(24, py + 14), Vector2(492, bh + 34))
		s.move_child(tmp, -1)
		py += bh + 48
	if out.has("note"):
		var ni := Meta.add_note()
		Meta.save()
		if ni >= 0:
			story_note(ni)
			UI.place(s, UI.button(UI.t("Перечитать: «%s»", "Read again: \"%s\"") % UI.name_of(D.story.notes[ni]), func(): story_note(ni), "dark", 15), Vector2(40, py + 14), Vector2(460, 44))
		else: bits.append(UI.t("Записка оказалась знакомой.", "The note turned out to be one you know."))
	if out.has("pick_rare"):
		for id in out.pick_rare: Meta.see("cards", id)
		UI.place(s, UI.label(UI.t("Возьмите одну", "Take one"), 18, UI.IVORY, true), Vector2(0, py + 14), Vector2(540, 26))
		_offer(s, out.pick_rare, py + 50, UI.t("Взять", "Take"), func(id):
			run.add_card(id)
			_leave())
		return
	if out.has("remove"):
		UI.place(s, UI.button(UI.t("Выбрать карту", "Choose a card"), func():
			card_list(UI.t("От какой карты избавиться?", "Which card to get rid of?"), run.deck, true, func(c):
				run.deck.erase(c)
				_leave(), UI.t("Избавиться", "Get rid of")), "gold", 19), Vector2(150, H - 150), Vector2(240, 52))
		return
	if out.has("edition") and not run.editable().is_empty():
		UI.place(s, UI.button(UI.t("Выбрать карту", "Choose a card"), func(): _edition_flow(out.edition, _leave), "gold", 19), Vector2(150, H - 150), Vector2(240, 52))
		return
	UI.place(s, UI.button(UI.t("Дальше", "Continue"), _leave, "gold", 20), Vector2(170, H - 110), Vector2(200, 52))

# ---------- the end of the run ----------

## Morning after the third night: the host offers you his face. With enough notes there is a door.
func ending() -> void:
	var s := _swap()
	music.play("dawn")
	# dawn at last: the corridor window from the prologue, or the attic when a door is waiting
	UI.backdrop(s, "bg/bg_attic.jpg" if Meta.notes_count() >= 9 else "bg/bg_story6.jpg", 0.25)
	# the face on offer: someone else's, worn for a hundred years, and a different one every win
	_gift_face(s, Vector2(270, UI.top + 40 + minf(120, maxf(0, H - 960) * 0.5)), 300, 1.8)
	var pages: Array = D.story.ending_offer.map(say_line)
	dialog(pages, func():
		var o := _overlay(0.3, false)
		heading(o, UI.t("Утро", "Morning"), H * 0.52)
		var take: Dictionary = D.story.ending_take
		UI.place(o, UI.button(UI.t("Надеть лицо", "Put on the face"), func(): _ending_text(take, "take"), "grand", 24), Vector2(60, H * 0.62), Vector2(420, 74))
		var door: Dictionary = D.story.ending_door
		var can_door := Meta.notes_count() >= 9
		var db := UI.button(UI.t("Пойти к двери", "Walk to the door") if can_door else UI.t("Дверь? Какая дверь…", "A door? What door…"), func(): _ending_text(door, "door"), "dark", 19)
		db.disabled = not can_door
		if can_door:
			db = UI.button(UI.t("Пойти к двери", "Walk to the door"), func(): _ending_text(door, "door"), "grand_teal", 22)
		UI.place(o, db, Vector2(90, H * 0.62 + 90), Vector2(360, 66 if can_door else 52))
		if not can_door:
			UI.place(o, shadow_label(UI.t("Найдено записок: %d из 9 нужных", "Notes found: %d of the 9 needed") % Meta.notes_count(), 14), Vector2(0, H * 0.62 + 150), Vector2(540, 20)))

const GIFT_FACES := 18

## The face the Master offers on this win, faded in slowly in an old portrait frame, centred on top_mid.
func _gift_face(parent: Control, top_mid: Vector2, side: float, fade: float) -> void:
	var k := int(Meta.d.wins) % GIFT_FACES
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(parent, holder, top_mid - Vector2(side / 2, 0), Vector2(side, side))
	UI.place(holder, UI.image("gifts/gift_%d.png" % k, Vector2(side * 0.8, side * 0.8), true), Vector2(side * 0.1, side * 0.1))
	var fr := UI.image("ui/frame.png", Vector2(side, side))
	fr.stretch_mode = TextureRect.STRETCH_SCALE
	UI.place(holder, fr, Vector2.ZERO)
	holder.modulate.a = 0.0
	create_tween().tween_property(holder, "modulate:a", 1.0, fade).set_trans(Tween.TRANS_SINE)

func _ending_text(e: Dictionary, key: String) -> void:
	if not key in Meta.d.endings: Meta.d.endings.append(key)
	var opened_z := false
	if key == "door": opened_z = Meta.unlock("z")
	Meta.save()
	var s := _swap()
	UI.backdrop(s, "bg/bg_attic.jpg" if key == "door" else "bg/bg_palazzo.jpg", 0.5)
	heading(s, UI.name_of(e), UI.top + 80)
	# the face you put on looks back at you; behind the door it stays lying on the table
	var ty: float = UI.top + 160
	if key == "take":
		_gift_face(s, Vector2(270, UI.top + 130), 220, 1.2)
		ty += 220
	var tx := shadow_label(e.tru if UI.lang == "ru" else e.ten, 19, UI.IVORY)
	tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tx.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	UI.place(s, tx, Vector2(40, ty), Vector2(460, 300))
	if opened_z:
		UI.place(s, shadow_label(UI.t("Открыт Дом: Безликие", "House unlocked: the Faceless"), 18, UI.GOLD, true), Vector2(0, H - 200), Vector2(540, 26))
	UI.place(s, UI.button(UI.t("Дальше", "Continue"), _memento, "grand", 22), Vector2(110, H - 120), Vector2(320, 70))

## A winner keeps one card as a memento: it may start the next run in the deck.
func _memento() -> void:
	var cards: Array = run.deck.filter(func(c): return D.cards[c.id].house != "x" and D.cards[c.id].rar != "s")
	if cards.is_empty():
		result()
		return
	var o := card_list(UI.t("Памятка: одна карта останется с вами", "Memento: one card stays with you"), cards, true, func(c):
		var m: Dictionary = c.duplicate()
		m.erase("temp")
		Meta.d.memento = m
		Meta.d.use_memento = true
		Meta.save()
		result(), UI.t("Сохранить", "Keep"), false)
	UI.place(o, UI.button(UI.t("Ничего не брать", "Keep nothing"), func():
		o.queue_free()
		result(), "dark", 17), Vector2(170, H - 64), Vector2(200, 46))

func result() -> void:
	Meta.clear_run()
	var s := _swap()
	var lost: bool = not run.won
	if lost: _defeat_backdrop(s)
	else: UI.backdrop(s, "bg/bg_title.jpg", 0.55)
	if lost: music.play("defeat", false)
	else: music.play("dawn")
	var first_ui := s.get_child_count()
	var h: String = run.house
	var counts := mode != "custom"
	var before: int = D.level(Meta.xp(h))
	var xp: int = run.xp_earned() if counts else 0
	Meta.d.xp[h] = Meta.xp(h) + xp
	if run.ally != "" and run.ally != h and counts: Meta.d.xp[run.ally] = Meta.xp(run.ally) + int(xp / 3)
	var after: int = D.level(Meta.xp(h))
	var opened := []
	if run.night >= 2 and Meta.unlock("f"): opened.append("f")
	if run.night >= 3 and Meta.unlock("p"): opened.append("p")
	if run.won and Meta.unlock("s"): opened.append("s")
	Meta.d.best_night = maxi(int(Meta.d.best_night), run.night)
	Meta.d.killer = run.killer if run.dead else ""
	Meta.d.last_won = run.won
	var circle_up := false
	if run.won:
		Meta.d.wins += 1
		if mode == "normal" and run.circle >= int(Meta.d.circle) and int(Meta.d.circle) < 15:
			Meta.d.circle = int(Meta.d.circle) + 1
			circle_up = true
	if run.daily != "": Meta.d.daily[run.daily] = {"night": run.night, "row": maxi(0, run.row), "won": run.won}
	Meta.save()
	sfx("win" if run.won else "die")
	var nt: Dictionary = D.story.nights[run.night - 1]
	heading(s, UI.t("Утро наступило", "Morning has come") if run.won else UI.t("Бал продолжается без вас", "The ball goes on without you"), UI.top + 50, 30)
	var line: String = UI.t("Вы видели рассвет над каналами. Бал, конечно, продолжится вечером – но уже без вас. Или с вами?", "You saw the dawn over the canals. The ball will go on tonight, of course – without you. Or with you?") if run.won \
		else UI.t("Вас проводили до дверей – очень вежливо. %s, %s. Личину оставили при вас: она ещё пригодится.", "You were shown to the door, very politely. %s, %s. They let you keep the guise: you will need it again.") % [say_line([nt.title_ru, nt.title_en]), say_line([nt.place_ru, nt.place_en]).to_lower() if UI.lang == "ru" else say_line([nt.place_ru, nt.place_en])]
	if run.dead and run.killer != "" and D.foes.has(run.killer):
		line += UI.t(" Последним вас ударил: %s.", " The last to hit you: %s.") % UI.name_of(D.foes[run.killer])
	# after a loss the one who beat you needs room to stand in: the words go lower when the screen allows
	var room := 0.0
	if lost:
		room = 230.0 if after <= before and opened.is_empty() and not circle_up else 70.0
		room += maxf(0, H - 960) * 0.5
	var y: float = _story_paper(s, line, UI.top + 112 + room) + 10
	var stats := [["duel", run.fights, UI.t("дуэлей", "duels")], ["elite", run.elites, UI.t("опасных", "dangerous")],
		["broken", run.unmasked, UI.t("личин", "guises")], ["atk", run.best_hit, UI.t("удар", "best hit")],
		["cour", run.best_cour, UI.t("Кураж", "Flair")]]
	y += _stat_medals(s, y, stats) + 10
	if counts:
		var xp_before: int = Meta.xp(h) - xp
		_mastery_bar(s, h, xp_before, Meta.xp(h), y)
		y += 104
	for o in opened:
		UI.place(s, UI.board(), Vector2(24, y), Vector2(492, 70))
		UI.place(s, UI.image("foes/%s.png" % D.HOUSE[o].art, Vector2(40, 56)), Vector2(44, y + 7))
		var ol := UI.fit_label(UI.t("Открыт Дом: %s", "House unlocked: %s") % house_name(o, true), 18, 400, UI.GOLD, true)
		ol.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		UI.place(s, ol, Vector2(96, y + 20), Vector2(400, 30))
		y += 78
	if circle_up:
		UI.place(s, shadow_label(UI.t("Открыт Круг бала %d: %s", "Circle %d is open: %s") % [Meta.d.circle, say_line(D.CIRCLES[int(Meta.d.circle)])], 15, UI.ROSE, true), Vector2(0, y), Vector2(540, 22))
		y += 28
	if after > before:
		UI.place(s, shadow_label(UI.t("Новый уровень мастерства: %d. В наградах появятся:", "New mastery level: %d. Now in your rewards:") % after, 16, UI.IVORY, true), Vector2(0, y), Vector2(540, 24))
		var fresh := []
		for id in D.card_order:
			var cd: Dictionary = D.cards[id]
			if cd.house == h and cd.lvl > before and cd.lvl <= after: fresh.append(id)
		var k := 0.8
		var w := Card.BASE.x * k
		var gap := (540.0 - fresh.size() * w) / (fresh.size() + 1)
		for i in fresh.size():
			var c := D.new_card(fresh[i])
			var node := Card.make(c, k)
			node.mouse_filter = Control.MOUSE_FILTER_STOP
			node.gui_input.connect(func(e):
				if e is InputEventMouseButton and e.pressed: zoom(c, null, []))
			UI.place(s, node, Vector2(gap + i * (w + gap), y + 34))
	UI.place(s, UI.button(UI.t("В палаццо", "To the palazzo"), palazzo, "gold", 22), Vector2(140, H - 100), Vector2(260, 56))
	# the morning (or the door) comes in piece by piece
	var kids := s.get_children()
	for i in range(first_ui, kids.size()):
		var nd = kids[i]
		if not nd is CanvasItem: continue
		nd.modulate.a = 0.0
		var tw: Tween = nd.create_tween()
		tw.tween_property(nd, "modulate:a", 1.0, 0.45).set_delay((1.1 if lost else 0.2) + (i - first_ui) * 0.06)

## Stats of the run as a row of brass medals: big emblem, big number, a word under it. Returns the height used.
func _stat_medals(s: Control, y: float, stats: Array) -> float:
	var w := 500.0 / stats.size()
	UI.place(s, UI.board(), Vector2(14, y), Vector2(512, 104))
	for i in stats.size():
		var x := 20.0 + i * w
		UI.place(s, UI.medal(false, 50), Vector2(x + w / 2 - 25, y + 8))
		UI.place(s, UI.icon(stats[i][0], 34), Vector2(x + w / 2 - 17, y + 16))
		var n := UI.label(str(stats[i][1]), 22, UI.GOLD, true)
		n.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.04))
		n.add_theme_constant_override("outline_size", 5)
		UI.place(s, n, Vector2(x, y + 54), Vector2(w, 26))
		UI.place(s, UI.fit_label(stats[i][1 + 1], 12, w - 6, UI.PAPER), Vector2(x + 3, y + 80), Vector2(w - 6, 18))
	return 104.0

## A lost run: the hall goes dark and red, and the one who struck last stands over you without its guise.
func _defeat_backdrop(s: Control) -> void:
	var night: int = clampi(run.night, 1, 3)
	UI.backdrop(s, ["bg/bg_battle.jpg", "bg/bg_battle2.jpg", "bg/bg_battle3.jpg"][night - 1], 0.78)
	var red := ColorRect.new()
	red.color = Color(0.35, 0.02, 0.05, 0.0)
	red.size = s.size
	red.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.add_child(red)
	red.create_tween().tween_property(red, "color:a", 0.32, 1.2)
	var who: String = run.killer if run.killer != "" and D.foes.has(run.killer) else ""
	var art := "foes/%s_bare.png" % who if who != "" and UI.tex("foes/%s_bare.png" % who) != null else ("foes/%s.png" % who if who != "" else "foes/host_bare.png")
	var t := UI.tex(art)
	if t != null:
		var fh := H * 0.7
		var fw := fh * t.get_width() / t.get_height()
		var fig := UI.image(art, Vector2(fw, fh))
		fig.position = Vector2(270 - fw / 2, H * 0.06)
		fig.modulate = Color(0.75, 0.55, 0.55, 0.0)
		s.add_child(fig)
		var tw := fig.create_tween()
		tw.tween_property(fig, "modulate", Color(0.82, 0.6, 0.6, 0.9), 1.4).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(fig, "position:y", H * 0.03, 2.4).set_trans(Tween.TRANS_SINE)
		# the lower part sinks into the dark so the words in front stay readable
		var shade := TextureRect.new()
		var g := Gradient.new()
		g.set_color(0, Color(0.02, 0.03, 0.04, 0.0))
		g.set_color(1, Color(0.02, 0.03, 0.04, 0.92))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = Vector2(0, 0)
		gt.fill_to = Vector2(0, 1)
		shade.texture = gt
		shade.stretch_mode = TextureRect.STRETCH_SCALE
		shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.position = Vector2(0, H * 0.3)
		shade.size = Vector2(540, H * 0.7)
		s.add_child(shade)
	# your guise drops and breaks
	var mask := UI.icon("broken", 96)
	mask.pivot_offset = Vector2(48, 48)
	mask.position = Vector2(222, -110)
	s.add_child(mask)
	var tm := mask.create_tween()
	tm.tween_property(mask, "position:y", H * 0.36, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tm.parallel().tween_property(mask, "rotation", 0.6, 0.7)
	tm.tween_callback(func():
		sfx("unmask")
		for k in 14:
			var sh := UI.panel(UI.IVORY, UI.GOLD_DARK, 1, 1)
			sh.size = Vector2(randf_range(6, 16), randf_range(5, 12))
			sh.position = Vector2(270, H * 0.36 + 48)
			sh.rotation = randf() * TAU
			sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
			s.add_child(sh)
			var d := Vector2(randf_range(-160, 160), randf_range(-120, 10))
			var tws := sh.create_tween()
			tws.tween_property(sh, "position", sh.position + d, 0.3).set_ease(Tween.EASE_OUT)
			tws.tween_property(sh, "position", sh.position + d + Vector2(d.x * 0.3, 240), 0.6).set_ease(Tween.EASE_IN)
			tws.parallel().tween_property(sh, "modulate:a", 0.0, 0.6)
			tws.tween_callback(sh.queue_free))
	tm.tween_property(mask, "modulate:a", 0.0, 0.25)
	tm.tween_callback(mask.queue_free)

## A House's mastery: medal with the level, a bar that fills from the old value to the new one.
func _mastery_bar(s: Control, h: String, xp0: int, xp1: int, y: float) -> void:
	UI.place(s, UI.board(), Vector2(24, y), Vector2(492, 94))
	UI.place(s, UI.image("foes/%s.png" % D.HOUSE[h].art, Vector2(46, 66)), Vector2(40, y + 14))
	var lv: int = D.level(xp1)
	var lo: int = D.LEVEL_XP[lv - 1] if lv - 1 < D.LEVEL_XP.size() else 0
	var top_xp: int = D.LEVEL_XP[lv] if lv < D.LEVEL_XP.size() else lo
	var tl := UI.fit_label(UI.t("%s · мастерство %d", "%s · mastery %d") % [house_name(h, true), lv], 18, 330, UI.GOLD, true)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(s, tl, Vector2(100, y + 12), Vector2(330, 28))
	var gl := UI.label("+%d" % (xp1 - xp0), 18, UI.IVORY, true)
	gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UI.place(s, gl, Vector2(420, y + 12), Vector2(76, 28))
	var bw := 390.0
	UI.place(s, UI.panel(Color(0, 0, 0, 0.55), UI.INK, 5, 1), Vector2(100, y + 48), Vector2(bw, 20))
	var span := float(maxi(1, top_xp - lo))
	var f0 := clampf((xp0 - lo) / span, 0, 1) if top_xp > lo else 1.0
	var f1 := clampf((xp1 - lo) / span, 0, 1) if top_xp > lo else 1.0
	var fill := UI.panel(UI.GOLD, Color.TRANSPARENT, 4)
	UI.place(s, fill, Vector2(101, y + 49), Vector2(maxf(2, (bw - 2) * f0), 18))
	fill.create_tween().tween_property(fill, "size:x", maxf(2, (bw - 2) * f1), 1.2).set_delay(0.4).set_trans(Tween.TRANS_SINE)
	var nl := UI.label(UI.t("до следующего уровня %d", "%d to the next level") % (top_xp - xp1) if top_xp > xp1 else UI.t("высший уровень", "top level"), 13, UI.PAPER)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.place(s, nl, Vector2(100, y + 68), Vector2(390, 20))

# ---------- album and library ----------

func _album_cards() -> Array:
	return D.card_order.filter(func(id): return D.cards[id].rar != "x" or id in ["gossip", "blunder", "shard", "burn"])

func _album_foes() -> Array:
	return D.foes.keys().filter(func(id): return not id.begins_with("hero") and id != "host_full")

func album() -> void:
	var s := _swap()
	back_cb = palazzo
	UI.backdrop(s, "bg/bg_library.jpg", 0.7)
	heading(s, UI.t("Альбом", "The Album"), UI.top + 18)
	var tabs := [["cards", UI.t("Карты", "Cards")], ["foes", UI.t("Гости", "Guests")], ["relics", UI.t("Диковины", "Curios")]]
	for i in tabs.size():
		var tb := UI.button(tabs[i][1], func():
			album_tab = tabs[i][0]
			album(), "gold" if album_tab == tabs[i][0] else "dark", 17)
		UI.place(s, tb, Vector2(20 + i * 170, UI.top + 78), Vector2(160, 44))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UI.place(s, sc, Vector2(14, UI.top + 132), Vector2(512, H - UI.top - 212))
	var grid := GridContainer.new()
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	sc.add_child(grid)
	match album_tab:
		"cards":
			grid.columns = 4
			for id in _album_cards():
				var seen: bool = id in Meta.d.seen_cards
				var c := D.new_card(id)
				var node := Card.make(c, 0.8)
				if not seen:
					node.modulate = Color(0.08, 0.09, 0.11)
					node.mouse_filter = Control.MOUSE_FILTER_IGNORE
				else:
					node.mouse_filter = Control.MOUSE_FILTER_PASS
					node.gui_input.connect(func(e):
						if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT: zoom(c, null, []))
				grid.add_child(node)
		"foes":
			grid.columns = 3
			for id in _album_foes():
				var seen2: bool = id in Meta.d.seen_foes
				var f: Dictionary = D.foes[id]
				var cell := Control.new()
				cell.custom_minimum_size = Vector2(164, 220)
				UI.place(cell, UI.wood(), Vector2.ZERO, Vector2(164, 220))
				var img := UI.image("foes/%s.png" % id, Vector2(144, 170))
				UI.place(cell, img, Vector2(10, 8))
				if not seen2: img.modulate = Color(0.05, 0.06, 0.08, 0.9)
				UI.place(cell, UI.fit_label(UI.name_of(f) if seen2 else "?", 14, 150, UI.GOLD if f.get("boss", false) else UI.IVORY, true), Vector2(7, 184), Vector2(150, 22))
				if seen2:
					cell.mouse_filter = Control.MOUSE_FILTER_PASS
					cell.gui_input.connect(func(e):
						if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
							foe_card(id))
				grid.add_child(cell)
		"relics":
			grid.columns = 5
			for id in D.relic_order:
				var seen3: bool = id in Meta.d.seen_relics
				var r: Dictionary = D.relics[id]
				var cell2 := Control.new()
				cell2.custom_minimum_size = Vector2(96, 96)
				var md := UI.medal(false, 92)
				UI.place(cell2, md, Vector2(2, 2))
				var ic := UI.image("relics/%s.png" % id, Vector2(60, 60))
				UI.place(cell2, ic, Vector2(18, 18))
				if not seen3: ic.modulate = Color(0.05, 0.06, 0.08, 0.9)
				else:
					cell2.mouse_filter = Control.MOUSE_FILTER_PASS
					cell2.gui_input.connect(func(e):
						if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
							note("[b]%s[/b]\n%s" % [UI.name_of(r), r.tru if UI.lang == "ru" else r.ten]))
				grid.add_child(cell2)
	for ch in grid.get_children():
		for g in ch.get_children(): if g is Control: g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(s, UI.round_button("back", UI.t("Назад", "Back"), palazzo, 56), Vector2(8, H - 90))

func library() -> void:
	var s := _swap()
	back_cb = palazzo
	UI.backdrop(s, "bg/bg_library.jpg", 0.45)
	heading(s, UI.t("Библиотека", "The Library"), UI.top + 18)
	UI.place(s, shadow_label(UI.t("Записки, найденные на балу. Девять откроют другой выход.", "Notes found at the ball. Nine of them reveal another way out."), 14), Vector2(0, UI.top + 74), Vector2(540, 20))
	var y: float = UI.top + 108
	var hh := minf(60.0, (H - UI.top - 200) / 13.0)
	var pb := UI.button(UI.t("Пролог: как вы сюда попали", "Prologue: how you got here"), func(): prologue(library), "rose", 16)
	UI.place(s, pb, Vector2(50, y), Vector2(440, hh - 6))
	y += hh
	for i in 12:
		var found := Meta.has_note(i)
		var n: Dictionary = D.story.notes[i]
		# a found note opens; one still lost lies sealed, its number on the wax
		var b := UI.button(("%d. %s" % [i + 1, UI.name_of(n)]) if found else UI.t("ещё не найдена", "not found yet"), func(): story_note(i), "gold" if found else "dark", 16 if found else 14)
		if not found:
			b.disabled = true
			b.add_theme_color_override("font_disabled_color", Color(UI.PAPER, 0.55))
		UI.place(s, b, Vector2(50, y), Vector2(440, hh - 6))
		var sl := UI.icon("letter" if found else "seal", hh - 16)
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(s, sl, Vector2(62, y + 5))
		if not found:
			UI.place(s, UI.label(str(i + 1), 12, UI.IVORY, true), Vector2(62, y + 5), Vector2(hh - 16, hh - 16))
		y += hh
	if not Meta.d.endings.is_empty():
		var ends: Array = Meta.d.endings.map(func(k): return UI.name_of(D.story["ending_" + k]))
		UI.place(s, shadow_label(UI.t("Концовки: %s", "Endings: %s") % ", ".join(ends), 14, UI.GOLD), Vector2(80, H - 70), Vector2(450, 20))
	UI.place(s, UI.round_button("back", UI.t("Назад", "Back"), palazzo, 56), Vector2(8, H - 90))
