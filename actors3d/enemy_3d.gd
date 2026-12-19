extends CharacterBody3D
class_name Enemy3D

# Articulated 3D quadruped beast enemy with 4-leg trot/gallop procedural gait,
# overhead Label3D HP bar, pulsing 3D red telegraph ring, soft arena leash, and boss AI.

signal defeated(enemy_id: String, location: Vector3)

const RigBuilderScript: GDScript = preload("res://actors3d/rig_builder_3d.gd")

const GRAVITY: float = 24.0

var game
var area
var world
var revealed: bool = true
var spec: Dictionary = {}
var anchor: Vector3 = Vector3.ZERO
var arena_center: Vector3 = Vector3.ZERO
var arena_radius: float = 0.0

var hp: float = 20.0
var max_hp: float = 20.0
var speed: float = 5.2
var awareness: float = 15.0
var state: String = "patrol"
var facing: Vector3 = Vector3(0.0, 0.0, 1.0)
var attack_timer: float = 0.0
var telegraph: float = 0.0
var telegraph_total: float = 0.28
var patrol_phase: float = 0.0
var flinch_timer: float = 0.0
var hitstop_timer := 0.0
var stagger_timer := 0.0
var attack_anim_timer: float = 0.0
var anim_time: float = 0.0

var rig: Dictionary = {}
var visual_root: Node3D
var _body: Node3D
var _head: Node3D
var _tail: Node3D
var _leg_fl: Node3D
var _paw_fl: Node3D
var _leg_fr: Node3D
var _paw_fr: Node3D
var _leg_bl: Node3D
var _paw_bl: Node3D
var _leg_br: Node3D
var _paw_br: Node3D
var _shadow: MeshInstance3D
var _base_body_y: float = 0.56
var _beast_scale: float = 1.0

var hp_label: Label3D
var _telegraph_root: Node3D
var _telegraph_ring: MeshInstance3D
var _telegraph_disc: MeshInstance3D
var _telegraph_ring_mat: StandardMaterial3D
var _telegraph_disc_mat: StandardMaterial3D

var _move_vel: Vector3 = Vector3.ZERO
var _last_step_half: int = -1
var _mesh_nodes: Array[MeshInstance3D] = []

func initialize(data: Dictionary, world_ref: Node, main: Node) -> void:
	spec = data.duplicate(true)
	world = world_ref
	area = world_ref
	game = main
	anchor = _resolve_spawn_world(data, world_ref)
	position = anchor
	max_hp = float(data.get("hp", 20.0))
	hp = max_hp
	speed = 4.6 if is_boss() else (6.4 if is_elite() else 5.2)
	awareness = 22.0 if is_boss() else (18.0 if is_elite() else 15.0)
	_init_arena_leash(data, world_ref)

func _resolve_cell_world(cell: Vector2i, world_ref: Node) -> Vector3:
	var pos := Vector3(float(cell.x) * 2.0, 0.0, float(cell.y) * 2.0)
	if world_ref != null:
		if world_ref.has_method("tile_to_world"):
			pos = world_ref.tile_to_world(cell)
		elif world_ref.has_method("cell_to_world"):
			pos = world_ref.cell_to_world(cell)
		elif world_ref.has_method("tile_world"):
			var p: Variant = world_ref.tile_world(cell)
			if p is Vector3:
				pos = p
			elif p is Vector2:
				pos = Vector3(p.x, 0.0, p.y)
	pos.y = _sample_terrain_height(pos.x, pos.z)
	return pos

func _resolve_spawn_world(data: Dictionary, world_ref: Node) -> Vector3:
	if data.has("world_pos") and data["world_pos"] is Vector3:
		var wp: Vector3 = data["world_pos"]
		wp.y = _sample_terrain_height(wp.x, wp.z)
		return wp
	return _resolve_cell_world(Vector2i(int(data.get("x", 0)), int(data.get("y", 0))), world_ref)

