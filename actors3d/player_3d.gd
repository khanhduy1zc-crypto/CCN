extends CharacterBody3D
class_name Player3D

# Articulated 3D player character with 360-degree aim, momentum physics,
# terrain/water rules, bone-wing & flying-sword mobility, and procedural combat animations.

const RigBuilderScript: GDScript = preload("res://actors3d/rig_builder_3d.gd")

const ACCEL: float = 38.0
const DECEL: float = 45.0
const WALK_SPEED: float = 5.4
const RUN_SPEED: float = 8.4
const GRAVITY: float = 24.0
const BASE_HIPS_Y: float = 0.82

var game
var area
var world
var facing: Vector3 = Vector3(0.0, 0.0, 1.0)
var move_facing: Vector3 = Vector3(0.0, 0.0, 1.0)
var aim_facing: Vector3 = Vector3(0.0, 0.0, 1.0)
var aim_lock: float = 0.0
var move_input: Vector2 = Vector2.ZERO
var running: bool = false
var mouse_aim_enabled: bool = true

var active_action: String = ""
var action_timer: float = 0.0
var action_duration: float = 0.38
var hurt_timer: float = 0.0
var anim_time: float = 0.0

var rig: Dictionary = {}
var visual_root: Node3D
var _hips: Node3D
var _torso: Node3D
var _head: Node3D
var _hair_tail: Node3D
var _arm_l: Node3D
var _forearm_l: Node3D
var _arm_r: Node3D
var _forearm_r: Node3D
var _leg_l: Node3D
var _shin_l: Node3D
var _leg_r: Node3D
var _shin_r: Node3D
var _wing_mount: Node3D
var _wing_l: Node3D
var _wing_r: Node3D
var _sword_mount: Node3D
var _shadow: MeshInstance3D

var _horizontal_vel: Vector3 = Vector3.ZERO
var _hover_altitude: float = 0.0
var _lunge_vel: Vector3 = Vector3.ZERO
var _lunge_timer: float = 0.0
var _last_step_half: int = -1
var _mesh_nodes: Array[MeshInstance3D] = []

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	var col := CollisionShape3D.new()
	col.name = "BodyCollider"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.65
	col.shape = cap
	col.position = Vector3(0.0, 0.825, 0.0)
	add_child(col)

	rig = RigBuilderScript.build_humanoid_rig()
	visual_root = rig["visual_root"]
	add_child(visual_root)
	_hips = rig["hips"]
	_torso = rig["torso"]
	_head = rig["head"]
	_hair_tail = rig["hair_tail"]
	_arm_l = rig["arm_l"]
	_forearm_l = rig["forearm_l"]
	_arm_r = rig["arm_r"]
	_forearm_r = rig["forearm_r"]
	_leg_l = rig["leg_l"]
	_shin_l = rig["shin_l"]
	_leg_r = rig["leg_r"]
	_shin_r = rig["shin_r"]
	_wing_mount = rig["wing_mount"]
	_wing_l = rig["wing_l"]
	_wing_r = rig["wing_r"]
	_sword_mount = rig["sword_mount"]
	_shadow = rig["shadow"]
	_build_aim_chevron()
	_collect_meshes(visual_root)

func _build_aim_chevron() -> void:
	var chevron := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.32, 0.42, 0.06)
	chevron.mesh = prism
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.55, 0.96, 0.86, 0.72)
	chevron.material_override = mat
	chevron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chevron.position = Vector3(0.0, 0.08, 0.95)
	chevron.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	visual_root.add_child(chevron)

func _collect_meshes(node: Node) -> void:
	for child in node.get_children():
		if child is MeshInstance3D and child != _shadow:
			_mesh_nodes.append(child)
		_collect_meshes(child)

func _normalize_xz(v: Vector3, fallback: Vector3 = Vector3(0.0, 0.0, 1.0)) -> Vector3:
	var flat := Vector3(v.x, 0.0, v.z)
	if flat.length_squared() < 0.0001:
		return fallback
	return flat.normalized()

func _sample_terrain_height(x: float, z: float) -> float:
	if world != null and world.has_method("get_walkable_height"):
		return float(world.get_walkable_height(x, z))
	if world != null and world.has_method("get_terrain_height"):
		return float(world.get_terrain_height(x, z))
	return 0.0

