extends SceneTree

# 3D Gu skills VFX runtime checks (replaces the legacy 2D version that used
# world/gu_skill_fx.gd, Node2D actors and the removed _open_area()).
# godot --headless --fixed-fps 60 --path . --script res://tests/gu_skills_vfx_runtime.gd
const GuVfx3DScript: GDScript = preload("res://world3d/gu_vfx_3d.gd")
const Projectile3DScript: GDScript = preload("res://world3d/projectile_3d.gd")
const DamagePopup3DScript: GDScript = preload("res://world3d/damage_popup_3d.gd")

var _spawned: Array[Node] = []
var _errors: Array[String] = []
var game: Node

func _initialize() -> void:
	call_deferred("_run_checks")

func _on_actor_child_entered(node: Node) -> void:
	_spawned.append(node)

func _check(ok: bool, message: String) -> void:
	if not ok:
		_errors.append(message)

func _has_fx(kind: String) -> bool:
	for n in _spawned:
		if is_instance_valid(n) and n.get_script() == GuVfx3DScript and str(n.get("kind")) == kind:
			return true
	return false

func _has_projectile(kind: String) -> bool:
	for n in _spawned:
		if is_instance_valid(n) and n.get_script() == Projectile3DScript and str(n.get("kind")) == kind:
			return true
	return false

func _has_popup(text: String) -> bool:
	for n in _spawned:
		if is_instance_valid(n) and n.get_script() == DamagePopup3DScript:
			var label: Label3D = n.get("_label")
			if label != null and label.text == text:
				return true
	return false

func _refill() -> void:
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	game.save_data.inventory.cooldown_until.clear()
	game.toast_throttle = 0.0

func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)

func _hold(code: Key, frames: int) -> void:
	_key(code, true)
	for _i in range(frames):
		await physics_frame
	_key(code, false)
	await physics_frame

