extends SceneTree
## Store screenshots at 1080x1920 for Google Play: opens the chosen screens directly, no lesson, no tips.
##   SHOTS_OUT=<dir> GUISE_NOTIPS=1 GUISE_LANG=ru GUISE_MUTE=1 GUISE_NOSAVE=1 godot --path . --resolution 540x960 -s tests/store_shots.gd
var main
var sv: SubViewport
var out := OS.get_environment("SHOTS_OUT")
var n := 0

func _initialize() -> void:
	sv = SubViewport.new()
	sv.size = Vector2i(1080, 1920)
	sv.size_2d_override = Vector2i(540, 960)
	sv.size_2d_override_stretch = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	main = load("res://game/main.tscn").instantiate()
	sv.add_child(main)
	_go.call_deferred()

func wait(s: float) -> void:
	await create_timer(s).timeout

func shot(name: String) -> void:
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	n += 1
	sv.get_texture().get_image().save_png(out + "/%d-%s.png" % [n, name])

func clear() -> void:
	for o in main.overlays.get_children(): o.queue_free()
	await process_frame

func _go() -> void:
	await wait(0.8)
	var Meta = load("res://game/meta.gd")
	for k in ["lesson", "intro", "prologue", "tutorial"]: Meta.d[k] = true
	for h in ["f", "p", "s"]: Meta.unlock(h)
	main.pick = {"main": "p", "ally": "s"}
	main.mode = "normal"
	main._begin("p", "s", 7, 0, [])
	await wait(0.5)
	await clear()
	# a duel, then a card up close
	main.duel("fight")
	await wait(3.0)
	await clear()
	await shot("battle")
	main.screen._tap_card(0)
	await wait(0.8)
	await shot("card")
	await clear()
	# the third night's host
	main.run._new_night(3)
	main.duel("boss")
	await wait(3.0)
	await clear()
	await shot("boss")
	main.run._new_night(1)
	main.houses()
	await wait(0.5)
	await shot("houses")
	main.show_map()
	await wait(0.8)
	await clear()
	await shot("map")
	main.run.gold = 240
	main.shop_stock = main.run.shop()
	main.shop()
	await wait(0.5)
	await clear()
	await shot("shop")
	main.event()
	await wait(0.5)
	await clear()
	await shot("event")
	main.run._new_night(1)
	main.duel("boss")
	await wait(3.0)
	await clear()
	await shot("boss-night1")
	quit()
