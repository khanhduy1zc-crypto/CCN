extends Node3D

const OpenWorldScript: GDScript = preload("res://world3d/open_world_3d.gd")
const HoaTuuCavernScript: GDScript = preload("res://world3d/hoa_tuu_cavern_3d.gd")
const PlayerScript: GDScript = preload("res://actors3d/player_3d.gd")
const NpcScript: GDScript = preload("res://actors3d/npc_3d.gd")
const EnemyScript: GDScript = preload("res://actors3d/enemy_3d.gd")
const BoarScript: GDScript = preload("res://actors3d/boar_3d.gd")
const Scout3DScript: GDScript = preload("res://world3d/scout_tracker_3d.gd")
const Pickup3DScript: GDScript = preload("res://world3d/pickup_3d.gd")
const Projectile3DScript: GDScript = preload("res://world3d/projectile_3d.gd")
const GuVfx3DScript: GDScript = preload("res://world3d/gu_vfx_3d.gd")
const DamagePopup3DScript: GDScript = preload("res://world3d/damage_popup_3d.gd")
const HudScript: GDScript = preload("res://ui/touch_hud.gd")
const StoryQuestsScript: GDScript = preload("res://modules/story_quests.gd")
const AttackTargetingScript: GDScript = preload("res://world/attack_targeting.gd")

const SHAKE_DURATION: float = 0.12
const BASE_CAM_OFFSET: Vector3 = Vector3(0.0, 12.8, 12.2)

var save_data: SaveData021 = SaveData021.new()
var gu_system: GuSystem021 = GuSystem021.new()
var mobility: MobilityController023 = MobilityController023.new()
var scout_tracker = Scout3DScript.new()
var world
var area
var player
var hud: TouchHud021
var camera: Camera3D
var actors_root: Node3D
var active_npcs: Array = []
var active_enemies: Array = []
var active_pickups: Array = []

var elapsed: float = 0.0
var toast_throttle: float = 0.0
var stun_timer: float = 0.0
var dialog_open: bool = false:
	set(value):
		dialog_open = value
		# All actors and projectiles inherit this mode. HUD and menus stay live.
		if actors_root != null:
			actors_root.process_mode = Node.PROCESS_MODE_DISABLED if value else Node.PROCESS_MODE_INHERIT
		if value and is_instance_valid(player):
			player.move_input = Vector2.ZERO
			player.has_aim_target = false
			player.mouse_aim_enabled = false
var qa_mobility_session: bool = false
var melee_combo_step: int = 0
var melee_combo_timer: float = 0.0
var melee_cooldown: float = 0.0
var _strike_fx: String = ""
var _strike_direction: Vector3
var _strike_contact: Vector3
var _strike_empowered: bool
var _shake_timer: float = 0.0
var _shake_intensity: float = 0.0
var _trail_fx_timer: float = 0.0
var _absorb_fx_timer: float = 0.0
var _was_shield_active: bool = false
var _camera_zoom: float = 1.16
var _last_aim_mouse_pos: Vector2 = Vector2(-1.0, -1.0)
var _current_zone_id: String = "co_nguyet_trai"
var _portal_prompt_cooldown: float = 0.0
var _scout_ring_pool: Array[MeshInstance3D] = []

var _jade_shield_mesh: MeshInstance3D
var _jade_shield_mat: StandardMaterial3D
var _strength_aura_ring: MeshInstance3D
var _speed_aura_ring: MeshInstance3D
var _absorb_aura_ring: MeshInstance3D
var _scout_rings_root: Node3D

func _ready() -> void:
	var existing: bool = save_data.load_game()
	if not existing:
		save_data.area_id = "co_nguyet_trai"
	gu_system.load_database()
	# Older versions allowed passive Gu to occupy an unusable skill slot.
	for slot in save_data.inventory.loadout.size():
		var gu_spec: Dictionary = gu_system.database.get(save_data.inventory.loadout[slot], {})
		if gu_spec.get("kind", "") == "passive":
			save_data.inventory.loadout[slot] = ""
	gu_system.restore_defense_state(save_data.defense_state, save_data, elapsed)
	_was_shield_active = gu_system.shield_active
	for gu_id in save_data.cooldowns_remaining.keys():
		save_data.inventory.cooldown_until[gu_id] = elapsed + maxf(0.0, float(save_data.cooldowns_remaining[gu_id]))

	var start_in_cavern: bool = existing and save_data.area_id == "bi_dong_hoa_tuu"
	world = HoaTuuCavernScript.new() if start_in_cavern else OpenWorldScript.new()
	world.name = "HoaTuuCavern" if start_in_cavern else "OpenWorld"
	add_child(world)
	area = world

	actors_root = $ActorsAndObjects
	camera = $Camera3D
	camera.fov = 42.0
	camera.near = 0.25
	camera.far = 420.0

	player = PlayerScript.new()
	player.name = "Player"
	player.game = self
	player.world = world
	player.area = world
	actors_root.add_child(player)
	_build_player_aura_meshes()

	_scout_rings_root = Node3D.new()
	_scout_rings_root.name = "ScoutRings"
	actors_root.add_child(_scout_rings_root)

	_spawn_world_actors()

	var initial: Vector3 = world.spawn_point("start")
	var pos_key: String = "bi_dong_hoa_tuu" if start_in_cavern else "open_world_3d"
	if save_data.area_positions.has(pos_key):
		var saved_pos: Variant = save_data.area_positions[pos_key]
		if saved_pos is Dictionary:
			var restored := Vector3(float(saved_pos.get("x", initial.x)), float(saved_pos.get("y", initial.y)), float(saved_pos.get("z", initial.z)))
			var flight_mode: String = str(save_data.mobility_state.get("mode", "ground"))
			var airborne: bool = flight_mode in ["wings", "sword"] and world.allows_aerial()
			if world.is_walkable_world(restored, flight_mode if airborne else "ground"):
				var ground_y: float = world.get_walkable_height(restored.x, restored.z)
				if airborne:
					player._hover_altitude = clampf(restored.y - ground_y, 0.0, 8.0)
				restored.y = ground_y + player._hover_altitude
				initial = restored
	player.global_position = initial
	var start_zone: Dictionary = world.get_zone_at(initial)
	_current_zone_id = str(start_zone.get("id", "co_nguyet_trai"))
	world.map_id = _current_zone_id
	world.map_data["name"] = str(start_zone.get("name", "Cổ Nguyệt Sơn Trại"))
	save_data.area_id = _current_zone_id

	mobility.restore(save_data.mobility_state, world, Vector2(initial.x, initial.z))
	for buff in ["strength", "speed"]:
		gu_system.buffs[buff] = maxf(0.0, save_data.buffs_remaining.get(buff, 0.0))
	gu_system.scout_timer = maxf(0.0, save_data.buffs_remaining.get("scout", 0.0))
	if gu_system.scout_timer > 0.0:
		scout_tracker.begin(self, gu_system.scout_timer)
	# Older saves may record a defeated boss outside its home zone without credit.
	for zone in StoryQuestsScript.BOSS_ZONES:
		var boss_id: String = StoryQuestsScript.boss_spec_for_map(zone)["id"]
		var defeated: bool = save_data.defeated.has("open_world_3d/" + boss_id) or save_data.defeated.has(zone + "/" + boss_id)
		if defeated and not save_data.quest_progress.get("boss_" + zone, false):
			_award_boss_progress(boss_id, zone, initial)
	_snap_camera_to_player()

	hud = HudScript.new()
	$Canvas.add_child(hud)
	hud.setup(self)
	hud.show_area(str(start_zone.get("name", "Cổ Nguyệt Sơn Trại")))
	if save_data.needs_backup:
		hud.show_message("Không đọc được bản lưu. Bản gốc sẽ được sao lưu trước khi ghi mới.")
	elif not existing:
		hud.show_message("Sương sớm Thanh Mao Sơn phủ Cổ Nguyệt Sơn Trại. Dùng WASD tới Học đường dự lễ Khai Khiếu.")

func _build_player_aura_meshes() -> void:
	_jade_shield_mat = StandardMaterial3D.new()
	_jade_shield_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_jade_shield_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_jade_shield_mat.emission_enabled = true
	_jade_shield_mat.emission = Color(0.36, 0.96, 0.72)
	_jade_shield_mat.emission_energy_multiplier = 1.2
	_jade_shield_mat.albedo_color = Color(0.36, 0.96, 0.72, 0.20)
	var sph := SphereMesh.new()
	sph.radius = 0.95
	sph.height = 1.9
	sph.radial_segments = 16
	sph.rings = 10
	_jade_shield_mesh = MeshInstance3D.new()
	_jade_shield_mesh.mesh = sph
	_jade_shield_mesh.material_override = _jade_shield_mat
	_jade_shield_mesh.position = Vector3(0.0, 0.92, 0.0)
	_jade_shield_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_jade_shield_mesh.visible = false
	player.add_child(_jade_shield_mesh)

	_strength_aura_ring = _make_ground_ring(0.76, 0.92, Color(0.96, 0.66, 0.24, 0.65))
	player.add_child(_strength_aura_ring)
	_speed_aura_ring = _make_ground_ring(0.68, 0.82, Color(0.48, 0.72, 0.98, 0.65))
	player.add_child(_speed_aura_ring)
	_absorb_aura_ring = _make_ground_ring(0.84, 0.98, Color(0.45, 0.98, 0.78, 0.72))
	player.add_child(_absorb_aura_ring)

