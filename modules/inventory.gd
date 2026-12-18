extends RefCounted
class_name GuInventory021

var items: Dictionary = {"nguyen_thach": 7, "linh_thao": 0, "co_lieu": 0, "nanh_soi": 0, "go_rung": 0, "da_thu": 0, "thit_rung": 0, "thit_lon_rung": 0, "da_lon_rung": 0, "nanh_lon_rung": 0}
var owned_gu: Array[String] = []
var loadout: Array[String] = ["", "", "", "", "", "", "", "", "", ""]
var cooldown_until: Dictionary = {}

func count(item_id: String) -> int:
	return int(items.get(item_id, 0))

func add(item_id: String, amount: int) -> void:
	if amount <= 0:
		return
	items[item_id] = count(item_id) + amount

func spend(item_id: String, amount: int) -> bool:
	if amount < 0 or count(item_id) < amount:
		return false
	items[item_id] = count(item_id) - amount
	return true

func obtain_gu(gu_id: String) -> void:
	if not owned_gu.has(gu_id):
		owned_gu.append(gu_id)

func equip(gu_id: String, slot: int, database: Dictionary) -> bool:
	if slot < 0 or slot > 9 or not owned_gu.has(gu_id):
		return false
	if not database.has(gu_id) or not bool(database[gu_id].get("implemented", false)):
		return false
	if database[gu_id].get("kind", "") == "passive":
		return false
	for i in range(10):
		if loadout[i] == gu_id:
			loadout[i] = ""
	loadout[slot] = gu_id
	return true

func serialize() -> Dictionary:
	return {"items": items.duplicate(true), "owned_gu": owned_gu.duplicate(), "loadout": loadout.duplicate()}

func restore(data: Dictionary) -> void:
	if data.has("items") and data["items"] is Dictionary:
		items = data["items"].duplicate(true)
	if data.has("owned_gu") and data["owned_gu"] is Array:
		owned_gu.clear()
		for value in data["owned_gu"]:
			if value is String:
				owned_gu.append(value)
	if data.has("loadout") and data["loadout"] is Array:
		for i in range(mini(10, data["loadout"].size())):
			loadout[i] = str(data["loadout"][i])
