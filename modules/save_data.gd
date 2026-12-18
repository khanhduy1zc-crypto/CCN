extends RefCounted
class_name SaveData021

const SAVE_PATH: String = "user://co_trung_v021.json"
var save_path: String = SAVE_PATH
var needs_backup: bool = false

# Older v21 saves omit some fields. Validate present fields before changing any
# live state. A wildcard describes maps keyed by arbitrary area, loot or Gu IDs.
const SAVE_FIELDS := {
	"area_id": TYPE_STRING, "control_mode": TYPE_STRING, "hp": TYPE_INT, "max_hp": TYPE_INT,
	"area_positions": {"*": {"x": TYPE_FLOAT, "y": TYPE_FLOAT, "z": TYPE_FLOAT}},
	"quest_progress": {"*": TYPE_BOOL}, "collected": {"*": TYPE_BOOL}, "defeated": {"*": TYPE_BOOL},
	"pending_loot": {"*": {
		"id": TYPE_STRING, "map_id": TYPE_STRING, "item_id": TYPE_STRING, "label": TYPE_STRING,
		"amount": TYPE_INT, "x": TYPE_FLOAT, "y": TYPE_FLOAT, "z": TYPE_FLOAT
	}},
	"defense_state": {"active": TYPE_BOOL, "hp": TYPE_FLOAT, "max_hp": TYPE_FLOAT, "time_left": TYPE_FLOAT, "cooldown_left": TYPE_FLOAT},
	"mobility_state": {
		"mode": TYPE_STRING, "remaining": TYPE_FLOAT, "upkeep": TYPE_FLOAT,
		"safe_x": TYPE_FLOAT, "safe_y": TYPE_FLOAT, "altitude": TYPE_FLOAT
	},
	"cooldowns_remaining": {"*": TYPE_FLOAT}, "buffs_remaining": {"*": TYPE_FLOAT},
	"inventory": {"items": {"*": TYPE_INT}, "owned_gu": [TYPE_STRING], "loadout": [TYPE_STRING]},
	"cultivation": {
		"awakened": TYPE_BOOL, "aptitude": TYPE_FLOAT, "rank": TYPE_INT, "stage": TYPE_INT,
		"progress": TYPE_FLOAT, "essence": TYPE_FLOAT, "absorb_timer": TYPE_FLOAT
	}
}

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
var buffs_remaining: Dictionary = {}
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
		"buffs_remaining": buffs_remaining.duplicate(true),
		"inventory": inventory.serialize(), "cultivation": cultivation.serialize()
	}

static func _matches(value: Variant, expected: Variant) -> bool:
	if expected is Dictionary:
		if not value is Dictionary:
			return false
		for key in value:
			var field: Variant = expected.get(key, expected.get("*"))
			if field != null and not _matches(value[key], field):
				return false
		return true
	if expected is Array:
		if not value is Array:
			return false
		for item in value:
			if not _matches(item, expected[0]):
				return false
		return true
	# Godot parses all JSON numbers as floats, including integer fields.
	if expected in [TYPE_INT, TYPE_FLOAT]:
		if not (value is float or value is int) or not is_finite(value):
			return false
		if expected == TYPE_INT:
			return absf(value) < 9007199254740992.0 and floorf(value) == value
		# Position components must also be representable in Vector3.
		return absf(value) <= 3.40282346e38
	return typeof(value) == expected

func _backup_original() -> bool:
	var backup := save_path + ".bak"
	var suffix := 0
	while FileAccess.file_exists(backup):
		suffix += 1
		backup = save_path + ".bak." + str(suffix)
	if DirAccess.copy_absolute(save_path, backup) != OK:
		return false
	push_warning("Preserved unreadable save at " + backup)
	needs_backup = false
	return true

func save_game() -> bool:
	# Keep the previous save intact if writing the new snapshot fails.
	var temp_path: String = save_path + ".tmp"
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return false
	var stored: bool = file.store_string(JSON.stringify(snapshot(), "  "))
	file.flush()
	var ok: bool = stored and file.get_error() == OK
	file.close()
	if ok and needs_backup:
		ok = _backup_original()
	if ok and DirAccess.rename_absolute(temp_path, save_path) == OK:
		return true
	DirAccess.remove_absolute(temp_path)
	return false

func load_game() -> bool:
	needs_backup = FileAccess.file_exists(save_path)
	if not needs_backup:
		return false
	var file: FileAccess = FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return false
	var json := JSON.new()
	var parsed := json.parse(file.get_as_text())
	file.close()
	if parsed != OK or not json.data is Dictionary:
		return false
	var data: Dictionary = json.data
	var version: Variant = data.get("save_version")
	if not _matches(version, TYPE_INT) or version != 21 or not _matches(data, SAVE_FIELDS):
		return false
	needs_backup = false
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
	buffs_remaining = data.get("buffs_remaining", {})
	if data.get("inventory") is Dictionary:
		inventory.restore(data["inventory"])
	if data.get("cultivation") is Dictionary:
		cultivation.restore(data["cultivation"])
	return true