func _init_arena_leash(data: Dictionary, world_ref: Node) -> void:
	arena_center = anchor
	arena_radius = float(data.get("arena_radius", 0.0))
	if arena_radius <= 0.0 and data.has("arena") and data["arena"] is Array:
		var ar: Array = data["arena"]
		if ar.size() >= 4:
			var p_min := _resolve_cell_world(Vector2i(int(ar[0]), int(ar[1])), world_ref)
			var p_max := _resolve_cell_world(Vector2i(int(ar[2]), int(ar[3])), world_ref)
			arena_center = (p_min + p_max) * 0.5
			arena_radius = maxf(6.0, Vector2(p_min.x, p_min.z).distance_to(Vector2(p_max.x, p_max.z)) * 0.55)
	elif arena_radius <= 0.0:
		arena_radius = 26.0 if is_boss() else 20.0

func _build_beast_rig() -> Dictionary:
	var animal_kind: String = str(spec.get("kind", "wolf"))
	_beast_scale = 1.65 if (is_boss() and not is_mini_boss()) else (1.42 if is_mini_boss() else (1.14 if is_elite() else 1.0))
	if animal_kind == "boar" or bool(spec.get("is_boar_boss", false)):
		return RigBuilderScript.build_boar_rig(is_boss(), _beast_scale)
	var variant: String = "wolf_king" if animal_kind == "boss" else ("wolf_crazy" if animal_kind in ["crazy_wolf", "frenzied_wolf"] else "wolf")
	return RigBuilderScript.build_wolf_rig(variant, _beast_scale)

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1

	rig = _build_beast_rig()
	visual_root = rig["visual_root"]
	add_child(visual_root)
	_body = rig["body"]
	_head = rig["head"]
	_tail = rig["tail"]
	_leg_fl = rig["leg_fl"]
	_paw_fl = rig["paw_fl"]
	_leg_fr = rig["leg_fr"]
	_paw_fr = rig["paw_fr"]
	_leg_bl = rig["leg_bl"]
	_paw_bl = rig["paw_bl"]
	_leg_br = rig["leg_br"]
	_paw_br = rig["paw_br"]
	_shadow = rig["shadow"]
	_base_body_y = _body.position.y
	_collect_meshes(visual_root)

	var col := CollisionShape3D.new()
	col.name = "BeastCollider"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45 * _beast_scale
	cap.height = 1.25 * _beast_scale
	col.shape = cap
	col.position = Vector3(0.0, 0.62 * _beast_scale, 0.0)
	add_child(col)

	_build_telegraph_ring(3.6 if is_boss() else 1.9)

	hp_label = Label3D.new()
	hp_label.name = "HpLabel"
	hp_label.position = Vector3(0.0, 1.15 * _beast_scale + 0.25, 0.0)
	hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hp_label.pixel_size = 0.0062
	hp_label.font_size = 34 if is_boss() else 28
	hp_label.outline_size = 8
	hp_label.modulate = Color(1.0, 0.72, 0.48) if is_boss() else Color(0.96, 0.94, 0.88)
	hp_label.outline_modulate = Color(0.06, 0.02, 0.02, 0.95)
	add_child(hp_label)
	_refresh_hp()

func _collect_meshes(node: Node) -> void:
	for child in node.get_children():
		if child is MeshInstance3D and child != _shadow:
			_mesh_nodes.append(child)
		_collect_meshes(child)

func _build_telegraph_ring(radius: float) -> void:
	_telegraph_root = Node3D.new()
	_telegraph_root.name = "TelegraphRing"
	_telegraph_root.position = Vector3(0.0, 0.06, 0.0)
	_telegraph_root.visible = false
	add_child(_telegraph_root)

	_telegraph_ring_mat = StandardMaterial3D.new()
	_telegraph_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_telegraph_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_telegraph_ring_mat.albedo_color = Color(1.0, 0.22, 0.16, 0.86)

	var torus := TorusMesh.new()
	torus.inner_radius = maxf(0.2, radius - 0.14)
	torus.outer_radius = radius
	torus.rings = 32
	torus.ring_segments = 12
	_telegraph_ring = MeshInstance3D.new()
	_telegraph_ring.mesh = torus
	_telegraph_ring.material_override = _telegraph_ring_mat
	_telegraph_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_telegraph_root.add_child(_telegraph_ring)

	_telegraph_disc_mat = StandardMaterial3D.new()
	_telegraph_disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_telegraph_disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_telegraph_disc_mat.albedo_color = Color(0.95, 0.16, 0.14, 0.20)

	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.015
	disc.radial_segments = 28
	_telegraph_disc = MeshInstance3D.new()
	_telegraph_disc.mesh = disc
	_telegraph_disc.material_override = _telegraph_disc_mat
	_telegraph_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_telegraph_root.add_child(_telegraph_disc)