func _make_ground_ring(inner_r: float, outer_r: float, col: Color) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = inner_r
	torus.outer_radius = outer_r
	torus.rings = 24
	torus.ring_segments = 10
	inst.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(col.r, col.g, col.b)
	mat.emission_energy_multiplier = 1.4
	mat.albedo_color = col
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.position = Vector3(0.0, 0.08, 0.0)
	inst.visible = false
	return inst

func _spawn_world_actors() -> void:
	active_npcs.clear()
	active_enemies.clear()
	active_pickups.clear()

	for raw_npc in world.npcs_meta:
		var npc_data: Dictionary = raw_npc.duplicate(true)
		npc_data["world_pos"] = raw_npc.get("pos", Vector3.ZERO)
		var npc = NpcScript.new()
		npc.initialize(npc_data, world, self)
		actors_root.add_child(npc)
		active_npcs.append(npc)

	for raw_enemy in world.enemy_spawns_meta:
		var enemy_id: String = str(raw_enemy.get("id", ""))
		var z_at: String = str(world.get_zone_at(raw_enemy.get("pos", Vector3.ZERO)).get("id", "ngoai_trai"))
		var defeat_key: String = "%s/%s" % [z_at, enemy_id]
		if save_data.defeated.has(defeat_key) or save_data.defeated.has("open_world_3d/" + enemy_id):
			continue
		var enemy_data: Dictionary = raw_enemy.duplicate(true)
		enemy_data["world_pos"] = raw_enemy.get("pos", Vector3.ZERO)
		var kind: String = str(enemy_data.get("kind", "wolf"))
		var enemy = BoarScript.new() if kind == "boar" else EnemyScript.new()
		enemy.initialize(enemy_data, world, self)
		actors_root.add_child(enemy)
		enemy.defeated.connect(_on_enemy_defeated)
		active_enemies.append(enemy)

	for raw_res in world.resources_meta:
		var res_id: String = str(raw_res.get("id", ""))
		if save_data.collected.has("open_world_3d/" + res_id) or save_data.collected.has("co_nguyet_trai/" + res_id) or save_data.collected.has(world.map_id + "/" + res_id):
			continue
		var item: Dictionary = _resource_info(raw_res)
		item["id"] = res_id
		var pickup = Pickup3DScript.new()
		actors_root.add_child(pickup)
		pickup.configure(item, raw_res.get("pos", Vector3.ZERO))
		active_pickups.append(pickup)

	var active_map_id: String = world.map_id
	for saved_id in save_data.pending_loot.keys():
		var payload: Dictionary = save_data.pending_loot[saved_id]
		var loot_map: String = str(payload.get("map_id", "co_nguyet_trai"))
		if active_map_id == "bi_dong_hoa_tuu" and loot_map != "bi_dong_hoa_tuu":
			continue
		if active_map_id != "bi_dong_hoa_tuu" and loot_map == "bi_dong_hoa_tuu":
			continue
		var lx: float = float(payload.get("x", 0.0))
		var lz: float = float(payload.get("z", payload.get("y", 0.0)))
		var ly: float = float(payload.get("y", world.get_walkable_height(lx, lz)))
		if not payload.has("z"):
			ly = world.get_walkable_height(lx, lz)
		var loot_actor = Pickup3DScript.new()
		actors_root.add_child(loot_actor)
		loot_actor.configure(payload, Vector3(lx, ly, lz))
		active_pickups.append(loot_actor)

func _resource_info(raw: Dictionary) -> Dictionary:
	var kind: String = str(raw.get("kind", "herb"))
	if kind in ["ore", "stone", "crystal"]:
		return {"item_id": "nguyen_thach", "amount": 2 if bool(raw.get("rare", false)) else 1, "label": "Mạch nguyên thạch"}
	if kind in ["herb", "plant"]:
		return {"item_id": "linh_thao", "amount": 2 if bool(raw.get("rare", false)) else 1, "label": "Linh thảo"}
	return {"item_id": "co_lieu", "amount": 1, "label": "Dấu Cổ liệu"}

func can_cultivate_in_aperture() -> bool:
	if mobility.active() or stun_timer > 0.0 or player.get_air_height() > 0.35:
		return false
	for enemy in active_enemies:
		if not is_instance_valid(enemy) or enemy.hp <= 0.0:
			continue
		var offset: Vector3 = enemy.global_position - player.global_position
		var danger_radius: float = enemy.awareness
		if enemy.state == "chase":
			danger_radius *= 2.3
		if Vector2(offset.x, offset.z).length() <= danger_radius:
			return false
	return true

func _aperture_active() -> bool:
	return hud.aperture_display != null and can_cultivate_in_aperture()

func _process(delta: float) -> void:
	toast_throttle = maxf(0.0, toast_throttle - delta)
	if dialog_open:
		if _aperture_active():
			save_data.cultivation.tick(delta)
		return
	elapsed += delta
	if not _strike_fx.is_empty():
		_update_strike_fx()
	stun_timer = maxf(0.0, stun_timer - delta)
	melee_cooldown = maxf(0.0, melee_cooldown - delta)
	if melee_combo_timer > 0.0:
		melee_combo_timer = maxf(0.0, melee_combo_timer - delta)
		if melee_combo_timer == 0.0:
			melee_combo_step = 0

	gu_system.tick(delta, save_data, elapsed)
	save_data.cultivation.tick(delta, Input.is_key_pressed(KEY_T))

	if _was_shield_active and not gu_system.shield_active and is_instance_valid(player):
		GuVfx3DScript.spawn(actors_root, player.global_position + Vector3(0.0, 0.9, 0.0), "jade_shatter")
	_was_shield_active = gu_system.shield_active

	if mobility.active():
		var p2 := Vector2(player.global_position.x, player.global_position.z)
		var flying: Dictionary = mobility.update(delta, save_data.cultivation, world, p2)
		if bool(flying.get("ended", false)):
			var lp: Variant = flying.get("landing", p2)
			var land_v2: Vector2 = lp if lp is Vector2 else (Vector2(lp.x, lp.z) if lp is Vector3 else p2)
			var relocated: bool = not p2.is_equal_approx(land_v2)
			player.on_mobility_landed(land_v2, relocated)
			_notice("Cổ di chuyển đã kết thúc (%s) — hạ xuống nơi an toàn" % str(flying.get("reason", "")))

	scout_tracker.tick(delta, self)
	_refresh_scout_rings()

	if not is_instance_valid(player):
		return

	var nearby := _nearest_pickup()
	if hud.touch_mode:
		hud.buttons["Nói"].text = "Nhặt" if nearby != null else "Nói"
	for dropped in active_pickups:
		if is_instance_valid(dropped) and not dropped.is_queued_for_deletion():
			dropped.show_near_player(dropped == nearby, hud.touch_mode)

	player.move_input = _read_move_input()
	player.running = Input.is_key_pressed(KEY_SHIFT)
	player.mouse_aim_enabled = (hud == null or not hud.touch_mode) and stun_timer <= 0.0
	if player.mouse_aim_enabled:
		_update_mouse_aim_3d()
	else:
		player.has_aim_target = false

	if stun_timer > 0.0:
		player.move_input = Vector2.ZERO

	_update_player_auras(delta)
	_update_zone_banner()
	_check_cave_portal_entry(delta)
	_update_camera(delta)

