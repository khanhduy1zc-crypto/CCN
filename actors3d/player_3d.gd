extends CharacterBody3D
class_name Player3D

signal touched_down
signal melee_contact(action_id: String)

# Articulated 3D player character with 360-degree aim, momentum physics,
# terrain/water rules, bone-wing & flying-sword mobility, and procedural combat animations.

const PlayerSkin := preload("res://assets/phuong_nguyen/ccn_skin.gd")
const MeleePose := preload("res://actors3d/melee_pose.gd")
const RigBuilderScript: GDScript = preload("res://actors3d/rig_builder_3d.gd")

const ACCEL: float = 38.0
const DECEL: float = 45.0
const WALK_SPEED: float = 5.4
const RUN_SPEED: float = 8.4
const GRAVITY: float = 24.0
const BASE_HIPS_Y: float = 0.82
const MIN_FLIGHT_HEIGHT := 1.8
const MAX_FLIGHT_HEIGHT := 7.5
const HEIGHT_SPEED := 4.0
const GROUND_SNAP := 0.28

var game
var area
var world
var facing: Vector3 = Vector3(0.0, 0.0, 1.0)
var move_facing: Vector3 = Vector3(0.0, 0.0, 1.0)
var aim_facing: Vector3 = Vector3(0.0, 0.0, 1.0)
var aim_target: Vector3 = Vector3.ZERO
var aim_dir_3d: Vector3 = Vector3(0.0, 0.0, 1.0)
var has_aim_target: bool = false
var aim_lock: float = 0.0
var move_input: Vector2 = Vector2.ZERO
var flight_input := 0.0
var obstacle_blocked := false
var hitstop_timer := 0.0
var strike_facing := Vector3.ZERO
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
var _flight_ground_ring: MeshInstance3D

var _horizontal_vel: Vector3 = Vector3.ZERO
var _hover_altitude: float = 0.0
var _flight_target := 0.0
var _landing_descent: bool = false
var _lunge_vel: Vector3 = Vector3.ZERO
var _lunge_timer: float = 0.0
var _aim_marker: Node3D
var _stride_phase: float = 0.0
var _local_travel := Vector3.ZERO
var _last_step_half: int = -1
var _base_colors: Dictionary[StandardMaterial3D, Color] = {}
var _flash_active := false
var _last_safe_dry_xz: Vector2 = Vector2.ZERO
var _has_safe_dry_xz: bool = false

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_stop_on_slope = true
	floor_constant_speed = true
	floor_max_angle = deg_to_rad(45.0)
	var col := CollisionShape3D.new()
	col.name = "BodyCollider"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.65
	col.shape = cap
	col.position = Vector3(0.0, 0.825, 0.0)
	add_child(col)

	rig = PlayerSkin.apply(RigBuilderScript.build_humanoid_rig())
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
	_collect_materials(visual_root)
	_build_flight_ground_ring()

func _build_aim_chevron() -> void:
	_aim_marker = Node3D.new()
	_aim_marker.name = "AimMarker"
	add_child(_aim_marker)
	# A dark silhouette behind a split jade point stays legible on paths,
	# grass and water. Both layers face upward in the actor's local space.
	for outer: bool in [true, false]:
		var chevron := MeshInstance3D.new()
		chevron.name = "AimBorder" if outer else "AimPoint"
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side: float in [-1.0, 1.0]:
			surface.set_color(Color("102b34") if outer else Color("c4fff1") if side < 0.0 else Color("53e7cd"))
			surface.add_vertex(Vector3(0, 0, 0.34))
			surface.add_vertex(Vector3(side * 0.25, 0, -0.25))
			surface.add_vertex(Vector3(0, 0, -0.105))
		chevron.mesh = surface.commit()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		chevron.material_override = mat
		chevron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chevron.position = Vector3(0.0, 0.08 if outer else 0.086, 0.96)
		if not outer:
			chevron.scale = Vector3.ONE * 0.69
		_aim_marker.add_child(chevron)

# Faint gold marker on the terrain under a flying rider: it pins the
# landing spot and sells the altitude. It is a ground marker, never an
# outline on the character, and it hides again near the ground.
func _build_flight_ground_ring() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.46
	torus.outer_radius = 0.56
	torus.rings = 36
	torus.ring_segments = 6
	_flight_ground_ring = MeshInstance3D.new()
	_flight_ground_ring.name = "FlightGroundRing"
	_flight_ground_ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.90, 0.62, 0.58)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.86, 0.52)
	mat.emission_energy_multiplier = 1.1
	_flight_ground_ring.material_override = mat
	_flight_ground_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flight_ground_ring.visible = false
	add_child(_flight_ground_ring)

func _collect_materials(node: Node) -> void:
	for child in node.get_children():
		if child is MeshInstance3D and child != _shadow:
			for i in child.mesh.get_surface_count():
				var mat := child.get_active_material(i) as StandardMaterial3D
				if mat != null:
					_base_colors[mat] = mat.albedo_color
		_collect_materials(child)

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
	if world.has_method("is_water_blocked") and bool(world.is_water_blocked(x, z, false)):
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

func get_air_height() -> float:
	return maxf(0.0, global_position.y - _sample_terrain_height(global_position.x, global_position.z))