func _update_telegraph_visual(active: bool, progress: float) -> void:
	if _telegraph_root == null:
		return
	_telegraph_root.visible = active
	if not active:
		return
	var pulse: float = 0.62 + 0.38 * sin(progress * PI * 4.0)
	_telegraph_ring.scale = Vector3.ONE * (0.92 + 0.10 * progress)
	_telegraph_ring_mat.albedo_color.a = 0.88 * pulse
	_telegraph_disc_mat.albedo_color.a = 0.22 * pulse

func reveal_from_scout(_seconds: float) -> void:
	revealed = true

func is_mini_boss() -> bool:
	return bool(spec.get("mini_boss", false)) and str(spec.get("kind", "wolf")) != "boss"

func is_boss() -> bool:
	return str(spec.get("kind", "wolf")) == "boss" or bool(spec.get("mini_boss", false))

func is_elite() -> bool:
	return str(spec.get("kind", "wolf")) in ["crazy_wolf", "frenzied_wolf"]

func display_title() -> String:
	var custom: String = str(spec.get("name", ""))
	if custom != "":
		return custom
	return "Bách Thú Vương" if is_boss() else ("Cuồng lang" if is_elite() else "Dã lang")

func _sample_terrain_height(x: float, z: float) -> float:
	if world != null and world.has_method("get_walkable_height"):
		return float(world.get_walkable_height(x, z))
	if world != null and world.has_method("get_terrain_height"):
		return float(world.get_terrain_height(x, z))
	return 0.0

func _is_point_walkable(x: float, z: float) -> bool:
	if world == null:
		return true
	if world.has_method("is_water_at") and bool(world.is_water_at(x, z)):
		return false
	if world.has_method("is_walkable_xz"):
		return bool(world.is_walkable_xz(x, z, "ground"))
	if world.has_method("is_walkable_world"):
		return bool(world.is_walkable_world(Vector3(x, global_position.y, z), "ground"))
	return true

func _is_outside_arena(margin: float = 1.5) -> bool:
	if arena_radius <= 0.0:
		return false
	var flat_pos := Vector2(global_position.x, global_position.z)
	var flat_center := Vector2(arena_center.x, arena_center.z)
	return flat_pos.distance_to(flat_center) > (arena_radius + margin)

func _is_player_dead() -> bool:
	if game == null:
		return true
	var sd: Variant = game.get("save_data")
	if sd != null and sd.get("hp") != null:
		return float(sd.hp) <= 0.0
	return false

func _normalize_xz(v: Vector3, fallback: Vector3 = Vector3(0.0, 0.0, 1.0)) -> Vector3:
	var flat := Vector3(v.x, 0.0, v.z)
	if flat.length_squared() < 0.0001:
		return fallback
	return flat.normalized()

func _slide_move_3d(target_vel: Vector3, accel: float, delta: float) -> float:
	_move_vel = _move_vel.move_toward(target_vel, accel * delta)
	var next_x: float = global_position.x + _move_vel.x * delta
	var next_z: float = global_position.z + _move_vel.z * delta
	if not _is_point_walkable(next_x, global_position.z):
		_move_vel.x = 0.0
	if not _is_point_walkable(global_position.x, next_z):
		_move_vel.z = 0.0
	velocity.x = _move_vel.x
	velocity.z = _move_vel.z
	var gy: float = _sample_terrain_height(global_position.x, global_position.z)
	if not is_on_floor() and global_position.y > gy + 0.02:
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0
	var before_xz := Vector2(global_position.x, global_position.z)
	move_and_slide()
	var post_gy: float = _sample_terrain_height(global_position.x, global_position.z)
	if global_position.y <= post_gy + 0.08 or (velocity.y <= 0.0 and global_position.y - post_gy < 0.35):
		global_position.y = post_gy
		velocity.y = maxf(0.0, velocity.y)
	var after_xz := Vector2(global_position.x, global_position.z)
	return after_xz.distance_to(before_xz) / maxf(delta, 0.0001)

