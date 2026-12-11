extends SceneTree

const GuSkillFxScript: GDScript = preload("res://world/gu_skill_fx.gd")
const IndicatorOverlayScript: GDScript = preload("res://world/indicator_overlay.gd")
const MoonProjectileScript: GDScript = preload("res://world/moon_projectile.gd")
const FireProjectileScript: GDScript = preload("res://world/fire_projectile.gd")
const AttackFxScript: GDScript = preload("res://world/attack_fx.gd")

var _spawned: Array[Node] = []

func _initialize() -> void:
	call_deferred("_run_checks")

func _on_actor_child_entered(node: Node) -> void:
	_spawned.append(node)

func _has_gu_fx(nodes: Array[Node], expected_kind: String) -> bool:
	for n in nodes:
		if is_instance_valid(n) and n.get_script() == GuSkillFxScript and str(n.get("kind")) == expected_kind:
			return true
	return false

func _has_script(nodes: Array[Node], expected_script: GDScript) -> bool:
	for n in nodes:
		if is_instance_valid(n) and n.get_script() == expected_script:
			return true
	return false

func _has_heal_label(nodes: Array[Node]) -> bool:
	for n in nodes:
		if is_instance_valid(n) and n is Label and str((n as Label).text) == "+22 HP":
			return true
	return false