func reset_motion() -> void:
	strike_facing = Vector3.ZERO
	hitstop_timer = 0.0
	flight_input = 0.0
	_flight_target = 0.0
	obstacle_blocked = false
	_stride_phase = 0.0
	_last_step_half = -1
	_local_travel = Vector3.ZERO
	velocity = Vector3.ZERO
	move_input = Vector2.ZERO
	_horizontal_vel = Vector3.ZERO
	_lunge_vel = Vector3.ZERO
	_lunge_timer = 0.0
	_hover_altitude = 0.0
	_landing_descent = false
	_has_safe_dry_xz = false
	has_aim_target = false
	aim_lock = 0.0

func on_mobility_landed(landing_pos: Vector2, relocated: bool) -> void:
	_flight_target = 0.0
	flight_input = 0.0
	_hover_altitude = 0.0
	if relocated:
		if _is_clear_terrain_point(landing_pos.x, landing_pos.y):
			var land_y: float = _sample_terrain_height(landing_pos.x, landing_pos.y)
			global_position = Vector3(landing_pos.x, land_y, landing_pos.y)
		else:
			_relocate_from_obstacle_top()
		velocity.y = 0.0
		_landing_descent = false
		_spawn_footstep_dust(1.25)
		touched_down.emit()
	else:
		velocity.y = minf(velocity.y, 0.0)
		_landing_descent = true

func _is_clear_terrain_point(wx: float, wz: float) -> bool:
	if world != null and world.has_method("is_walkable_world"):
		if not bool(world.is_walkable_world(Vector2(wx, wz), "ground")):
			return false
	if _is_ground_blocked(wx, wz):
		return false
	var w3d: World3D = get_world_3d()
	if w3d != null:
		var space: PhysicsDirectSpaceState3D = w3d.direct_space_state
		if space != null:
			var terrain_y: float = _sample_terrain_height(wx, wz)
			# Check the full capsule, including points beside a tree or column.
			var q := PhysicsShapeQueryParameters3D.new()
			var collider := $BodyCollider as CollisionShape3D
			q.shape = collider.shape
			q.transform = Transform3D(Basis.IDENTITY, Vector3(wx, terrain_y + GROUND_SNAP, wz) + collider.position)
			q.collision_mask = collision_mask
			q.exclude = [get_rid()]
			if not space.intersect_shape(q, 1).is_empty():
				return false
	return true

