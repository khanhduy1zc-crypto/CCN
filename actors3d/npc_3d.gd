extends CharacterBody3D
class_name Npc3D

# Articulated 3D NPC with role-themed cultivation outfits, floating billboard nameplate,
# anchor wandering with dwell pauses, and smooth turn-to-player interaction.

const RigBuilderScript: GDScript = preload("res://actors3d/rig_builder_3d.gd")

const NPC_WALK_SPEED: float = 2.2
const BASE_HIPS_Y: float = 0.82
const GRAVITY: float = 22.0

var game
var area
var world
var npc_info: Dictionary = {}
var anchor: Vector3 = Vector3.ZERO
var target: Vector3 = Vector3.ZERO
var facing: Vector3 = Vector3(0.0, 0.0, 1.0)
var think_timer: float = 0.0
var dwell_timer: float = 0.0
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
var nameplate: Label3D

var _move_vel: Vector3 = Vector3.ZERO
var _near_distance: float = 14.0
var _important: bool = false
var _turn_target: Vector3 = Vector3.ZERO
var _turning_to_player: bool = false

static func palette_for_role(role: String, special: String = "") -> Dictionary:
	var key: String = role.to_lower()
	if key == "villager" and special != "":
		var sp: String = special.to_lower()
		if sp in ["elder", "guard", "merchant", "herbalist", "waiter", "smith", "cultivator"]:
			key = sp
	var pal: Dictionary
	match key:
		"elder":
			pal = {
				"robe": Color(0.24, 0.24, 0.30),
				"robe_trim": Color(0.76, 0.64, 0.30),
				"sash": Color(0.18, 0.45, 0.40),
				"trousers": Color(0.12, 0.12, 0.16),
				"hair": Color(0.84, 0.84, 0.86),
				"hair_pin": Color(0.86, 0.72, 0.32)
			}
		"guard":
			pal = {
				"robe": Color(0.16, 0.18, 0.22),
				"robe_trim": Color(0.56, 0.58, 0.64),
				"sash": Color(0.64, 0.16, 0.14),
				"trousers": Color(0.10, 0.10, 0.12),
				"hair": Color(0.08, 0.08, 0.10),
				"hair_pin": Color(0.70, 0.72, 0.76)
			}
		"merchant":
			pal = {
				"robe": Color(0.18, 0.26, 0.38),
				"robe_trim": Color(0.80, 0.64, 0.26),
				"sash": Color(0.68, 0.48, 0.16),
				"trousers": Color(0.12, 0.14, 0.18),
				"hair": Color(0.10, 0.09, 0.09),
				"hair_pin": Color(0.85, 0.70, 0.28)
			}
		"herbalist":
			pal = {
				"robe": Color(0.16, 0.32, 0.24),
				"robe_trim": Color(0.58, 0.70, 0.46),
				"sash": Color(0.46, 0.34, 0.20),
				"trousers": Color(0.12, 0.16, 0.14),
				"hair": Color(0.12, 0.10, 0.10),
				"hair_pin": Color(0.46, 0.82, 0.56)
			}
		"waiter":
			pal = {
				"robe": Color(0.66, 0.60, 0.50),
				"robe_trim": Color(0.42, 0.34, 0.26),
				"sash": Color(0.36, 0.22, 0.14),
				"trousers": Color(0.18, 0.16, 0.14),
				"hair": Color(0.09, 0.09, 0.10),
				"hair_pin": Color(0.58, 0.46, 0.32)
			}
		"smith":
			pal = {
				"robe": Color(0.24, 0.18, 0.16),
				"robe_trim": Color(0.52, 0.30, 0.20),
				"sash": Color(0.66, 0.32, 0.14),
				"trousers": Color(0.12, 0.10, 0.10),
				"hair": Color(0.10, 0.08, 0.08),
				"hair_pin": Color(0.72, 0.48, 0.30)
			}
		"cultivator":
			pal = {
				"robe": Color(0.18, 0.34, 0.44),
				"robe_trim": Color(0.54, 0.82, 0.86),
				"sash": Color(0.84, 0.88, 0.92),
				"trousers": Color(0.12, 0.16, 0.22),
				"hair": Color(0.08, 0.09, 0.12),
				"hair_pin": Color(0.44, 0.88, 0.94)
			}
		_:
			pal = {
				"robe": Color(0.34, 0.31, 0.24),
				"robe_trim": Color(0.48, 0.44, 0.34),
				"sash": Color(0.42, 0.26, 0.18),
				"trousers": Color(0.16, 0.15, 0.13),
				"hair": Color(0.10, 0.09, 0.09),
				"hair_pin": Color(0.56, 0.48, 0.36)
			}
	pal["prop_role"] = key
	return pal