func _update_mouse_aim_3d() -> void:
	if camera == null or get_viewport() == null or not is_instance_valid(player):
		return
	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	_last_aim_mouse_pos = mouse_pos
	var ray_origin: Vector3 = camera.project_ray_origin(mouse_pos)
	var ray_dir: Vector3 = camera.project_ray_normal(mouse_pos).normalized()
	var air_h: float = player.get_air_height()
	var is_airborne: bool = air_h > 0.8

	var env_hit_pos: Vector3 = Vector3.ZERO
	var env_hit_dist: float = INF
	var has_env_hit: bool = false
	var w3d: World3D = get_world_3d()
	if w3d != null and w3d.direct_space_state != null:
		var env_q := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_dir * 120.0, 1)
		env_q.collide_with_bodies = true
		env_q.collide_with_areas = false
		if is_instance_valid(player) and player is CollisionObject3D:
			env_q.exclude = [player.get_rid()]
		var env_hit: Dictionary = w3d.direct_space_state.intersect_ray(env_q)
		if not env_hit.is_empty():
			var hp: Vector3 = env_hit.get("position", Vector3.ZERO)
			if not is_airborne or hp.y <= player.global_position.y + 0.4:
				has_env_hit = true
				env_hit_pos = hp
				env_hit_dist = ray_origin.distance_to(hp)

	var best_enemy: Node3D = null
	var best_enemy_target: Vector3 = Vector3.ZERO
	var best_ray_dist: float = INF
	if w3d != null and w3d.direct_space_state != null:
		var enemy_q := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_dir * 120.0, 4)
		enemy_q.collide_with_bodies = true
		enemy_q.collide_with_areas = false
		var ehit: Dictionary = w3d.direct_space_state.intersect_ray(enemy_q)
		if not ehit.is_empty():
			var col: Variant = ehit.get("collider", null)
			if is_instance_valid(col) and col is Node3D and not col.is_queued_for_deletion() and str(col.get("state")) != "dead":
				var epos: Vector3 = (col as Node3D).global_position + Vector3(0.0, 0.85, 0.0)
				var e_along: float = (epos - ray_origin).dot(ray_dir)
				if e_along > 0.0 and (not has_env_hit or e_along <= env_hit_dist + 0.35):
					best_enemy = col as Node3D
					best_enemy_target = epos
					best_ray_dist = 0.0

	if best_enemy == null:
		for enemy in active_enemies:
			if not is_instance_valid(enemy) or not (enemy is Node3D) or enemy.is_queued_for_deletion() or str(enemy.get("state")) == "dead":
				continue
			var enemy_node: Node3D = enemy
			var e_center: Vector3 = enemy_node.global_position + Vector3(0.0, 0.85, 0.0)
			var to_e: Vector3 = e_center - ray_origin
			var along: float = to_e.dot(ray_dir)
			if along <= 0.0 or along > 120.0:
				continue
			if has_env_hit and along > env_hit_dist + 0.35:
				continue
			var closest_pt: Vector3 = ray_origin + ray_dir * along
			var ray_dist: float = closest_pt.distance_to(e_center)
			if ray_dist <= 1.4 and ray_dist < best_ray_dist:
				best_ray_dist = ray_dist
				best_enemy = enemy_node
				best_enemy_target = e_center

	if best_enemy != null:
		player.update_mouse_aim(best_enemy_target)
		return
	if has_env_hit:
		player.update_mouse_aim(env_hit_pos)
		return

	var ground_y: float = world.get_walkable_height(player.global_position.x, player.global_position.z) if world != null and world.has_method("get_walkable_height") else 0.0
	var plane_y: float = (ground_y + 0.75) if is_airborne else (player.global_position.y + 0.75)
	var plane := Plane(Vector3.UP, plane_y)
	var hit: Variant = plane.intersects_ray(ray_origin, ray_dir)
	if hit is Vector3:
		player.update_mouse_aim(hit)

func _update_player_auras(delta: float) -> void:
	if _jade_shield_mesh != null:
		_jade_shield_mesh.visible = gu_system.shield_active
		if gu_system.shield_active:
			_jade_shield_mat.albedo_color.a = 0.18 + gu_system.shield_flash * 0.45 + sin(elapsed * 4.0) * 0.03
	if _strength_aura_ring != null:
		_strength_aura_ring.visible = gu_system.has_buff("strength")
		if _strength_aura_ring.visible:
			_strength_aura_ring.rotation.y += delta * 2.4
			_strength_aura_ring.scale = Vector3.ONE * (1.0 + sin(elapsed * 7.0) * 0.06)
	if _speed_aura_ring != null:
		_speed_aura_ring.visible = gu_system.has_buff("speed")
		if _speed_aura_ring.visible:
			_speed_aura_ring.rotation.y -= delta * 4.5
	if _absorb_aura_ring != null:
		_absorb_aura_ring.visible = save_data.cultivation.absorbing
		if _absorb_aura_ring.visible:
			_absorb_aura_ring.rotation.y += delta * 3.0
			_absorb_fx_timer -= delta
			if _absorb_fx_timer <= 0.0:
				_absorb_fx_timer = 0.32
				GuVfx3DScript.spawn(actors_root, player.global_position + Vector3(0.0, 0.8, 0.0), "heal_bloom")

	_trail_fx_timer -= delta
	if _trail_fx_timer <= 0.0:
		_trail_fx_timer = 0.11
		var moving_now: bool = player.move_input.length_squared() > 0.04
		if mobility.active() and moving_now:
			GuVfx3DScript.spawn(actors_root, player.global_position + Vector3(0.0, 0.55, 0.0), "flight_trail", -player.facing)
		if gu_system.has_buff("speed") and moving_now:
			GuVfx3DScript.spawn(actors_root, player.global_position + Vector3(0.0, 0.55, 0.0), "speed_afterimage", -player.facing)

func _refresh_scout_rings() -> void:
	if _scout_rings_root == null:
		return
	for ring_node in _scout_ring_pool:
		if is_instance_valid(ring_node) and not ring_node.is_queued_for_deletion():
			ring_node.visible = false
	if not scout_tracker.active():
		return
	var entries: Array[Dictionary] = scout_tracker.visible_markers(self)
	for idx in range(entries.size()):
		var entry: Dictionary = entries[idx]
		var mp: Vector3 = entry["position"]
		var col: Color = Color(1.0, 0.48, 0.34, 0.85) if bool(entry["danger"]) else (Color(0.98, 0.78, 0.42, 0.85) if str(entry["kind"]) == "enemy" else Color(0.45, 0.94, 0.62, 0.85))
		var ring: MeshInstance3D
		if idx < _scout_ring_pool.size() and is_instance_valid(_scout_ring_pool[idx]) and not _scout_ring_pool[idx].is_queued_for_deletion():
			ring = _scout_ring_pool[idx]
		else:
			ring = _make_ground_ring(0.75, 0.92, col)
			_scout_rings_root.add_child(ring)
			_scout_ring_pool.append(ring)
		var mat: StandardMaterial3D = ring.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color = col
			mat.emission = Color(col.r, col.g, col.b)
		ring.visible = true
		ring.position = mp + Vector3(0.0, 0.18, 0.0)

func _update_zone_banner() -> void:
	if world == null or player == null:
		return
	var zinfo: Dictionary = world.get_zone_at(player.global_position)
	var next_id: String = str(zinfo.get("id", "co_nguyet_trai"))
	if next_id != _current_zone_id:
		_current_zone_id = next_id
		world.map_id = next_id
		world.map_data["name"] = str(zinfo.get("name", next_id))
		save_data.area_id = next_id
		if hud != null:
			hud.show_area(str(zinfo.get("name", next_id)))

func _snap_camera_to_player() -> void:
	if camera == null or player == null:
		return
	var target: Vector3 = player.global_position
	var air_t: float = clampf(player.get_air_height() / 5.2, 0.0, 1.0)
	var cam_offset: Vector3 = BASE_CAM_OFFSET.lerp(BASE_CAM_OFFSET + Vector3(0.0, 2.8, 2.4), air_t)
	var look_y: float = lerpf(0.85, -1.15, air_t)
	var cam_pos: Vector3 = target + cam_offset * _camera_zoom
	cam_pos = _clamp_camera_pos(cam_pos)
	camera.global_position = cam_pos
	camera.look_at(target + Vector3(0.0, look_y, 0.0), Vector3.UP)
	if world != null and world.has_method("set_view_target"):
		world.set_view_target(player.global_position)

func _update_camera(delta: float) -> void:
	if camera == null or player == null:
		return
	var shake_offset := Vector3.ZERO
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		if _shake_timer > 0.0:
			var mag: float = _shake_intensity * (_shake_timer / SHAKE_DURATION)
			shake_offset = Vector3(randf_range(-mag, mag), randf_range(-mag * 0.4, mag * 0.4), randf_range(-mag, mag))
		else:
			_shake_intensity = 0.0
	var air_t: float = clampf(player.get_air_height() / 5.2, 0.0, 1.0)
	var cam_offset: Vector3 = BASE_CAM_OFFSET.lerp(BASE_CAM_OFFSET + Vector3(0.0, 2.8, 2.4), air_t)
	var look_y: float = lerpf(0.85, -1.15, air_t)
	var lead: Vector3 = Vector3(player.facing.x, 0.0, player.facing.z) * 1.15
	var focus: Vector3 = player.global_position + lead * 0.45
	var desired_pos: Vector3 = _clamp_camera_pos(focus + cam_offset * _camera_zoom + shake_offset)
	camera.global_position = camera.global_position.lerp(desired_pos, minf(1.0, delta * 9.5))
	camera.look_at(focus + Vector3(0.0, look_y, 0.0) + shake_offset * 0.35, Vector3.UP)
	if world != null and world.has_method("set_view_target"):
		world.set_view_target(player.global_position)

func _clamp_camera_pos(cam_pos: Vector3) -> Vector3:
	var out: Vector3 = cam_pos
	if world != null and world.has_method("get_terrain_height"):
		var half_lim: float = 138.0
		if "WORLD_HALF" in world:
			half_lim = float(world.WORLD_HALF) + 28.0
		out.x = clampf(out.x, -half_lim, half_lim)
		out.z = clampf(out.z, -half_lim, half_lim)
		var ground_y: float = float(world.get_terrain_height(out.x, out.z))
		out.y = maxf(out.y, ground_y + 5.5)
	return out

func _read_move_input() -> Vector2:
	var desired := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		desired.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		desired.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		desired.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		desired.y += 1.0
	if hud != null and hud.touch_mode and hud.joystick.vector.length() > 0.08:
		desired = hud.joystick.vector
	return desired.limit_length(1.0)

