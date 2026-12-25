extends Node2D

const WorldScript: GDScript = preload("res://world/area_view.gd")
const PlayerScript: GDScript = preload("res://actors/player.gd")
const NpcScript: GDScript = preload("res://actors/npc.gd")
const EnemyScript: GDScript = preload("res://actors/enemy.gd")
const BoarScript: GDScript = preload("res://actors/boar.gd")
const ScoutScript: GDScript = preload("res://modules/scout_tracker.gd")
const PickupScript: GDScript = preload("res://world/pickup.gd")
const HudScript: GDScript = preload("res://ui/touch_hud.gd")
const ProjectileScript: GDScript = preload("res://world/moon_projectile.gd")
const FireProjectileScript: GDScript = preload("res://world/fire_projectile.gd")
const AttackTargetingScript: GDScript = preload("res://world/attack_targeting.gd")
const AttackScript: GDScript = preload("res://world/attack_fx.gd")
const NameScript: GDScript = preload("res://actors/name_display.gd")
const DamageFeedbackScript: GDScript = preload("res://world/damage_feedback.gd")
const IndicatorOverlayScript: GDScript = preload("res://world/indicator_overlay.gd")
const GuSkillFxScript: GDScript = preload("res://world/gu_skill_fx.gd")
const StoryQuestsScript: GDScript = preload("res://modules/story_quests.gd")
const AtmosphereOverlayScript: GDScript = preload("res://world/atmosphere_overlay.gd")

var save_data: SaveData021 = SaveData021.new()
var gu_system: GuSystem021 = GuSystem021.new()
var mobility: MobilityController023 = MobilityController023.new()
var scout_tracker: ScoutTracker0221 = ScoutScript.new()
var area: AreaView021
var player: Player021
var hud: TouchHud021
var camera: Camera2D
var actors_root: Node2D
var active_npcs: Array[Npc021] = []
var active_enemies: Array[Enemy021] = []
var active_pickups: Array[Pickup021] = []
var elapsed: float = 0.0
var transition_cooldown: float = 0.0
var toast_throttle: float = 0.0
var stun_timer: float = 0.0
var dialog_open: bool = false
var qa_mobility_session: bool = false # F8 isolated QA play session; save writes disabled
var melee_combo_step: int = 0
var melee_combo_timer: float = 0.0
var melee_cooldown: float = 0.0
var _foliage_sway_material: ShaderMaterial = null
var _shake_timer: float = 0.0
var _shake_intensity: float = 0.0
var _trail_fx_timer: float = 0.0
var _was_shield_active: bool = false
const SHAKE_DURATION: float = 0.10

func _ready() -> void:
	var existing: bool = save_data.load_game()
	if not existing:
		save_data.area_id = "co_nguyet_trai"
	# Migrate legacy slot-0 loadout into the 1-9 hotbar.
	if save_data.inventory.loadout[0] != "":
		for slot_idx in range(1, 10):
			if save_data.inventory.loadout[slot_idx] == "":
				save_data.inventory.loadout[slot_idx] = save_data.inventory.loadout[0]
				break
		save_data.inventory.loadout[0] = ""
	gu_system.load_database()
	gu_system.restore_defense_state(save_data.defense_state, save_data, elapsed)
	_was_shield_active = gu_system.shield_active
	for gu_id in save_data.cooldowns_remaining.keys():
		save_data.inventory.cooldown_until[gu_id] = elapsed + maxf(0.0, float(save_data.cooldowns_remaining[gu_id]))
	var world_fx: Node = get_node_or_null("WorldFx")
	if world_fx != null and world_fx.get_script() == null:
		world_fx.set_script(IndicatorOverlayScript)
	actors_root = $ActorsAndObjects
	# Y-sort buildings/trees/actors by their ground foot-pivot, not node creation order.
	actors_root.y_sort_enabled = true
	camera = $Camera
	player = PlayerScript.new()
	actors_root.add_child(player)
	player.game = self
	camera.zoom = Vector2.ONE # Native pixel art: integer 1:1 zoom prevents fractional resampling
	hud = HudScript.new()
	$Canvas.add_child(hud)
	# HUD must be initialized before _open_area(), because that function
	# calls hud.show_area() after loading a map.
	hud.setup(self)
	_open_area(save_data.area_id, "start", true)
	mobility.restore(save_data.mobility_state, area, player.position)
	if area != null and not area.map_data.is_empty():
		hud.show_area(str(area.map_data.get("name", "Cổ Nguyệt Sơn Trại")))
	if not existing:
		hud.show_message("Sương sớm Thanh Mao Sơn phủ Cổ Nguyệt Sơn Trại. Dùng WASD tới học đường dự lễ Khai Khiếu.")

func _open_area(map_id: String, entry: String = "start", restoring: bool = false) -> void:
	var scene_path: String = "res://scenes/areas/%s.tscn" % map_id
	if not ResourceLoader.exists(scene_path):
		push_error("Thiếu scene khu vực: " + scene_path)
		return
	scout_tracker.clear()
	$WorldFx.queue_redraw()
	if area != null:
		$Terrain.remove_child(area)
		area.queue_free()
	area = load(scene_path).instantiate()
	$Terrain.add_child(area)
	if area.map_id != map_id:
		push_error("Không thể đọc dữ liệu khu vực: " + map_id)
		return
	save_data.area_id = map_id
	for entity in actors_root.get_children():
		if entity != player:
			actors_root.remove_child(entity)
			entity.queue_free()
	active_npcs.clear()
	active_enemies.clear()
	active_pickups.clear()
	_build_objects()
	var initial: Vector2 = area.spawn_point(entry)
	# Entry spawns win over the saved position: restoring a saved edge cell
	# on area entry re-triggered _check_area_exit and bounced the player
	# straight back out (Đầm Nguyệt Quang from_west). Saved pos is only for
	# the plain "start" restore, and never on an exit edge cell.
	if entry == "start" and save_data.area_positions.has(map_id):
		var saved_pos: Variant = save_data.area_positions[map_id]
		if saved_pos is Dictionary:
			var restored: Vector2 = Vector2(float(saved_pos.get("x", initial.x)), float(saved_pos.get("y", initial.y)))
			var restored_cell: Vector2i = area.world_tile(restored)
			var on_exit_edge: bool = restored_cell.x <= 1 or restored_cell.y <= 1 or restored_cell.x >= area.map_width - 2 or restored_cell.y >= area.map_height - 2
			if area.is_walkable_world(restored) and not on_exit_edge:
				initial = restored
	player.area = area
	player.position = initial
	camera.position = initial
	# Flight survives area transitions (launching is still restricted in
	# the village); previously crossing an edge silently cancelled flight.
	if mobility.active():
		mobility.safe_ground = initial
	transition_cooldown = 1.4
	_apply_atmosphere(map_id)
	if hud != null:
		hud.show_area(str(area.map_data.get("name", map_id)))
	if not restoring:
		save_now(false)

