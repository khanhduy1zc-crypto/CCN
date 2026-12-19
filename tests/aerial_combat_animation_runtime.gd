extends SceneTree

const SAVE_PATH: String = "user://co_trung_v021.json"

var _original_save_existed: bool = false
var _original_save_contents: String = ""

func _initialize() -> void:
	call_deferred("_run_checks")

func _backup_save() -> void:
	_original_save_existed = FileAccess.file_exists(SAVE_PATH)
	if _original_save_existed:
		var old: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
		if old != null:
			_original_save_contents = old.get_as_text()
			old.close()

func _restore_save() -> void:
	if _original_save_existed:
		var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if file != null:
			file.store_string(_original_save_contents)
			file.close()
	elif FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

func _step_frames(count: int) -> void:
	for _i in range(count):
		await physics_frame
		await process_frame

func _snapshot_pose(player: Node) -> Dictionary:
	return {
		"arm_l": player._arm_l.rotation,
		"arm_r": player._arm_r.rotation,
		"leg_r": player._leg_r.rotation,
		"torso": player._torso.rotation,
		"wing_l": player._wing_l.rotation,
		"wing_r": player._wing_r.rotation,
	}

func _max_pose_delta(a: Dictionary, b: Dictionary) -> float:
	var best: float = 0.0
	for k in a.keys():
		var va: Vector3 = a[k]
		var vb: Vector3 = b[k]
		best = maxf(best, va.distance_to(vb))
	return best

func _find_ground_enemy(game: Node, preferred_id: String = "") -> Node3D:
	for enemy in game.active_enemies:
		if not (enemy is Node3D) or not is_instance_valid(enemy) or str(enemy.get("state")) == "dead":
			continue
		if preferred_id != "" and str(enemy.spec.get("id", "")) == preferred_id:
			return enemy as Node3D
	for enemy in game.active_enemies:
		if enemy is Node3D and is_instance_valid(enemy) and str(enemy.get("state")) != "dead":
			return enemy as Node3D
	return null

func _find_active_projectiles(game: Node) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if game.actors_root == null:
		return out
	for child in game.actors_root.get_children():
		if is_instance_valid(child) and not child.is_queued_for_deletion() and child is Projectile3D:
			out.append(child as Node3D)
	return out

func _refill_and_clear_cd(game: Node) -> void:
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	game.save_data.inventory.cooldown_until.clear()
	game.melee_cooldown = 0.0