func _unhandled_input(event: InputEvent) -> void:
	if dialog_open:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_camera_zoom = clampf(_camera_zoom - 0.08, 0.72, 1.48)
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_camera_zoom = clampf(_camera_zoom + 0.08, 0.72, 1.48)
			return
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if stun_timer > 0.0:
				return
			if hud != null and (hud.touch_mode or (hud.modal != null and hud.modal.visible)):
				return
			if is_instance_valid(player):
				_update_mouse_aim_3d()
				var aim_vec: Vector3 = player.aim_dir_3d if (player.has_aim_target and player.get_air_height() > 0.8) else player.aim_facing
				player.face_aim(aim_vec)
			perform_melee_combo()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if dialog_open:
		if event.keycode == KEY_ESCAPE or (event.keycode == KEY_M and hud.is_world_map_open()):
			hud.close_modal()
		return
	match event.keycode:
		KEY_J: perform_melee_combo()
		KEY_L: perform_action("kick")
		KEY_E: perform_action("interact")
		KEY_R: perform_action("absorb")
		KEY_K: hud.show_inventory()
		KEY_C: hud.show_aperture()
		KEY_O: hud.show_settings()
		KEY_P: save_now()
		KEY_F8: start_mobility_qa()
		KEY_B: try_breakthrough()
		KEY_M:
			if hud != null and hud.has_method("toggle_world_map"):
				hud.toggle_world_map()
		KEY_ESCAPE: hud.close_modal()
	if event.keycode >= KEY_0 and event.keycode <= KEY_9:
		use_gu(event.keycode - KEY_0)

func _record_position() -> void:
	if is_instance_valid(player):
		var pos_key: String = "bi_dong_hoa_tuu" if (world != null and world.map_id == "bi_dong_hoa_tuu") else "open_world_3d"
		save_data.area_positions[pos_key] = {"x": player.global_position.x, "y": player.global_position.y, "z": player.global_position.z}

func save_now(show_notice: bool = true) -> void:
	if qa_mobility_session:
		if show_notice:
			_notice("QA: không lưu tiến độ. Khởi động lại để trở về save thật.")
		return
	_record_position()
	save_data.defense_state = gu_system.export_defense_state()
	save_data.mobility_state = mobility.serialize()
	save_data.buffs_remaining = gu_system.buffs.duplicate()
	save_data.buffs_remaining["scout"] = scout_tracker.remaining
	save_data.cooldowns_remaining.clear()
	for gu_id in save_data.inventory.cooldown_until.keys():
		var time_left: float = maxf(0.0, float(save_data.inventory.cooldown_until[gu_id]) - elapsed)
		if time_left > 0.0:
			save_data.cooldowns_remaining[gu_id] = time_left
	if save_data.save_game():
		if show_notice and hud != null:
			hud.show_message("Đã lưu vào máy")
	elif hud != null:
		hud.show_message("Không thể lưu trò chơi")

func is_dialog_open() -> bool:
	return dialog_open

func perform_melee_combo() -> String:
	if dialog_open or stun_timer > 0.0 or melee_cooldown > 0.0:
		return ""
	if save_data.cultivation.absorbing:
		_notice("Đang hấp thu nguyên thạch")
		return ""
	var step: int = melee_combo_step
	var fx_action: String = "kick" if step == 2 else ("punch_2" if step == 1 else "punch")
	var power: float = 12.5 if step == 2 else (8.5 if step == 1 else 7.0)
	var reach: float = 3.8 if step == 2 else 2.8
	melee_combo_step = (step + 1) % 3
	melee_combo_timer = 1.0
	melee_cooldown = 0.34 if step == 2 else 0.24
	if is_instance_valid(player):
		player.action(fx_action, true)
	_apply_melee_hit(fx_action, power, reach)
	return fx_action

func _apply_melee_hit(fx_action: String, base_power: float, reach: float) -> void:
	var power: float = base_power
	var empowered: bool = gu_system.has_buff("strength")
	if empowered:
		power *= 1.75
	var is_aerial: bool = is_instance_valid(player) and (player.get_air_height() > 0.8 or mobility.active())
	var landed: bool = false
	if is_aerial:
		var strike_dir: Vector3 = get_skill_direction()
		player.face_aim(strike_dir)
		var origin: Vector3 = player.global_position + Vector3(0.0, 0.85, 0.0)
		var ground_here: float = world.get_walkable_height(player.global_position.x, player.global_position.z) if world != null and world.has_method("get_walkable_height") else (player.global_position.y - player.get_air_height())
		var face_xz := Vector2(strike_dir.x, strike_dir.z)
		if face_xz.length_squared() < 0.0001:
			face_xz = Vector2(player.facing.x, player.facing.z)
		face_xz = face_xz.normalized() if face_xz.length_squared() > 0.0001 else Vector2(0.0, 1.0)
		var horiz_offset := Vector2.ZERO
		if strike_dir.y < -0.05:
			var t_ground: float = maxf(0.0, origin.y - ground_here) / maxf(-strike_dir.y, 0.05)
			horiz_offset = Vector2(strike_dir.x, strike_dir.z) * t_ground
		else:
			horiz_offset = face_xz * minf(reach + 1.5, reach + 3.2)
		var max_horiz: float = reach + 3.2
		if horiz_offset.length() > max_horiz:
			horiz_offset = horiz_offset.normalized() * max_horiz
		var sx: float = player.global_position.x + horiz_offset.x
		var sz: float = player.global_position.z + horiz_offset.y
		var sy: float = world.get_walkable_height(sx, sz) if world != null and world.has_method("get_walkable_height") else ground_here
		var strike_pos := Vector3(sx, sy + 0.15, sz)
		GuVfx3DScript.spawn(actors_root, origin + strike_dir * 1.1, fx_action, strike_dir, empowered)
		GuVfx3DScript.spawn(actors_root, strike_pos, "kick" if fx_action == "kick" else "punch", Vector3(face_xz.x, 0.0, face_xz.y), empowered)
		var air_h: float = player.get_air_height()
		for enemy in active_enemies:
			if not is_instance_valid(enemy) or not (enemy is Node3D) or enemy.is_queued_for_deletion() or str(enemy.get("state")) == "dead":
				continue
			var diff: Vector3 = enemy.global_position - player.global_position
			var xz_dist: float = Vector2(diff.x, diff.z).length()
			var dir_xz := Vector2(diff.x, diff.z).normalized()
			var in_impact: bool = enemy.global_position.distance_to(strike_pos) <= 2.6
			var in_cone: bool = xz_dist < reach + 2.8 and diff.y <= 1.5 and diff.y >= -(air_h + 2.2) and (xz_dist < 1.2 or dir_xz.dot(face_xz) > 0.15)
			if in_impact or in_cone:
				enemy.take_hit(power)
				landed = true
	else:
		var dir: Vector3 = player.facing
		# Resolve gameplay immediately. Cue the visible impact on full extension.
		_strike_fx = fx_action
		_strike_direction = dir
		_strike_contact = Vector3.INF
		_strike_empowered = empowered
		var nearest := INF
		for enemy in active_enemies:
			if not is_instance_valid(enemy) or not (enemy is Node3D) or enemy.is_queued_for_deletion() or str(enemy.get("state")) == "dead":
				continue
			var diff: Vector3 = enemy.global_position - player.global_position
			var xz_dist: float = Vector2(diff.x, diff.z).length()
			var dir_xz := Vector2(diff.x, diff.z).normalized()
			var face_xz := Vector2(dir.x, dir.z).normalized()
			if xz_dist < reach and absf(diff.y) < 3.0 and (xz_dist < 0.9 or dir_xz.dot(face_xz) > 0.25):
				if xz_dist < nearest:
					nearest = xz_dist
					_strike_contact = enemy.global_position + Vector3.UP * 0.85 - dir * 0.25
				enemy.take_hit(power)
	if landed:
		_shake_on_hit(fx_action)

func _update_strike_fx() -> void:
	if player.active_action != _strike_fx or mobility.active():
		_strike_fx = ""
		return
	var phase: float = 1.0 - player.action_timer / player.action_duration
	if phase < PlayerScript.MeleePose.contact_phase(_strike_fx):
		return
	var origin: Vector3 = player.global_position + Vector3.UP * 0.95 + _strike_direction * 0.75
	GuVfx3DScript.spawn(actors_root, origin, _strike_fx, _strike_direction, _strike_empowered)
	if _strike_contact.is_finite():
		GuVfx3DScript.spawn(actors_root, _strike_contact, "melee_contact", _strike_direction, _strike_empowered)
		_shake_on_hit(_strike_fx)
	_strike_fx = ""

func _shake_on_hit(action: String) -> void:
	_shake_intensity = 0.32 if action == "kick" else 0.18
	_shake_timer = SHAKE_DURATION

func perform_action(action_id: String) -> void:
	if dialog_open and (action_id != "absorb" or not _aperture_active()):
		return
	match action_id:
		"punch", "kick":
			if save_data.cultivation.absorbing:
				_notice("Đang hấp thu nguyên thạch")
				return
			if stun_timer > 0.0 or melee_cooldown > 0.0:
				return
			melee_cooldown = 0.34 if action_id == "kick" else 0.24
			player.action(action_id, true)
			var power: float = 11.0 if action_id == "kick" else 7.0
			var reach: float = 3.6 if action_id == "kick" else 2.6
			_apply_melee_hit(action_id, power, reach)
		"interact":
			_interact()
		"absorb":
			if mobility.active():
				_notice("Không thể hấp thu nguyên thạch khi đang bay")
				return
			if save_data.cultivation.start_absorption(save_data.inventory):
				_notice("Đang hấp thu nguyên thạch — không thể tấn công/di chuyển")
			else:
				_notice("Cần Không Khiếu, nguyên thạch và chân nguyên chưa đầy")