func _apply_atmosphere(map_id: String) -> void:
	var tint_node: CanvasModulate = get_node_or_null("BiomeTint")
	if tint_node == null:
		tint_node = CanvasModulate.new()
		tint_node.name = "BiomeTint"
		add_child(tint_node)
	match map_id:
		"co_nguyet_trai":
			tint_node.color = Color(1.04, 1.02, 0.98, 1.0)
		"ngoai_trai", "duoi_chan_nui":
			tint_node.color = Color(0.98, 1.02, 0.99, 1.0)
		"nui_thanh_mao":
			tint_node.color = Color(0.97, 1.00, 1.04, 1.0)
		"dam_nguyet_quang":
			tint_node.color = Color(0.94, 1.00, 1.06, 1.0)
		_:
			tint_node.color = Color.WHITE
	var motes: CPUParticles2D = camera.get_node_or_null("AmbientMotes")
	if motes == null:
		motes = CPUParticles2D.new()
		motes.name = "AmbientMotes"
		motes.z_index = 4
		motes.amount = 26
		motes.lifetime = 5.5
		motes.preprocess = 2.0
		motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		motes.emission_rect_extents = Vector2(680.0, 380.0)
		motes.direction = Vector2(0.7, 0.35)
		motes.spread = 28.0
		motes.initial_velocity_min = 8.0
		motes.initial_velocity_max = 22.0
		motes.gravity = Vector2(0.0, 2.0)
		motes.scale_amount_min = 1.5
		motes.scale_amount_max = 3.0
		camera.add_child(motes)
	motes.color = Color(0.96, 0.92, 0.72, 0.28) if map_id == "co_nguyet_trai" else (Color(0.78, 0.92, 1.0, 0.34) if map_id == "dam_nguyet_quang" else Color(0.76, 0.95, 0.84, 0.26))
	# Denser fireflies/motes over water and forest, sparse in the village.
	motes.amount = 64 if map_id == "dam_nguyet_quang" else (44 if map_id in ["ngoai_trai", "nui_thanh_mao"] else 30)
	var overlay: AtmosphereOverlay = get_node_or_null("AtmosphereOverlay")
	if overlay == null:
		overlay = AtmosphereOverlayScript.new()
		overlay.name = "AtmosphereOverlay"
		add_child(overlay)
	match map_id:
		"dam_nguyet_quang":
			overlay.configure(Color(0.78, 0.88, 0.96, 0.10), 0.38, Color(0.72, 0.84, 1.0, 0.08))
		"nui_thanh_mao":
			overlay.configure(Color(0.80, 0.86, 0.92, 0.08), 0.36, Color(0.78, 0.86, 1.0, 0.05))
		"co_nguyet_trai":
			overlay.configure(Color(0.90, 0.92, 0.84, 0.04), 0.26, Color(1.0, 0.94, 0.78, 0.05))
		_:
			overlay.configure(Color(0.84, 0.90, 0.88, 0.06), 0.30, Color(0.86, 0.92, 0.96, 0.05))

func _build_objects() -> void:
	var objects: Dictionary = area.map_data.get("objects", {})
	for building in objects.get("buildings", []):
		var kind: String = str(building.get("kind", "cottage_0"))
		# Balanced RPG proportion against 0.90x actors: buildings tower naturally without dwarfing characters.
		var building_scale: float = 1.06 if area.uses_environment_v025(kind) else 0.85
		_add_sprite(kind, Vector2i(int(building.get("x", 0)), int(building.get("y", 0))), building_scale, building, true)
	for tree in objects.get("decorations", []):
		var kind: String = str(tree.get("kind", "pine_0"))
		var tree_scale: float = 0.94 if kind == "broadleaf_1" else (1.06 if area.uses_environment_v025(kind) else 0.88)
		var sways: bool = kind not in ["den_da", "nguyet_thach", "bien_chi", "low_rock"]
		_add_sprite(kind, Vector2i(int(tree.get("x", 0)), int(tree.get("y", 0))), tree_scale, {}, false, sways)
	for obstacle in objects.get("traversal_obstacles", []):
		_add_sprite(str(obstacle.get("kind", "low_rock")), Vector2i(int(obstacle.get("x", 0)), int(obstacle.get("y", 0))), 0.72, {}, false, false)
	for data in objects.get("npcs", []):
		var npc: Npc021 = NpcScript.new()
		npc.initialize(data, area, self)
		actors_root.add_child(npc)
		active_npcs.append(npc)
	for raw in objects.get("resources", []):
		var key: String = "%s/%s" % [area.map_id, str(raw.get("id", ""))]
		if save_data.collected.has(key):
			continue
		var item: Dictionary = _resource_info(raw)
		item["id"] = str(raw.get("id", ""))
		var pickup: Pickup021 = PickupScript.new()
		actors_root.add_child(pickup)
		pickup.configure(item, area.tile_world(Vector2i(int(raw.get("x", 0)), int(raw.get("y", 0)))))
		active_pickups.append(pickup)
	# Persist drops independent of dead enemies, so save/load cannot erase loot.
	for saved_id in save_data.pending_loot.keys():
		if not str(saved_id).begins_with(area.map_id + "/"):
			continue
		var payload: Dictionary = save_data.pending_loot[saved_id]
		var loot_actor: Pickup021 = PickupScript.new()
		actors_root.add_child(loot_actor)
		loot_actor.configure(payload, Vector2(float(payload.get("x", 0)), float(payload.get("y", 0))))
		active_pickups.append(loot_actor)
	if str(area.map_data.get("biome", "")) != "village" and area.map_id != "co_nguyet_trai":
		for raw in area.map_data.get("enemySpawns", []):
			var key: String = "%s/%s" % [area.map_id, str(raw.get("id", ""))]
			if save_data.defeated.has(key):
				continue
			var enemy: Enemy021 = BoarScript.new() if str(raw.get("kind", "wolf")) == "boar" else EnemyScript.new()
			enemy.initialize(raw, area, self)
			actors_root.add_child(enemy)
			enemy.defeated.connect(_on_enemy_defeated)
			active_enemies.append(enemy)
		if area.map_id in ["ngoai_trai", "duoi_chan_nui"]:
			var map_boss: Dictionary = StoryQuestsScript.boss_spec_for_map(area.map_id)
			if not map_boss.is_empty():
				var boss_key: String = "%s/%s" % [area.map_id, str(map_boss.get("id", ""))]
				if not save_data.defeated.has(boss_key):
					var boss_enemy: Enemy021 = BoarScript.new() if str(map_boss.get("kind", "")) == "boar" else EnemyScript.new()
					boss_enemy.initialize(map_boss, area, self)
					actors_root.add_child(boss_enemy)
					boss_enemy.defeated.connect(_on_enemy_defeated)
					active_enemies.append(boss_enemy)