func _relocate_from_obstacle_top() -> void:
	var target_xz := Vector2(global_position.x, global_position.z)
	var found: bool = false
	if game != null and game.get("mobility") != null:
		var sg: Vector2 = game.mobility.safe_ground
		if _is_clear_terrain_point(sg.x, sg.y):
			target_xz = sg
			found = true
	if not found:
		for r in [2.2, 4.0, 6.2]:
			for i in range(8):
				var ang: float = float(i) * (TAU / 8.0)
				var cx: float = global_position.x + cos(ang) * r
				var cz: float = global_position.z + sin(ang) * r
				if _is_clear_terrain_point(cx, cz):
					target_xz = Vector2(cx, cz)
					found = true
					break
			if found:
				break
	if not found and world != null and world.has_method("spawn_point"):
		var sp: Variant = world.spawn_point()
		if sp is Vector3:
			target_xz = Vector2(sp.x, sp.z)
			found = true
		elif sp is Vector2:
			target_xz = sp
			found = true
	if not found and game != null and game.get("mobility") != null:
		target_xz = game.mobility.safe_ground
	_hover_altitude = 0.0
	_landing_descent = false
	velocity.y = 0.0
	var land_y: float = _sample_terrain_height(target_xz.x, target_xz.y)
	global_position = Vector3(target_xz.x, land_y, target_xz.y)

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
	if hitstop_timer > 0.0:
		hitstop_timer = maxf(0.0, hitstop_timer - delta)
		return
	var previous_timer := action_timer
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
		flight_input = 0.0

	var raw_input := Vector3(move_input.x, 0.0, move_input.y)
	var input_dir: Vector3 = raw_input.normalized() if raw_input.length_squared() > 1.0 else raw_input
	var has_move_input: bool = input_dir.length_squared() > 0.015
	if has_move_input:
		move_facing = input_dir.normalized()

	var directional_cast: bool = action_timer > 0.0 and active_action == "cast"
	if active_action in ["punch", "punch_2", "kick"] and not strike_facing.is_zero_approx():
		facing = strike_facing
	elif aim_lock > 0.0:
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
	# Shed momentum promptly on reversals without snapping the velocity vector.
	if mode == "ground" and has_move_input and _horizontal_vel.dot(input_dir) < 0.0:
		rate = DECEL * 1.45
	_horizontal_vel = _horizontal_vel.move_toward(input_dir * target_speed, rate * delta)

	if _lunge_timer > 0.0:
		_lunge_timer = maxf(0.0, _lunge_timer - delta)
	else:
		_lunge_vel = Vector3.ZERO

	var desired_horiz: Vector3 = _horizontal_vel + _lunge_vel
	obstacle_blocked = false
	if mode == "ground" and world != null:
		var next_x: float = global_position.x + desired_horiz.x * delta
		if _is_ground_blocked(next_x, global_position.z):
			obstacle_blocked = true
			desired_horiz.x = 0.0
			_horizontal_vel.x = 0.0
		var next_z: float = global_position.z + desired_horiz.z * delta
		if _is_ground_blocked(global_position.x, next_z):
			obstacle_blocked = true
			desired_horiz.z = 0.0
			_horizontal_vel.z = 0.0
	elif mode != "ground" and world != null and world.has_method("is_walkable_world"):
		if not world.is_walkable_world(global_position + desired_horiz * delta, mode):
			obstacle_blocked = true
			_horizontal_vel = Vector3.ZERO
			desired_horiz = Vector3.ZERO

	velocity.x = desired_horiz.x
	velocity.z = desired_horiz.z

	var ground_y: float = _sample_terrain_height(global_position.x, global_position.z)
	if mode == "ground" and not _landing_descent and not desired_horiz.is_zero_approx():
		var probe := global_position + desired_horiz.normalized() * 0.42
		var rise := _sample_terrain_height(probe.x, probe.z) - ground_y
		# Reject cliffs in both directions. A lateral step along the contour
		# remains legal even if crossing the contour would be too steep.
		if absf(rise) > 0.42 * tan(floor_max_angle):
			obstacle_blocked = true
			_horizontal_vel = Vector3.ZERO
			velocity.x = 0.0
			velocity.z = 0.0
	floor_snap_length = GROUND_SNAP if mode == "ground" else 0.0
	if mode != "ground":
		_landing_descent = false
		if _flight_target == 0.0:
			# Resume saved ground clearance, or start at the original Gu height.
			var default_height: float = (48.0 if mode == "sword" else 58.0) * game.mobility.METRES_PER_ALTITUDE_UNIT
			_flight_target = _hover_altitude if _hover_altitude > 0.0 else default_height
		var climb := clampf(flight_input, -1.0, 1.0) * HEIGHT_SPEED * delta
		_flight_target = clampf(_flight_target + climb, MIN_FLIGHT_HEIGHT, MAX_FLIGHT_HEIGHT)
		_hover_altitude = move_toward(_hover_altitude, _flight_target, 12.5 * delta)
		var follow := (ground_y + _hover_altitude - global_position.y) * 12.0
		# Follow rising ground without dropping below the low-flight targeting threshold.
		if not desired_horiz.is_zero_approx():
			var ahead := global_position + desired_horiz * delta
			follow += (_sample_terrain_height(ahead.x, ahead.z) - ground_y) / delta
		velocity.y = clampf(follow, -13.0, 13.0)
	else:
		_flight_target = 0.0
		_hover_altitude = 0.0
		if _landing_descent:
			velocity.y = move_toward(velocity.y, -clampf((global_position.y - ground_y) * 12.0, 2.0, 13.0), 65.0 * delta)
		elif not is_on_floor() and global_position.y > ground_y + 0.02 and not _resting_on_steep_slope(ground_y):
			velocity.y -= GRAVITY * delta
		else:
			velocity.y = 0.0

	var before_xz := Vector2(global_position.x, global_position.z)
	if mode == "ground" and world != null and world.has_method("is_water_blocked") and not bool(world.is_water_blocked(before_xz.x, before_xz.y, false)):
		_last_safe_dry_xz = before_xz
		_has_safe_dry_xz = true
	move_and_slide()
	if is_on_wall() and desired_horiz.dot(get_wall_normal()) < -0.01:
		obstacle_blocked = true

	if mode == "ground" and world != null and world.has_method("is_water_blocked") and bool(world.is_water_blocked(global_position.x, global_position.z, false)):
		if _has_safe_dry_xz and not bool(world.is_water_blocked(_last_safe_dry_xz.x, _last_safe_dry_xz.y, false)):
			global_position.x = _last_safe_dry_xz.x
			global_position.z = _last_safe_dry_xz.y
		elif world.has_method("get_river_center_x"):
			var rcx: float = float(world.get_river_center_x(global_position.z))
			var push_dir: float = -1.0 if global_position.x < rcx else 1.0
			global_position.x = rcx + push_dir * 6.5
		_horizontal_vel = Vector3.ZERO
		velocity.x = 0.0
		velocity.z = 0.0

	var post_ground_y: float = _sample_terrain_height(global_position.x, global_position.z)
	if mode == "ground":
		if global_position.y <= post_ground_y + 0.08 or (velocity.y <= 0.0 and global_position.y - post_ground_y < 0.35):
			# A capsule rests above the sampled centre height on a slope. Forcing
			# its base into the terrain causes downhill depenetration every tick.
			if (not is_on_floor() and not is_on_wall()) or global_position.y < post_ground_y:
				global_position.y = post_ground_y
			velocity.y = maxf(0.0, velocity.y)
			if _landing_descent:
				_landing_descent = false
				_spawn_footstep_dust(1.25)
				touched_down.emit()
		elif (is_on_floor() or absf(velocity.y) < 0.1) and get_air_height() > 0.35:
			var was_landing := _landing_descent
			_relocate_from_obstacle_top()
			if was_landing:
				touched_down.emit()
	else:
		global_position.y = maxf(global_position.y, post_ground_y)

	var after_xz := Vector2(global_position.x, global_position.z)
	var actual_speed: float = after_xz.distance_to(before_xz) / maxf(delta, 0.0001)
	var actually_moved: bool = (has_move_input or _horizontal_vel.length_squared() > 0.25) and actual_speed > 0.35

	var target_yaw: float = atan2(facing.x, facing.z)
	_aim_marker.rotation.y = target_yaw
	visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, 1.0 - exp(-22.0 * delta))
	# Project achieved motion (including wall slides) into the turning rig's frame.
	var travel := after_xz - before_xz
	_local_travel = visual_root.basis.inverse() * Vector3(travel.x, 0.0, travel.y).normalized()

	var air_height: float = get_air_height()
	if mode != "ground":
		game.mobility.sync_flight_height(air_height)
	var anim_state: String = "walk" if actually_moved else "idle"
	if anim_state == "walk" and running:
		anim_state = "run"
	match mode:
		"sword":
			anim_state = "ride_move" if actually_moved else "ride_idle"
		"wings":
			anim_state = "fly_move" if actually_moved else "fly_idle"
		_:
			if air_height > 0.25:
				anim_state = "air_fall"

	if hurt_timer > 0.0 and action_timer <= 0.0:
		anim_state = "hit"
	elif action_timer > 0.0:
		if mode == "sword":
			anim_state = "sword_" + active_action
		elif mode == "wings":
			anim_state = "wing_" + active_action
		else:
			anim_state = active_action

	_wing_mount.visible = (mode == "wings")
	_sword_mount.visible = (mode == "sword")

	if _shadow != null:
		_shadow.position.y = -air_height + 0.03
		var alt_ratio: float = clampf(air_height / 7.5, 0.0, 1.0)
		var disc: float = lerpf(0.52, 0.34, alt_ratio)
		_shadow.scale = Vector3(disc, 1.0, disc)
		var shadow_mat := _shadow.material_override as StandardMaterial3D
		if shadow_mat != null:
			shadow_mat.albedo_color.a = lerpf(0.36, 0.20, alt_ratio)
	if _flight_ground_ring != null:
		_flight_ground_ring.visible = air_height > 0.6
		if _flight_ground_ring.visible:
			_flight_ground_ring.position.y = -air_height + 0.055
			var pulse: float = 1.0 + sin(anim_time * 4.5) * 0.05
			_flight_ground_ring.scale = Vector3(pulse, 1.0, pulse)

	var ref_speed: float = RUN_SPEED if running else WALK_SPEED
	_animate_procedural(delta, anim_state, actual_speed / maxf(ref_speed, 0.1), mode, actually_moved)
	if active_action in ["punch", "punch_2", "kick"]:
		var contact := action_duration * (1.0 - MeleePose.contact_phase(active_action))
		if previous_timer > contact and action_timer <= contact:
			melee_contact.emit(active_action)