# Use the same selection for the pickup prompt and the interaction itself.
func _nearest_pickup() -> Pickup3D:
	var nearest: Pickup3D = null
	var distance_sq := Pickup3D.PROMPT_RADIUS * Pickup3D.PROMPT_RADIUS
	for pickup in active_pickups:
		if not is_instance_valid(pickup) or pickup.is_queued_for_deletion():
			continue
		var d: float = player.global_position.distance_squared_to(pickup.global_position)
		if d <= distance_sq:
			nearest = pickup
			distance_sq = d
	return nearest

func _interact() -> void:
	var pickup := _nearest_pickup()
	if pickup != null:
		save_data.inventory.add(pickup.item_id, pickup.amount)
		save_data.collected["open_world_3d/" + pickup.pickup_id] = true
		save_data.pending_loot.erase(pickup.pickup_id)
		active_pickups.erase(pickup)
		if scout_tracker.active():
			scout_tracker.refresh(self)
		_notice("Nhặt %s ×%d" % [pickup.label_name, pickup.amount])
		pickup.queue_free()
		save_now(false)
		return
	var closest = null
	var nearest: float = 4.4
	for npc in active_npcs:
		if not is_instance_valid(npc) or not (npc is Node3D) or npc.is_queued_for_deletion():
			continue
		var dist: float = player.global_position.distance_to(npc.global_position)
		if dist < nearest:
			closest = npc
			nearest = dist
	if closest != null:
		closest.turn_to_player()
		_talk_to(closest.npc_info)
		return
	for building in world.buildings_meta:
		var bpos: Vector3 = building.get("pos", Vector3.ZERO)
		var interact_radius: float = float(building.get("radius", 3.5)) + 3.2
		if Vector2(bpos.x - player.global_position.x, bpos.z - player.global_position.z).length() < interact_radius:
			var kind: String = str(building.get("interact", ""))
			if kind == "inn":
				hud.show_dialog(str(building.get("label", "Quán trọ")), ["Đèn lồng vẫn sáng, có thể thuê một gian phòng để nghỉ."], [{"id": "rest", "label": "Nghỉ trọ (2 nguyên thạch)"}])
			elif kind == "shop":
				hud.show_dialog(str(building.get("label", "Tiệm Cổ Trùng")), ["Quầy có thức ăn, Cổ liệu và Cổ trùng. Có thể đổi vật phẩm săn thú lấy nguyên thạch."], _shop_dialog_options())
			else:
				var dlg: Dictionary = StoryQuestsScript.building_dialog(kind, building, save_data)
				hud.show_dialog(str(building.get("label", "Công trình")), dlg.get("lines", ["Nơi yên tĩnh thích hợp tụ khí."]), dlg.get("options", []))
			return
	_notice("Không có NPC hay vật phẩm ở gần")

func _talk_to(info: Dictionary) -> void:
	var speaker_name: String = str(info.get("name", "Tộc nhân"))
	var special: String = str(info.get("special", ""))
	var options: Array = []
	var lines: Array = []
	match special:
		"awakening":
			if not save_data.cultivation.awakened:
				lines = ["Học đường đang chuẩn bị đại điển Khai Khiếu.", "Tư chất quyết định mức nguyên hải ban đầu. Hãy quyết định khi đã sẵn sàng."]
				options = [{"id": "awaken", "label": "Tham gia Khai Khiếu"}, {"id": "close", "label": "Để sau"}]
			else:
				lines = ["Tu luyện phải ôn dưỡng vách Không Khiếu, không thể chỉ săn thú để tăng cảnh giới."]
				options = [{"id": "aperture", "label": "Xem Không Khiếu"}]
		"inn":
			lines = ["Khách quan muốn nghỉ hay muốn hỏi chuyện trong trại?"]
			options = [{"id": "rest", "label": "Nghỉ (2 nguyên thạch)"}, {"id": "rumor", "label": "Hỏi tin"}]
		"shop":
			lines = ["Linh thảo tươi, Cổ liệu thô. Nguyên thạch trao tay, hàng trao tay.", "Các Cổ di chuyển chỉ phù hợp ngoài trại, nơi đủ khoảng trống."]
			options = _shop_dialog_options()
		"herbalist", "guard", "hunter", "cave":
			var lore_dlg: Dictionary = StoryQuestsScript.npc_dialog(special, info, save_data)
			lines = lore_dlg.get("lines", ["Thanh Mao Sơn gần đây nhiều dị động."])
			options = lore_dlg.get("options", [])
		_:
			var fallback_dlg: Dictionary = StoryQuestsScript.npc_dialog("", info, save_data)
			lines = fallback_dlg.get("lines", ["Thanh Mao Sơn quanh năm sương phủ, dã lang rình rập ngoài trại."])
			options = fallback_dlg.get("options", [])
	hud.show_dialog(speaker_name, lines, options, info)

func _shop_dialog_options() -> Array:
	var options: Array = [
		{"id": "buy_herb", "label": "Mua linh thảo (2 nguyên thạch)"},
		{"id": "buy_gu_material", "label": "Mua Cổ liệu (3 nguyên thạch)"},
		{"id": "buy_hoa_tien", "label": "Hỏa Tiễn Cổ (8 nguyên thạch)"},
		{"id": "buy_thao_moc", "label": "Thảo Mộc Cổ (10 nguyên thạch)"},
		{"id": "sell_beast_parts", "label": "Đổi vật phẩm săn thú -> Nguyên thạch"}
	]
	if save_data.cultivation.rank >= 2:
		options.append({"id": "buy_kiem_don", "label": "Kiếm Độn Cổ · 18 nguyên thạch"})
		options.append({"id": "buy_canh_duc", "label": "Cánh Dực Cổ · 24 nguyên thạch"})
	return options

