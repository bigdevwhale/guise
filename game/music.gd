extends Node
## Background music: one track per mood, crossfaded when the mood changes.
## A track is res://audio/music/<name>.ogg. A missing one fades to silence, so the game
## runs the same before the music is in; play() also takes a list, the first track found wins.

const DIR := "res://audio/music/%s.ogg"
const FADE := 1.2           # seconds for one track to give way to the next
const LEVEL := 0.45         # music under the sound effects (linear, 1.0 = full)

var players: Array[AudioStreamPlayer] = []
var active := 0             # the player that holds the current track
var current := ""           # the track playing now, "" for silence
var wanted: Array = []      # what was last asked for, to come back to when music is switched on
var wanted_loop := true
var enabled := true
var tween: Tween

func _ready() -> void:
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = linear_to_db(0.0)
		add_child(p)
		players.append(p)

## Plays a track (or the first of several that exists), crossfading from the one before.
## loop = false for a jingle that plays once and leaves silence.
func play(names, loop := true) -> void:
	wanted = names if names is Array else [names]
	wanted_loop = loop
	if not enabled: return
	var name := ""
	for n in wanted:
		if ResourceLoader.exists(DIR % n):
			name = n
			break
	if name == current: return
	current = name
	var old := players[active]
	active = 1 - active
	var nxt := players[active]
	if tween != null: tween.kill()
	tween = create_tween().set_parallel()
	tween.tween_method(_set_level.bind(old), db_to_linear(old.volume_db), 0.0, FADE)
	if name != "":
		var stream: AudioStream = load(DIR % name)
		if stream is AudioStreamOggVorbis: stream.loop = loop
		nxt.stream = stream
		nxt.volume_db = linear_to_db(0.0)
		nxt.play()
		tween.tween_method(_set_level.bind(nxt), 0.0, LEVEL, FADE)
	elif nxt.playing:
		# a fade cut short can leave this one half-heard: take it down too
		tween.tween_method(_set_level.bind(nxt), db_to_linear(nxt.volume_db), 0.0, FADE)
	tween.chain().tween_callback(old.stop)
	if name == "": tween.tween_callback(nxt.stop)

func stop() -> void:
	play([], true)

## Switching music off fades it out; switching it on brings back what the screen asked for.
func set_enabled(on: bool) -> void:
	if on == enabled: return
	if not on:
		var keep := wanted.duplicate()
		var keep_loop := wanted_loop
		play([], true)
		wanted = keep
		wanted_loop = keep_loop
		enabled = false
		return
	enabled = true
	current = ""
	play(wanted.duplicate(), wanted_loop)

func _set_level(v: float, p: AudioStreamPlayer) -> void:
	p.volume_db = linear_to_db(maxf(v, 0.0001))