func initialize(data: Dictionary, world_ref: Node, main: Node) -> void:
	npc_info = data.duplicate(true)
	world = world_ref
	area = world_ref
	game = main
	anchor = _resolve_spawn_world(data, world_ref)
	position = anchor
	target = anchor
	dwell_timer = randf_range(0.4, 1.8)

func _resolve_spawn_world(data: Dictionary, world_ref: Node) -> Vector3:
	if data.has("world_pos") and data["world_pos"] is Vector3:
		var wp: Vector3 = data["world_pos"]
		wp.y = _sample_terrain_height(wp.x, wp.z)
		return wp
	var cell := Vector2i(int(data.get("x", 0)), int(data.get("y", 0)))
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

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	var col := CollisionShape3D.new()
	col.name = "BodyCollider"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.40
	cap.height = 1.60
	col.shape = cap
	col.position = Vector3(0.0, 0.80, 0.0)
	add_child(col)

	var role: String = str(npc_info.get("role", "villager"))
	var special: String = str(npc_info.get("special", ""))
	rig = RigBuilderScript.build_humanoid_rig(palette_for_role(role, special))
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

	var display_name: String = str(npc_info.get("name", npc_info.get("label", "")))
	if display_name != "":
		_important = special != "" or role in ["elder", "merchant", "herbalist", "cultivator", "guard"]
		_near_distance = 22.0 if _important else 14.0
		nameplate = Label3D.new()
		nameplate.name = "Nameplate"
		nameplate.text = display_name
		nameplate.position = Vector3(0.0, 2.25, 0.0)
		nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		nameplate.fixed_size = true
		nameplate.pixel_size = 0.00049
		nameplate.font_size = 34
		nameplate.outline_size = 10
		nameplate.modulate = Color("f0e2be") if _important else Color("dff4e6")
		nameplate.outline_modulate = Color(0.03, 0.06, 0.07, 0.95)
		add_child(nameplate)
		_add_name_backing(display_name)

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

# Same billboard and font metrics as the text. A horizontal fade keeps
# long Vietnamese names readable against bright plaster and lanterns.
func _add_name_backing(display_name: String) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, nameplate.font_size).x
	var ramp := Gradient.new()
	var ink := Color("0b1c21bd")
	ramp.offsets = PackedFloat32Array([0.0, 0.12, 0.88, 1.0])
	ramp.colors = PackedColorArray([Color(ink, 0), ink, ink, Color(ink, 0)])
	var strip := GradientTexture2D.new()
	strip.gradient = ramp
	strip.width = 64
	strip.height = 4
	strip.fill_to = Vector2.RIGHT
	var backing := Sprite3D.new()
	backing.name = "NameBacking"
	backing.texture = strip
	backing.pixel_size = nameplate.pixel_size
	backing.scale = Vector3((width + 88.0) / strip.width, 53.0 / strip.height, 1.0)
	backing.fixed_size = true
	backing.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	backing.render_priority = -2
	backing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nameplate.add_child(backing)

func _update_nameplate_visibility() -> void:
	if nameplate == null:
		return
	if game == null or game.get("player") == null:
		nameplate.visible = true
		return
	var player_node: Node3D = game.player as Node3D
	if player_node == null:
		return
	var dist: float = global_position.distance_to(player_node.global_position)
	nameplate.visible = dist <= _near_distance