func _resource_info(raw: Dictionary) -> Dictionary:
	var kind: String = str(raw.get("kind", "herb"))
	if kind in ["ore", "stone", "crystal"]:
		return {"item_id": "nguyen_thach", "amount": 2 if bool(raw.get("rare", false)) else 1, "label": "Mạch nguyên thạch", "icon": "res://assets/item_stone.png"}
	if kind in ["herb", "plant"]:
		return {"item_id": "linh_thao", "amount": 2 if bool(raw.get("rare", false)) else 1, "label": "Linh thảo", "icon": "res://assets/item_herb.png"}
	return {"item_id": "co_lieu", "amount": 1, "label": "Dấu Cổ liệu", "icon": "res://assets/item_gu_material.png"}

func _get_foliage_sway_material() -> ShaderMaterial:
	if _foliage_sway_material != null:
		return _foliage_sway_material
	var shader := Shader.new()
	shader.code = "\n".join([
		"shader_type canvas_item;",
		"void vertex() {",
		"\tfloat top_weight = clamp(1.0 - UV.y, 0.0, 1.0);",
		"\tVERTEX.x += sin(TIME * 1.45 + VERTEX.x * 0.03) * top_weight * top_weight * 2.4;",
		"}"
	])
	_foliage_sway_material = ShaderMaterial.new()
	_foliage_sway_material.shader = shader
	return _foliage_sway_material

func _add_lantern_glow(parent_node: Node2D, local_pos: Vector2) -> void:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for ring in [[34.0, 0.06], [20.0, 0.09], [10.0, 0.12]]:
		var glow := Polygon2D.new()
		var pts := PackedVector2Array()
		var r: float = float(ring[0])
		for i in range(16):
			var a: float = float(i) * TAU / 16.0
			pts.append(Vector2(cos(a) * r, sin(a) * r * 0.75))
		glow.polygon = pts
		glow.position = local_pos
		glow.color = Color(1.0, 0.76, 0.34, float(ring[1]))
		glow.material = mat
		parent_node.add_child(glow)

func _add_sprite(name: String, cell: Vector2i, scale_factor: float, building_data: Dictionary = {}, is_building: bool = false, sway_foliage: bool = false) -> void:
	var display: Sprite2D = Sprite2D.new()
	display.texture = area.texture_for_name(name)
	if display.texture == null:
		return
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var world_anchor: Vector2 = area.tile_world(cell)
	display.scale = Vector2.ONE * scale_factor
	if is_building:
		# Place Y-sort split line along the building's front foundation baseline instead of
		# its bottommost tip so characters walking beside front walls/steps stay in front.
		var sort_lift: float = 26.0
		display.position = world_anchor + Vector2(0.0, -sort_lift)
		display.offset = Vector2(0.0, -display.texture.get_height() * 0.5 + 14.0 + sort_lift / scale_factor)
		_add_soft_ground_shadow(display, clampf(float(display.texture.get_width()) * 0.34, 40.0, 110.0))
	else:
		display.position = world_anchor
		display.offset = Vector2(0.0, -display.texture.get_height() * 0.5 + 12.0)
		var shadow := Polygon2D.new()
		shadow.show_behind_parent = true
		var rx: float = clampf(float(display.texture.get_width()) * 0.22, 12.0, 36.0)
		var ry: float = clampf(rx * 0.42, 6.0, 15.0)
		var pts := PackedVector2Array()
		for i in range(16):
			var a: float = float(i) * TAU / 16.0
			pts.append(Vector2(cos(a) * rx, sin(a) * ry + 3.0))
		shadow.polygon = pts
		shadow.color = Color(0.03, 0.05, 0.04, 0.22)
		display.add_child(shadow)
	if sway_foliage:
		display.material = _get_foliage_sway_material()
	actors_root.add_child(display)
	if not building_data.is_empty() and str(building_data.get("label", "")) != "" and str(building_data.get("interact", "")) != "":
		_add_lantern_glow(display, Vector2(0.0, 4.0))
		var sign: NameDisplay0212 = NameScript.new()
		actors_root.add_child(sign)
		sign.global_position = world_anchor + Vector2(0.0, -display.texture.get_height() * scale_factor * 0.82)
		sign.configure(building_data, self, true)

