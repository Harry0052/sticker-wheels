class_name Progress
extends RefCounted
## SaveV1 (kid-safe: nothing personal, nothing typed): courses finished and
## their stars, the car on the craft table, the scrapbook's five machines, the
## course in progress and assist drive.

const SAVE_VERSION := 1

const DEFAULTS := {
	"settings": {},
	# empty on purpose: the save store keeps an empty-default dictionary whole, and Garage.repair()
	# checks every field of it (a listed key here would make the store drop every unlisted one)
	"garage": {},
}


static func sanitize(d: Dictionary) -> void:
	if typeof(d.get("garage")) != TYPE_DICTIONARY:
		d["garage"] = {}
	var g := Garage.new(GameData.db(), d["garage"])
	if typeof(d.get("completed_level_ids")) == TYPE_ARRAY:
		for id in g.s["done"]:
			if not (d["completed_level_ids"] as Array).has(str(id)):
				(d["completed_level_ids"] as Array).append(str(id))
	if typeof(d.get("unlocked_content_ids")) == TYPE_ARRAY:
		for id in g.owned():
			if not (d["unlocked_content_ids"] as Array).has(str(id)):
				(d["unlocked_content_ids"] as Array).append(str(id))


static func garage(d: Dictionary) -> Garage:
	return Garage.new(GameData.db(), d["garage"])