func _update_hit_flash() -> void:
	var flash: bool = flinch_timer > 0.0 or (state == "windup" and int(telegraph * 12.0) % 2 == 0)
	var tint: Color = Color(1.45, 0.48, 0.42) if flash else Color.WHITE
	for mi in _mesh_nodes:
		var mat := mi.material_override as StandardMaterial3D
		if mat != null:
			if not mi.has_meta("base_albedo"):
				mi.set_meta("base_albedo", mat.albedo_color)
			var base_col: Color = mi.get_meta("base_albedo")
			mat.albedo_color = Color(clampf(base_col.r * tint.r, 0.0, 1.0), clampf(base_col.g * tint.g, 0.0, 1.0), clampf(base_col.b * tint.b, 0.0, 1.0), base_col.a)

func react_to_melee(direction: Vector3, action: String, stop: float) -> void:
	if state == "dead":
		return
	var heavy := action == "kick"
	hitstop_timer = stop
	stagger_timer = 0.24 if heavy else 0.13
	var impulse := 5.4 if heavy else (3.0 if action == "punch_2" else 2.0)
	if is_boss():
		stagger_timer *= 0.4
		impulse *= 0.22
	elif heavy and state == "windup":
		state = "chase"
		telegraph = 0.0
		attack_timer = maxf(attack_timer, 0.55)
		_update_telegraph_visual(false, 0.0)
	flinch_timer = stagger_timer
	_move_vel = direction * impulse

func _tick_melee_reaction(delta: float) -> bool:
	if hitstop_timer > 0.0:
		hitstop_timer = maxf(0.0, hitstop_timer - delta)
		return true
	if stagger_timer <= 0.0:
		return false
	stagger_timer = maxf(0.0, stagger_timer - delta)
	flinch_timer = maxf(0.0, flinch_timer - delta)
	_update_hit_flash()
	_slide_move_3d(Vector3.ZERO, 22.0, delta)
	_animate_beast(delta, "hit", 0.0)
	return true