func _add_soft_ground_shadow(display: Sprite2D, rx: float) -> void:
	# Layered translucent ellipses offset away from the key light read as a
	# soft directional shadow instead of one hard black block.
	for layer in range(3):
		var shadow := Polygon2D.new()
		shadow.show_behind_parent = true
		var t: float = 1.0 - float(layer) * 0.22
		var pts := PackedVector2Array()
		for i in range(20):
			var a: float = float(i) * TAU / 20.0
			pts.append(Vector2(cos(a) * rx * t + rx * 0.30, sin(a) * rx * 0.36 * t + 10.0))
		shadow.polygon = pts
		shadow.color = Color(0.03, 0.06, 0.05, 0.10 + float(layer) * 0.05)
		display.add_child(shadow)

func _process(delta: float) -> void:
	elapsed += delta
	toast_throttle = maxf(0.0, toast_throttle - delta)
	transition_cooldown = maxf(0.0, transition_cooldown - delta)
	stun_timer = maxf(0.0, stun_timer - delta)
	melee_cooldown = maxf(0.0, melee_cooldown - delta)
	if melee_combo_timer > 0.0:
		melee_combo_timer = maxf(0.0, melee_combo_timer - delta)
		if melee_combo_timer == 0.0:
			melee_combo_step = 0
	gu_system.tick(delta, save_data, elapsed)
	if _was_shield_active and not gu_system.shield_active and is_instance_valid(player) and actors_root != null:
		GuSkillFxScript.spawn(actors_root, player.position + Vector2(0, -24), "jade_shatter")
	_was_shield_active = gu_system.shield_active
	save_data.cultivation.tick(delta)
	if mobility.active():
		var flying: Dictionary = mobility.update(delta, save_data.cultivation, area, player.position)
		if bool(flying.get("ended", false)):
			player.position = flying.get("landing", player.position)
			_notice("Cổ di chuyển đã kết thúc (%s) — hạ xuống nơi an toàn" % str(flying.get("reason", "")))
	scout_tracker.tick(delta, self)
	if not is_instance_valid(player):
		return
	var is_moving: bool = player.move_velocity.length_squared() > 64.0 or player.move_input.length_squared() > 0.015
	if is_moving and (mobility.active() or gu_system.has_buff("speed")):
		_trail_fx_timer -= delta
		if _trail_fx_timer <= 0.0:
			_trail_fx_timer = 0.09
			var trail_dir: Vector2 = player.move_velocity.normalized() if player.move_velocity.length_squared() > 1.0 else player.facing
			if mobility.active():
				GuSkillFxScript.spawn(actors_root, player.position + Vector2(0.0, -mobility.altitude - 16.0), "flight_trail", trail_dir)
			if gu_system.has_buff("speed"):
				GuSkillFxScript.spawn(actors_root, player.position + Vector2(0.0, -24.0), "speed_afterimage", trail_dir)
	else:
		_trail_fx_timer = 0.0
	for dropped in active_pickups:
		if is_instance_valid(dropped):
			dropped.show_near_player(dropped.position.distance_to(player.position) <= 100.0)
	player.move_input = _read_move_input()
	player.running = Input.is_key_pressed(KEY_SHIFT)
	player.mouse_aim_enabled = (hud == null or not hud.touch_mode) and not dialog_open and stun_timer <= 0.0
	if player.mouse_aim_enabled:
		player.update_mouse_aim(get_global_mouse_position())
	if dialog_open or stun_timer > 0.0:
		player.move_input = Vector2.ZERO
	if Input.is_key_pressed(KEY_T) and not dialog_open:
		save_data.cultivation.nurturing = true
	elif not dialog_open and hud.mode != "mobile":
		save_data.cultivation.nurturing = false
	var shake_offset: Vector2 = Vector2.ZERO
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		if _shake_timer > 0.0:
			var shake_mag: float = _shake_intensity * (_shake_timer / SHAKE_DURATION)
			shake_offset = Vector2(randf_range(-shake_mag, shake_mag), randf_range(-shake_mag, shake_mag))
		else:
			_shake_intensity = 0.0
	camera.position = player.position + shake_offset
	area.update_visible_chunks(player.position, get_viewport_rect().size, camera.zoom, delta)
	_check_area_exit()
	# Always repaint the light-weight overlay so no ghost ring survives expiry.
	$WorldFx.queue_redraw()

