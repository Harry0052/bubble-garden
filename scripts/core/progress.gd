class_name Progress
extends RefCounted
## SaveV1 (kid-safe: nothing personal, nothing typed): the gardens' plots and
## petal meters, the wallet of drops, the album, the plant being fed and its
## board, and the daily picture.

const SAVE_VERSION := 1

const DEFAULTS := {
	"settings": {},
	# empty on purpose: the save store keeps an empty-default dictionary whole, and GardenBook.repair()
	# checks every field of it (a listed key here would make the store drop every unlisted one)
	"garden": {},
}


static func sanitize(d: Dictionary) -> void:
	if typeof(d.get("garden")) != TYPE_DICTIONARY:
		d["garden"] = {}
	var b := GardenBook.new(GameData.db(), d["garden"])
	if typeof(d.get("completed_level_ids")) == TYPE_ARRAY:
		for id in b.s["album"]:
			if not (d["completed_level_ids"] as Array).has(str(id)):
				(d["completed_level_ids"] as Array).append(str(id))


static func book(d: Dictionary) -> GardenBook:
	return GardenBook.new(GameData.db(), d["garden"])


## Today's date on this device, for the daily picture (local only, never sent anywhere).
static func today() -> String:
	var t := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(t["year"]), int(t["month"]), int(t["day"])]