func _physics_process(delta: float) -> void:
	if game == null or game.get("player") == null or state == "dead":
		return
	if _tick_melee_reaction(delta):
		return
	var player_node := game.player as Node3D
	if player_node == null:
		return
	var diff: Vector3 = player_node.global_position - global_position
	var distance: float = diff.length()
	var xz_dist: float = Vector2(diff.x, diff.z).length()
	if distance > 62.0:
		return

	attack_timer = maxf(0.0, attack_timer - delta)
	attack_anim_timer = maxf(0.0, attack_anim_timer - delta)
	if flinch_timer > 0.0:
		flinch_timer = maxf(0.0, flinch_timer - delta)
		_update_hit_flash()
		_update_telegraph_visual(false, 0.0)
		_move_vel = Vector3.ZERO
		_animate_beast(delta, "hit", 0.0)
		return

	_update_hit_flash()

	if state == "windup":
		_move_vel = _move_vel.move_toward(Vector3.ZERO, 24.0 * delta)
		facing = _normalize_xz(player_node.global_position - global_position, facing)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(facing.x, facing.z), minf(1.0, delta * 14.0))
		telegraph -= delta
		var progress: float = clampf(1.0 - telegraph / maxf(telegraph_total, 0.01), 0.0, 1.0)
		_update_telegraph_visual(true, progress)
		_animate_beast(delta, "attack", 0.0)
		if telegraph <= 0.0:
			_update_telegraph_visual(false, 0.0)
			_perform_attack(distance)
			attack_anim_timer = 0.28
			state = "chase"
		return

	_update_telegraph_visual(false, 0.0)

	if state == "patrol" and distance < awareness and not _is_outside_arena(1.5) and not _is_player_dead():
		state = "chase"
	if state == "chase" and (distance > awareness * 2.3 or _is_player_dead() or _is_outside_arena(2.5)):
		state = "return"
	if state == "return" and Vector2(global_position.x, global_position.z).distance_to(Vector2(anchor.x, anchor.z)) < 1.4:
		state = "patrol"

	var melee_range: float = 3.4 if is_boss() else 2.15
	var player_airborne: bool = false
	if game.get("mobility") != null and game.mobility.has_method("is_airborne"):
		player_airborne = bool(game.mobility.is_airborne())
	elif player_node.has_method("get_air_height"):
		player_airborne = float(player_node.call("get_air_height")) > 0.8
	var can_windup: bool = distance < melee_range
	if is_boss() and player_airborne:
		can_windup = xz_dist < 5.5 and absf(diff.y) < 6.8
	if state == "chase" and can_windup and attack_timer <= 0.0:
		_move_vel = Vector3.ZERO
		facing = _normalize_xz(player_node.global_position - global_position, facing)
		state = "windup"
		telegraph_total = 0.44 if is_boss() else 0.26
		telegraph = telegraph_total
		return

	var target: Vector3 = player_node.global_position if state == "chase" else anchor
	if state == "patrol":
		patrol_phase += delta
		if patrol_phase < 2.2:
			_move_vel = _move_vel.move_toward(Vector3.ZERO, 16.0 * delta)
			_slide_move_3d(Vector3.ZERO, 16.0, delta)
			_animate_beast(delta, "idle", 0.0)
			return
		if patrol_phase > 5.2:
			patrol_phase = 0.0
		target = anchor + Vector3(cos(patrol_phase * 2.2), 0.0, sin(patrol_phase * 2.2)) * 3.8

	var desired_dir: Vector3 = _normalize_xz(target - global_position, facing)
	facing = _normalize_xz(facing.lerp(desired_dir, minf(1.0, delta * 10.0)), facing)
	visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(facing.x, facing.z), minf(1.0, delta * 12.0))

	var enraged_mul: float = 1.45 if is_boss() and hp < max_hp * 0.35 else 1.0
	var target_speed: float = speed * enraged_mul * (1.0 if state == "chase" else 0.58)
	var accel: float = 28.0 if state == "chase" else 16.0
	var actual_speed: float = _slide_move_3d(facing * target_speed, accel, delta)

	if attack_anim_timer > 0.0:
		_animate_beast(delta, "attack", 0.0)
	elif actual_speed > 0.35:
		var anim_mode: String = "run" if state == "chase" else "walk"
		_animate_beast(delta, anim_mode, actual_speed / maxf(target_speed, 0.1))
	else:
		_animate_beast(delta, "idle", 0.0)
	if hp_label != null:
		hp_label.visible = _should_show_hp_label()

func _perform_attack(distance: float) -> void:
	var enraged: float = 1.45 if is_boss() and hp < max_hp * 0.35 else 1.0
	attack_timer = (2.1 if is_boss() else 1.35) / enraged
	if not is_boss():
		if distance < 2.65 and game.has_method("damage_player"):
			game.damage_player(7 if is_elite() else 5)
		return
	var p_pos: Vector3 = (game.player as Node3D).global_position
	var diff: Vector3 = p_pos - global_position
	var xz_dist: float = Vector2(diff.x, diff.z).length()
	var choice: int = 2 if diff.y > 2.5 else randi_range(0, 2)
	if choice == 0 and distance < 4.2:
		if game.has_method("damage_player"):
			game.damage_player(15)
	elif choice == 1:
		var towards: Vector3 = _normalize_xz(p_pos - global_position, facing)
		var landing: Vector3 = global_position + towards * 5.2
		if _is_point_walkable(landing.x, landing.z):
			landing.y = _sample_terrain_height(landing.x, landing.z)
			global_position = landing
		if global_position.distance_to(p_pos) < 3.6:
			if game.has_method("damage_player"):
				game.damage_player(12)
			if game.has_method("apply_stun"):
				game.apply_stun(0.6)
	elif choice == 2 and xz_dist < 7.6 and absf(diff.y) < 7.2:
		if game.has_method("damage_player"):
			game.damage_player(10, "both")