func apply_dialog_choice(action_id: String) -> void:
	match action_id:
		"awaken":
			if save_data.cultivation.awakened:
				_notice("Không Khiếu đã khai mở từ trước — không thể khai lại")
				hud.show_aperture()
				return
			save_data.cultivation.awaken()
			for gu_id in ["nguyet_quang", "trinh_sat", "ngoc_bi", "cuong_luc"]:
				save_data.inventory.obtain_gu(gu_id)
			save_data.inventory.equip("nguyet_quang", 1, gu_system.database)
			save_data.inventory.equip("trinh_sat", 2, gu_system.database)
			save_data.quest_progress["khai_khieu"] = true
			GuVfx3DScript.spawn(actors_root, player.global_position + Vector3(0.0, 0.9, 0.0), "heal_bloom")
			save_now(false)
			hud.show_aperture()
			_notice("Khai Khiếu thành công: Tư chất Bính 44%, nhận Nguyệt Quang Cổ")
		"aperture":
			hud.show_aperture()
		"rest":
			if save_data.inventory.spend("nguyen_thach", 2):
				save_data.hp = save_data.max_hp
				save_data.cultivation.essence = save_data.cultivation.max_essence()
				GuVfx3DScript.spawn(actors_root, player.global_position + Vector3(0.0, 0.8, 0.0), "heal_bloom")
				_notice("Đã hồi phục sinh lực và chân nguyên")
				save_now(false)
			else:
				_notice("Không đủ nguyên thạch")
		"buy_herb":
			if save_data.inventory.spend("nguyen_thach", 2):
				save_data.inventory.add("linh_thao", 1)
				_notice("Đã mua 1 linh thảo")
				save_now(false)
			else:
				_notice("Cần 2 nguyên thạch")
		"buy_gu_material":
			if save_data.inventory.spend("nguyen_thach", 3):
				save_data.inventory.add("co_lieu", 1)
				_notice("Đã mua 1 Cổ liệu")
				save_now(false)
			else:
				_notice("Cần 3 nguyên thạch")
		"buy_hoa_tien":
			if save_data.inventory.owned_gu.has("hoa_tien"):
				_notice("Đã sở hữu Hỏa Tiễn Cổ")
			elif save_data.inventory.spend("nguyen_thach", 8):
				save_data.inventory.obtain_gu("hoa_tien")
				save_data.inventory.equip("hoa_tien", 6, gu_system.database)
				_notice("Đã mua và gán Hỏa Tiễn Cổ vào ô 6")
				save_now(false)
			else:
				_notice("Cần 8 nguyên thạch")
		"buy_thao_moc":
			if save_data.inventory.owned_gu.has("thao_moc"):
				_notice("Đã sở hữu Thảo Mộc Cổ")
			elif save_data.inventory.spend("nguyen_thach", 10):
				save_data.inventory.obtain_gu("thao_moc")
				save_data.inventory.equip("thao_moc", 7, gu_system.database)
				_notice("Đã mua và gán Thảo Mộc Cổ vào ô 7")
				save_now(false)
			else:
				_notice("Cần 10 nguyên thạch")
		"buy_kiem_don":
			if save_data.cultivation.rank < 2:
				_notice("Cần đạt Nhị chuyển mới luyện được Kiếm Độn Cổ")
			elif save_data.inventory.owned_gu.has("kiem_don"):
				_notice("Đã sở hữu Kiếm Độn Cổ")
			elif save_data.inventory.spend("nguyen_thach", 18):
				save_data.inventory.obtain_gu("kiem_don")
				save_data.inventory.equip("kiem_don", 4, gu_system.database)
				_notice("Đã mua Kiếm Độn Cổ (ô 4)")
				save_now(false)
			else:
				_notice("Cần 18 nguyên thạch")
		"buy_canh_duc":
			if save_data.cultivation.rank < 2:
				_notice("Cần đạt Nhị chuyển mới luyện được Cánh Dực Cổ")
			elif save_data.inventory.owned_gu.has("canh_duc"):
				_notice("Đã sở hữu Cánh Dực Cổ")
			elif save_data.inventory.spend("nguyen_thach", 24):
				save_data.inventory.obtain_gu("canh_duc")
				save_data.inventory.equip("canh_duc", 5, gu_system.database)
				_notice("Đã mua Cánh Dực Cổ (ô 5)")
				save_now(false)
			else:
				_notice("Cần 24 nguyên thạch")
		"refine_stones":
			if save_data.inventory.count("co_lieu") >= 2 and save_data.inventory.count("linh_thao") >= 1:
				save_data.inventory.spend("co_lieu", 2)
				save_data.inventory.spend("linh_thao", 1)
				save_data.inventory.add("nguyen_thach", 4)
				GuVfx3DScript.spawn(actors_root, player.global_position + Vector3(0.0, 0.8, 0.0), "strength_burst")
				_notice("Tinh luyện thành công +4 nguyên thạch")
				save_now(false)
			else:
				_notice("Cần ít nhất 2 Cổ liệu và 1 Linh thảo để tinh luyện")
		"sell_beast_parts":
			var rates: Dictionary = {
				"da_thu": 1,
				"thit_rung": 1,
				"nanh_soi": 2,
				"thit_lon_rung": 1,
				"da_lon_rung": 2,
				"nanh_lon_rung": 3
			}
			var total_stones: int = 0
			var total_items: int = 0
			for item_id in rates.keys():
				var qty: int = save_data.inventory.count(item_id)
				if qty > 0 and save_data.inventory.spend(item_id, qty):
					total_items += qty
					total_stones += qty * int(rates[item_id])
			if total_stones > 0:
				save_data.inventory.add("nguyen_thach", total_stones)
				GuVfx3DScript.spawn(actors_root, player.global_position + Vector3(0.0, 0.8, 0.0), "strength_burst")
				_notice("Đã đổi %d vật phẩm săn thú lấy +%d nguyên thạch" % [total_items, total_stones])
				save_now(false)
			else:
				_notice("Không có vật phẩm săn thú để đổi (Da, Thịt, Nanh)")
		"shrine_meditate":
			if save_data.inventory.spend("nguyen_thach", 1):
				save_data.cultivation.essence = save_data.cultivation.max_essence()
				GuVfx3DScript.spawn(actors_root, player.global_position + Vector3(0.0, 0.8, 0.0), "heal_bloom")
				_notice("Tịnh tâm Từ đường: chân nguyên đã hồi đầy")
				save_now(false)
			else:
				_notice("Cần 1 nguyên thạch để dâng hương tịnh tâm")
		"outpost_heal", "outpost_rest":
			var before_hp: int = save_data.hp
			save_data.hp = mini(save_data.max_hp, save_data.hp + 30)
			var healed: int = save_data.hp - before_hp
			GuVfx3DScript.spawn(actors_root, player.global_position + Vector3(0.0, 0.8, 0.0), "heal_bloom")
			if healed > 0:
				DamagePopup3DScript.spawn(actors_root, player.global_position + Vector3(0.0, 2.0, 0.0), "+%d HP" % healed, Color(0.45, 0.96, 0.62))
			_notice("Băng bó tại tiền trạm: hồi %d sinh lực" % maxi(healed, 0))
			save_now(false)
		"enter_hoa_tuu":
			_switch_world_3d("bi_dong_hoa_tuu")
			_notice("Bước vào Bí Động Hoa Tửu Hành Giả...")
		"exit_hoa_tuu":
			_switch_world_3d("co_nguyet_trai", "from_cavern")
			_notice("Đã trở lại đỉnh Thanh Mao Sơn.")
		"claim_hoa_tuu":
			if not bool(save_data.quest_progress.get("boss_bi_dong_hoa_tuu", false)):
				_notice("Cần hạ Hoa Tửu Khôi Lỗi Vương trước.")
				return
			if bool(save_data.quest_progress.get("hoa_tuu_claimed", false)):
				_notice("Đã tiếp nhận Truyền Thừa Hoa Tửu từ trước.")
				hud.close_modal()
				return
			save_data.quest_progress["hoa_tuu_claimed"] = true
			save_data.inventory.obtain_gu("tuu_trung")
			save_data.inventory.add("nguyen_thach", 15)
			save_data.cultivation.essence = save_data.cultivation.max_essence()
			GuVfx3DScript.spawn(actors_root, player.global_position + Vector3(0.0, 0.9, 0.0), "heal_bloom")
			save_now(false)
			hud.close_modal()
			_notice("Tiếp nhận Truyền Thừa Hoa Tửu! Nhận Tửu Trùng, +15 nguyên thạch & hồi đầy chân nguyên.")
		"rumor":
			_notice("Tin đồn: Thiết Bì Trư Vương đang chiếm khu đầm lầy Ngoại Trại, Cuồng Lang Vương chặn đường Tây!")

func _check_cave_portal_entry(delta: float) -> void:
	_portal_prompt_cooldown = maxf(0.0, _portal_prompt_cooldown - delta)
	if dialog_open or world == null or player == null or hud == null or _portal_prompt_cooldown > 0.0:
		return
	if world.map_id != "bi_dong_hoa_tuu":
		var dist_cave: float = Vector2(player.global_position.x, player.global_position.z + 96.0).length()
		if dist_cave < 2.6:
			_portal_prompt_cooldown = 2.5
			var dlg: Dictionary = StoryQuestsScript.building_dialog("deep_cave", {"id": "deep_cave", "label": "Hang sâu · Hoa Tửu", "interact": "deep_cave"}, save_data)
			hud.show_dialog("Hang sâu · Hoa Tửu", dlg.get("lines", []), dlg.get("options", []))
	else:
		var dist_exit: float = Vector2(player.global_position.x, player.global_position.z - 34.5).length()
		if dist_exit < 2.4:
			_portal_prompt_cooldown = 2.5
			var dlg_exit: Dictionary = StoryQuestsScript.building_dialog("exit_cavern", {"id": "exit_cavern", "label": "Lối Ra Thanh Mao Sơn", "interact": "exit_cavern"}, save_data)
			hud.show_dialog("Lối Ra Thanh Mao Sơn", dlg_exit.get("lines", []), dlg_exit.get("options", []))