func _is_ground_blocked(x: float, z: float) -> bool:
	if world == null:
		return false
	if world.has_method("is_water_at") and bool(world.is_water_at(x, z)):
		return true
	if world.has_method("is_walkable_xz") and not bool(world.is_walkable_xz(x, z, "ground")):
		return true
	if world.has_method("is_walkable_world"):
		var test_pos := Vector3(x, global_position.y, z)
		if not bool(world.is_walkable_world(test_pos, "ground")):
			return true
	return false

func _travel_mode() -> String:
	if game != null and game.get("mobility") != null and game.mobility.active():
		return str(game.mobility.mode)
	return "ground"

func _is_input_locked() -> bool:
	if game == null:
		return false
	var sd: Variant = game.get("save_data")
	if sd != null and sd.get("cultivation") != null and bool(sd.cultivation.absorbing):
		return true
	if game.has_method("is_dialog_open") and bool(game.is_dialog_open()):
		return true
	return false

func _physics_process(delta: float) -> void:
	if action_timer > 0.0:
		action_timer = maxf(0.0, action_timer - delta)
		if action_timer <= 0.0:
			active_action = ""
	aim_lock = maxf(0.0, aim_lock - delta)
	if hurt_timer > 0.0:
		hurt_timer = maxf(0.0, hurt_timer - delta)
	_update_hurt_tint()

	if _is_input_locked():
		move_input = Vector2.ZERO

	var raw_input := Vector3(move_input.x, 0.0, move_input.y)
	var input_dir: Vector3 = raw_input.normalized() if raw_input.length_squared() > 1.0 else raw_input
	var has_move_input: bool = input_dir.length_squared() > 0.015
	if has_move_input:
		move_facing = input_dir.normalized()

	var directional_cast: bool = action_timer > 0.0 and active_action == "cast"
	if aim_lock > 0.0:
		facing = aim_facing
	elif mouse_aim_enabled and (game == null or not game.has_method("is_dialog_open") or not game.is_dialog_open()):
		facing = aim_facing
	elif directional_cast:
		facing = aim_facing
	elif has_move_input:
		facing = move_facing
	facing = _normalize_xz(facing)

	var mode: String = _travel_mode()
	var target_speed: float = RUN_SPEED if running else WALK_SPEED
	if game != null and game.get("gu_system") != null and game.gu_system.has_buff("speed"):
		target_speed *= 1.65
	if mode != "ground" and game != null and game.get("mobility") != null:
		var mob_speed: float = float(game.mobility.speed())
		target_speed = mob_speed / 24.0 if mob_speed > 30.0 else mob_speed

	var rate: float = ACCEL if has_move_input else DECEL
	_horizontal_vel = _horizontal_vel.move_toward(input_dir * target_speed, rate * delta)

	if _lunge_timer > 0.0:
		_lunge_timer = maxf(0.0, _lunge_timer - delta)
	else:
		_lunge_vel = Vector3.ZERO

	var desired_horiz: Vector3 = _horizontal_vel + _lunge_vel
	if mode == "ground" and world != null:
		var next_x: float = global_position.x + desired_horiz.x * delta
		if _is_ground_blocked(next_x, global_position.z):
			desired_horiz.x = 0.0
			_horizontal_vel.x = 0.0
		var next_z: float = global_position.z + desired_horiz.z * delta
		if _is_ground_blocked(global_position.x, next_z):
			desired_horiz.z = 0.0
			_horizontal_vel.z = 0.0

	velocity.x = desired_horiz.x
	velocity.z = desired_horiz.z

	var ground_y: float = _sample_terrain_height(global_position.x, global_position.z)
	if mode != "ground":
		var raw_alt: float = float(game.mobility.altitude) if (game != null and game.get("mobility") != null) else 1.8
		var target_alt: float = raw_alt * 0.055 if raw_alt > 6.0 else raw_alt
		target_alt = maxf(target_alt, 1.35 if mode == "sword" else 1.65)
		_hover_altitude = move_toward(_hover_altitude, target_alt, 6.5 * delta)
		velocity.y = ((ground_y + _hover_altitude) - global_position.y) * 10.0
	else:
		_hover_altitude = move_toward(_hover_altitude, 0.0, 12.0 * delta)
		if not is_on_floor() and global_position.y > ground_y + 0.02:
			velocity.y -= GRAVITY * delta
		else:
			velocity.y = 0.0

	var before_xz := Vector2(global_position.x, global_position.z)
	move_and_slide()

	var post_ground_y: float = _sample_terrain_height(global_position.x, global_position.z)
	if mode == "ground":
		if global_position.y <= post_ground_y + 0.08 or (velocity.y <= 0.0 and global_position.y - post_ground_y < 0.35):
			global_position.y = post_ground_y
			velocity.y = maxf(0.0, velocity.y)
	else:
		if global_position.y < post_ground_y + 0.45:
			global_position.y = post_ground_y + 0.45

	var after_xz := Vector2(global_position.x, global_position.z)
	var actual_speed: float = after_xz.distance_to(before_xz) / maxf(delta, 0.0001)
	var actually_moved: bool = (has_move_input or _horizontal_vel.length_squared() > 0.25) and actual_speed > 0.35

	var target_yaw: float = atan2(facing.x, facing.z)
	visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, minf(1.0, delta * 18.0))

	var anim_state: String = "walk" if actually_moved else "idle"
	if anim_state == "walk" and running:
		anim_state = "run"
	match mode:
		"sword":
			anim_state = "ride_move" if actually_moved else "ride_idle"
		"wings":
			anim_state = "fly_move" if actually_moved else "fly_idle"

	if action_timer > 0.0 and mode == "ground":
		anim_state = active_action
	elif hurt_timer > 0.0:
		anim_state = "hit"

	_wing_mount.visible = (mode == "wings")
	_sword_mount.visible = (mode == "sword")

	var air_height: float = maxf(0.0, global_position.y - post_ground_y)
	if _shadow != null:
		_shadow.position.y = -air_height + 0.03
		var alt_ratio: float = clampf(air_height / 3.5, 0.0, 0.45)
		_shadow.scale = Vector3(0.44 * (1.0 - alt_ratio), 1.0, 0.44 * (1.0 - alt_ratio))

	var ref_speed: float = RUN_SPEED if running else WALK_SPEED
	_animate_procedural(delta, anim_state, actual_speed / maxf(ref_speed, 0.1), mode, actually_moved)