func _resting_on_steep_slope(ground_y: float) -> bool:
	return is_on_wall() and get_wall_normal().y > 0.2 and global_position.y - ground_y < 0.35

func _update_hurt_tint() -> void:
	var flash := hurt_timer > 0.0 and int(hurt_timer * 20.0) % 2 == 0
	if flash == _flash_active:
		return
	_flash_active = flash
	var tint := Color(1.4, 0.5, 0.45) if flash else Color.WHITE
	for mat: StandardMaterial3D in _base_colors:
		mat.albedo_color = (_base_colors[mat] * tint).clamp()

func _aerial_drive(phase: float, action_id: String) -> float:
	var contact := MeleePose.contact_phase(action_id)
	return smoothstep(contact * 0.15, contact, phase) * (1.0 - smoothstep(contact + 0.10, 0.88, phase))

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
	var down_pitch: float = clampf(-aim_dir_3d.y * 0.45, 0.0, 0.42) if mode in ["sword", "wings"] else 0.0

	if state in ["walk", "run"]:
		var is_run: bool = (state == "run")
		# One half-cycle per step. Keep phase independent of idle and attack clocks.
		var distance: float = delta * speed_ratio * (RUN_SPEED if is_run else WALK_SPEED)
		var step_length: float = 1.82 if is_run else 1.56
		_stride_phase = fposmod(_stride_phase + PI * distance / step_length, TAU)
		anim_time += PI * distance / step_length
		var drive: float = clampf(speed_ratio, 0.0, 1.0)
		var side: float = _local_travel.x
		var forward: float = _local_travel.z
		var reach: float = cos(_stride_phase) * drive
		var lift: float = sin(_stride_phase) * drive
		# Hips open toward travel. Shoulders and eyes track the reticle.
		var twist: float = side * drive * 0.38
		var swing: float = reach * forward * (0.16 if is_run else 0.10)
		hips_rot.y = twist - swing
		hips_rot.z = 0.04 * lift
		var lead: float = clampf(angle_difference(visual_root.rotation.y, _aim_marker.rotation.y), -0.65, 0.65)
		torso_rot.y = -twist + swing * 1.65 + lead * 0.45
		torso_rot.x = forward * drive * (0.23 if is_run else 0.10)
		torso_rot.z = -side * drive * 0.14 - hips_rot.z
		head_rot = Vector3(-torso_rot.x * 0.6, lead * 0.55 - swing * 0.65, side * drive * 0.08)

		# The passing knee folds behind the thigh even when backing up.
		var bend: float = 0.97 if is_run else 0.67
		shin_l_rot.x = 0.16 + maxf(0.0, -lift) * bend
		shin_r_rot.x = 0.16 + maxf(0.0, lift) * bend
		var stride: float = reach * forward * (0.63 if is_run else 0.44)
		leg_l_rot.x = -stride - shin_l_rot.x * 0.52
		leg_r_rot.x = stride - shin_r_rot.x * 0.52
		# Limit the closing step so the boots never cross during a pure strafe.
		var spread: float = maxf(-0.06, reach * side * 0.34)
		leg_l_rot.z = spread
		leg_r_rot.z = -spread
		var pump: float = reach * (0.61 if is_run else 0.38) * forward
		arm_l_rot = Vector3(pump, 0.0, 0.13 + absf(side) * 0.13 - side * reach * 0.09)
		arm_r_rot = Vector3(-pump, 0.0, -arm_l_rot.z)
		forearm_l_rot.x = -0.78 if is_run else -0.38
		forearm_r_rot.x = forearm_l_rot.x
		hips_y = BASE_HIPS_Y - drive * 0.048 + lift * lift * (0.064 if is_run else 0.035)
		hair_rot.x = drive * (0.35 if is_run else 0.16) + sin(_stride_phase * 2.0) * 0.08
		blend = 1.0 - exp(-32.0 * delta)
	elif state in ["punch", "punch_2", "kick"]:
		anim_time += delta * 14.0
		var strike := MeleePose.sample(state, 1.0 - action_timer / action_duration)
		hips_y += strike.hips_offset
		blend = 1.0 - exp(-strike.response * delta)
		hips_rot = strike.hips_rot
		torso_rot = strike.torso_rot
		head_rot = strike.head_rot
		hair_rot = strike.hair_rot
		arm_l_rot = strike.arm_l_rot
		arm_r_rot = strike.arm_r_rot
		forearm_l_rot = strike.forearm_l_rot
		forearm_r_rot = strike.forearm_r_rot
		leg_l_rot = strike.leg_l_rot
		leg_r_rot = strike.leg_r_rot
		shin_l_rot = strike.shin_l_rot
		shin_r_rot = strike.shin_r_rot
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
	elif state == "air_fall":
		anim_time += delta * 6.0
		var fall_sway: float = sin(anim_time) * 0.05
		hips_y = BASE_HIPS_Y - 0.05
		torso_rot = Vector3(0.24, 0.0, fall_sway * 0.5)
		head_rot = Vector3(-0.12, 0.0, 0.0)
		leg_l_rot = Vector3(-0.48, 0.0, 0.12)
		shin_l_rot = Vector3(0.92, 0.0, 0.0)
		leg_r_rot = Vector3(-0.28, 0.0, -0.12)
		shin_r_rot = Vector3(0.76, 0.0, 0.0)
		arm_l_rot = Vector3(-0.55, 0.0, 0.42 + fall_sway)
		arm_r_rot = Vector3(-0.55, 0.0, -0.42 - fall_sway)
		forearm_l_rot = Vector3(-0.72, 0.0, 0.0)
		forearm_r_rot = Vector3(-0.72, 0.0, 0.0)
		hair_rot.x = 0.52 + absf(fall_sway)
		blend = fast_blend
		_last_step_half = -1
	elif state == "sword_punch":
		anim_time += delta * 14.0
		var sp1: float = 1.0 - clampf(action_timer / maxf(action_duration, 0.01), 0.0, 1.0)
		var ssnap1 := _aerial_drive(sp1, "punch")
		var swave1: float = sin(anim_time * 0.35)
		hips_y = BASE_HIPS_Y + 0.12 + swave1 * 0.018
		hips_rot = Vector3(0.0, 0.24 - 0.28 * ssnap1, 0.0)
		torso_rot = Vector3(0.28 + down_pitch, -0.64 * ssnap1, 0.0)
		head_rot = Vector3(-0.10 + down_pitch * 0.35, 0.24 * ssnap1, 0.0)
		arm_l_rot = Vector3(-0.24 - 1.50 * ssnap1 + down_pitch * 0.50, -0.18, 0.14)
		forearm_l_rot = Vector3(-0.12, 0.0, 0.0)
		arm_r_rot = Vector3(0.42, 0.18, -0.22)
		forearm_r_rot = Vector3(-1.35, 0.0, 0.0)
		leg_l_rot = Vector3(-0.18, 0.0, 0.12)
		shin_l_rot = Vector3(0.28, 0.0, 0.0)
		leg_r_rot = Vector3(0.20, 0.0, -0.12)
		shin_r_rot = Vector3(0.26, 0.0, 0.0)
		hair_rot.x = 0.45 + swave1 * 0.06
		sword_y = 0.06 + swave1 * 0.02
		sword_rot = Vector3(-0.04 - down_pitch * 0.15, 0.0, 0.06 * ssnap1)
		blend = fast_blend
		_last_step_half = -1
	elif state == "sword_punch_2":
		anim_time += delta * 14.0
		var sp2: float = 1.0 - clampf(action_timer / maxf(action_duration, 0.01), 0.0, 1.0)
		var ssnap2 := _aerial_drive(sp2, "punch_2")
		var swave2: float = sin(anim_time * 0.35)
		hips_y = BASE_HIPS_Y + 0.12 + swave2 * 0.018
		hips_rot = Vector3(0.0, 0.24 + 0.28 * ssnap2, 0.0)
		torso_rot = Vector3(0.30 + down_pitch, 0.68 * ssnap2, 0.0)
		head_rot = Vector3(-0.10 + down_pitch * 0.35, -0.24 * ssnap2, 0.0)
		arm_r_rot = Vector3(-0.24 - 1.55 * ssnap2 + down_pitch * 0.50, 0.18, -0.14)
		forearm_r_rot = Vector3(-0.10, 0.0, 0.0)
		arm_l_rot = Vector3(0.40, -0.18, 0.22)
		forearm_l_rot = Vector3(-1.30, 0.0, 0.0)
		leg_l_rot = Vector3(-0.16, 0.0, 0.12)
		shin_l_rot = Vector3(0.26, 0.0, 0.0)
		leg_r_rot = Vector3(0.22, 0.0, -0.12)
		shin_r_rot = Vector3(0.28, 0.0, 0.0)
		hair_rot.x = 0.45 + swave2 * 0.06
		sword_y = 0.06 + swave2 * 0.02
		sword_rot = Vector3(-0.04 - down_pitch * 0.15, 0.0, -0.06 * ssnap2)
		blend = fast_blend
		_last_step_half = -1
	elif state == "sword_kick":
		anim_time += delta * 14.0
		var spk: float = 1.0 - clampf(action_timer / maxf(action_duration, 0.01), 0.0, 1.0)
		var sarc := _aerial_drive(spk, "kick")
		hips_y = BASE_HIPS_Y + 0.08 * sarc + 0.13
		hips_rot = Vector3(-0.08 * sarc, 0.46 * sarc + 0.18, -0.16 * sarc)
		torso_rot = Vector3((-0.14 + down_pitch * 0.8) * sarc + 0.12, 0.54 * sarc, 0.20 * sarc)
		head_rot = Vector3(-0.06 + down_pitch * 0.30, -0.18 * sarc, 0.0)
		leg_r_rot = Vector3(-1.55 * sarc + down_pitch * 0.35 * sarc, 0.0, -0.44 * sarc)
		shin_r_rot = Vector3(0.22 * sarc, 0.0, 0.0)
		leg_l_rot = Vector3(0.18 * sarc, 0.0, 0.12)
		shin_l_rot = Vector3(0.30 * sarc, 0.0, 0.0)
		arm_l_rot = Vector3(-0.55 * sarc, 0.0, 0.68 * sarc + 0.16)
		forearm_l_rot = Vector3(-0.75, 0.0, 0.0)
		arm_r_rot = Vector3(0.45 * sarc, 0.0, -0.68 * sarc - 0.16)
		forearm_r_rot = Vector3(-0.65, 0.0, 0.0)
		hair_rot.x = 0.44 + 0.16 * sarc
		sword_y = 0.05
		sword_rot = Vector3(-0.05, 0.0, -0.06 * sarc)
		blend = fast_blend
		_last_step_half = -1
	elif state == "sword_cast":
		anim_time += delta * 10.0
		var spc: float = 1.0 - clampf(action_timer / maxf(action_duration, 0.01), 0.0, 1.0)
		var sswell: float = sin(clampf(spc, 0.0, 1.0) * PI)
		var scwave: float = sin(anim_time * 0.6)
		hips_y = BASE_HIPS_Y + 0.14 + 0.03 * sswell
		hips_rot = Vector3(0.0, 0.18, 0.0)
		torso_rot = Vector3(0.22 * sswell + 0.10 + down_pitch, -0.12, 0.0)
		head_rot = Vector3(down_pitch * 0.35 - 0.06, 0.0, 0.0)
		arm_l_rot = Vector3(-1.48 * sswell - 0.25 + down_pitch * 0.55, 0.22, 0.42 * sswell + 0.12)
		arm_r_rot = Vector3(-1.48 * sswell - 0.25 + down_pitch * 0.55, -0.22, -0.42 * sswell - 0.12)
		forearm_l_rot = Vector3(-0.22, 0.0, 0.0)
		forearm_r_rot = Vector3(-0.22, 0.0, 0.0)
		leg_l_rot = Vector3(-0.14, 0.0, 0.10)
		shin_l_rot = Vector3(0.24, 0.0, 0.0)
		leg_r_rot = Vector3(0.16, 0.0, -0.10)
		shin_r_rot = Vector3(0.22, 0.0, 0.0)
		hair_rot.x = 0.42 + 0.28 * sswell
		sword_y = 0.06 + scwave * 0.025
		sword_rot = Vector3(-0.04 - down_pitch * 0.12, 0.0, sin(anim_time * 0.4) * 0.03)
		blend = fast_blend
		_last_step_half = -1
	elif state == "wing_punch":
		anim_time += delta * 14.0
		var wp1: float = 1.0 - clampf(action_timer / maxf(action_duration, 0.01), 0.0, 1.0)
		var wsnap1 := _aerial_drive(wp1, "punch")
		var wflare1: float = sin(clampf(wp1, 0.0, 1.0) * PI)
		hips_y = BASE_HIPS_Y + 0.04 * wflare1
		hips_rot = Vector3(0.0, -0.24 * wsnap1, 0.0)
		torso_rot = Vector3(0.34 + down_pitch, -0.58 * wsnap1, 0.0)
		head_rot = Vector3(-0.14 + down_pitch * 0.35, 0.22 * wsnap1, 0.0)
		arm_l_rot = Vector3(-0.26 - 1.52 * wsnap1 + down_pitch * 0.55, -0.18, 0.16)
		forearm_l_rot = Vector3(-0.10, 0.0, 0.0)
		arm_r_rot = Vector3(-0.52, 0.20, -0.24)
		forearm_r_rot = Vector3(-1.38, 0.0, 0.0)
		leg_l_rot = Vector3(0.22, 0.0, 0.08)
		shin_l_rot = Vector3(0.52, 0.0, 0.0)
		leg_r_rot = Vector3(0.42, 0.0, -0.08)
		shin_r_rot = Vector3(0.58, 0.0, 0.0)
		var wing_yaw1: float = maxf(0.04, 0.58 * wflare1 + 0.08)
		wing_l_rot = Vector3(0.12, wing_yaw1, 0.28 * wflare1)
		wing_r_rot = Vector3(0.12, -wing_yaw1, -0.28 * wflare1)
		hair_rot.x = 0.48 + 0.18 * wflare1
		blend = fast_blend
		_last_step_half = -1
	elif state == "wing_punch_2":
		anim_time += delta * 14.0
		var wp2: float = 1.0 - clampf(action_timer / maxf(action_duration, 0.01), 0.0, 1.0)
		var wsnap2 := _aerial_drive(wp2, "punch_2")
		var wflare2: float = sin(clampf(wp2, 0.0, 1.0) * PI)
		hips_y = BASE_HIPS_Y + 0.04 * wflare2
		hips_rot = Vector3(0.0, 0.24 * wsnap2, 0.0)
		torso_rot = Vector3(0.34 + down_pitch, 0.62 * wsnap2, 0.0)
		head_rot = Vector3(-0.14 + down_pitch * 0.35, -0.22 * wsnap2, 0.0)
		arm_r_rot = Vector3(-0.26 - 1.56 * wsnap2 + down_pitch * 0.55, 0.18, -0.16)
		forearm_r_rot = Vector3(-0.08, 0.0, 0.0)
		arm_l_rot = Vector3(-0.48, -0.20, 0.24)
		forearm_l_rot = Vector3(-1.35, 0.0, 0.0)
		leg_l_rot = Vector3(0.24, 0.0, 0.08)
		shin_l_rot = Vector3(0.54, 0.0, 0.0)
		leg_r_rot = Vector3(0.40, 0.0, -0.08)
		shin_r_rot = Vector3(0.56, 0.0, 0.0)
		var wing_yaw2: float = maxf(0.04, 0.58 * wflare2 + 0.08)
		wing_l_rot = Vector3(0.12, wing_yaw2, 0.28 * wflare2)
		wing_r_rot = Vector3(0.12, -wing_yaw2, -0.28 * wflare2)
		hair_rot.x = 0.48 + 0.18 * wflare2
		blend = fast_blend
		_last_step_half = -1
	elif state == "wing_kick":
		anim_time += delta * 14.0
		var wpk: float = 1.0 - clampf(action_timer / maxf(action_duration, 0.01), 0.0, 1.0)
		var warc := _aerial_drive(wpk, "kick")
		hips_y = BASE_HIPS_Y + 0.06 * warc
		hips_rot = Vector3(-0.12 * warc, 0.40 * warc, -0.14 * warc)
		torso_rot = Vector3(0.14 + down_pitch * 0.85 - 0.18 * warc, 0.48 * warc, 0.18 * warc)
		head_rot = Vector3(-0.10 + down_pitch * 0.30, -0.16 * warc, 0.0)
		leg_r_rot = Vector3(-1.58 * warc + down_pitch * 0.35 * warc, 0.0, -0.42 * warc)
		shin_r_rot = Vector3(0.18 * warc, 0.0, 0.0)
		leg_l_rot = Vector3(0.42 * warc + 0.20, 0.0, 0.10)
		shin_l_rot = Vector3(0.75 * warc + 0.30, 0.0, 0.0)
		arm_l_rot = Vector3(-0.62 * warc, 0.0, 0.62 * warc + 0.18)
		forearm_l_rot = Vector3(-0.82, 0.0, 0.0)
		arm_r_rot = Vector3(0.42 * warc, 0.0, -0.62 * warc - 0.18)
		forearm_r_rot = Vector3(-0.68, 0.0, 0.0)
		wing_l_rot = Vector3(0.10, 0.55 * warc + 0.24, 0.24 * warc)
		wing_r_rot = Vector3(0.10, -(0.55 * warc + 0.24), -0.24 * warc)
		hair_rot.x = 0.52 + 0.18 * warc
		blend = fast_blend
		_last_step_half = -1
	elif state == "wing_cast":
		anim_time += delta * 10.0
		var wpc: float = 1.0 - clampf(action_timer / maxf(action_duration, 0.01), 0.0, 1.0)
		var wswell: float = sin(clampf(wpc, 0.0, 1.0) * PI)
		hips_y = BASE_HIPS_Y + 0.06 * wswell
		torso_rot = Vector3(0.26 * wswell + 0.10 + down_pitch, 0.0, 0.0)
		head_rot = Vector3(-0.08 + down_pitch * 0.35, 0.0, 0.0)
		arm_l_rot = Vector3(-1.45 * wswell - 0.22 + down_pitch * 0.55, 0.20, 0.40 * wswell + 0.12)
		arm_r_rot = Vector3(-1.45 * wswell - 0.22 + down_pitch * 0.55, -0.20, -0.40 * wswell - 0.12)
		forearm_l_rot = Vector3(-0.28, 0.0, 0.0)
		forearm_r_rot = Vector3(-0.28, 0.0, 0.0)
		leg_l_rot = Vector3(0.24, 0.0, 0.08)
		shin_l_rot = Vector3(0.48, 0.0, 0.0)
		leg_r_rot = Vector3(0.32, 0.0, -0.08)
		shin_r_rot = Vector3(0.52, 0.0, 0.0)
		wing_l_rot = Vector3(0.14, 0.62 * wswell + 0.16, 0.30 * wswell + 0.08)
		wing_r_rot = Vector3(0.14, -(0.62 * wswell + 0.16), -(0.30 * wswell + 0.08))
		hair_rot.x = 0.45 + 0.32 * wswell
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
		var wing_yaw: float = maxf(0.04, 0.36 * flap + 0.40)
		wing_l_rot = Vector3(0.06, wing_yaw, 0.16 * flap)
		wing_r_rot = Vector3(0.06, -wing_yaw, -0.16 * flap)
		_last_step_half = -1
	elif mode == "sword":
		anim_time += delta * (4.6 if actually_moved else 2.6)
		var hover_wave: float = sin(anim_time)
		# Ride the blade with staggered feet. Match pitch to ascent and lean
		# into lateral motion without rotating the player's aim or collider.
		var bank := -_local_travel.x * 0.11 if actually_moved else 0.0
		var pitch := clampf(-velocity.y * 0.023, -0.14, 0.14)
		var crouch := absf(pitch) * 0.45
		hips_y = BASE_HIPS_Y + 0.095 + hover_wave * 0.025 - crouch * 0.32
		hips_rot = Vector3(pitch, 0.32, bank)
		torso_rot = Vector3(0.16 if actually_moved else 0.03, -0.24, bank * 0.5)
		leg_l_rot = Vector3(-0.34 - crouch, 0.0, 0.025)
		shin_l_rot = Vector3(0.33 + crouch * 2.0, 0.0, 0.0)
		leg_r_rot = Vector3(0.08 - crouch, 0.0, -0.025)
		shin_r_rot = Vector3(0.18 + crouch * 2.0, 0.0, 0.0)
		# Sword-immortal stance: right hand in sword seal forward, left hand behind back
		arm_r_rot = Vector3(-0.78, 0.15, -0.18)
		forearm_r_rot = Vector3(-0.82, 0.0, 0.0)
		arm_l_rot = Vector3(0.45, 0.0, 0.18)
		forearm_l_rot = Vector3(-0.55, 0.0, 0.0)
		hair_rot.x = (0.42 if actually_moved else 0.12) + hover_wave * 0.06
		sword_y = 0.06 + hover_wave * 0.025
		sword_rot = Vector3(pitch, 0.0, bank + sin(anim_time * 0.5) * 0.018)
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

	if mode != "ground" and active_action in ["punch", "punch_2", "kick"]:
		var phase := 1.0 - action_timer / action_duration
		var response := lerpf(22.0, 500.0, smoothstep(0.0, MeleePose.contact_phase(active_action), phase))
		blend = 1.0 - exp(-response * delta)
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
	PlayerSkin.animate_silk(rig, anim_time)
	_wing_l.rotation = _wing_l.rotation.lerp(wing_l_rot, blend)
	_wing_r.rotation = _wing_r.rotation.lerp(wing_r_rot, blend)
	_sword_mount.position.y = lerpf(_sword_mount.position.y, sword_y, blend)
	_sword_mount.rotation = _sword_mount.rotation.lerp(sword_rot, blend)

	if state in ["walk", "run"]:
		_check_footstep_dust(state == "run")