func use_gu(slot: int) -> void:
	if dialog_open or stun_timer > 0.0 or player == null or world == null or actors_root == null:
		return
	if slot < 0 or slot >= save_data.inventory.loadout.size():
		return
	if save_data.cultivation.absorbing:
		_notice("Đang hấp thu nguyên thạch — chờ hoàn tất hoặc chịu đòn để ngắt")
		return
	var gu_id: String = save_data.inventory.loadout[slot]
	if gu_id == "":
		_notice("Ô %d chưa gán Cổ trùng" % slot)
		return
	var spec: Dictionary = gu_system.database.get(gu_id, {})
	var effect_key: String = str(spec.get("effect_key", ""))
	if effect_key in ["sword_flight", "wing_flight"]:
		if mobility.active() and mobility.gu_id() == gu_id:
			var p2 := Vector2(player.global_position.x, player.global_position.z)
			var ended: Dictionary = mobility.end("manual", world, p2)
			var lp: Variant = ended.get("landing", p2)
			var land_v2: Vector2 = lp if lp is Vector2 else (Vector2(lp.x, lp.z) if lp is Vector3 else p2)
			var relocated: bool = not p2.is_equal_approx(land_v2)
			player.on_mobility_landed(land_v2, relocated)
			_notice("Đã thu hồi %s" % str(spec.get("name", gu_id)))
			return
		if mobility.active():
			_notice("Đang sử dụng Cổ di chuyển khác — bấm lại ô đang bay để thu hồi")
			return
		if not world.allows_aerial():
			_notice("Trong sơn động chật hẹp không thể thi triển %s" % str(spec.get("name", gu_id)))
			return
	var prior_hp: int = save_data.hp
	var prior_essence: float = save_data.cultivation.essence
	if effect_key == "heal" and prior_hp >= save_data.max_hp:
		_notice("Sinh lực đã đầy")
		return
	if effect_key == "restore_essence" and prior_essence >= save_data.cultivation.max_essence():
		_notice("Chân nguyên đã đầy")
		return
	var result: Dictionary = gu_system.activate(slot, save_data, elapsed)
	if result.is_empty():
		_notice(gu_system.last_error if gu_system.last_error != "" else "Không thể kích hoạt Cổ")
		return
	var fx_pos: Vector3 = player.global_position + Vector3(0.0, 0.85, 0.0)
	match str(result.get("effect", "")):
		"moon_projectile":
			_fire_moon()
			player.action("cast")
		"fire_projectile":
			_fire_flame()
			player.action("cast")
		"mark_and_detect":
			scout_tracker.begin(self, gu_system.scout_timer)
			GuVfx3DScript.spawn(actors_root, player.global_position + Vector3(0.0, 0.25, 0.0), "scout_pulse")
			player.action("cast")
			_notice("Trinh Sát Cổ: soi động tĩnh xung quanh %.0fs" % gu_system.scout_timer)
		"speed_buff":
			GuVfx3DScript.spawn(actors_root, fx_pos, "speed_burst", player.facing)
			player.action("cast")
			_notice("Ảnh Bộ Cổ kích hoạt")
		"sword_flight", "wing_flight":
			if mobility.launch(str(result.get("effect", "")), spec, world, Vector2(player.global_position.x, player.global_position.z)):
				var launch_fx: String = "sword_launch" if str(result.get("effect", "")) == "sword_flight" else "wing_launch"
				GuVfx3DScript.spawn(actors_root, fx_pos, launch_fx, player.facing)
				_notice("Kích hoạt %s — bấm lại ô %d để hạ cánh" % [str(result.get("name", "")), slot])
		"defense_buff":
			GuVfx3DScript.spawn(actors_root, fx_pos, "jade_activate")
			player.action("cast")
			_notice("Ngọc Bì Cổ bảo hộ: 35 khiên / 10 giây (bấm lại để tắt)")
		"defense_off":
			GuVfx3DScript.spawn(actors_root, fx_pos, "jade_shatter")
			player.action("cast")
			_notice("Đã thu hồi Ngọc Bì Cổ — bắt đầu hồi 12 giây")
		"strength_buff":
			GuVfx3DScript.spawn(actors_root, fx_pos, "strength_burst")
			player.action("cast")
			_notice("Cường Lực Cổ: tăng sức đánh 16s")
		"heal", "restore_essence":
			var heal := effect_key == "heal"
			GuVfx3DScript.spawn(actors_root, player.global_position + Vector3(0.0, 0.6, 0.0), "heal_bloom" if heal else "essence_bloom")
			player.action("cast")
			var gain := "+%d HP" % (save_data.hp - prior_hp) if heal else "+%.1f chân nguyên" % (save_data.cultivation.essence - prior_essence)
			var ink := Color(0.45, 0.96, 0.62) if heal else Color(0.38, 0.85, 0.96)
			DamagePopup3DScript.spawn(actors_root, player.global_position + Vector3(0.0, 2.35, 0.0), gain, ink)
			_notice("%s  ·  %s" % [result.name, gain])

func start_mobility_qa() -> void:
	qa_mobility_session = true
	gu_system.shield_cooldown = 0.0
	save_data.quest_progress["qa_session"] = true
	if not save_data.cultivation.awakened:
		save_data.cultivation.awaken()
	save_data.cultivation.rank = maxi(save_data.cultivation.rank, 2)
	save_data.cultivation.essence = save_data.cultivation.max_essence()
	save_data.inventory.add("nguyen_thach", 80)
	for id in ["kiem_don", "canh_duc", "hoa_tien", "nguyet_quang", "thao_moc", "cuong_luc", "anh_bo", "ngoc_bi", "trinh_sat", "hoi_nguyen", "tuu_trung"]:
		save_data.inventory.obtain_gu(id)
		save_data.inventory.cooldown_until.erase(id)
	for pair in [["nguyet_quang", 1], ["trinh_sat", 2], ["anh_bo", 3], ["kiem_don", 4], ["canh_duc", 5], ["hoa_tien", 6], ["thao_moc", 7], ["cuong_luc", 8], ["ngoc_bi", 9], ["hoi_nguyen", 0]]:
		save_data.inventory.equip(str(pair[0]), int(pair[1]), gu_system.database)
	var qa_pos := Vector3(36.0, world.get_walkable_height(36.0, 22.0), 22.0)
	player.global_position = qa_pos
	_snap_camera_to_player()
	_notice("Thử Cổ bằng phím 0–9. Dùng ô 4 hoặc 5 để bay và hạ cánh.")

func get_skill_aim_vector() -> Vector3:
	if not is_instance_valid(player):
		return Vector3.FORWARD
	if player.mouse_aim_enabled:
		var vp: Viewport = get_viewport()
		var cur_m: Vector2 = vp.get_mouse_position() if vp != null else Vector2.ZERO
		if not player.has_aim_target or (_last_aim_mouse_pos.x >= 0.0 and cur_m.distance_squared_to(_last_aim_mouse_pos) > 1.0):
			_update_mouse_aim_3d()
	var air_h: float = player.get_air_height()
	if air_h <= 0.8 and player.aim_dir_3d.y > -0.18:
		var base_dir: Vector3 = player.aim_facing if (player.mouse_aim_enabled and (hud == null or not hud.touch_mode)) else player.facing
		var flat := Vector3(base_dir.x, 0.0, base_dir.z)
		return flat.normalized() if flat.length_squared() > 0.0001 else Vector3(0.0, 0.0, 1.0)
	if air_h > 0.8:
		if player.mouse_aim_enabled and player.has_aim_target and player.aim_dir_3d.y < -0.12:
			return player.aim_dir_3d.normalized()
		var origin: Vector3 = player.global_position + Vector3(0.0, 0.95, 0.0)
		var face_xz := Vector2(player.facing.x, player.facing.z)
		face_xz = face_xz.normalized() if face_xz.length_squared() > 0.0001 else Vector2(0.0, 1.0)
		var best_enemy: Node3D = null
		var best_dist: float = 14.0
		for enemy in active_enemies:
			if not is_instance_valid(enemy) or not (enemy is Node3D) or enemy.is_queued_for_deletion() or str(enemy.get("state")) == "dead":
				continue
			var enemy_node: Node3D = enemy
			var diff_xz := Vector2(enemy_node.global_position.x - player.global_position.x, enemy_node.global_position.z - player.global_position.z)
			var xz_d: float = diff_xz.length()
			if xz_d > 14.0:
				continue
			if xz_d > 0.6 and diff_xz.normalized().dot(face_xz) <= 0.15:
				continue
			if xz_d < best_dist:
				best_dist = xz_d
				best_enemy = enemy_node
		if best_enemy != null:
			var target_pt: Vector3 = best_enemy.global_position + Vector3(0.0, 0.65, 0.0)
			var vel_val: Variant = best_enemy.get("velocity")
			if vel_val is Vector3:
				var enemy_vel: Vector3 = vel_val
				var lead_t: float = clampf(origin.distance_to(target_pt) / 21.0, 0.0, 0.45)
				target_pt += Vector3(enemy_vel.x, 0.0, enemy_vel.z) * lead_t
			var to_target: Vector3 = target_pt - origin
			if to_target.length_squared() > 0.0001:
				return to_target.normalized()
		var fwd_pos: Vector3 = player.global_position + Vector3(face_xz.x, 0.0, face_xz.y) * 6.0
		var ground_y: float = world.get_walkable_height(fwd_pos.x, fwd_pos.z) if world != null and world.has_method("get_walkable_height") else 0.0
		var ground_target := Vector3(fwd_pos.x, ground_y + 0.5, fwd_pos.z)
		var to_ground: Vector3 = ground_target - origin
		if to_ground.length_squared() > 0.0001:
			return to_ground.normalized()
	return player.aim_dir_3d.normalized() if player.aim_dir_3d.length_squared() > 0.0001 else Vector3(0.0, 0.0, 1.0)

func get_skill_direction() -> Vector3:
	return get_skill_aim_vector()

func _fire_moon() -> void:
	var flight: Vector3 = get_skill_direction()
	player.face_aim(flight)
	var moon = Projectile3DScript.new()
	actors_root.add_child(moon)
	moon.configure(self, player.global_position + Vector3(0.0, 0.95, 0.0) + flight * 0.7, flight, "moon", 21.0)

func _fire_flame() -> void:
	var aim: Vector3 = get_skill_direction()
	player.face_aim(aim)
	var fire = Projectile3DScript.new()
	actors_root.add_child(fire)
	fire.configure(self, player.global_position + Vector3(0.0, 0.95, 0.0) + aim * 0.7, aim, "fire", 17.0)

func toggle_nurturing() -> void:
	if dialog_open and not _aperture_active():
		return
	if not save_data.cultivation.awakened:
		_notice("Cần Khai Khiếu trước")
		return
	save_data.cultivation.nurturing = not save_data.cultivation.nurturing
	_notice("Bắt đầu ôn dưỡng" if save_data.cultivation.nurturing else "Dừng ôn dưỡng")

