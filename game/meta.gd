extends RefCounted
## What is kept between runs: House mastery, unlocked Houses, Circles, notes found, the album,
## the memento card, daily results and settings. The unfinished run lives in its own file.

const PATH := "user://meta.json"
const RUN_PATH := "user://run.json"

static var d := {"lang": "ru", "runs": 0, "wins": 0, "circle": 0, "xp": {}, "tutorial": false, "lesson": false, "prologue": false, "intro": false,
	"unlocked": ["h", "d", "g"], "best_night": 1, "notes": [], "endings": [], "seen_cards": [], "seen_foes": [], "seen_relics": [], "seen_bare": [],
	"memento": {}, "use_memento": false, "daily": {}, "killer": "", "last_won": false, "sound": true, "music": true, "speed": 1.0, "tips": []}

static func load_meta() -> void:
	if OS.has_environment("GUISE_NOSAVE") or not FileAccess.file_exists(PATH): return
	var v = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if v is Dictionary:
		for k in v: d[k] = v[k]
	for k in ["runs", "wins", "circle", "best_night"]: d[k] = int(d[k])
	for h in d.xp: d.xp[h] = int(d.xp[h])

static func save() -> void:
	if OS.has_environment("GUISE_NOSAVE"): return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null: f.store_string(JSON.stringify(d))

static func xp(h: String) -> int:
	return int(d.xp.get(h, 0))

static func unlocked(h: String) -> bool:
	return h in d.unlocked

static func unlock(h: String) -> bool:
	if h in d.unlocked: return false
	d.unlocked.append(h)
	return true

static func see(kind: String, id: String) -> void:
	var key := "seen_" + kind
	if not id in d[key]: d[key].append(id)

static func has_note(i: int) -> bool:
	return float(i) in d.notes or i in d.notes

static func notes_count() -> int:
	return d.notes.size()

## The first note not yet found, or -1.
static func next_note() -> int:
	for i in 12:
		if not has_note(i): return i
	return -1

static func add_note() -> int:
	var i := next_note()
	if i >= 0: d.notes.append(i)
	return i

# ---------- the unfinished run ----------

static func has_run() -> bool:
	return not OS.has_environment("GUISE_NOSAVE") and FileAccess.file_exists(RUN_PATH)

static func save_run(snapshot: Dictionary) -> void:
	if OS.has_environment("GUISE_NOSAVE"): return
	var f := FileAccess.open(RUN_PATH, FileAccess.WRITE)
	if f != null: f.store_string(JSON.stringify(snapshot))

static func load_run() -> Dictionary:
	if not has_run(): return {}
	var v = JSON.parse_string(FileAccess.get_file_as_string(RUN_PATH))
	return v if v is Dictionary else {}

static func clear_run() -> void:
	if FileAccess.file_exists(RUN_PATH): DirAccess.remove_absolute(RUN_PATH)

## Today as YYYYMMDD: the seed of the daily night.
static func today() -> String:
	var t := Time.get_date_dict_from_system()
	return "%04d%02d%02d" % [t.year, t.month, t.day]
