class_name Garage
extends RefCounted
## The player's progress (GarageSave): the courses finished and their best
## stars, the stickers won (the starting ones, plus each finished course's),
## the car on the craft table and the course it's for, five favourite
## machines in the scrapbook, and whether assist drive is on. Stars per run:
## one for the finish, one for fuel to spare, one for few tries this visit
## (CourseGoals); a course's best counts once. `s` is the "garage" dictionary
## in the save, edited in place.

const FAVOURITES := 5

var db: Dictionary
var t: Dictionary
var s: Dictionary
var events: Array[Dictionary] = []


func _init(p_db: Dictionary, state: Dictionary) -> void:
	db = p_db
	t = db.get("tuning", {})
	s = state
	repair()


# ---- content -----------------------------------------------------------------------------------

func parts() -> Dictionary:
	var out := {}
	for p in db["parts"]["parts"]:
		out[str(p["id"])] = p
	return out


func part_list() -> Array:
	return db["parts"]["parts"]


func tracks() -> Array:
	return db["tracks"]["tracks"]


func track(id: String) -> Dictionary:
	for tr in tracks():
		if str(tr["id"]) == id:
			return tr
	return {}


func track_index(id: String) -> int:
	for i in tracks().size():
		if str(tracks()[i]["id"]) == id:
			return i
	return -1


# ---- progress ----------------------------------------------------------------------------------

func stars(id: String) -> int:
	return int(s["done"].get(id, 0))


func done(id: String) -> bool:
	return stars(id) > 0


func total_stars() -> int:
	var n := 0
	for tr in tracks():
		n += stars(str(tr["id"]))
	return n


func max_stars() -> int:
	return tracks().size() * 3


func unlocked(id: String) -> bool:
	var i := track_index(id)
	return i == 0 or (i > 0 and done(str(tracks()[i - 1]["id"])))


func next_course() -> String:
	for tr in tracks():
		if not done(str(tr["id"])):
			return str(tr["id"])
	return str(tracks()[tracks().size() - 1]["id"])


## The stickers owned: the starting ones and every finished course's prizes.
func owned() -> Array:
	var out: Array = []
	for p in part_list():
		if bool(p.get("start", false)):
			out.append(str(p["id"]))
	for tr in tracks():
		if done(str(tr["id"])):
			for id in tr.get("unlocks", []):
				if not out.has(str(id)):
					out.append(str(id))
	return out


## The themes open (one per course).
func open_themes() -> Array:
	return tracks().filter(func(tr: Dictionary) -> bool: return unlocked(str(tr["id"]))).map(func(tr: Dictionary) -> String: return str(tr["theme"]))


func build() -> Build:
	return Build.new(parts(), db["parts"]["sockets"], owned(), s["build"])


func course() -> String:
	return str(s["course"])


func set_course(id: String) -> bool:
	if not unlocked(id):
		return false
	if course() != id:
		s["tries"] = 0
	s["course"] = id
	return true


func tries() -> int:
	return int(s["tries"])


func assist() -> bool:
	return bool(s["assist"])


func set_assist(on: bool) -> void:
	s["assist"] = on


## A run started (GO): counts a try on this course.
func try_run() -> void:
	s["tries"] = tries() + 1


## The stars a finished run earns: the finish, fuel to spare, few tries.
func run_stars(fuel_left: float, fuel_full: float, p_tries: int) -> int:
	var n := 1
	if fuel_full > 0.0 and fuel_left / fuel_full >= float(t.get("fuel_star", 0.25)):
		n += 1
	if p_tries <= int(t.get("tries_star", 3)):
		n += 1
	return n


## A course finished. Keeps its best stars and returns {"first", "stars", "new_stars", "unlocked": [part ids]}.
func finish(id: String, run_star_count: int) -> Dictionary:
	var out := {"first": false, "stars": clampi(run_star_count, 1, 3), "new_stars": 0, "unlocked": []}
	if track(id).is_empty():
		return out
	var had := stars(id)
	var before := owned()
	out["first"] = had == 0
	if int(out["stars"]) > had:
		s["done"][id] = int(out["stars"])
		out["new_stars"] = int(out["stars"]) - had
	for p in owned():
		if not before.has(p):
			(out["unlocked"] as Array).append(p)
			events.append({"type": "unlocked", "part": p})
	s["tries"] = 0
	return out


# ---- the scrapbook -----------------------------------------------------------------------------

func favourite(i: int) -> Dictionary:
	var v: Variant = (s["favourites"] as Array)[i]
	return v if typeof(v) == TYPE_DICTIONARY else {}


## Saves the car on the craft table into slot i (0..4).
func save_favourite(i: int) -> bool:
	if i < 0 or i >= FAVOURITES or not build().complete():
		return false
	(s["favourites"] as Array)[i] = build().copy()
	return true


## Puts a saved machine back on the craft table (any parts no longer owned are left off).
func load_favourite(i: int) -> bool:
	var f := favourite(i)
	if f.is_empty():
		return false
	var b: Dictionary = s["build"]
	b.clear()
	b.merge(f.duplicate())
	build()  # repairs in place
	return true


# ---- repair ------------------------------------------------------------------------------------

func repair() -> void:
	for key in ["done", "build"]:
		if typeof(s.get(key)) != TYPE_DICTIONARY:
			s[key] = {}
	for id in (s["done"] as Dictionary).keys():
		var v: Variant = s["done"][id]
		if track(str(id)).is_empty() or not (typeof(v) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(v)) or int(v) < 1:
			s["done"].erase(id)
		else:
			s["done"][id] = clampi(int(v), 1, 3)
	if typeof(s.get("favourites")) != TYPE_ARRAY:
		s["favourites"] = []
	var favs: Array = s["favourites"]
	while favs.size() < FAVOURITES:
		favs.append(null)
	while favs.size() > FAVOURITES:
		favs.pop_back()
	var own := owned()
	for i in FAVOURITES:
		if typeof(favs[i]) != TYPE_DICTIONARY:
			favs[i] = null
			continue
		var b := Build.new(parts(), db["parts"]["sockets"], own, favs[i])
		if not b.complete():
			favs[i] = null
	if typeof(s.get("course")) != TYPE_STRING or not unlocked(str(s["course"])):
		s["course"] = str(tracks()[0]["id"])
	if not (typeof(s.get("tries")) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(s["tries"])) or int(s["tries"]) < 0:
		s["tries"] = 0
	s["tries"] = int(s["tries"])
	if typeof(s.get("assist")) != TYPE_BOOL:
		s["assist"] = false
	# a new player's first car: the box car on a button and a donut, with the spring
	if (s["build"] as Dictionary).is_empty():
		s["build"].merge({"body": "box", "front": "donut", "back": "button", "booster": "spring", "topper": ""})
	build()  # repairs the build in place