func _update_hurt_tint() -> void:
	if _mesh_nodes.is_empty():
		return
	var flash: bool = hurt_timer > 0.0 and int(hurt_timer * 20.0) % 2 == 0
	var tint: Color = Color(1.4, 0.5, 0.45) if flash else Color.WHITE
	for mi in _mesh_nodes:
		var mat := mi.material_override as StandardMaterial3D
		if mat != null:
			if not mi.has_meta("base_albedo"):
				mi.set_meta("base_albedo", mat.albedo_color)
			var base_col: Color = mi.get_meta("base_albedo")
			mat.albedo_color = Color(clampf(base_col.r * tint.r, 0.0, 1.0), clampf(base_col.g * tint.g, 0.0, 1.0), clampf(base_col.b * tint.b, 0.0, 1.0), base_col.a)

func _animate_procedural(delta: float, state: String, speed_ratio: float, mode: String, actually_moved: bool) -> void:
	var blend: float = minf(1.0, delta * 18.0)
	var fast_blend: float = minf(1.0, delta * 28.0)

	var hips_y: float = BASE_HIPS_Y
	var hips_rot := Vector3.ZERO
	var torso_rot := Vector3.ZERO
	var head_rot := Vector3.ZERO
	var hair_rot := Vector3.ZERO
	var arm_l_rot := Vector3(0.0, 0.0, 0.08)
	var forearm_l_rot := Vector3(-0.18, 0.0, 0.0)
	var arm_r_rot := Vector3(0.0, 0.0, -0.08)
	var forearm_r_rot := Vector3(-0.18, 0.0, 0.0)
	var leg_l_rot := Vector3.ZERO
	var shin_l_rot := Vector3.ZERO
	var leg_r_rot := Vector3.ZERO
	var shin_r_rot := Vector3.ZERO
	var wing_l_rot := Vector3.ZERO
	var wing_r_rot := Vector3.ZERO
	var sword_y: float = 0.06
	var sword_rot := Vector3.ZERO

	if state in ["walk", "run"]:
		var is_run: bool = (state == "run")
		var freq: float = (13.0 if is_run else 8.4) * clampf(speed_ratio, 0.65, 1.35)
		anim_time += delta * freq
		var s: float = sin(anim_time)
		var c: float = cos(anim_time)
		var stride_amp: float = 0.68 if is_run else 0.46
		leg_l_rot.x = -s * stride_amp
		leg_r_rot.x = s * stride_amp
		shin_l_rot.x = clampf(0.18 + (c * 0.48 + 0.35) if s < 0.0 else 0.14 - s * 0.10, 0.05, 1.05) if is_run else clampf(0.12 + maxf(0.0, -c) * 0.45, 0.05, 0.72)
		shin_r_rot.x = clampf(0.18 + (-c * 0.48 + 0.35) if s > 0.0 else 0.14 + s * 0.10, 0.05, 1.05) if is_run else clampf(0.12 + maxf(0.0, c) * 0.45, 0.05, 0.72)
		var arm_amp: float = 0.64 if is_run else 0.40
		arm_l_rot = Vector3(s * arm_amp, 0.0, 0.10)
		arm_r_rot = Vector3(-s * arm_amp, 0.0, -0.10)
		forearm_l_rot.x = -0.78 if is_run else -0.32
		forearm_r_rot.x = -0.78 if is_run else -0.32
		hips_y = BASE_HIPS_Y + absf(sin(anim_time)) * (0.065 if is_run else 0.032)
		torso_rot.x = 0.22 if is_run else 0.07
		torso_rot.y = s * (0.14 if is_run else 0.07)
		hair_rot.x = (0.35 if is_run else 0.16) + sin(anim_time * 2.0) * 0.08
		_check_footstep_dust(is_run)
	elif state == "punch":
		anim_time += delta * 14.0
		var p: float = 1.0 - clampf(action_timer / maxf(action_duration, 0.01), 0.0, 1.0)
		var snap: float = sin(clampf(p * 1.35, 0.0, 1.0) * PI * 0.5)
		torso_rot = Vector3(0.16, -0.58 * snap, 0.0)
		hips_rot = Vector3(0.0, -0.22 * snap, 0.0)
		arm_l_rot = Vector3(-1.48 * snap, -0.15, 0.12)
		forearm_l_rot = Vector3(-0.10, 0.0, 0.0)
		arm_r_rot = Vector3(-0.72, 0.18, -0.18)
		forearm_r_rot = Vector3(-1.52, 0.0, 0.0)
		leg_l_rot = Vector3(-0.22, 0.0, 0.05)
		shin_l_rot = Vector3(0.32, 0.0, 0.0)
		leg_r_rot = Vector3(0.28, 0.0, -0.05)
		shin_r_rot = Vector3(0.24, 0.0, 0.0)
		blend = fast_blend
		_last_step_half = -1
	elif state == "punch_2":
		anim_time += delta * 14.0
		var p2: float = 1.0 - clampf(action_timer / maxf(action_duration, 0.01), 0.0, 1.0)
		var snap2: float = sin(clampf(p2 * 1.35, 0.0, 1.0) * PI * 0.5)
		torso_rot = Vector3(0.18, 0.64 * snap2, 0.0)
		hips_rot = Vector3(0.0, 0.25 * snap2, 0.0)
		arm_r_rot = Vector3(-1.54 * snap2, 0.16, -0.10)
		forearm_r_rot = Vector3(-0.08, 0.0, 0.0)
		arm_l_rot = Vector3(-0.58, -0.18, 0.16)
		forearm_l_rot = Vector3(-1.48, 0.0, 0.0)
		leg_r_rot = Vector3(-0.24, 0.0, -0.05)
		shin_r_rot = Vector3(0.30, 0.0, 0.0)
		leg_l_rot = Vector3(0.30, 0.0, 0.05)
		shin_l_rot = Vector3(0.22, 0.0, 0.0)
		blend = fast_blend
		_last_step_half = -1
	elif state == "kick":
		anim_time += delta * 14.0
		var pk: float = 1.0 - clampf(action_timer / maxf(action_duration, 0.01), 0.0, 1.0)
		var arc: float = sin(clampf(pk * 1.15, 0.0, 1.0) * PI)
		hips_y = BASE_HIPS_Y + 0.06 * arc
		hips_rot = Vector3(-0.10 * arc, 0.42 * arc, -0.14 * arc)
		torso_rot = Vector3(-0.22 * arc, 0.52 * arc, 0.18 * arc)
		leg_r_rot = Vector3(-1.62 * arc, 0.0, -0.46 * arc)
		shin_r_rot = Vector3(0.20 * arc, 0.0, 0.0)
		leg_l_rot = Vector3(0.14 * arc, 0.0, 0.08)
		shin_l_rot = Vector3(0.28 * arc, 0.0, 0.0)
		arm_l_rot = Vector3(-0.65 * arc, 0.0, 0.58 * arc)
		forearm_l_rot = Vector3(-0.90, 0.0, 0.0)
		arm_r_rot = Vector3(0.45 * arc, 0.0, -0.62 * arc)
		forearm_r_rot = Vector3(-0.75, 0.0, 0.0)
		blend = fast_blend
		_last_step_half = -1
	elif state == "cast":
		anim_time += delta * 10.0
		var pc: float = 1.0 - clampf(action_timer / maxf(action_duration, 0.01), 0.0, 1.0)
		var swell: float = sin(clampf(pc, 0.0, 1.0) * PI)
		torso_rot = Vector3(0.12 * swell, 0.0, 0.0)
		arm_l_rot = Vector3(-1.32 * swell - 0.25, 0.18, 0.36 * swell + 0.10)
		arm_r_rot = Vector3(-1.32 * swell - 0.25, -0.18, -0.36 * swell - 0.10)
		forearm_l_rot = Vector3(-0.35, 0.0, 0.0)
		forearm_r_rot = Vector3(-0.35, 0.0, 0.0)
		hair_rot.x = 0.28 * swell
		blend = fast_blend
		_last_step_half = -1
	elif state == "hit":
		anim_time += delta * 8.0
		torso_rot = Vector3(-0.30, 0.0, 0.0)
		head_rot = Vector3(-0.20, 0.0, 0.0)
		arm_l_rot = Vector3(0.32, 0.0, 0.42)
		arm_r_rot = Vector3(0.32, 0.0, -0.42)
		blend = fast_blend
		_last_step_half = -1
	elif mode == "wings":
		var flap_speed: float = 7.4 if actually_moved else 4.2
		anim_time += delta * flap_speed
		var flap: float = sin(anim_time)
		var flap_lag: float = cos(anim_time)
		hips_y = BASE_HIPS_Y + flap * 0.055
		torso_rot.x = 0.34 if actually_moved else 0.12
		head_rot.x = -0.22 if actually_moved else -0.06
		leg_l_rot = Vector3(0.30 + flap * 0.06, 0.0, 0.05)
		shin_l_rot = Vector3(0.46, 0.0, 0.0)
		leg_r_rot = Vector3(0.38 - flap * 0.06, 0.0, -0.05)
		shin_r_rot = Vector3(0.52, 0.0, 0.0)
		arm_l_rot = Vector3(0.18, 0.0, 0.26 + flap * 0.08)
		arm_r_rot = Vector3(0.18, 0.0, -0.26 - flap * 0.08)
		forearm_l_rot = Vector3(-0.45, 0.0, 0.0)
		forearm_r_rot = Vector3(-0.45, 0.0, 0.0)
		hair_rot.x = (0.48 if actually_moved else 0.18) + flap_lag * 0.10
		# Symmetric wing flap around Y + subtle roll around Z
		wing_l_rot = Vector3(0.06, 0.42 * flap + 0.18, 0.16 * flap)
		wing_r_rot = Vector3(0.06, -(0.42 * flap + 0.18), -0.16 * flap)
		_last_step_half = -1
	elif mode == "sword":
		anim_time += delta * (4.6 if actually_moved else 2.6)
		var hover_wave: float = sin(anim_time)
		hips_y = BASE_HIPS_Y + 0.04 + hover_wave * 0.025
		hips_rot = Vector3(0.0, 0.32, 0.0)
		torso_rot = Vector3(0.16 if actually_moved else 0.03, -0.24, 0.0)
		leg_l_rot = Vector3(-0.14, 0.0, 0.10)
		shin_l_rot = Vector3(0.22, 0.0, 0.0)
		leg_r_rot = Vector3(0.16, 0.0, -0.10)
		shin_r_rot = Vector3(0.20, 0.0, 0.0)
		# Sword-immortal stance: right hand in sword seal forward, left hand behind back
		arm_r_rot = Vector3(-0.78, 0.15, -0.18)
		forearm_r_rot = Vector3(-0.82, 0.0, 0.0)
		arm_l_rot = Vector3(0.45, 0.0, 0.18)
		forearm_l_rot = Vector3(-0.55, 0.0, 0.0)
		hair_rot.x = (0.42 if actually_moved else 0.12) + hover_wave * 0.06
		sword_y = 0.06 + hover_wave * 0.025
		sword_rot = Vector3(-0.05 if actually_moved else 0.0, 0.0, sin(anim_time * 0.5) * 0.03)
		_last_step_half = -1
	else:
		anim_time += delta * 2.4
		var breath: float = sin(anim_time)
		hips_y = BASE_HIPS_Y + breath * 0.012
		arm_l_rot = Vector3(0.03 * breath, 0.0, 0.09)
		arm_r_rot = Vector3(-0.03 * breath, 0.0, -0.09)
		forearm_l_rot = Vector3(-0.22, 0.0, 0.0)
		forearm_r_rot = Vector3(-0.22, 0.0, 0.0)
		hair_rot.x = 0.06 + breath * 0.03
		_last_step_half = -1

	_hips.position.y = lerpf(_hips.position.y, hips_y, blend)
	_hips.rotation = _hips.rotation.lerp(hips_rot, blend)
	_torso.rotation = _torso.rotation.lerp(torso_rot, blend)
	_head.rotation = _head.rotation.lerp(head_rot, blend)
	_hair_tail.rotation = _hair_tail.rotation.lerp(hair_rot, blend)
	_arm_l.rotation = _arm_l.rotation.lerp(arm_l_rot, blend)
	_forearm_l.rotation = _forearm_l.rotation.lerp(forearm_l_rot, blend)
	_arm_r.rotation = _arm_r.rotation.lerp(arm_r_rot, blend)
	_forearm_r.rotation = _forearm_r.rotation.lerp(forearm_r_rot, blend)
	_leg_l.rotation = _leg_l.rotation.lerp(leg_l_rot, blend)
	_shin_l.rotation = _shin_l.rotation.lerp(shin_l_rot, blend)
	_leg_r.rotation = _leg_r.rotation.lerp(leg_r_rot, blend)
	_shin_r.rotation = _shin_r.rotation.lerp(shin_r_rot, blend)
	_wing_l.rotation = _wing_l.rotation.lerp(wing_l_rot, blend)
	_wing_r.rotation = _wing_r.rotation.lerp(wing_r_rot, blend)
	_sword_mount.position.y = lerpf(_sword_mount.position.y, sword_y, blend)
	_sword_mount.rotation = _sword_mount.rotation.lerp(sword_rot, blend)

