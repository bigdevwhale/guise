extends SceneTree
## Plays a whole run by itself (three nights) and saves screenshots into build/screens.
##   GUISE_MUTE=1 GUISE_NOSAVE=1 GUISE_SEED=7 GUISE_HOUSE=p GUISE_ALLY=s godot --path . --resolution 540x960 -s tests/screens.gd
## The bot is kept alive on purpose (health topped up, lost duels counted as won): the point is to see every screen.

var main
var n := 0
var dir := "res://build/screens/"
var seen := {}
var first := true

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for f in DirAccess.get_files_at(ProjectSettings.globalize_path(dir)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir) + f)
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	run.call_deferred()

func frames(k := 2) -> void:
	for i in k: await process_frame

func sec(s: float) -> void:
	await create_timer(s).timeout

func shot(name: String) -> void:
	await frames(4)
	await RenderingServer.frame_post_draw
	n += 1
	root.get_texture().get_image().save_png(dir + "%02d-%s.png" % [n, name])
	print("shot ", name)

func buttons(node: Node, out: Array) -> Array:
	for c in node.get_children():
		if c is Button and c.is_visible_in_tree(): out.append(c)
		buttons(c, out)
	return out

func press(fragment: String) -> bool:
	var list := buttons(root, [])
	list.reverse()
	for b in list:
		if fragment in b.text and not b.disabled:
			b.pressed.emit()
			await frames(3)
			return true
	return false

func talk() -> void:
	for i in 6:
		if not (await press("Дальше") or await press("Ясно")): break

## Reads the lesson's explaining steps (the ones with «Next») until it asks for an action or ends.
func lesson(v, tag: String) -> void:
	var k := 0
	while v.tut in [1, 5, 7, 8, 10] and k < 6:
		await shot("%s-%d" % [tag, k])
		await press("Дальше")
		k += 1

func close_overlays() -> void:
	for o in main.overlays.get_children(): o.queue_free()
	await frames(2)

func run() -> void:
	await sec(0.5)
	await shot("title")
	await press("На бал")
	for k in 6:
		await sec(1.0)
		await shot("prologue-%d" % (k + 1))
		if not await press("Дальше"): await press("Войти")
	await shot("palazzo")
	main.album()
	await shot("album")
	main.library()
	await shot("library")
	main.custom_ball()
	await shot("custom")
	var house := OS.get_environment("GUISE_HOUSE") if OS.has_environment("GUISE_HOUSE") else "p"
	var ally := OS.get_environment("GUISE_ALLY") if OS.has_environment("GUISE_ALLY") else "s"
	for h in ["f", "p", "s"]: main.Meta.unlock(h)
	main.mode = "normal"
	main.pick = {"main": house, "ally": ally}
	main.houses()
	await shot("houses")
	main.start_run(house, ally)
	await frames(3)
	await shot("intro")
	await talk()
	await shot("night-1")
	await talk()
	await shot("map")
	var guard := 0
	while not main.run.dead and not main.run.won and guard < 60:
		guard += 1
		var opts: Array = main.run.choices()
		var pick: int = opts[0]
		if main.run.row + 1 < 10:
			for c in opts:
				var k: String = main.run.map[main.run.row + 1][c].kind
				if not seen.has(k): pick = c
		main.run.hp = main.run.max_hp
		main._enter(pick)
		await frames(4)
		var kind := "boss" if main.run.row >= 10 else String(main.run.map[main.run.row][main.run.col].kind)
		var fresh := not seen.has(kind + str(main.run.night)) and not seen.has(kind)
		seen[kind] = true
		match kind:
			"fight", "elite", "boss":
				await duel(kind, fresh)
			"shop":
				if fresh: await shot("shop")
				main._leave()
			"rest":
				if fresh:
					await shot("rest")
					main._upgrade_pick(main.run.deck[0])
					await shot("upgrade")
					await close_overlays()
				main.run.upgrade_random(1)
				main._leave()
			"event":
				if fresh: await shot("event")
				var btns := buttons(main.screen, [])
				for bt in btns:
					if not bt.disabled and bt.get_parent() == main.screen and bt.size.x > 300:
						bt.pressed.emit()
						break
				await frames(4)
				if main.screen.get("b") != null:
					await duel("elite", false)
				else:
					if fresh: await shot("event-result")
					await close_overlays()
					if not await press("Дальше"):
						if main.run.row < 10 and not main.run.map[main.run.row][main.run.col].done: main._leave()
		await frames(3)
		if guard == 3:
			main.card_list("Ваша колода", main.run.deck, true)
			await shot("deck")
			await close_overlays()
	await frames(4)
	await shot("end")
	if main.run.won:
		await talk()
		await sec(2.0)  # the offered face fades in
		await shot("morning")
		await press("Надеть лицо")
		await sec(1.5)
		await shot("ending")
		await press("Дальше")
		await shot("memento")
		await press("Ничего не брать")
	await frames(4)
	await shot("result")
	main.palazzo()
	await shot("palazzo-after")
	quit()