func try_breakthrough() -> void:
	if dialog_open and not _aperture_active():
		return
	if save_data.cultivation.breakthrough(save_data.inventory):
		GuVfx3DScript.spawn(actors_root, player.global_position + Vector3(0.0, 0.9, 0.0), "heal_bloom")
		_notice("Đột phá thành công: %s" % save_data.cultivation.label())
		if save_data.cultivation.rank >= 2 and not save_data.inventory.owned_gu.has("anh_bo"):
			save_data.inventory.obtain_gu("anh_bo")
			save_data.inventory.equip("anh_bo", 3, gu_system.database)
		save_now(false)
	else:
		_notice("Chưa đủ tiến độ / chân nguyên / nguyên thạch để đột phá")

func damage_player(amount: int, attack_reach: String = "ground") -> void:
	if not AttackTargetingScript.can_hit(mobility.is_airborne(), attack_reach):
		return
	var outcome: Dictionary = gu_system.absorb_damage(float(amount), save_data, elapsed)
	var blocked: float = float(outcome.get("absorbed", 0.0))
	var taken: int = maxi(0, roundi(float(outcome.get("hp_damage", amount))))
	if blocked > 0.0:
		_notice("Ngọc Bì chịu %.0f sát thương · còn %.0f HP" % [blocked, gu_system.shield_hp])
	if taken > 0:
		if save_data.cultivation.absorbing:
			save_data.cultivation.absorbing = false
			save_data.cultivation.absorb_timer = 0.0
			_notice("Bị đánh gián đoạn hấp thu!")
		save_data.hp = maxi(0, save_data.hp - taken)
		player.hit()
		show_damage_feedback(player.global_position, float(taken), false)
	if save_data.hp == 0:
		save_data.hp = save_data.max_hp
		if mobility.active():
			mobility.end("defeat", world, Vector2(player.global_position.x, player.global_position.z))
		_strike_fx = ""
		player.reset_motion()
		player.global_position = world.spawn_point("start")
		stun_timer = 0.0
		hud.close_modal()
		_update_zone_banner()
		_snap_camera_to_player()
		hud.show_message("Thất bại — được đưa về cửa Bí Động" if world.map_id == "bi_dong_hoa_tuu" else "Thất bại — được đưa về Cổ Nguyệt Sơn Trại")
		save_now(false)

func apply_stun(seconds: float) -> void:
	stun_timer = maxf(stun_timer, seconds)

func get_active_boss():
	if not is_instance_valid(player):
		return null
	var nearest = null
	var best_dist: float = INF
	for enemy in active_enemies:
		if not (is_instance_valid(enemy) and enemy is Node3D and not enemy.is_queued_for_deletion()):
			continue
		if not (enemy.has_method("is_boss") and enemy.is_boss()):
			continue
		var enemy_state: String = str(enemy.get("state"))
		if enemy_state == "dead":
			continue
		var dist: float = player.global_position.distance_to(enemy.global_position)
		var is_engaged: bool = float(enemy.get("hp")) < float(enemy.get("max_hp")) or enemy_state in ["chase", "attack", "charge", "telegraph", "recover"]
		var max_range: float = 28.0 if is_engaged else 20.0
		if dist <= max_range and dist < best_dist:
			best_dist = dist
			nearest = enemy
	return nearest

func show_damage_feedback(target: Vector3, power: float, boss: bool = false) -> void:
	var col: Color = Color(1.0, 0.42, 0.32) if boss else Color(1.0, 0.90, 0.45)
	var y_offset: float = 2.85 if boss else 2.35
	DamagePopup3DScript.spawn(actors_root, target + Vector3(0.0, y_offset, 0.0), "-%d" % roundi(power), col)

func _on_enemy_defeated(enemy_id: String, at: Vector3) -> void:
	if save_data.defeated.has("open_world_3d/" + enemy_id):
		return
	var z_at: String = str(world.get_zone_at(at).get("id", _current_zone_id))
	save_data.defeated["%s/%s" % [z_at, enemy_id]] = true
	save_data.defeated["open_world_3d/" + enemy_id] = true
	var is_boss_enemy: bool = enemy_id.begins_with("boss_")
	var drops: Array = []
	if is_boss_enemy:
		drops = [
			{"item_id": "nguyen_thach", "amount": 12, "label": "Mạch nguyên thạch"},
			{"item_id": "da_thu", "amount": 2, "label": "Da thú"},
			{"item_id": "thit_rung", "amount": 2, "label": "Thịt rừng"}
		]
	elif "_boar_" in enemy_id or "boar" in enemy_id:
		drops = [
			{"item_id": "thit_lon_rung", "amount": 1, "label": "Thịt lợn rừng"},
			{"item_id": "da_lon_rung", "amount": 1, "label": "Da lợn rừng"},
			{"item_id": "nanh_lon_rung", "amount": 1, "label": "Nanh lợn rừng"}
		]
	else:
		drops = [
			{"item_id": "nanh_soi", "amount": 1, "label": "Nanh sói"},
			{"item_id": "thit_rung", "amount": 1, "label": "Thịt rừng"}
		]
	for idx in range(drops.size()):
		var item: Dictionary = drops[idx]
		var loot_id: String = "%s_%s_%d" % [z_at, enemy_id, idx]
		item["id"] = loot_id
		var drop_pos: Vector3 = at + Vector3(float(idx) * 1.1 - 0.5, 0.0, 0.4)
		drop_pos.y = world.get_walkable_height(drop_pos.x, drop_pos.z)
		item["x"] = drop_pos.x
		item["y"] = drop_pos.y
		item["z"] = drop_pos.z
		item["map_id"] = "bi_dong_hoa_tuu" if world.map_id == "bi_dong_hoa_tuu" else "co_nguyet_trai"
		save_data.pending_loot[loot_id] = item.duplicate(true)
		var pickup = Pickup3DScript.new()
		actors_root.add_child(pickup)
		pickup.configure(item, drop_pos)
		active_pickups.append(pickup)
	_award_boss_progress(enemy_id, z_at, at)
	save_now(false)

func _award_boss_progress(enemy_id: String, z_at: String, at: Vector3) -> void:
	var is_boss_enemy: bool = enemy_id.begins_with("boss_")
	var story_reward: Dictionary = StoryQuestsScript.on_enemy_defeated(save_data, z_at, enemy_id, is_boss_enemy)
	if not story_reward.is_empty():
		var stones: int = int(story_reward.get("reward_stones", 0))
		if stones > 0:
			save_data.inventory.add("nguyen_thach", stones)
		var grant_gu: String = str(story_reward.get("grant_gu", ""))
		if grant_gu != "":
			save_data.inventory.obtain_gu(grant_gu)
			if not save_data.inventory.loadout.has(grant_gu):
				for slot_idx in range(1, 10):
					if save_data.inventory.loadout[slot_idx] == "":
						save_data.inventory.equip(grant_gu, slot_idx, gu_system.database)
						break
		GuVfx3DScript.spawn(actors_root, at + Vector3(0.0, 0.8, 0.0), "heal_bloom")
		_notice(str(story_reward.get("milestone", "")))
	elif is_boss_enemy:
		_notice("Đã hạ Boss %s!" % enemy_id)

func _notice(message: String) -> void:
	if hud == null or toast_throttle > 0.0:
		return
	hud.show_message(message)
	toast_throttle = 0.25

func _switch_world_3d(target_world_id: String, entry_key: String = "start") -> void:
	if mobility.active() and player != null and world != null:
		mobility.end("world_switch", world, Vector2(player.global_position.x, player.global_position.z))
	_record_position()
	for child in actors_root.get_children():
		if child != player and child != _scout_rings_root:
			actors_root.remove_child(child)
			child.queue_free()
	if _scout_rings_root != null:
		for ring in _scout_rings_root.get_children():
			_scout_rings_root.remove_child(ring)
			ring.queue_free()
	_scout_ring_pool.clear()
	scout_tracker.clear()
	if world != null:
		remove_child(world)
		world.queue_free()
	var entering_cavern: bool = target_world_id == "bi_dong_hoa_tuu"
	world = HoaTuuCavernScript.new() if entering_cavern else OpenWorldScript.new()
	world.name = "HoaTuuCavern" if entering_cavern else "OpenWorld"
	add_child(world)
	area = world
	if player != null:
		player.world = world
		player.area = world
	_spawn_world_actors()
	var target_pos: Vector3 = world.spawn_point("start")
	if not entering_cavern and entry_key == "from_cavern":
		target_pos = Vector3(0.0, world.get_walkable_height(0.0, -89.0), -89.0)
	if player != null:
		_strike_fx = ""
		player.reset_motion()
		player.global_position = target_pos
	var zone_info: Dictionary = world.get_zone_at(target_pos)
	_current_zone_id = str(zone_info.get("id", target_world_id))
	world.map_id = _current_zone_id
	var zone_name: String = str(zone_info.get("name", "Bí Động Hoa Tửu Hành Giả" if entering_cavern else "Cổ Nguyệt Sơn Trại"))
	world.map_data["name"] = zone_name
	save_data.area_id = _current_zone_id
	_snap_camera_to_player()
	if hud != null:
		hud.close_modal()
		hud.show_area(zone_name)
		if hud.minimap != null:
			hud.minimap.queue_redraw()
		if hud.world_map != null and hud.world_map.has_method("refresh_map"):
			hud.world_map.refresh_map()
	save_now(false)
