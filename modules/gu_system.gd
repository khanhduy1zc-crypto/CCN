extends RefCounted
class_name GuSystem021

var database: Dictionary = {}
var buffs: Dictionary = {}
var scout_timer: float = 0.0
var last_error: String = ""
# One skin shield, never stacks. Cooldown begins only when the shield ENDS.
var shield_active: bool = false
var shield_hp: float = 0.0
var shield_max_hp: float = 35.0
var shield_time: float = 0.0
var shield_cooldown: float = 0.0
var shield_flash: float = 0.0

func load_database() -> void:
	var file: FileAccess = FileAccess.open("res://data/gu_database.json", FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Array:
		for entry in parsed:
			if entry is Dictionary:
				database[str(entry.get("id", ""))] = entry

func _shield_spec() -> Dictionary:
	return database.get("ngoc_bi", {})

func _end_shield(save: SaveData021, now: float) -> void:
	if not shield_active:
		return
	shield_active = false
	shield_hp = 0.0
	shield_time = 0.0
	shield_cooldown = float(_shield_spec().get("cooldown", 12.0))
	save.inventory.cooldown_until["ngoc_bi"] = now + shield_cooldown

func tick(delta: float, save: SaveData021, now: float) -> void:
	for key in buffs.keys():
		buffs[key] = maxf(0.0, float(buffs[key]) - delta)
	scout_timer = maxf(0.0, scout_timer - delta)
	shield_flash = maxf(0.0, shield_flash - delta)
	if shield_active:
		shield_time -= delta
		var drain: float = float(_shield_spec().get("shield_upkeep_per_second", 0.75)) * delta
		# Using Jade Skin and absorbing a stone simultaneously is a valid tactic:
		# Cultivation.consume() rejects while absorbing, so account directly here.
		if save.cultivation.essence + 0.0001 >= drain:
			save.cultivation.essence = maxf(0.0, save.cultivation.essence - drain)
		else:
			_end_shield(save, now)
		if shield_active and shield_time <= 0.0:
			_end_shield(save, now)
	else:
		shield_cooldown = maxf(0.0, shield_cooldown - delta)
	if save.cultivation.awakened and not save.cultivation.absorbing and save.inventory.owned_gu.has("tuu_trung"):
		var bonus_regen: float = save.cultivation.regen_per_second() * 0.25 * delta
		save.cultivation.essence = minf(save.cultivation.max_essence(), save.cultivation.essence + bonus_regen)

func activate(slot: int, save: SaveData021, now: float) -> Dictionary:
	last_error = ""
	if slot < 0 or slot > 9:
		return {}
	var gu_id: String = save.inventory.loadout[slot]
	if not database.has(gu_id):
		last_error = "Ô kỹ năng trống."
		return {}
	var gu: Dictionary = database[gu_id]
	if not bool(gu.get("implemented", false)):
		last_error = "Cổ này chưa được triển khai."
		return {}
	if not save.inventory.owned_gu.has(gu_id):
		last_error = "Chưa sở hữu Cổ."
		return {}
	if save.cultivation.rank < int(gu.get("required_rank", 1)):
		last_error = "Chưa đủ tu vi."
		return {}
	if str(gu.get("kind", "")) == "passive" or str(gu.get("effect_key", "")) == "passive_essence_regen":
		last_error = "%s là Cổ bị động, tự động có tác dụng khi sở hữu." % str(gu.get("name", gu_id))
		return {}
	if gu_id == "ngoc_bi" and shield_active:
		_end_shield(save, now)
		return {"effect": "defense_off", "id": gu_id, "name": str(gu.get("name", gu_id))}
	if gu_id == "ngoc_bi" and shield_cooldown > 0.0:
		last_error = "Ngọc Bì chưa hồi xong (%.1f giây)." % shield_cooldown
		return {}
	if float(save.inventory.cooldown_until.get(gu_id, 0.0)) > now:
		last_error = "Cổ đang hồi chiêu."
		return {}
	if not save.cultivation.consume(float(gu.get("mp", 0))):
		last_error = "Không đủ chân nguyên hoặc đang hấp thu."
		return {}
	if gu_id != "ngoc_bi":
		save.inventory.cooldown_until[gu_id] = now + float(gu.get("cooldown", 0))
	var effect: String = str(gu.get("effect_key", ""))
	match effect:
		"mark_and_detect":
			scout_timer = float(gu.get("scan_duration", 12.0))
		"speed_buff":
			buffs["speed"] = 2.6
		"sword_flight", "wing_flight":
			pass # MobilityController owns movement, duration and upkeep.
		"defense_buff":
			shield_max_hp = float(gu.get("shield_hp", 35.0))
			shield_hp = shield_max_hp
			shield_time = float(gu.get("shield_duration", 10.0))
			shield_active = true
			shield_flash = 0.28
		"blood_siphon":
			buffs["blood"] = 5.0
		"strength_buff":
			buffs["strength"] = 16.0
		"heal":
			save.hp = mini(save.max_hp, save.hp + 22)
		"restore_essence":
			save.cultivation.essence = minf(save.cultivation.max_essence(), save.cultivation.essence + 24.0)
	return {"effect": effect, "id": gu_id, "name": str(gu.get("name", gu_id))}

func absorb_damage(incoming: float, save: SaveData021, now: float) -> Dictionary:
	var absorbed: float = 0.0
	if shield_active and incoming > 0.0:
		absorbed = minf(shield_hp, incoming)
		shield_hp -= absorbed
		shield_flash = 0.23
		if shield_hp <= 0.0001:
			_end_shield(save, now)
	return {"absorbed": absorbed, "hp_damage": maxf(0.0, incoming - absorbed)}

func has_buff(buff_id: String) -> bool:
	return shield_active if buff_id == "defense" else float(buffs.get(buff_id, 0.0)) > 0.0

func export_defense_state() -> Dictionary:
	return {"active": shield_active, "hp": shield_hp, "time_left": shield_time, "cooldown_left": shield_cooldown, "max_hp": shield_max_hp}

func restore_defense_state(snapshot: Dictionary, save: SaveData021, now: float) -> void:
	shield_max_hp = float(_shield_spec().get("shield_hp", 35.0))
	shield_active = bool(snapshot.get("active", false))
	shield_hp = clampf(float(snapshot.get("hp", 0.0)), 0.0, shield_max_hp)
	shield_time = maxf(0.0, float(snapshot.get("time_left", 0.0)))
	shield_cooldown = maxf(0.0, float(snapshot.get("cooldown_left", 0.0)))
	if shield_time <= 0.0 or shield_hp <= 0.0 or not save.cultivation.awakened:
		shield_active = false
		shield_hp = 0.0
		shield_time = 0.0
	if shield_cooldown > 0.0:
		save.inventory.cooldown_until["ngoc_bi"] = now + shield_cooldown