func duel(kind: String, fresh: bool) -> void:
	var v = main.screen
	var b = v.b
	var night: int = main.run.night
	if first:
		for k in 3:
			await shot("tut-%d" % k)
			await press("Дальше")
		await shot("tut-play")
		for i in b.hand.size():
			if b.can_play(b.hand[i]):
				await v._act(func(): b.play(i, 0))
				break
		await lesson(v, "tut-discard")
		await shot("tut-other-side")
		var want: int = 1 - b.last_side
		if not b.hand.any(func(c): return b.side_played(c) == want):
			for i in b.hand.size():
				if not main.D.cards[b.hand[i].id].nf and b.flips_left > 0:
					await v._act(func(): b.free_flip(i))
					break
		for i in b.hand.size():
			if b.side_played(b.hand[i]) == want and b.can_play(b.hand[i]):
				await v._act(func(): b.play(i, 0))
				break
		await lesson(v, "tut-flair")
		await shot("tut-end")
		await v._act(func(): b.end_turn())
		await lesson(v, "tut-poise")
		await shot("tut-sleeve")
		await v._act(func(): b.tuck(0))
		await lesson(v, "tut-help")
		await talk()
		await shot("battle-start")
		v._tap_card(0)
		await shot("zoom")
		await close_overlays()
		b._seek(3)
		v.refresh()
		await shot("seek")
		b.skip_pick()
		v.refresh()
		for k in 3:
			var played := false
			for i in b.hand.size():
				if b.can_play(b.hand[i]):
					await v._act(func(): b.play(i, 0))
					played = true
					break
			if not played: break
		await sec(0.2)
		await shot("battle-mid")
		await v._act(func(): b.end_turn())
		await shot("battle-turn2")
		first = false
	elif kind == "boss" or (fresh and not seen.has("shot-" + kind + str(night))):
		seen["shot-" + kind + str(night)] = true
		await talk()
		await sec(0.3)
		await shot("battle-%s-n%d" % [kind, night])
		for t in 2:
			if b.result != "": break
			await v._act(func(): b.bot_turn())
			if not b.pending.is_empty():
				await shot("battle-pending")
				b._bot_pick()
		await shot("battle-%s-n%d-later" % [kind, night])
	var turns := 0
	while b.result == "" and turns < 100:
		b.bot_turn()
		turns += 1
	if b.result != "win":
		b.result = "win"
		b.p.hp = maxi(b.p.hp, 20)
	main._after_duel(b, kind)
	await frames(4)
	if main.run.won: return
	if kind == "boss":
		await shot("boss-note-n%d" % night)
		await close_overlays()
		await shot("boss-reward-n%d" % night)
		for bt in buttons(main.screen, []):
			if bt.flat and bt.size.x > 400:
				bt.pressed.emit()
				break
		await frames(4)
		await shot("boss-cards-n%d" % night)
		await press("Обойдусь")
		await talk()
		await shot("night-%d" % main.run.night)
		await talk()
		await shot("map-n%d" % main.run.night)
		return
	if not seen.has("reward-" + kind):
		seen["reward-" + kind] = true
		await shot("reward-" + kind)
	main.run.add_card(main.run.card_choices(1)[0])
	main._leave()