func _check_footstep_dust(is_run: bool) -> void:
	var step_half: int = int(floor(_stride_phase / PI))
	if _last_step_half < 0:
		_last_step_half = step_half
		return
	if step_half == _last_step_half:
		return
	_last_step_half = step_half
	var shin: Node3D = _shin_l if step_half == 0 else _shin_r
	var contact: Vector3 = shin.to_global(Vector3(0.0, -0.345, 0.032))
	contact.y = _sample_terrain_height(contact.x, contact.z)
	_spawn_footstep_dust(1.15 if is_run else 0.85, contact)

func _spawn_footstep_dust(puff_scale: float = 0.9, contact: Vector3 = global_position) -> void:
	if world != null and world.has_method("spawn_dust"):
		world.spawn_dust(contact, puff_scale)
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
	puff.global_position = contact + Vector3(0.0, 0.08, 0.0)
	var tw := puff.create_tween()
	tw.set_parallel(true)
	tw.tween_property(puff, "scale", Vector3.ONE * 1.9, 0.28)
	tw.tween_property(puff, "position:y", puff.position.y + 0.22, 0.28)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.28)
	tw.chain().tween_callback(puff.queue_free)

func update_mouse_aim(target_world: Vector3) -> void:
	aim_target = target_world
	has_aim_target = true
	var delta_xz := Vector3(target_world.x - global_position.x, 0.0, target_world.z - global_position.z)
	if delta_xz.length_squared() > 0.04:
		aim_facing = delta_xz.normalized()
	var aim_delta: Vector3 = target_world - (global_position + Vector3(0.0, 0.95, 0.0))
	if aim_delta.length_squared() > 0.04:
		aim_dir_3d = aim_delta.normalized()

func face_aim(dir_3d: Vector3) -> void:
	aim_facing = _normalize_xz(dir_3d, facing)
	if dir_3d.length_squared() > 0.0001:
		aim_dir_3d = dir_3d.normalized()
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
