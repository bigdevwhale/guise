extends SceneTree
## Films the card motion in a duel: frames saved every few hundredths of a second into build/motion.
##   GUISE_MUTE=1 GUISE_NOSAVE=1 godot --path . --resolution 540x960 -s tests/motion.gd

var main
var dir := "res://build/motion/"
var n := 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for f in DirAccess.get_files_at(ProjectSettings.globalize_path(dir)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir) + f)
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	run.call_deferred()

func frames(k := 2) -> void:
	for i in k: await process_frame

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	n += 1
	root.get_texture().get_image().save_png(dir + "%03d-%s.png" % [n, name])

## Saves a frame every `step` seconds while `what` runs.
func film(name: String, what: Callable, total := 1.2, step := 0.06) -> void:
	what.call()
	var t := 0.0
	while t < total:
		await create_timer(step).timeout
		t += step
		await shot(name)

func run() -> void:
	await frames(10)
	main.Meta.d.lesson = true
	for h in ["f", "p", "s"]: main.Meta.unlock(h)
	main.mode = "normal"
	main.start_run("p", "s")
	await frames(5)
	main.run.row = 0
	main.duel("fight")
	for o in main.overlays.get_children(): o.queue_free()
	var v = main.screen
	var b = v.b
	await film("deal", func(): v.refresh.call_deferred(), 0.2)
	for i in b.hand.size():
		if b.can_play(b.hand[i]):
			await film("play", func(): v._act(func(): b.play(i, 0)), 1.0)
			break
	for i in b.hand.size():
		if not main.D.cards[b.hand[i].id].nf and b.flips_left > 0:
			await film("flip", func(): v._act(func(): b.free_flip(i)), 0.4, 0.04)
			break
	await film("tuck", func(): v._act(func(): b.tuck(0)), 0.5)
	await film("end", func(): v._act(func(): b.end_turn()), 2.6, 0.08)
	print("motion: ", n, " frames")
	quit()