func take_hit(damage: float) -> void:
	if state == "dead":
		return
	hp = maxf(0.0, hp - damage)
	flinch_timer = 0.18
	_update_hit_flash()
	if game != null and game.has_method("show_damage_feedback"):
		game.show_damage_feedback(global_position, damage, is_boss())
	_refresh_hp()
	if hp <= 0.0:
		state = "dead"
		_update_telegraph_visual(false, 0.0)
		defeated.emit(str(spec.get("id", "unknown")), global_position)
		_play_death_sequence()

func _play_death_sequence() -> void:
	set_physics_process(false)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(visual_root, "rotation:z", PI * 0.48, 0.34)
	tw.tween_property(visual_root, "position:y", -0.18, 0.34)
	tw.tween_property(visual_root, "scale", Vector3.ONE * (_beast_scale * 0.15), 0.72).set_delay(0.22)
	tw.chain().tween_callback(queue_free)

func _animate_beast(delta: float, anim_state: String, speed_ratio: float) -> void:
	var blend: float = minf(1.0, delta * 18.0)
	var body_y: float = _base_body_y
	var body_rot := Vector3.ZERO
	var head_rot := Vector3.ZERO
	var tail_rot := Vector3.ZERO
	var fl_rot := Vector3.ZERO
	var p_fl_rot := Vector3.ZERO
	var fr_rot := Vector3.ZERO
	var p_fr_rot := Vector3.ZERO
	var bl_rot := Vector3.ZERO
	var p_bl_rot := Vector3.ZERO
	var br_rot := Vector3.ZERO
	var p_br_rot := Vector3.ZERO

	if anim_state in ["run", "charge"]:
		var freq: float = (16.5 if anim_state == "charge" else 13.5) * clampf(speed_ratio, 0.70, 1.45)
		anim_time += delta * freq
		var s: float = sin(anim_time)
		var c: float = cos(anim_time)
		# Bounding quadruped gallop: forelegs & hindlegs sweep opposite + body pitch heave
		fl_rot.x = -s * 0.72
		fr_rot.x = -sin(anim_time + 0.32) * 0.72
		bl_rot.x = s * 0.74
		br_rot.x = sin(anim_time + 0.32) * 0.74
		p_fl_rot.x = clampf(0.16 + c * 0.55, 0.0, 0.90)
		p_fr_rot.x = clampf(0.16 + cos(anim_time + 0.32) * 0.55, 0.0, 0.90)
		p_bl_rot.x = clampf(0.18 - c * 0.55, 0.0, 0.90)
		p_br_rot.x = clampf(0.18 - cos(anim_time + 0.32) * 0.55, 0.0, 0.90)
		body_y = _base_body_y + absf(s) * 0.11
		body_rot.x = c * 0.22
		head_rot.x = -c * 0.14
		tail_rot = Vector3(0.28 + s * 0.20, sin(anim_time * 0.5) * 0.18, 0.0)
		_check_beast_dust(anim_state == "charge")
	elif anim_state == "walk":
		anim_time += delta * 7.8 * clampf(speed_ratio, 0.65, 1.30)
		var s_w: float = sin(anim_time)
		var c_w: float = cos(anim_time)
		# Diagonal trot gait: FL+BR vs FR+BL
		fl_rot.x = -s_w * 0.46
		br_rot.x = -s_w * 0.46
		fr_rot.x = s_w * 0.46
		bl_rot.x = s_w * 0.46
		p_fl_rot.x = clampf(0.12 + maxf(0.0, -c_w) * 0.45, 0.0, 0.68)
		p_br_rot.x = clampf(0.12 + maxf(0.0, -c_w) * 0.45, 0.0, 0.68)
		p_fr_rot.x = clampf(0.12 + maxf(0.0, c_w) * 0.45, 0.0, 0.68)
		p_bl_rot.x = clampf(0.12 + maxf(0.0, c_w) * 0.45, 0.0, 0.68)
		body_y = _base_body_y + absf(s_w) * 0.04
		body_rot.x = c_w * 0.06
		tail_rot = Vector3(0.10, sin(anim_time * 0.8) * 0.14, 0.0)
		_last_step_half = -1
	elif anim_state == "attack":
		anim_time += delta * 12.0
		body_rot.x = 0.24
		head_rot.x = 0.28
		fl_rot = Vector3(-0.78, 0.0, 0.12)
		fr_rot = Vector3(-0.78, 0.0, -0.12)
		p_fl_rot.x = 0.45
		p_fr_rot.x = 0.45
		bl_rot.x = 0.28
		br_rot.x = 0.28
		_last_step_half = -1
	elif anim_state == "hit":
		body_rot.x = -0.26
		head_rot.x = -0.24
		fl_rot.x = 0.24
		fr_rot.x = 0.24
		_last_step_half = -1
	else:
		anim_time += delta * 2.5
		var br: float = sin(anim_time)
		body_y = _base_body_y + br * 0.015
		head_rot.x = br * 0.05
		tail_rot = Vector3(0.0, sin(anim_time * 1.4) * 0.16, 0.0)
		_last_step_half = -1

	_body.position.y = lerpf(_body.position.y, body_y, blend)
	_body.rotation = _body.rotation.lerp(body_rot, blend)
	_head.rotation = _head.rotation.lerp(head_rot, blend)
	_tail.rotation = _tail.rotation.lerp(tail_rot, blend)
	_leg_fl.rotation = _leg_fl.rotation.lerp(fl_rot, blend)
	_paw_fl.rotation = _paw_fl.rotation.lerp(p_fl_rot, blend)
	_leg_fr.rotation = _leg_fr.rotation.lerp(fr_rot, blend)
	_paw_fr.rotation = _paw_fr.rotation.lerp(p_fr_rot, blend)
	_leg_bl.rotation = _leg_bl.rotation.lerp(bl_rot, blend)
	_paw_bl.rotation = _paw_bl.rotation.lerp(p_bl_rot, blend)
	_leg_br.rotation = _leg_br.rotation.lerp(br_rot, blend)
	_paw_br.rotation = _paw_br.rotation.lerp(p_br_rot, blend)

