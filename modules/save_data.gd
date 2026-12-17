extends RefCounted
class_name SaveData021

const SAVE_PATH: String = "user://co_trung_v021.json"
var area_id: String = "co_nguyet_trai"
var area_positions: Dictionary = {}
var hp: int = 100
var max_hp: int = 100
var control_mode: String = "auto"
var quest_progress: Dictionary = {}
var collected: Dictionary = {}
var defeated: Dictionary = {}
var pending_loot: Dictionary = {}
var defense_state: Dictionary = {}
var mobility_state: Dictionary = {}
var cooldowns_remaining: Dictionary = {}
var inventory: GuInventory021 = GuInventory021.new()
var cultivation: Cultivation021 = Cultivation021.new()

func snapshot() -> Dictionary:
	return {
		"save_version": 21,
		"area_id": area_id,
		"area_positions": area_positions.duplicate(true),
		"hp": hp, "max_hp": max_hp, "control_mode": control_mode,
		"quest_progress": quest_progress.duplicate(true), "collected": collected.duplicate(true),
		"defeated": defeated.duplicate(true),
		"pending_loot": pending_loot.duplicate(true),
		"defense_state": defense_state.duplicate(true),
		"mobility_state": mobility_state.duplicate(true),
		"cooldowns_remaining": cooldowns_remaining.duplicate(true),
		"inventory": inventory.serialize(), "cultivation": cultivation.serialize()
	}

func save_game() -> bool:
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(snapshot(), "  "))
	file.close()
	return true

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var result: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not result is Dictionary:
		return false
	var data: Dictionary = result
	if int(data.get("save_version", 0)) != 21:
		return false
	area_id = str(data.get("area_id", area_id))
	if data.get("area_positions") is Dictionary:
		area_positions = data["area_positions"].duplicate(true)
	max_hp = maxi(1, int(data.get("max_hp", max_hp)))
	hp = clampi(int(data.get("hp", hp)), 1, max_hp)
	control_mode = str(data.get("control_mode", control_mode))
	if data.get("quest_progress") is Dictionary:
		quest_progress = data["quest_progress"].duplicate(true)
	if data.get("collected") is Dictionary:
		collected = data["collected"].duplicate(true)
	if data.get("defeated") is Dictionary:
		defeated = data["defeated"].duplicate(true)
	if data.get("pending_loot") is Dictionary:
		pending_loot = data["pending_loot"].duplicate(true)
	if data.get("defense_state") is Dictionary:
		defense_state = data["defense_state"].duplicate(true)
	if data.get("mobility_state") is Dictionary:
		mobility_state = data["mobility_state"].duplicate(true)
	if data.get("cooldowns_remaining") is Dictionary:
		cooldowns_remaining = data["cooldowns_remaining"].duplicate(true)
	if data.get("inventory") is Dictionary:
		inventory.restore(data["inventory"])
	if data.get("cultivation") is Dictionary:
		cultivation.restore(data["cultivation"])
	return true