func _run_checks() -> void:
	var main_scene: PackedScene = load("res://scenes/Main.tscn")
	if main_scene == null:
		push_error("Main scene missing")
		quit(1)
		return
	game = main_scene.instantiate()
	game.save_data.save_path = "user://qa-gu-vfx-%d.json" % OS.get_process_id()
	root.add_child(game)
	await process_frame
	await physics_frame
	game.hud.touch_mode = true
	game.hud.close_modal()
	for enemy in game.active_enemies:
		enemy.set_physics_process(false)

	# Open-world 3D: no _open_area(); aerial Gu are allowed outside the cavern.
	_check(game.world != null and game.world.allows_aerial(), "Open world should allow aerial Gu")
	_check(game.actors_root is Node3D, "Actors root is not Node3D")
	game.player.global_position = Vector3(36.0, game.world.get_walkable_height(36.0, 22.0), 22.0)
	game.player.face_aim(Vector3.RIGHT)
	game._snap_camera_to_player()

	if not game.save_data.cultivation.awakened:
		game.save_data.cultivation.awaken()
	game.save_data.cultivation.rank = 2
	game.save_data.cultivation.stage = 0
	_refill()
	game.save_data.inventory.add("nguyen_thach", 40)

	# Shop purchase of thao_moc still works cleanly.
	if game.save_data.inventory.owned_gu.has("thao_moc"):
		game.save_data.inventory.owned_gu.erase("thao_moc")
	game.apply_dialog_choice("buy_thao_moc")
	_check(game.save_data.inventory.owned_gu.has("thao_moc"), "buy_thao_moc did not grant thao_moc")

	var all_skills: Array[String] = [
		"nguyet_quang", "hoa_tien", "cuong_luc", "ngoc_bi", "thao_moc",
		"anh_bo", "trinh_sat", "kiem_don", "canh_duc",
	]
	for i in range(all_skills.size()):
		var gu_id: String = all_skills[i]
		game.save_data.inventory.obtain_gu(gu_id)
		if not game.save_data.inventory.equip(gu_id, i, game.gu_system.database):
			_errors.append("Failed to equip Gu skill: " + gu_id)
	game.gu_system.shield_active = false
	game.gu_system.shield_cooldown = 0.0
	game._was_shield_active = false
	game.actors_root.child_entered_tree.connect(_on_actor_child_entered)

	# 1. nguyet_quang (slot 0): 3D moon projectile + muzzle fx.
	_refill()
	_spawned.clear()
	game.use_gu(0)
	_check(_has_projectile("moon") and _has_fx("moon_muzzle"), "nguyet_quang did not spawn Projectile3D(moon) + moon_muzzle")

	# 2. hoa_tien (slot 1): 3D fire projectile + muzzle fx.
	_refill()
	_spawned.clear()
	game.use_gu(1)
	_check(_has_projectile("fire") and _has_fx("fire_muzzle"), "hoa_tien did not spawn Projectile3D(fire) + fire_muzzle")

	# 3. cuong_luc (slot 2) + empowered melee slash fx on contact.
	_refill()
	_spawned.clear()
	game.use_gu(2)
	_check(_has_fx("strength_burst"), "cuong_luc did not spawn strength_burst")
	_spawned.clear()
	game.melee_cooldown = 0.0
	game.melee_combo_step = 0
	_check(game.perform_melee_combo() == "punch", "Melee combo did not start with punch")
	for _i in range(20):
		await physics_frame
	var empowered := false
	for n in _spawned:
		if is_instance_valid(n) and n.get_script() == GuVfx3DScript and bool(n.get("empowered")) and str(n.get("kind")) in ["punch", "punch_2", "kick", "melee_contact"]:
			empowered = true
	_check(empowered, "Strength-buffed melee did not spawn empowered GuVfx3D")

	# 4. ngoc_bi (slot 3): activate, manual toggle off, depletion shatter.
	_refill()
	_spawned.clear()
	game.use_gu(3)
	_check(_has_fx("jade_activate") and game.gu_system.shield_active, "ngoc_bi activation did not spawn jade_activate / shield")
	_spawned.clear()
	game.use_gu(3)
	_check(_has_fx("jade_shatter") and not game.gu_system.shield_active, "ngoc_bi manual off did not spawn jade_shatter")
	game.gu_system.shield_cooldown = 0.0
	_refill()
	game.use_gu(3)
	for _i in range(4):
		await process_frame
	_spawned.clear()
	var hp_before: int = game.save_data.hp
	game.damage_player(50, "ground")
	for _i in range(4):
		await process_frame
	_check(_has_fx("jade_shatter"), "ngoc_bi damage depletion did not spawn jade_shatter")
	_check(game.save_data.hp == hp_before - 15, "Shield should absorb 35 of 50 damage (hp %d -> %d)" % [hp_before, game.save_data.hp])

	# 5. thao_moc (slot 4): heal bloom + '+22 HP' 3D popup.
	game.save_data.hp = maxi(1, game.save_data.max_hp - 30)
	_refill()
	_spawned.clear()
	game.use_gu(4)
	_check(_has_fx("heal_bloom") and _has_popup("+22 HP"), "thao_moc did not spawn heal_bloom + '+22 HP' popup")

	# 6. anh_bo (slot 5) + afterimage while really moving (held key input).
	_refill()
	_spawned.clear()
	game.use_gu(5)
	_check(_has_fx("speed_burst"), "anh_bo did not spawn speed_burst")
	game._trail_fx_timer = 0.0
	_spawned.clear()
	await _hold(KEY_D, 24)
	_check(_has_fx("speed_afterimage"), "anh_bo moving did not emit speed_afterimage")
	game.gu_system.buffs["speed"] = 0.0

	# 7. trinh_sat (slot 6).
	_refill()
	_spawned.clear()
	game.use_gu(6)
	_check(_has_fx("scout_pulse"), "trinh_sat did not spawn scout_pulse")

	# 8. kiem_don (slot 7): sword launch, flight trail while flying, land.
	_refill()
	_spawned.clear()
	game.use_gu(7)
	_check(_has_fx("sword_launch") and game.mobility.active() and game.mobility.mode == "sword", "kiem_don did not launch sword flight")
	game._trail_fx_timer = 0.0
	_spawned.clear()
	await _hold(KEY_D, 36)
	_check(_has_fx("flight_trail"), "kiem_don flying did not emit flight_trail")
	_check(game.player.get_air_height() > 0.8, "kiem_don did not gain altitude")
	game.use_gu(7)
	for _i in range(50):
		await physics_frame
	_check(not game.mobility.active(), "kiem_don did not land on toggle off")

	# 9. canh_duc (slot 8): wing launch, wing trail while flying, land.
	_refill()
	_spawned.clear()
	game.use_gu(8)
	_check(_has_fx("wing_launch") and game.mobility.active() and game.mobility.mode == "wings", "canh_duc did not launch wing flight")
	game._trail_fx_timer = 0.0
	_spawned.clear()
	await _hold(KEY_W, 36)
	_check(_has_fx("wing_trail"), "canh_duc flying did not emit wing_trail")
	_check(game.player.get_air_height() > 0.8, "canh_duc did not gain altitude")
	game.use_gu(8)
	for _i in range(50):
		await physics_frame
	_check(not game.mobility.active(), "canh_duc did not land on toggle off")

	if _errors.is_empty():
		print("PASS Gu skills VFX 3D runtime checks (all 9 skills + trails + shield)")
	else:
		for msg in _errors:
			push_error(msg)
	quit(0 if _errors.is_empty() else 1)