func _check_beast_dust(is_charge: bool) -> void:
	var step_half: int = int(floor(anim_time / PI))
	if step_half == _last_step_half:
		return
	_last_step_half = step_half
	var puff_scale: float = (1.25 if is_charge else 0.95) * _beast_scale
	if world != null and world.has_method("spawn_dust"):
		world.spawn_dust(global_position, puff_scale)
		return
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var puff := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.18 * puff_scale
	sphere.height = 0.24 * puff_scale
	sphere.radial_segments = 8
	sphere.rings = 4
	puff.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.76, 0.72, 0.62, 0.40)
	mat.roughness = 1.0
	puff.material_override = mat
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_node.add_child(puff)
	puff.global_position = global_position + Vector3(0.0, 0.10, 0.0) - facing * (0.35 * _beast_scale)
	var tw := puff.create_tween()
	tw.set_parallel(true)
	tw.tween_property(puff, "scale", Vector3.ONE * 2.0, 0.30)
	tw.tween_property(puff, "position:y", puff.position.y + 0.25, 0.30)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.30)
	tw.chain().tween_callback(puff.queue_free)

func _should_show_hp_label() -> bool:
	if is_boss():
		return false
	if state in ["patrol", "forage"] and hp >= max_hp:
		return false
	return state != "dead"

func _refresh_hp() -> void:
	if hp_label == null:
		return
	var ratio: float = clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
	var filled: int = roundi(ratio * 8.0)
	var bar: String = ""
	for i in range(8):
		bar += "█" if i < filled else "░"
	hp_label.text = "%s\n[%s] %d/%d" % [display_title(), bar, int(hp), int(max_hp)]
	hp_label.visible = _should_show_hp_label()