func _run_checks() -> void:
	var errors: Array[String] = []
	_backup_save()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

	var main_scene: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	if main_scene == null:
		errors.append("Main.tscn missing")
		_finish(errors, null)
		return

	var game: Node = main_scene.instantiate()
	root.add_child(game)
	await _step_frames(3)

	if game.world == null or game.player == null or game.hud == null or game.camera == null:
		errors.append("Core 3D nodes missing (world/player/hud/camera)")
		_finish(errors, game)
		return

	game.qa_mobility_session = true
	game.start_mobility_qa()
	await _step_frames(3)

	# -----------------------------------------------------------------------
	# R4: Higher Flight Altitude, Camera Framing & Safe Landing
	# -----------------------------------------------------------------------
	var ground_cam_y: float = game.camera.global_position.y
	game.player.global_position = Vector3(36.0, game.world.get_walkable_height(36.0, 22.0), 22.0)
	game._snap_camera_to_player()
	await _step_frames(2)
	ground_cam_y = game.camera.global_position.y

	# 1) Sword flight altitude & camera tracking
	_refill_and_clear_cd(game)
	game.use_gu(4) # kiem_don (sword)
	await _step_frames(60)
	var sword_h: float = game.player.get_air_height()
	if not game.mobility.active() or game.mobility.mode != "sword":
		errors.append("Sword flight failed to activate")
	if sword_h < 3.8:
		errors.append("Sword flight altitude too low: %.2fm (expected >= 3.8m)" % sword_h)
	var sword_cam_y: float = game.camera.global_position.y
	if sword_cam_y <= ground_cam_y + 2.0:
		errors.append("Camera did not track upward in sword flight: ground=%.2f sword=%.2f" % [ground_cam_y, sword_cam_y])
	var cam_fwd: Vector3 = -game.camera.global_transform.basis.z
	if cam_fwd.y >= -0.35:
		errors.append("Camera pitch not angled downward toward ground in flight: fwd.y=%.2f" % cam_fwd.y)

	# Manual landing from sword flight
	game.use_gu(4)
	for _i in range(85):
		await _step_frames(1)
		if game.player.get_air_height() < 0.15:
			break
	if game.mobility.active():
		errors.append("Manual sword landing left mobility active")
	if game.player.get_air_height() >= 0.2:
		errors.append("Manual sword landing did not reach ground: air_h=%.2f" % game.player.get_air_height())

	# 2) Wing flight altitude & camera tracking
	_refill_and_clear_cd(game)
	game.use_gu(5) # canh_duc (wings)
	await _step_frames(65)
	var wings_h: float = game.player.get_air_height()
	if not game.mobility.active() or game.mobility.mode != "wings":
		errors.append("Wing flight failed to activate")
	if wings_h < 4.8:
		errors.append("Wing flight altitude too low: %.2fm (expected >= 4.8m)" % wings_h)
	var wings_cam_y: float = game.camera.global_position.y
	if wings_cam_y <= ground_cam_y + 3.0:
		errors.append("Camera did not track upward in wing flight: ground=%.2f wings=%.2f" % [ground_cam_y, wings_cam_y])

	# 3) Exhausted landing over river -> safe_ground relocation
	var safe_pos := Vector3(38.0, game.world.get_walkable_height(38.0, 22.0) + 5.1, 22.0)
	game.player.global_position = safe_pos
	await _step_frames(3)
	var river_x: float = game.world.get_river_center_x(0.0)
	game.player.global_position = Vector3(river_x, game.world.get_terrain_height(river_x, 0.0) + 5.1, 0.0)
	game.save_data.cultivation.essence = 0.0
	await _step_frames(3)
	if game.mobility.active():
		errors.append("Essence exhaustion did not end wing flight")
	if game.world.is_water_blocked(game.player.global_position.x, game.player.global_position.z, false):
		errors.append("Exhausted landing left player in river water!")
	if game.player.get_air_height() >= 0.2:
		errors.append("Exhausted landing over river did not settle to ground: air_h=%.2f" % game.player.get_air_height())

	# 4) Obstacle-top recovery above North Stone Gate pillar collider (0 +/- 3.1, z = 12.0, top ~4.1m)
	_refill_and_clear_cd(game)
	game.player.global_position = Vector3(0.0, game.world.get_walkable_height(0.0, 16.0), 16.0)
	await _step_frames(2)
	game.use_gu(5) # wings
	await _step_frames(65)
	var gate_ground_y: float = game.world.get_terrain_height(3.1, 12.0)
	game.player.global_position = Vector3(3.1, gate_ground_y + 5.1, 12.0)
	await _step_frames(1)
	game.use_gu(5) # manual land above gate pillar
	await _step_frames(45)
	if game.player.get_air_height() >= 0.2:
		errors.append("Obstacle-top landing recovery failed above gate pillar: air_h=%.2f" % game.player.get_air_height())

	# 5) _switch_world_3d() resets _hover_altitude cleanly
	_refill_and_clear_cd(game)
	game.player.global_position = Vector3(36.0, game.world.get_walkable_height(36.0, 22.0), 22.0)
	game.use_gu(4) # sword
	await _step_frames(55)
	if game.player._hover_altitude < 3.5:
		errors.append("Pre-switch _hover_altitude unexpected: %.2f" % game.player._hover_altitude)
	game._switch_world_3d("bi_dong_hoa_tuu")
	await _step_frames(2)
	if game.mobility.active() or not is_zero_approx(game.player._hover_altitude) or game.player.get_air_height() >= 0.2:
		errors.append("_switch_world_3d did not cleanly reset flight/hover_altitude")
	game._switch_world_3d("co_nguyet_trai")
	await _step_frames(2)

	# -----------------------------------------------------------------------
	# R2: Downward Aerial Combat (Melee + Nguyet Quang + Hoa Tien)
	# -----------------------------------------------------------------------
	game.start_mobility_qa()
	await _step_frames(2)
	var target_enemy: Node3D = _find_ground_enemy(game, "boss_thiet_bi_tru_vuong")
	if target_enemy == null:
		errors.append("Could not find living ground enemy for aerial combat checks")
		_finish(errors, game)
		return

	_refill_and_clear_cd(game)
	var enemy_pos: Vector3 = target_enemy.global_position
	game.player.global_position = Vector3(enemy_pos.x, enemy_pos.y, enemy_pos.z + 2.4)
	game.use_gu(4) # sword flight
	await _step_frames(60)

	# Keep enemy anchored inside clearing for deterministic downward combat checks
	target_enemy.global_position = enemy_pos
	target_enemy.velocity = Vector3.ZERO
	game.player.global_position = Vector3(enemy_pos.x, enemy_pos.y + 4.25, enemy_pos.z + 2.2)

	# 2a) Basic melee combo downward hit (mouse-targeted)
	game.hud.touch_mode = false
	game.player.mouse_aim_enabled = true
	target_enemy.hp = target_enemy.max_hp
	target_enemy.state = "patrol"
	game.player.update_mouse_aim(enemy_pos + Vector3(0.0, 0.75, 0.0))
	var hp_before_melee: float = target_enemy.hp
	game.melee_cooldown = 0.0
	var combo_act: String = game.perform_melee_combo()
	await _step_frames(2)
	if target_enemy.hp != hp_before_melee:
		errors.append("Aerial downward melee dealt damage during windup")
	await _step_frames(10)
	if combo_act == "" or target_enemy.hp >= hp_before_melee:
		errors.append("Aerial downward melee failed to damage ground enemy (act=%s, hp=%.1f/%.1f)" % [combo_act, target_enemy.hp, hp_before_melee])

	# 2b) Nguyet Quang (slot 1) & Hoa Tien (slot 6) under mouse-targeted mode
	for slot in [1, 6]:
		_refill_and_clear_cd(game)
		target_enemy.global_position = enemy_pos
		target_enemy.velocity = Vector3.ZERO
		target_enemy.hp = target_enemy.max_hp
		target_enemy.state = "patrol"
		game.player.global_position = Vector3(enemy_pos.x, enemy_pos.y + 4.25, enemy_pos.z + 6.5)
		game.hud.touch_mode = false
		game.player.mouse_aim_enabled = true
		game._snap_camera_to_player()
		await _step_frames(1)
		game.player.update_mouse_aim(enemy_pos + Vector3(0.0, 0.75, 0.0))
		game.use_gu(slot)
		var spawned: Array[Node3D] = _find_active_projectiles(game)
		if spawned.is_empty():
			errors.append("Mouse-aim slot %d did not spawn Projectile3D" % slot)
		else:
			var proj: Node3D = spawned[spawned.size() - 1]
			var launch_y: float = proj.position.y
			var min_y: float = launch_y
			if proj.direction.y >= -0.15:
				errors.append("Mouse-aim slot %d projectile direction not downward: dir.y=%.2f" % [slot, proj.direction.y])
			for _p in range(36):
				await _step_frames(1)
				if is_instance_valid(proj):
					min_y = minf(min_y, proj.position.y)
					if proj.is_queued_for_deletion() or proj.get("consumed") == true:
						break
				else:
					break
			if min_y >= launch_y - 1.2:
				errors.append("Mouse-aim slot %d projectile stayed near launch_y (launch=%.2f, min=%.2f)" % [slot, launch_y, min_y])
		if target_enemy.hp >= target_enemy.max_hp:
			errors.append("Mouse-aim slot %d failed to hit ground enemy from flight (hp=%.1f)" % [slot, target_enemy.hp])
		await _step_frames(4)

	# 2c) Auto-targeted mode (player.mouse_aim_enabled = false via touch_mode = true)
	game.hud.touch_mode = true
	await _step_frames(1)
	if game.player.mouse_aim_enabled:
		errors.append("Failed to enter mouse_aim_enabled = false auto-target test state")

	# Auto-target downward melee
	_refill_and_clear_cd(game)
	target_enemy.global_position = enemy_pos
	target_enemy.velocity = Vector3.ZERO
	target_enemy.hp = target_enemy.max_hp
	target_enemy.state = "patrol"
	game.player.global_position = Vector3(enemy_pos.x, enemy_pos.y + 4.25, enemy_pos.z + 2.2)
	game.player.face_aim(Vector3(0.0, 0.0, -1.0))
	game.perform_melee_combo()
	await _step_frames(2)
	if target_enemy.hp != target_enemy.max_hp:
		errors.append("Auto-target aerial melee dealt damage during windup")
	await _step_frames(10)
	if target_enemy.hp >= target_enemy.max_hp:
		errors.append("Auto-target aerial melee failed to damage ground enemy (hp=%.1f)" % target_enemy.hp)

	# Auto-target Nguyet Quang (slot 1) & Hoa Tien (slot 6)
	for slot in [1, 6]:
		_refill_and_clear_cd(game)
		target_enemy.global_position = enemy_pos
		target_enemy.velocity = Vector3.ZERO
		target_enemy.hp = target_enemy.max_hp
		target_enemy.state = "patrol"
		game.player.global_position = Vector3(enemy_pos.x, enemy_pos.y + 4.25, enemy_pos.z + 6.5)
		game.player.face_aim(Vector3(0.0, 0.0, -1.0))
		game.use_gu(slot)
		var spawned_auto: Array[Node3D] = _find_active_projectiles(game)
		if spawned_auto.is_empty():
			errors.append("Auto-aim slot %d did not spawn Projectile3D" % slot)
		else:
			var proj_a: Node3D = spawned_auto[spawned_auto.size() - 1]
			var launch_ya: float = proj_a.position.y
			var min_ya: float = launch_ya
			if proj_a.direction.y >= -0.15:
				errors.append("Auto-aim slot %d projectile direction not downward: dir.y=%.2f" % [slot, proj_a.direction.y])
			for _p in range(36):
				await _step_frames(1)
				if is_instance_valid(proj_a):
					min_ya = minf(min_ya, proj_a.position.y)
					if proj_a.is_queued_for_deletion() or proj_a.get("consumed") == true:
						break
				else:
					break
			if min_ya >= launch_ya - 1.2:
				errors.append("Auto-aim slot %d projectile stayed near launch_y (launch=%.2f, min=%.2f)" % [slot, launch_ya, min_ya])
		if target_enemy.hp >= target_enemy.max_hp:
			errors.append("Auto-aim slot %d failed to hit ground enemy from flight (hp=%.1f)" % [slot, target_enemy.hp])
		await _step_frames(4)

	game.hud.touch_mode = false
	await _step_frames(1)

	# -----------------------------------------------------------------------
	# R3: Flying Attack & Skill-Cast Animations (Sword & Wings)
	# -----------------------------------------------------------------------
	# Ensure player is clear in sword flight
	game.player.global_position = Vector3(36.0, game.world.get_walkable_height(36.0, 22.0) + 4.25, 22.0)
	game.player.move_input = Vector2.ZERO
	game.player.action_timer = 0.0
	game.player.active_action = ""
	await _step_frames(12)

	if not game.player._sword_mount.visible:
		errors.append("Sword mount not visible in sword flight")
	var sword_idle_pose: Dictionary = _snapshot_pose(game.player)
	var sword_poses: Dictionary = {}
	for act in ["punch", "punch_2", "kick", "cast"]:
		game.player.face_aim(Vector3(0.0, -0.70, -0.71))
		game.player.action(act, true)
		await _step_frames(4)
		if not game.player._sword_mount.visible:
			errors.append("Sword mount disappeared during sword_%s" % act)
		var pose_s: Dictionary = _snapshot_pose(game.player)
		sword_poses[act] = pose_s
		var delta_s: float = _max_pose_delta(sword_idle_pose, pose_s)
		if delta_s <= 0.35:
			errors.append("Sword %s animation joint delta too small vs idle: %.3f rad" % [act, delta_s])
		game.player.action_timer = 0.0
		game.player.active_action = ""
		await _step_frames(10)

	if _max_pose_delta(sword_poses["punch"], sword_poses["punch_2"]) <= 0.35:
		errors.append("sword_punch and sword_punch_2 are not distinct")
	if _max_pose_delta(sword_poses["punch"], sword_poses["kick"]) <= 0.35:
		errors.append("sword_punch and sword_kick are not distinct")
	if _max_pose_delta(sword_poses["punch"], sword_poses["cast"]) <= 0.35:
		errors.append("sword_punch and sword_cast are not distinct")

	# Switch to wing flight and repeat R3 animation checks
	game.use_gu(4) # land sword
	await _step_frames(35)
	_refill_and_clear_cd(game)
	game.use_gu(5) # launch wings
	await _step_frames(65)
	game.player.move_input = Vector2.ZERO
	game.player.action_timer = 0.0
	game.player.active_action = ""
	await _step_frames(10)

	if not game.player._wing_mount.visible:
		errors.append("Wing mount not visible in wing flight")
	var wing_idle_pose: Dictionary = _snapshot_pose(game.player)
	var wing_poses: Dictionary = {}
	for act in ["punch", "punch_2", "kick", "cast"]:
		game.player.face_aim(Vector3(0.0, -0.70, -0.71))
		game.player.action(act, true)
		await _step_frames(4)
		if not game.player._wing_mount.visible:
			errors.append("Wing mount disappeared during wing_%s" % act)
		var pose_w: Dictionary = _snapshot_pose(game.player)
		wing_poses[act] = pose_w
		var delta_w: float = _max_pose_delta(wing_idle_pose, pose_w)
		if delta_w <= 0.35:
			errors.append("Wing %s animation joint delta too small vs idle: %.3f rad" % [act, delta_w])
		game.player.action_timer = 0.0
		game.player.active_action = ""
		await _step_frames(10)

	if _max_pose_delta(wing_poses["punch"], wing_poses["punch_2"]) <= 0.35:
		errors.append("wing_punch and wing_punch_2 are not distinct")
	if _max_pose_delta(wing_poses["punch"], wing_poses["kick"]) <= 0.35:
		errors.append("wing_punch and wing_kick are not distinct")
	if _max_pose_delta(wing_poses["punch"], wing_poses["cast"]) <= 0.35:
		errors.append("wing_punch and wing_cast are not distinct")

	# Verify skill cast in flight triggers cast action
	_refill_and_clear_cd(game)
	game.use_gu(1)
	if game.player.active_action != "cast" or game.player.action_timer <= 0.0:
		errors.append("use_gu(1) in wing flight did not trigger player cast action")

	# -----------------------------------------------------------------------
	# R2/R4 Boundary: Steep Downward Projectile Shot from Wing Flight (~5.1m)
	# -----------------------------------------------------------------------
	_refill_and_clear_cd(game)
	var steep_enemy_pos: Vector3 = Vector3(36.0, game.world.get_walkable_height(36.0, 22.0), 22.0)
	target_enemy.global_position = steep_enemy_pos
	target_enemy.velocity = Vector3.ZERO
	target_enemy.hp = target_enemy.max_hp
	target_enemy.state = "patrol"
	game.hud.touch_mode = false
	game.player.mouse_aim_enabled = true
	game.player.global_position = Vector3(steep_enemy_pos.x, steep_enemy_pos.y + 5.15, steep_enemy_pos.z + 1.0)
	game._snap_camera_to_player()
	await _step_frames(2)
	game.player.update_mouse_aim(steep_enemy_pos + Vector3(0.0, 0.75, 0.0))
	game.use_gu(1) # nguyet_quang steep downward shot
	var steep_projs: Array[Node3D] = _find_active_projectiles(game)
	if steep_projs.is_empty():
		errors.append("Steep wing-flight slot 1 did not spawn Projectile3D")
	else:
		var sproj: Node3D = steep_projs[steep_projs.size() - 1]
		if sproj.direction.y > -0.85:
			errors.append("Steep wing-flight shot not steep downward: dir.y=%.2f" % sproj.direction.y)
		var s_impacted: bool = false
		for _sp in range(32):
			await _step_frames(1)
			if not is_instance_valid(sproj) or sproj.is_queued_for_deletion() or sproj.get("consumed") == true:
				s_impacted = true
				break
		if not s_impacted:
			errors.append("Steep wing-flight projectile stayed stuck in mid-air")
	if target_enemy.hp >= target_enemy.max_hp:
		errors.append("Steep wing-flight projectile tunneled past ground enemy (hp=%.1f)" % target_enemy.hp)
	await _step_frames(3)

	# Steep downward shot onto empty ground (park any aggroed enemies within 12m first)
	_refill_and_clear_cd(game)
	target_enemy.global_position = enemy_pos
	var parked_enemies: Array[Dictionary] = []
	for e in game.active_enemies:
		if is_instance_valid(e) and e is Node3D and not e.is_queued_for_deletion():
			var en := e as Node3D
			if Vector2(en.global_position.x - 36.0, en.global_position.z - 21.0).length() < 12.0:
				parked_enemies.append({"node": en, "pos": en.global_position, "state": en.get("state")})
				var park_x: float = 80.0
				var park_z: float = 60.0
				en.global_position = Vector3(park_x, game.world.get_walkable_height(park_x, park_z), park_z)
				if en.get("velocity") != null:
					en.velocity = Vector3.ZERO
	var empty_ground_y: float = game.world.get_walkable_height(36.0, 22.0)
	game.player.global_position = Vector3(36.0, empty_ground_y + 5.15, 22.0)
	game.player.update_mouse_aim(Vector3(36.0, empty_ground_y, 20.8))
	game.use_gu(6) # hoa_tien steep downward into terrain
	var terr_projs: Array[Node3D] = _find_active_projectiles(game)
	if terr_projs.is_empty():
		errors.append("Steep wing-flight terrain shot did not spawn Projectile3D")
	else:
		var tproj: Node3D = terr_projs[terr_projs.size() - 1]
		var t_min_y: float = tproj.position.y
		var t_impacted: bool = false
		for _tp in range(36):
			await _step_frames(1)
			if is_instance_valid(tproj):
				t_min_y = minf(t_min_y, tproj.position.y)
				if tproj.is_queued_for_deletion() or tproj.get("consumed") == true:
					t_impacted = true
					break
			else:
				t_impacted = true
				break
		if not t_impacted:
			errors.append("Steep terrain shot did not impact within 36 frames")
		if t_min_y > empty_ground_y + 0.75:
			errors.append("Steep terrain shot stopped high above ground: min_y=%.2f vs ground=%.2f" % [t_min_y, empty_ground_y])
		if t_min_y < empty_ground_y - 0.35:
			errors.append("Steep terrain shot tunneled below terrain: min_y=%.2f vs ground=%.2f" % [t_min_y, empty_ground_y])
	for entry in parked_enemies:
		var en: Node3D = entry["node"]
		if is_instance_valid(en):
			en.global_position = entry["pos"]
			en.set("state", entry["state"])

	# -----------------------------------------------------------------------
	# R4 Boundary: Obstacle-Top Landing Recovery Above Tree Collider
	# -----------------------------------------------------------------------
	var tree_pos: Vector3 = _find_tree_collider_pos(game.world)
	if tree_pos == Vector3.ZERO:
		errors.append("Could not locate a tree StaticBody3D collider in OpenWorld3D")
	else:
		_refill_and_clear_cd(game)
		if not game.mobility.active():
			game.use_gu(5)
			await _step_frames(65)
		var tree_gy: float = game.world.get_terrain_height(tree_pos.x, tree_pos.z)
		game.player.global_position = Vector3(tree_pos.x, tree_gy + 5.15, tree_pos.z)
		await _step_frames(1)
		game.use_gu(5) # manual land directly above tree collider
		await _step_frames(45)
		if game.player.get_air_height() >= 0.2:
			errors.append("Obstacle-top landing recovery failed above tree collider: air_h=%.2f" % game.player.get_air_height())

	# -----------------------------------------------------------------------
	# R4 Boss Anti-Air Reach: Boss Roar Hits Airborne Player at ~5.1m
	# -----------------------------------------------------------------------
	var roar_boss: Node3D = _find_ground_enemy(game, "boss_cuong_lang_vuong")
	if roar_boss == null:
		errors.append("Could not find boss_cuong_lang_vuong for anti-air roar check")
	else:
		_refill_and_clear_cd(game)
		game.gu_system.shield_active = false
		game.save_data.hp = game.save_data.max_hp
		var b_pos: Vector3 = roar_boss.global_position
		game.player.global_position = Vector3(b_pos.x + 2.4, b_pos.y, b_pos.z)
		game.use_gu(5) # wings (~5.1m)
		await _step_frames(65)
		game.player.global_position = Vector3(b_pos.x + 2.4, b_pos.y + 5.10, b_pos.z)
		roar_boss.global_position = b_pos
		roar_boss.state = "chase"
		roar_boss.attack_timer = 0.0
		roar_boss.flinch_timer = 0.0
		var saw_windup: bool = false
		var hp_before_roar: int = game.save_data.hp
		for _rb in range(75):
			await _step_frames(1)
			if roar_boss.state == "windup":
				saw_windup = true
			if game.save_data.hp < hp_before_roar:
				break
		if not saw_windup:
			errors.append("Boss did not enter windup against airborne player at ~5.1m")
		if game.save_data.hp >= hp_before_roar:
			errors.append("Boss roar did not hit airborne player at ~5.1m (hp=%d/%d)" % [game.save_data.hp, hp_before_roar])
		game.save_data.hp = game.save_data.max_hp
		if game.mobility.active():
			game.use_gu(5)
			await _step_frames(45)

	# -----------------------------------------------------------------------
	# R2 Wall-Base Splash-Through Protection (Projectile3D)
	# -----------------------------------------------------------------------
	var wall_x: float = 36.0
	var wall_z: float = 14.0
	var wall_gy: float = game.world.get_walkable_height(wall_x, wall_z)
	var test_wall := StaticBody3D.new()
	test_wall.name = "QA_ThinWall"
	test_wall.collision_layer = 1
	test_wall.collision_mask = 0
	test_wall.position = Vector3(wall_x, wall_gy + 2.0, wall_z)
	var wall_shape := BoxShape3D.new()
	wall_shape.size = Vector3(6.0, 4.0, 0.4)
	var wall_col := CollisionShape3D.new()
	wall_col.shape = wall_shape
	test_wall.add_child(wall_col)
	game.world.add_child(test_wall)

	var dummy_script: GDScript = load("res://actors3d/enemy_3d.gd") as GDScript
	var wall_enemy: Node3D = dummy_script.new()
	wall_enemy.initialize({
		"id": "qa_wall_wolf",
		"name": "QA Wall Wolf",
		"kind": "wolf",
		"world_pos": Vector3(wall_x, game.world.get_walkable_height(wall_x, wall_z - 0.9), wall_z - 0.9),
		"hp": 40.0
	}, game.world, game)
	game.actors_root.add_child(wall_enemy)
	wall_enemy.set_physics_process(false)
	game.active_enemies.append(wall_enemy)
	await _step_frames(2)

	# 1) Direct hit at vertical base of wall -> far-side enemy within 1.4m takes 0 damage
	var far_pos := Vector3(wall_x, game.world.get_walkable_height(wall_x, wall_z - 0.9), wall_z - 0.9)
	wall_enemy.global_position = far_pos
	wall_enemy.hp = wall_enemy.max_hp
	wall_enemy.state = "patrol"
	var p_wall := Projectile3D.new()
	game.actors_root.add_child(p_wall)
	var wall_aim_start := Vector3(wall_x, wall_gy + 0.55, wall_z + 2.6)
	var wall_aim_target := Vector3(wall_x, wall_gy + 0.35, wall_z + 0.2)
	p_wall.configure(game, wall_aim_start, (wall_aim_target - wall_aim_start).normalized(), "fire", 17.0)
	for _pw in range(28):
		await _step_frames(1)
		if not is_instance_valid(p_wall) or p_wall.is_queued_for_deletion() or p_wall.consumed:
			break
	if wall_enemy.hp < wall_enemy.max_hp:
		errors.append("Wall-base vertical hit splashed through wall onto far-side enemy (hp=%.1f/%.1f)" % [wall_enemy.hp, wall_enemy.max_hp])

	# 2) Downward ground impact 0.55m in front of wall -> far-side enemy within 1.45m still takes 0 damage
	wall_enemy.global_position = far_pos
	wall_enemy.hp = wall_enemy.max_hp
	wall_enemy.state = "patrol"
	var p_wall_g := Projectile3D.new()
	game.actors_root.add_child(p_wall_g)
	var wg_start := Vector3(wall_x, wall_gy + 2.4, wall_z + 2.1)
	var wg_target := Vector3(wall_x, wall_gy + 0.05, wall_z + 0.55)
	p_wall_g.configure(game, wg_start, (wg_target - wg_start).normalized(), "moon", 21.0)
	for _pwg in range(28):
		await _step_frames(1)
		if not is_instance_valid(p_wall_g) or p_wall_g.is_queued_for_deletion() or p_wall_g.consumed:
			break
	if wall_enemy.hp < wall_enemy.max_hp:
		errors.append("Near-wall ground impact splashed through wall onto far-side enemy (hp=%.1f/%.1f)" % [wall_enemy.hp, wall_enemy.max_hp])

	# 3) Unobstructed ground impact within 1.4m on the SAME side -> DOES deal splash damage
	var near_pos := Vector3(wall_x, game.world.get_walkable_height(wall_x, wall_z + 1.55), wall_z + 1.55)
	wall_enemy.global_position = near_pos
	wall_enemy.hp = wall_enemy.max_hp
	wall_enemy.state = "patrol"
	var p_same := Projectile3D.new()
	game.actors_root.add_child(p_same)
	var same_start := Vector3(wall_x, wall_gy + 2.4, wall_z + 0.65)
	var same_target := Vector3(wall_x, wall_gy + 0.05, wall_z + 0.55)
	p_same.configure(game, same_start, (same_target - same_start).normalized(), "moon", 21.0)
	for _ps in range(28):
		await _step_frames(1)
		if not is_instance_valid(p_same) or p_same.is_queued_for_deletion() or p_same.consumed:
			break
	if wall_enemy.hp >= wall_enemy.max_hp:
		errors.append("Unobstructed same-side ground impact within 1.4m failed to deal splash damage (hp=%.1f/%.1f)" % [wall_enemy.hp, wall_enemy.max_hp])

	game.active_enemies.erase(wall_enemy)
	wall_enemy.queue_free()
	test_wall.queue_free()
	await _step_frames(2)

	# -----------------------------------------------------------------------
	# Freed-Instance Safety Probe (invalid enemy reference in active_enemies)
	# -----------------------------------------------------------------------
	var freed_enemy: Node3D = dummy_script.new()
	freed_enemy.initialize({
		"id": "qa_freed_wolf",
		"name": "QA Freed Wolf",
		"kind": "wolf",
		"world_pos": Vector3(36.0, game.world.get_walkable_height(36.0, 22.0), 22.0),
		"hp": 25.0
	}, game.world, game)
	game.actors_root.add_child(freed_enemy)
	game.active_enemies.append(freed_enemy)
	freed_enemy.queue_free()
	await process_frame
	if is_instance_valid(freed_enemy):
		errors.append("Test setup failed: freed_enemy still valid after queue_free + process_frame")
	else:
		game.player.global_position = Vector3(36.0, game.world.get_walkable_height(36.0, 22.0), 22.0)
		game._snap_camera_to_player()
		game._update_mouse_aim_3d()
		var _aim_v: Vector3 = game.get_skill_aim_vector()
		game.melee_cooldown = 0.0
		game.perform_melee_combo()
		await _step_frames(12)
		var _boss_ref: Variant = game.get_active_boss()
		# Also probe airborne melee/aim with freed enemy in active_enemies
		_refill_and_clear_cd(game)
		game.use_gu(5)
		await _step_frames(20)
		game._update_mouse_aim_3d()
		var _air_aim_v: Vector3 = game.get_skill_aim_vector()
		game.melee_cooldown = 0.0
		game.perform_melee_combo()
		await _step_frames(12)
		game.use_gu(5)
		await _step_frames(15)
		game.scout_tracker.begin(game, 1.0)
		game.scout_tracker.refresh(game)
		game.scout_tracker.clear()
		var p_freed := Projectile3D.new()
		game.actors_root.add_child(p_freed)
		var f_start := Vector3(36.0, game.world.get_walkable_height(36.0, 22.0) + 2.5, 23.0)
		p_freed.configure(game, f_start, Vector3(0.0, -0.8, -0.6).normalized(), "moon", 21.0)
		for _pf in range(20):
			await _step_frames(1)
			if not is_instance_valid(p_freed) or p_freed.is_queued_for_deletion() or p_freed.consumed:
				break
	for idx in range(game.active_enemies.size() - 1, -1, -1):
		if not is_instance_valid(game.active_enemies[idx]):
			game.active_enemies.remove_at(idx)

	# -----------------------------------------------------------------------
	# R1/R4 Boundary: HoaTuuCavern3D Airspace & South Camera Corridor Clearance
	# -----------------------------------------------------------------------
	game._switch_world_3d("bi_dong_hoa_tuu")
	await _step_frames(3)
	var cliffs_node: Node = game.world.get_node_or_null("PerimeterCavernCliffs")
	if cliffs_node == null:
		errors.append("HoaTuuCavern3D missing PerimeterCavernCliffs node")
	else:
		var bad_airspace: int = 0
		var bad_corridor: int = 0
		for child in cliffs_node.get_children():
			if child is MeshInstance3D:
				var mi := child as MeshInstance3D
				var aabb: AABB = mi.global_transform * mi.get_aabb()
				var bmin: Vector3 = aabb.position
				var bmax: Vector3 = aabb.position + aabb.size
				if bmax.x > -42.5 and bmin.x < 42.5 and bmax.z > -42.5 and bmin.z < 42.5 and bmin.y < 12.0:
					bad_airspace += 1
				if bmax.x > -46.0 and bmin.x < 46.0 and bmax.z > -35.0 and bmin.z < 56.0 and bmax.y > 14.0 and bmin.y < 26.0:
					bad_corridor += 1
		if bad_airspace > 0:
			errors.append("HoaTuuCavern3D PerimeterCavernCliffs intrudes playable airspace (%d meshes)" % bad_airspace)
		if bad_corridor > 0:
			errors.append("HoaTuuCavern3D PerimeterCavernCliffs intrudes south camera corridor (%d meshes)" % bad_corridor)

	# Also verify elevated flight camera sightline inside cavern is unobstructed by world colliders
	var cav_space: PhysicsDirectSpaceState3D = game.world.get_world_3d().direct_space_state
	if cav_space != null:
		for pt in [Vector2(0.0, 20.0), Vector2(-20.0, 0.0), Vector2(20.0, 0.0), Vector2(0.0, -20.0)]:
			var p_y: float = game.world.get_walkable_height(pt.x, pt.y) + 5.1
			var target_pt := Vector3(pt.x, p_y + 0.85, pt.y)
			var cam_pt := Vector3(pt.x, p_y + 17.3, pt.y + 14.2)
			var cam_q := PhysicsRayQueryParameters3D.create(cam_pt, target_pt, 1)
			cam_q.collide_with_bodies = true
			cam_q.collide_with_areas = false
			var cam_hit: Dictionary = cav_space.intersect_ray(cam_q)
			if not cam_hit.is_empty():
				errors.append("Cavern flight camera sightline blocked at (%s): hit=%s" % [str(pt), str(cam_hit.get("position", Vector3.ZERO))])

	_finish(errors, game)

func _find_tree_collider_pos(world_node: Node) -> Vector3:
	for zone_name in ["DuoiChanNui", "NuiThanhMao"]:
		var z_node: Node = world_node.get_node_or_null(zone_name)
		if z_node == null:
			continue
		for prop in z_node.get_children():
			for child in prop.get_children():
				if child is StaticBody3D:
					for shape_node in child.get_children():
						if shape_node is CollisionShape3D and (shape_node as CollisionShape3D).shape is CylinderShape3D:
							var cyl := (shape_node as CollisionShape3D).shape as CylinderShape3D
							if cyl.height >= 4.5 and absf(cyl.radius - 0.48) < 0.05:
								return (prop as Node3D).global_position
	return Vector3.ZERO

func _finish(errors: Array[String], game: Node) -> void:
	if game != null and is_instance_valid(game):
		game.queue_free()
		await process_frame
	_restore_save()
	if errors.is_empty():
		print("PASS aerial_combat_animation_runtime (R4 altitude/camera/landing, R2 downward melee/skills, R3 sword+wing animations)")
	else:
		for msg in errors:
			push_error("aerial_combat_animation_runtime FAIL: " + msg)
	quit(0 if errors.is_empty() else 1)