func _physics_process(delta: float) -> void:
	_update_nameplate_visibility()
	if _turning_to_player:
		var yaw_target: float = atan2(_turn_target.x, _turn_target.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, yaw_target, minf(1.0, delta * 12.0))
		if absf(angle_difference(visual_root.rotation.y, yaw_target)) < 0.05:
			_turning_to_player = false

	if bool(npc_info.get("stationary", false)):
		_move_vel = Vector3.ZERO
		_snap_to_terrain(delta)
		_animate_npc(delta, false, 0.0)
		return

	if game != null and game.get("player") != null:
		var p: Node3D = game.player as Node3D
		if p != null and global_position.distance_to(p.global_position) > 48.0:
			_move_vel = Vector3.ZERO
			_animate_npc(delta, false, 0.0)
			return

	if dwell_timer > 0.0:
		dwell_timer = maxf(0.0, dwell_timer - delta)
		_move_vel = _move_vel.move_toward(Vector3.ZERO, 14.0 * delta)
		_snap_to_terrain(delta)
		_animate_npc(delta, false, 0.0)
		return

	think_timer -= delta
	if think_timer <= 0.0:
		think_timer = randf_range(1.6, 3.2)
		var flat_anchor := Vector2(anchor.x, anchor.z)
		var flat_pos := Vector2(global_position.x, global_position.z)
		if flat_pos.distance_to(flat_anchor) > 9.0:
			target = anchor
		else:
			var picked := anchor
			for _i in range(6):
				var angle: float = randf_range(0.0, TAU)
				var radius: float = randf_range(1.8, 5.5)
				var cx: float = anchor.x + cos(angle) * radius
				var cz: float = anchor.z + sin(angle) * radius
				if _is_point_walkable(cx, cz):
					picked = Vector3(cx, _sample_terrain_height(cx, cz), cz)
					break
			target = picked

	var to_target := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	if to_target.length() < 0.45:
		dwell_timer = randf_range(1.6, 3.4)
		_move_vel = Vector3.ZERO
		_snap_to_terrain(delta)
		_animate_npc(delta, false, 0.0)
		return

	var dir: Vector3 = to_target.normalized()
	facing = dir
	_move_vel = _move_vel.move_toward(dir * NPC_WALK_SPEED, 12.0 * delta)

	var next_x: float = global_position.x + _move_vel.x * delta
	var next_z: float = global_position.z + _move_vel.z * delta
	if not _is_point_walkable(next_x, global_position.z):
		_move_vel.x = 0.0
	if not _is_point_walkable(global_position.x, next_z):
		_move_vel.z = 0.0

	velocity.x = _move_vel.x
	velocity.z = _move_vel.z
	_apply_gravity(delta)
	var before_xz := Vector2(global_position.x, global_position.z)
	move_and_slide()
	_clamp_terrain()
	var after_xz := Vector2(global_position.x, global_position.z)
	var actual_speed: float = after_xz.distance_to(before_xz) / maxf(delta, 0.0001)

	if not _turning_to_player:
		var target_yaw: float = atan2(facing.x, facing.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, minf(1.0, delta * 10.0))

	if actual_speed > 0.25:
		_animate_npc(delta, true, actual_speed / NPC_WALK_SPEED)
	else:
		dwell_timer = randf_range(0.8, 1.8)
		_move_vel = Vector3.ZERO
		_animate_npc(delta, false, 0.0)

func _apply_gravity(delta: float) -> void:
	var gy: float = _sample_terrain_height(global_position.x, global_position.z)
	if not is_on_floor() and global_position.y > gy + 0.02:
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0

func _clamp_terrain() -> void:
	var gy: float = _sample_terrain_height(global_position.x, global_position.z)
	if global_position.y <= gy + 0.08 or (velocity.y <= 0.0 and global_position.y - gy < 0.30):
		global_position.y = gy
		velocity.y = maxf(0.0, velocity.y)