func _check_footstep_dust(is_run: bool) -> void:
	var step_half: int = int(floor(anim_time / PI))
	if step_half == _last_step_half:
		return
	_last_step_half = step_half
	_spawn_footstep_dust(1.15 if is_run else 0.85)

func _spawn_footstep_dust(puff_scale: float = 0.9) -> void:
	if world != null and world.has_method("spawn_dust"):
		world.spawn_dust(global_position, puff_scale)
		return
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var puff := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.16 * puff_scale
	sphere.height = 0.24 * puff_scale
	sphere.radial_segments = 8
	sphere.rings = 4
	puff.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.78, 0.74, 0.65, 0.42)
	mat.roughness = 1.0
	puff.material_override = mat
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_node.add_child(puff)
	puff.global_position = global_position + Vector3(0.0, 0.08, 0.0) - facing * 0.18
	var tw := puff.create_tween()
	tw.set_parallel(true)
	tw.tween_property(puff, "scale", Vector3.ONE * 1.9, 0.28)
	tw.tween_property(puff, "position:y", puff.position.y + 0.22, 0.28)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.28)
	tw.chain().tween_callback(puff.queue_free)

func update_mouse_aim(target_world: Vector3) -> void:
	var delta_xz := Vector3(target_world.x - global_position.x, 0.0, target_world.z - global_position.z)
	if delta_xz.length_squared() > 0.04:
		aim_facing = delta_xz.normalized()

func face_aim(dir_3d: Vector3) -> void:
	aim_facing = _normalize_xz(dir_3d, facing)
	facing = aim_facing
	aim_lock = 0.70

func apply_attack_lunge(dir_3d: Vector3, dist: float = 0.45) -> void:
	var dir: Vector3 = _normalize_xz(dir_3d, facing)
	var scaled_dist: float = dist * 0.045 if dist > 3.0 else dist
	_lunge_timer = 0.11
	_lunge_vel = dir * (scaled_dist / _lunge_timer)

func action(which: String, force_restart: bool = false) -> void:
	if not force_restart and action_timer > 0.14:
		return
	active_action = which
	action_duration = 0.36 if which in ["punch", "punch_2", "kick"] else (0.52 if which == "cast" else 0.58)
	action_timer = action_duration
	if which in ["punch", "punch_2", "kick"] and _travel_mode() == "ground":
		apply_attack_lunge(facing, 0.38 if which == "kick" else 0.24)

func hit() -> void:
	hurt_timer = 0.30
