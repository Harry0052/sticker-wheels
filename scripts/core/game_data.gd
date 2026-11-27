class_name GameData
extends RefCounted
## Loads the authored JSON content: the sticker parts, the courses, and tuning.

static var _db: Dictionary = {}


static func load_all() -> void:
	_db = {"parts": read_json("res://data/parts.json"), "tracks": read_json("res://data/tracks.json"), "tuning": read_json("res://data/tuning.json")}


static func db() -> Dictionary:
	if _db.is_empty():
		load_all()
	return _db


## Every part by id.
static func parts() -> Dictionary:
	var out := {}
	for p in db()["parts"]["parts"]:
		out[str(p["id"])] = p
	return out


static func tracks() -> Array:
	return db()["tracks"]["tracks"]


static func track(id: String) -> Dictionary:
	for tr in tracks():
		if str(tr["id"]) == id:
			return tr
	return {}


static func tuning() -> Dictionary:
	return db()["tuning"]


static func read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("GameData: %s is missing or not a JSON object" % path)
		return {}
	return parsed