func _snap_to_terrain(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_apply_gravity(delta)
	move_and_slide()
	_clamp_terrain()

func _animate_npc(delta: float, walking: bool, speed_ratio: float) -> void:
	var blend: float = minf(1.0, delta * 14.0)
	var hips_y: float = BASE_HIPS_Y
	var torso_rot := Vector3.ZERO
	var hair_rot := Vector3.ZERO
	var arm_l_rot := Vector3(0.0, 0.0, 0.08)
	var forearm_l_rot := Vector3(-0.20, 0.0, 0.0)
	var arm_r_rot := Vector3(0.0, 0.0, -0.08)
	var forearm_r_rot := Vector3(-0.20, 0.0, 0.0)
	var leg_l_rot := Vector3.ZERO
	var shin_l_rot := Vector3.ZERO
	var leg_r_rot := Vector3.ZERO
	var shin_r_rot := Vector3.ZERO

	if walking:
		anim_time += delta * 6.8 * clampf(speed_ratio, 0.65, 1.25)
		var s: float = sin(anim_time)
		var c: float = cos(anim_time)
		leg_l_rot.x = -s * 0.42
		leg_r_rot.x = s * 0.42
		shin_l_rot.x = clampf(0.10 + maxf(0.0, -c) * 0.42, 0.04, 0.65)
		shin_r_rot.x = clampf(0.10 + maxf(0.0, c) * 0.42, 0.04, 0.65)
		arm_l_rot = Vector3(s * 0.36, 0.0, 0.09)
		var npc_role: String = str(npc_info.get("role", "")).to_lower()
		var arm_r_amp: float = 0.12 if npc_role in ["guard", "elder"] else 0.36
		arm_r_rot = Vector3(-s * arm_r_amp, 0.0, -0.09)
		forearm_l_rot.x = -0.28
		forearm_r_rot.x = -0.34 if npc_role in ["guard", "elder"] else -0.28
		hips_y = BASE_HIPS_Y + absf(s) * 0.024
		torso_rot = Vector3(0.05, s * 0.05, 0.0)
		hair_rot.x = 0.12 + absf(s) * 0.06
	else:
		anim_time += delta * 2.1
		var b: float = sin(anim_time)
		hips_y = BASE_HIPS_Y + b * 0.010
		arm_l_rot = Vector3(0.02 * b, 0.0, 0.08)
		arm_r_rot = Vector3(-0.02 * b, 0.0, -0.08)
		hair_rot.x = 0.05 + b * 0.02

	_hips.position.y = lerpf(_hips.position.y, hips_y, blend)
	_torso.rotation = _torso.rotation.lerp(torso_rot, blend)
	_hair_tail.rotation = _hair_tail.rotation.lerp(hair_rot, blend)
	_arm_l.rotation = _arm_l.rotation.lerp(arm_l_rot, blend)
	_forearm_l.rotation = _forearm_l.rotation.lerp(forearm_l_rot, blend)
	_arm_r.rotation = _arm_r.rotation.lerp(arm_r_rot, blend)
	_forearm_r.rotation = _forearm_r.rotation.lerp(forearm_r_rot, blend)
	_leg_l.rotation = _leg_l.rotation.lerp(leg_l_rot, blend)
	_shin_l.rotation = _shin_l.rotation.lerp(shin_l_rot, blend)
	_leg_r.rotation = _leg_r.rotation.lerp(leg_r_rot, blend)
	_shin_r.rotation = _shin_r.rotation.lerp(shin_r_rot, blend)
	RigBuilderScript.animate_silk(rig, anim_time)

func turn_to_player() -> void:
	if game == null or game.get("player") == null:
		return
	var p: Node3D = game.player as Node3D
	if p == null:
		return
	var delta_xz := Vector3(p.global_position.x - global_position.x, 0.0, p.global_position.z - global_position.z)
	if delta_xz.length_squared() > 0.001:
		facing = delta_xz.normalized()
		_turn_target = facing
		_turning_to_player = true
		dwell_timer = maxf(dwell_timer, 2.2)
