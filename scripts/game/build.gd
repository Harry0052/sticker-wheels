class_name Build
extends RefCounted
## A sticker car on the craft table (SocketAssembly + BuildConstraint). A body
## has four sockets: two for wheels (front and back), one for a booster and
## one for a topper sticker. A part dropped on a socket that doesn't take its
## kind - or a part not yet won - snaps back to the tray (T01). Every part is
## one sticker, so it can only be in one socket: dropping it on another
## socket moves it there and leaves the first empty (T02). Whatever was in a
## socket goes back to the tray when something else is put there.
## `s` is the build dictionary ({"body", "front", "back", "booster", "topper"}),
## edited in place.

const SOCKETS := ["front", "back", "booster", "topper"]

var parts: Dictionary          # id -> part
var accepts: Dictionary = {}   # socket -> part kind
var owned: Array = []
var s: Dictionary
var events: Array[Dictionary] = []


func _init(p_parts: Dictionary, sockets: Array, p_owned: Array, state: Dictionary) -> void:
	parts = p_parts
	for sk in sockets:
		accepts[str(sk["id"])] = str(sk["accepts"])
	owned = p_owned
	s = state
	repair()


func part_at(socket: String) -> String:
	return str(s.get(socket, ""))


func body() -> String:
	return str(s.get("body", ""))


## Which socket holds this part ("" if none; "body" for the body).
func socket_of(id: String) -> String:
	if id != "" and body() == id:
		return "body"
	for sk in SOCKETS:
		if part_at(sk) == id and id != "":
			return sk
	return ""


func kind(id: String) -> String:
	return str(parts.get(id, {}).get("kind", ""))


## Puts a part in a socket. Returns "ok", or why it snapped back: "unknown", "locked", "wrong_kind", "no_socket".
func place(id: String, socket: String) -> String:
	if not parts.has(id):
		return _snap(id, "unknown")
	if not owned.has(id):
		return _snap(id, "locked")
	if socket == "body":
		if kind(id) != "body":
			return _snap(id, "wrong_kind")
		s["body"] = id
		events.append({"type": "placed", "part": id, "socket": "body"})
		return "ok"
	if not accepts.has(socket):
		return _snap(id, "no_socket")
	if accepts[socket] != kind(id):
		return _snap(id, "wrong_kind")
	# one sticker, one place: take it out of wherever it was
	var was := socket_of(id)
	if was == socket:
		return "ok"
	if was != "" and was != "body":
		s[was] = ""
	var old := part_at(socket)
	s[socket] = id
	events.append({"type": "placed", "part": id, "socket": socket, "moved_from": was, "returned": old})
	return "ok"


func _snap(id: String, why: String) -> String:
	events.append({"type": "snap_back", "part": id, "why": why})
	return why


func remove(socket: String) -> String:
	if not SOCKETS.has(socket):
		return ""
	var old := part_at(socket)
	s[socket] = ""
	if old != "":
		events.append({"type": "removed", "part": old, "socket": socket})
	return old


## Ready to drive: a body and two wheels.
func complete() -> bool:
	return body() != "" and part_at("front") != "" and part_at("back") != ""


## What's missing, for the hint: "body", "front", "back" or "".
func missing() -> String:
	if body() == "":
		return "body"
	for sk in ["front", "back"]:
		if part_at(sk) == "":
			return sk
	return ""


func copy() -> Dictionary:
	var out := {"body": body()}
	for sk in SOCKETS:
		out[sk] = part_at(sk)
	return out


## Makes any loaded build valid, in place: only owned parts of the right kind, each in one socket.
func repair() -> void:
	var b := str(s.get("body", ""))
	if not parts.has(b) or kind(b) != "body" or not owned.has(b):
		b = ""
		for id in owned:
			if kind(str(id)) == "body":
				b = str(id)
				break
	s["body"] = b
	var used := {}
	for sk in SOCKETS:
		var id := str(s.get(sk, "")) if typeof(s.get(sk)) == TYPE_STRING else ""
		if id == "" or not parts.has(id) or not owned.has(id) or kind(id) != accepts.get(sk, "") or used.has(id):
			s[sk] = ""
		else:
			s[sk] = id
			used[id] = true
	for key in s.keys():
		if key != "body" and not SOCKETS.has(key):
			s.erase(key)