func _run_checks() -> void:
	var errors: Array[String] = []
	var main_scene: PackedScene = load("res://scenes/Main.tscn")
	if main_scene == null:
		push_error("Main scene missing")
		quit(1)
		return
	var game: Node = main_scene.instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame
	game.qa_mobility_session = true

	var world_fx: Node = game.get_node_or_null("WorldFx")
	if world_fx == null or world_fx.get_script() != IndicatorOverlayScript:
		errors.append("$WorldFx missing indicator_overlay.gd script")

	# Move to outdoor area where aerial Gu skills are permitted
	game._open_area("ngoai_trai", "start", true)
	await process_frame

	if not game.save_data.cultivation.awakened:
		game.save_data.cultivation.awaken()
	game.save_data.cultivation.rank = 2
	game.save_data.cultivation.stage = 0
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	game.save_data.inventory.add("nguyen_thach", 40)

	# Verify shop purchase of thao_moc works cleanly
	if game.save_data.inventory.owned_gu.has("thao_moc"):
		game.save_data.inventory.owned_gu.erase("thao_moc")
	game.apply_dialog_choice("buy_thao_moc")
	if not game.save_data.inventory.owned_gu.has("thao_moc"):
		errors.append("buy_thao_moc did not grant thao_moc")

	var all_skills: Array[String] = [
		"nguyet_quang",
		"hoa_tien",
		"cuong_luc",
		"ngoc_bi",
		"thao_moc",
		"anh_bo",
		"trinh_sat",
		"kiem_don",
		"canh_duc"
	]
	for i in range(all_skills.size()):
		var gu_id: String = all_skills[i]
		game.save_data.inventory.obtain_gu(gu_id)
		game.save_data.inventory.cooldown_until.erase(gu_id)
		if not game.save_data.inventory.equip(gu_id, i, game.gu_system.database):
			errors.append("Failed to equip Gu skill: " + gu_id)
	game.gu_system.shield_active = false
	game.gu_system.shield_cooldown = 0.0
	game._was_shield_active = false

	var actors: Node2D = game.actors_root
	actors.child_entered_tree.connect(_on_actor_child_entered)

	# 1. nguyet_quang (slot 0)
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	_spawned.clear()
	game.use_gu(0)
	if not _has_script(_spawned, MoonProjectileScript) or not _has_gu_fx(_spawned, "moon_muzzle"):
		errors.append("nguyet_quang did not spawn MoonProjectile021 + moon_muzzle")

	# 2. hoa_tien (slot 1)
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	_spawned.clear()
	game.use_gu(1)
	if not _has_script(_spawned, FireProjectileScript) or not _has_gu_fx(_spawned, "fire_muzzle"):
		errors.append("hoa_tien did not spawn FireProjectile0231 + fire_muzzle")

	# 3. cuong_luc (slot 2) + empowered melee slash
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	_spawned.clear()
	game.use_gu(2)
	if not _has_gu_fx(_spawned, "strength_burst"):
		errors.append("cuong_luc did not spawn strength_burst")
	_spawned.clear()
	game.melee_cooldown = 0.0
	game.perform_melee_combo()
	var found_empowered_melee: bool = false
	for n in _spawned:
		if is_instance_valid(n) and n.get_script() == AttackFxScript and bool(n.get("empowered")):
			found_empowered_melee = true
			break
	if not found_empowered_melee:
		errors.append("Strength-buffed melee did not configure empowered AttackFx021")

	# 4. ngoc_bi (slot 3): activate, manual toggle off, and depletion shatter
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	_spawned.clear()
	game.use_gu(3)
	if not _has_gu_fx(_spawned, "jade_activate"):
		errors.append("ngoc_bi activation did not spawn jade_activate")
	_spawned.clear()
	game.use_gu(3)
	if not _has_gu_fx(_spawned, "jade_shatter"):
		errors.append("ngoc_bi manual off did not spawn jade_shatter")
	game.gu_system.shield_cooldown = 0.0
	game.save_data.inventory.cooldown_until.erase("ngoc_bi")
	game.use_gu(3)
	await process_frame
	_spawned.clear()
	game.damage_player(50, "ground")
	await process_frame
	if not _has_gu_fx(_spawned, "jade_shatter"):
		errors.append("ngoc_bi damage depletion did not spawn jade_shatter")

	# 5. thao_moc (slot 4)
	game.save_data.hp = maxi(1, game.save_data.max_hp - 30)
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	_spawned.clear()
	game.use_gu(4)
	if not _has_gu_fx(_spawned, "heal_bloom") or not _has_heal_label(_spawned):
		errors.append("thao_moc did not spawn heal_bloom + '+22 HP' label")

	# 6. anh_bo (slot 5) + afterimage while moving
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	_spawned.clear()
	game.use_gu(5)
	if not _has_gu_fx(_spawned, "speed_burst"):
		errors.append("anh_bo did not spawn speed_burst")
	game.player.move_velocity = Vector2(180.0, 0.0)
	game._trail_fx_timer = 0.0
	_spawned.clear()
	await process_frame
	if not _has_gu_fx(_spawned, "speed_afterimage"):
		errors.append("anh_bo moving did not emit speed_afterimage")
	game.gu_system.buffs["speed"] = 0.0
	game.player.move_velocity = Vector2.ZERO

	# 7. trinh_sat (slot 6)
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	_spawned.clear()
	game.use_gu(6)
	if not _has_gu_fx(_spawned, "scout_pulse"):
		errors.append("trinh_sat did not spawn scout_pulse")

	# 8. kiem_don (slot 7) + flight_trail while moving
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	_spawned.clear()
	game.use_gu(7)
	if not _has_gu_fx(_spawned, "sword_launch"):
		errors.append("kiem_don did not spawn sword_launch")
	game.player.move_velocity = Vector2(220.0, 0.0)
	game._trail_fx_timer = 0.0
	_spawned.clear()
	await process_frame
	if not _has_gu_fx(_spawned, "flight_trail"):
		errors.append("kiem_don moving did not emit flight_trail")
	game.use_gu(7)

	# 9. canh_duc (slot 8) + flight_trail while moving
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	_spawned.clear()
	game.use_gu(8)
	if not _has_gu_fx(_spawned, "wing_launch"):
		errors.append("canh_duc did not spawn wing_launch")
	game.player.move_velocity = Vector2(200.0, 0.0)
	game._trail_fx_timer = 0.0
	_spawned.clear()
	await process_frame
	if not _has_gu_fx(_spawned, "flight_trail"):
		errors.append("canh_duc moving did not emit flight_trail")
	game.use_gu(8)

	if errors.is_empty():
		print("PASS Gu skills VFX runtime checks (all 9 skills + WorldFx + trails)")
	else:
		for msg in errors:
			push_error(msg)
	quit(0 if errors.is_empty() else 1)