func _read_move_input() -> Vector2:
	var desired: Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		desired.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		desired.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		desired.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		desired.y += 1
	if hud != null and hud.touch_mode and hud.joystick.vector.length() > 0.08:
		desired = hud.joystick.vector
	return desired.limit_length(1.0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if dialog_open or stun_timer > 0.0:
			return
		if hud != null and (hud.touch_mode or (hud.modal != null and hud.modal.visible)):
			return
		if is_instance_valid(player):
			player.update_mouse_aim(get_global_mouse_position())
			player.face_aim(player.aim_facing)
		perform_melee_combo()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_J: perform_action("punch")
		KEY_L: perform_action("kick")
		KEY_E: perform_action("interact")
		KEY_R: perform_action("absorb")
		KEY_K: hud.show_inventory()
		KEY_C: hud.show_aperture()
		KEY_O: hud.show_settings()
		KEY_P: save_now()
		KEY_F8: start_mobility_qa() # Does not modify stored progression
		KEY_B: try_breakthrough()
		KEY_ESCAPE: hud.close_modal()
	# Hotbar slots are labelled 1-9 and loadout slots are 1-9: key N casts
	# the slot labelled N. (Slot 0 was the old off-by-one source.)
	if event.keycode >= KEY_1 and event.keycode <= KEY_9:
		use_gu(event.keycode - KEY_0)

func _check_area_exit() -> void:
	if transition_cooldown > 0.0:
		return
	var cell: Vector2i = area.world_tile(player.position)
	# Only leave when actually moving toward that edge; standing/spawning
	# on an edge cell must not bounce the player back out.
	var toward: Vector2 = player.move_input if player.move_input.length_squared() > 0.015 else player.move_velocity
	var target_edge: String = ""
	if cell.x <= 1 and toward.x < -0.05:
		target_edge = "west"
	elif cell.x >= area.map_width - 2 and toward.x > 0.05:
		target_edge = "east"
	elif cell.y <= 1 and toward.y < -0.05:
		target_edge = "north"
	elif cell.y >= area.map_height - 2 and toward.y > 0.05:
		target_edge = "south"
	var door: Dictionary = area.exit_for(target_edge)
	if target_edge != "" and not door.is_empty():
		_record_position()
		_open_area(str(door["to"]), "from_%s" % str(door["entry"]))

func _record_position() -> void:
	save_data.area_positions[area.map_id] = {"x": player.position.x, "y": player.position.y}

func save_now(show_notice: bool = true) -> void:
	if qa_mobility_session:
		if show_notice:
			_notice("QA: không lưu tiến độ. Khởi động lại để trở về save thật.")
		return
	_record_position()
	save_data.defense_state = gu_system.export_defense_state()
	save_data.mobility_state = mobility.serialize()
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
	var anim_action: String = "kick" if step == 2 else "punch"
	var fx_action: String = "kick" if step == 2 else ("punch_2" if step == 1 else "punch")
	var power: float = 12.5 if step == 2 else (8.5 if step == 1 else 7.0)
	var reach: float = 112.0 if step == 2 else 84.0
	melee_combo_step = (step + 1) % 3
	melee_combo_timer = 1.0
	melee_cooldown = 0.34 if step == 2 else 0.24
	if is_instance_valid(player):
		player.apply_attack_lunge(player.facing, 11.0 if step == 2 else 6.0)
		player.action(anim_action, true)
	_apply_melee_hit(fx_action, power, reach)
	return fx_action

func _apply_melee_hit(fx_action: String, base_power: float, reach: float) -> void:
	var power: float = base_power
	if gu_system.has_buff("strength"):
		power *= 1.75
	var fx: AttackFx021 = AttackScript.new()
	actors_root.add_child(fx)
	fx.configure(player.position + player.facing * 32.0, player.facing, fx_action, gu_system.has_buff("strength"))
	var landed: bool = false
	for enemy in active_enemies:
		if not is_instance_valid(enemy) or enemy.state == "dead":
			continue
		var separation: Vector2 = enemy.position - player.position
		if separation.length() < reach and separation.normalized().dot(player.facing) > 0.28:
			enemy.take_hit(power)
			landed = true
	if landed:
		_shake_intensity = 6.0 if fx_action == "kick" else 3.5
		_shake_timer = SHAKE_DURATION

func perform_action(action_id: String) -> void:
	if dialog_open and action_id != "absorb":
		return
	match action_id:
		"punch", "kick":
			if save_data.cultivation.absorbing:
				_notice("Đang hấp thu nguyên thạch")
				return
			player.action(action_id)
			var power: float = 11.0 if action_id == "kick" else 7.0
			var reach: float = 108.0 if action_id == "kick" else 79.0
			_apply_melee_hit(action_id, power, reach)
		"interact": _interact()
		"absorb":
			if mobility.active():
				_notice("Không thể hấp thu nguyên thạch khi đang bay")
				return
			if save_data.cultivation.start_absorption(save_data.inventory):
				_notice("Đang hấp thu nguyên thạch — không thể tấn công/di chuyển")
			else:
				_notice("Cần Không Khiếu, nguyên thạch và chân nguyên chưa đầy")

func _interact() -> void:
	for pickup in active_pickups:
		if is_instance_valid(pickup) and player.position.distance_to(pickup.position) < 85.0:
			save_data.inventory.add(pickup.item_id, pickup.amount)
			save_data.collected["%s/%s" % [area.map_id, pickup.pickup_id]] = true
			save_data.pending_loot.erase("%s/%s" % [area.map_id, pickup.pickup_id])
			if scout_tracker.active():
				scout_tracker.refresh(self)
			_notice("Nhận %d %s" % [pickup.amount, pickup.label_name])
			active_pickups.erase(pickup)
			pickup.queue_free()
			save_now(false)
			return
	var closest: Npc021
	var nearest: float = 104.0
	for npc in active_npcs:
		if not is_instance_valid(npc):
			continue
		var dist: float = player.position.distance_to(npc.position)
		if dist < nearest:
			closest = npc
			nearest = dist
	if closest != null:
		closest.turn_to_player()
		_talk_to(closest.npc_info)
		return
	for building in area.buildings:
		var place: Vector2 = area.tile_world(Vector2i(int(building.get("x", 0)), int(building.get("y", 0))))
		if place.distance_to(player.position) < 130.0:
			var kind: String = str(building.get("interact", ""))
			if kind == "inn":
				hud.show_dialog(str(building.get("label", "Quán trọ")), ["Đèn lồng vẫn sáng, có thể thuê một gian phòng để nghỉ."], [{"id": "rest", "label": "Nghỉ trọ (2 nguyên thạch)"}])
			elif kind == "shop":
				hud.show_dialog(str(building.get("label", "Tiệm Cổ")), ["Quầy có thức ăn và nguyên liệu nuôi Cổ."], [{"id": "buy_herb", "label": "Mua 1 linh thảo (2 nguyên thạch)"}])
			elif kind in ["academy", "shrine", "craft", "tea", "watch", "cave", "deep_cave"]:
				var b_dialog: Dictionary = StoryQuestsScript.building_dialog(kind, building, save_data)
				hud.show_dialog(str(building.get("label", "Công trình")), b_dialog.get("lines", []), b_dialog.get("options", []))
			else:
				_notice("%s — chức năng nội thất sẽ chuyển ở bản sau" % str(building.get("label", "Công trình")))
			return
	_notice("Không có NPC hay vật phẩm ở gần")

func _talk_to(info: Dictionary) -> void:
	var name: String = str(info.get("name", "Tộc nhân"))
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
			options = [{"id": "buy_herb", "label": "Mua linh thảo (2 nguyên thạch)"}, {"id": "buy_gu_material", "label": "Mua Cổ liệu (3 nguyên thạch)"}, {"id": "buy_hoa_tien", "label": "Hỏa Tiễn Cổ (8 nguyên thạch)"}, {"id": "buy_thao_moc", "label": "Thảo Mộc Cổ (10 nguyên thạch)"}]
			if save_data.cultivation.rank >= 2:
				options.append({"id": "buy_kiem_don", "label": "Kiếm Độn Cổ · 18 nguyên thạch"})
				options.append({"id": "buy_canh_duc", "label": "Cánh Dực Cổ · 24 nguyên thạch"})
		"herbalist", "guard", "hunter", "cave":
			var dialog_data: Dictionary = StoryQuestsScript.npc_dialog(special, info, save_data)
			lines = dialog_data.get("lines", [])
			options = dialog_data.get("options", [])
		_:
			lines = ["%s nhìn quanh rồi chào khẽ." % name, "Gần đây rừng Thanh Mao có tiếng thú hú. Đừng đi sâu nếu chưa đủ sức."]
			options = [{"id": "rumor", "label": "Nghe tin"}, {"id": "close", "label": "Rời đi"}]
	hud.show_dialog(name, lines, options, info)

func apply_dialog_choice(action: String) -> void:
	match action:
		"awaken":
			# Idempotent transaction. A repeated UI click or old save must not
			# reset the essence ocean or duplicate the one-time unlock.
			if save_data.cultivation.awakened:
				_notice("Ngươi đã Khai Khiếu, không thể lặp lại nghi thức.")
				return
			save_data.cultivation.awaken()
			save_data.cultivation.aptitude = 44.0
			save_data.cultivation.rank = 1
			save_data.cultivation.stage = 0
			save_data.inventory.obtain_gu("nguyet_quang")
			save_data.inventory.obtain_gu("trinh_sat")
			save_data.inventory.obtain_gu("ngoc_bi")
			save_data.inventory.obtain_gu("cuong_luc")
			save_data.inventory.equip("nguyet_quang", 1, gu_system.database)
			save_data.inventory.equip("trinh_sat", 2, gu_system.database)
			save_data.quest_progress["khai_khieu"] = true
			_notice("Đại điển hoàn tất! Bính đẳng · 44%% nguyên hải · Nhất chuyển sơ giai")
			hud.show_aperture()
		"aperture": hud.show_aperture()
		"rest":
			if save_data.inventory.spend("nguyen_thach", 2):
				save_data.hp = save_data.max_hp
				save_data.cultivation.essence = save_data.cultivation.max_essence()
				_notice("Nghỉ ngơi hoàn tất")
			else:
				_notice("Không đủ nguyên thạch")
		"buy_herb":
			if save_data.inventory.spend("nguyen_thach", 2):
				save_data.inventory.add("linh_thao", 1)
				_notice("Đã mua linh thảo")
			else:
				_notice("Không đủ nguyên thạch")
		"buy_gu_material":
			if save_data.inventory.spend("nguyen_thach", 3):
				save_data.inventory.add("co_lieu", 1)
				_notice("Đã mua Cổ liệu")
			else:
				_notice("Không đủ nguyên thạch")
		"buy_hoa_tien":
			if not save_data.cultivation.awakened:
				_notice("Phải Khai Khiếu để luyện hóa Hỏa Tiễn Cổ")
			elif save_data.inventory.owned_gu.has("hoa_tien"):
				_notice("Đã sở hữu Hỏa Tiễn Cổ")
			elif save_data.inventory.spend("nguyen_thach", 8):
				save_data.inventory.obtain_gu("hoa_tien")
				save_data.inventory.equip("hoa_tien", 6, gu_system.database)
				_notice("Hỏa Tiễn Cổ đã gán phím 6 · ngắm chuột để bắn")
			else:
				_notice("Cần 8 nguyên thạch")
		"buy_thao_moc":
			if not save_data.cultivation.awakened:
				_notice("Phải Khai Khiếu để luyện hóa Thảo Mộc Cổ")
			elif save_data.inventory.owned_gu.has("thao_moc"):
				_notice("Đã sở hữu Thảo Mộc Cổ")
			elif save_data.inventory.spend("nguyen_thach", 10):
				save_data.inventory.obtain_gu("thao_moc")
				save_data.inventory.equip("thao_moc", 7, gu_system.database)
				_notice("Thảo Mộc Cổ đã gán phím 7 · hồi 22 sinh lực")
			else:
				_notice("Cần 10 nguyên thạch")
		"buy_kiem_don", "buy_canh_duc":
			var id: String = "kiem_don" if action == "buy_kiem_don" else "canh_duc"
			var price: int = 18 if id == "kiem_don" else 24
			if save_data.cultivation.rank < 2:
				_notice("Phải đạt Nhị chuyển mới có thể luyện hóa Cổ di chuyển này")
			elif save_data.inventory.owned_gu.has(id):
				_notice("Đã sở hữu Cổ này")
			elif save_data.inventory.spend("nguyen_thach", price):
				save_data.inventory.obtain_gu(id)
				save_data.inventory.equip(id, 4 if id == "kiem_don" else 5, gu_system.database)
				_notice("Nhận %s — đã gán vào ô %d" % [str(gu_system.database[id].get("name", id)), 4 if id == "kiem_don" else 5])
			else:
				_notice("Không đủ nguyên thạch")
		"rumor": _notice("Đầu mối: Suối Thanh Trúc và những phiến đá cổ có thể chứa tài nguyên.")
		"refine_stones":
			if save_data.inventory.count("co_lieu") >= 2 and save_data.inventory.count("linh_thao") >= 1:
				save_data.inventory.spend("co_lieu", 2)
				save_data.inventory.spend("linh_thao", 1)
				save_data.inventory.add("nguyen_thach", 4)
				_notice("Luyện thạch thành công: +4 nguyên thạch")
			else:
				_notice("Cần 2 Cổ liệu và 1 linh thảo để luyện nguyên thạch")
		"shrine_meditate":
			if save_data.inventory.spend("nguyen_thach", 1):
				save_data.cultivation.essence = save_data.cultivation.max_essence()
				if actors_root != null and is_instance_valid(player):
					GuSkillFxScript.spawn(actors_root, player.position, "heal_bloom")
				_notice("Tĩnh tâm Từ đường: chân nguyên hồi đầy")
			else:
				_notice("Cần 1 nguyên thạch")
		"outpost_rest", "outpost_heal":
			var healed: int = mini(save_data.max_hp - save_data.hp, 30)
			save_data.hp = mini(save_data.max_hp, save_data.hp + 30)
			if actors_root != null and is_instance_valid(player):
				GuSkillFxScript.spawn(actors_root, player.position, "heal_bloom")
				if healed > 0:
					_show_heal_feedback(player.position, healed)
			_notice("Nghỉ tại trạm: hồi %d sinh lực" % healed if healed > 0 else "Sinh lực đã đầy")
	save_now(false)

func use_gu(slot: int) -> void:
	if dialog_open:
		return
	var gu_id: String = save_data.inventory.loadout[slot] if slot >= 0 and slot <= 9 else ""
	var spec: Dictionary = gu_system.database.get(gu_id, {})
	var preview_effect: String = str(spec.get("effect_key", ""))
	if preview_effect in ["sword_flight", "wing_flight"]:
		if not area.allows_aerial():
			_notice("Trong Sơn Trại và nội thất không cho phép bay")
			return
		if mobility.active():
			if mobility.gu_id() == gu_id:
				var stopped: Dictionary = mobility.end("manual", area, player.position)
				player.position = stopped.get("landing", player.position)
				_notice("Đã chủ động thu hồi " + str(spec.get("name", "Cổ di chuyển")))
				save_now(false)
			else:
				_notice("Hai Cổ bay không thể bật cùng lúc. Hãy tắt Cổ đang dùng trước.")
			return
		if save_data.cultivation.absorbing:
			_notice("Không thể bay trong lúc đang hấp thu nguyên thạch")
			return
	var result: Dictionary = gu_system.activate(slot, save_data, elapsed)
	if result.is_empty():
		_notice(gu_system.last_error)
		return
	match str(result.get("effect", "")):
		"moon_projectile":
			_fire_moon()
			player.action("cast")
		"fire_projectile":
			_fire_flame()
			player.action("cast")
		"mark_and_detect":
			scout_tracker.begin(self, gu_system.scout_timer)
			GuSkillFxScript.spawn(actors_root, player.position, "scout_pulse")
			var count: int = scout_tracker.visible_markers(self).size()
			_notice("Trinh Sát: %d dấu hiệu hợp lệ trong khu vực (không xuyên vách)" % count)
		"speed_buff":
			GuSkillFxScript.spawn(actors_root, player.position + Vector2(0, -24), "speed_burst", player.facing)
			_notice("Ảnh Bộ: chạy nhanh hơn 2,6 giây, không xuyên vật cản")
		"sword_flight", "wing_flight":
			var effect: String = str(result.get("effect", ""))
			var data: Dictionary = gu_system.database.get(str(result.get("id", "")), {})
			if mobility.launch(effect, data, area, player.position):
				player.aim_lock = 0.0
				player.move_velocity = Vector2.ZERO
				GuSkillFxScript.spawn(actors_root, player.position + Vector2(0, -24), "sword_launch" if effect == "sword_flight" else "wing_launch", player.facing)
				_notice("Kiếm Độn: tốc độ bùng nổ" if effect == "sword_flight" else "Cánh Dực: bay linh hoạt, hao chân nguyên duy trì")
		"defense_buff":
			_was_shield_active = true
			GuSkillFxScript.spawn(actors_root, player.position + Vector2(0, -24), "jade_activate")
			_notice("Ngọc Bì: hộ thể 35 HP, duy trì 0,75 chân nguyên/giây")
		"defense_off":
			_was_shield_active = false
			GuSkillFxScript.spawn(actors_root, player.position + Vector2(0, -24), "jade_shatter")
			_notice("Ngọc Bì đã tắt; bắt đầu hồi chiêu")
		"strength_buff":
			GuSkillFxScript.spawn(actors_root, player.position + Vector2(0, -24), "strength_burst")
			_notice("Cường Lực: quyền cước được cường hóa")
		"heal":
			GuSkillFxScript.spawn(actors_root, player.position, "heal_bloom")
			_show_heal_feedback(player.position, 22)
			_notice("Thảo Mộc Cổ hồi 22 sinh lực")
	save_now(false)

func start_mobility_qa() -> void:
	# Testing session: changes only RAM, never writes the player's real save.
	if qa_mobility_session:
		_notice("Đang ở QA — thoát game rồi bấm F5 để về save thật")
		return
	hud.close_modal()
	if mobility.active():
		mobility.end("qa_reset", area, player.position)
	qa_mobility_session = true
	if not save_data.cultivation.awakened:
		save_data.cultivation.awaken()
	save_data.cultivation.rank = 2
	save_data.cultivation.stage = 0
	save_data.cultivation.essence = save_data.cultivation.max_essence()
	save_data.inventory.add("nguyen_thach", 80)
	for id in ["kiem_don", "canh_duc", "hoa_tien", "nguyet_quang"]:
		save_data.inventory.obtain_gu(id)
	for id in ["kiem_don", "canh_duc", "hoa_tien", "nguyet_quang"]:
		save_data.inventory.cooldown_until.erase(id)
	for pair in [["hoa_tien", 1], ["kiem_don", 4], ["canh_duc", 5], ["nguyet_quang", 2]]:
		save_data.inventory.equip(str(pair[0]), int(pair[1]), gu_system.database)
	_open_area("ngoai_trai", "start", true)
	_notice("QA KHÔNG LƯU · 1 Hỏa Tiễn · 4 Kiếm Độn · 5 Cánh Dực · thử bay qua suối")

func get_skill_direction() -> Vector2:
	# Mouse position is a world-space point already transformed through Camera2D.
	# Forced-mobile mode deliberately uses the facing direction until right-stick aiming is added.
	if hud != null and hud.touch_mode:
		return DirectionResolver0212.normalize_or(player.facing)
	return SkillAiming0212.from_target(player.global_position, get_global_mouse_position(), player.facing)

func _fire_moon() -> void:
	var flight: Vector2 = get_skill_direction()
	player.face_aim(flight)
	var moon: MoonProjectile021 = ProjectileScript.new()
	actors_root.add_child(moon)
	moon.configure(self, player.position + flight * 8.0, flight, 21.0)

func _fire_flame() -> void:
	var aim: Vector2 = get_skill_direction()
	player.face_aim(aim)
	var fire: FireProjectile0231 = FireProjectileScript.new()
	actors_root.add_child(fire)
	fire.configure(self, player.position + aim * 8.0, aim, 17.0)

func toggle_nurturing() -> void:
	if not save_data.cultivation.awakened:
		_notice("Cần Khai Khiếu trước")
		return
	save_data.cultivation.nurturing = not save_data.cultivation.nurturing
	_notice("Bắt đầu ôn dưỡng" if save_data.cultivation.nurturing else "Dừng ôn dưỡng")

func try_breakthrough() -> void:
	if save_data.cultivation.breakthrough(save_data.inventory):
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
		# Absorbing stone is interrupted only if damage reaches the body.
		if save_data.cultivation.absorbing:
			save_data.cultivation.absorbing = false
			save_data.cultivation.absorb_timer = 0.0
			_notice("Bị đánh gián đoạn hấp thu!")
		save_data.hp = maxi(0, save_data.hp - taken)
		player.hit()
		show_damage_feedback(player.position, float(taken), false)
	if save_data.hp == 0:
		save_data.hp = save_data.max_hp
		player.position = area.spawn_point()
		_notice("Thất bại — được đưa về trạm an toàn")
		save_now(false)

func apply_stun(seconds: float) -> void:
	stun_timer = maxf(stun_timer, seconds)

func get_active_boss() -> Enemy021:
	for enemy in active_enemies:
		if is_instance_valid(enemy) and enemy.is_boss() and enemy.state != "dead" and player.position.distance_to(enemy.position) < 650.0:
			return enemy
	return null

func show_damage_feedback(target: Vector2, power: float, boss: bool = false) -> void:
	var impact: DamageFeedback022 = DamageFeedbackScript.new()
	actors_root.add_child(impact)
	impact.configure(target, power, boss)

func _show_heal_feedback(target: Vector2, amount: int) -> void:
	if actors_root == null:
		return
	var popup: Label = Label.new()
	popup.text = "+%d HP" % amount
	popup.position = target + Vector2(-28.0, -52.0)
	popup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup.z_index = 16
	popup.add_theme_color_override("font_color", Color("7ef29d"))
	popup.add_theme_color_override("font_outline_color", Color("172527"))
	popup.add_theme_constant_override("outline_size", 4)
	popup.add_theme_font_size_override("font_size", 17)
	actors_root.add_child(popup)
	var tw: Tween = popup.create_tween()
	tw.set_parallel(true)
	tw.tween_property(popup, "position:y", popup.position.y - 22.0, 0.65)
	tw.tween_property(popup, "modulate:a", 0.0, 0.65)
	tw.chain().tween_callback(popup.queue_free)

func _on_enemy_defeated(enemy_id: String, at: Vector2) -> void:
	save_data.defeated["%s/%s" % [area.map_id, enemy_id]] = true
	# Record loot in the save before displaying actors. Never duplicate on reload.
	var boar_kill: bool = enemy_id.contains("_boar_")
	var materials: Array[String] = ["da_thu", "thit_rung"]
	if boar_kill:
		materials = ["thit_lon_rung", "da_lon_rung", "nanh_lon_rung"]
	_spawn_persistent_loot(enemy_id, "nguyen_thach", 12 if enemy_id.begins_with("boss") else 1, "Nguyên thạch", at)
	for index in range(materials.size()):
		var material_id: String = materials[index]
		var where: Vector2 = at + Vector2((index - 1) * 26, 10 + index * 3)
		var amount: int = 2 if enemy_id.begins_with("boss") else 1
		_spawn_persistent_loot(enemy_id, material_id, amount, str(material_id).replace("_", " "), where)
	if scout_tracker.active():
		scout_tracker.refresh(self)
	var quest_outcome: Dictionary = StoryQuestsScript.on_enemy_defeated(save_data, area.map_id, enemy_id, enemy_id.begins_with("boss_"))
	var reward_stones: int = int(quest_outcome.get("reward_stones", 0))
	if reward_stones > 0:
		save_data.inventory.add("nguyen_thach", reward_stones)
	var grant_gu: String = str(quest_outcome.get("grant_gu", ""))
	if grant_gu != "":
		save_data.inventory.obtain_gu(grant_gu)
		if not save_data.inventory.loadout.has(grant_gu):
			for slot_idx in range(1, 10):
				if save_data.inventory.loadout[slot_idx] == "":
					save_data.inventory.equip(grant_gu, slot_idx, gu_system.database)
					break
	var milestone: String = str(quest_outcome.get("milestone", ""))
	if milestone != "":
		if actors_root != null:
			GuSkillFxScript.spawn(actors_root, at, "heal_bloom")
		if hud != null:
			hud.show_message(milestone)
	else:
		_notice("Lợn rừng bị hạ — có thể nhặt thịt, da và nanh" if boar_kill else ("Đã hạ Bách Thú Vương!" if enemy_id.begins_with("boss") else "Dã lang đánh bại"))
	save_now(false)

func _spawn_persistent_loot(enemy_id: String, item_id: String, amount: int, label: String, where: Vector2) -> void:
	var id: String = "loot_%s_%s" % [enemy_id, item_id]
	var key: String = "%s/%s" % [area.map_id, id]
	if save_data.collected.has(key) or save_data.pending_loot.has(key):
		return
	var payload: Dictionary = {"id": id, "item_id": item_id, "amount": amount, "label": label, "x": where.x, "y": where.y}
	save_data.pending_loot[key] = payload
	var loot: Pickup021 = PickupScript.new()
	actors_root.add_child(loot)
	loot.configure(payload, where)
	active_pickups.append(loot)

func _notice(message: String) -> void:
	if toast_throttle <= 0.0 and hud != null:
		hud.show_message(message)
		toast_throttle = 0.40

