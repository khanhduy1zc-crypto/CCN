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
var speech_bubble: Label3D
var _speech_timer: float = 4.0
var _speech_index: int = 0
var _speaking: bool = false
var _base_yaw: float = 0.0
var _has_base_yaw: bool = false
var _wander_radius: float = 5.5
var _walk_speed: float = NPC_WALK_SPEED

# Short ambient lines so the village talks to itself between quests.
# Flavor follows Cổ Chân Nhân: khai khiếu, nguyên thạch, cổ trùng, gia tộc.
const AMBIENT_LINES: Dictionary = {
	"elder": ["Khai khiếu là cửa ải đầu tiên.", "Tư chất chỉ là khởi đầu thôi."],
	"waiter": ["Khách quan, trà trúc mới pha!", "Quán trọ còn phòng thượng hạng."],
	"merchant": ["Cổ trùng tốt không rẻ đâu.", "Nguyên thạch đủ, hàng sẽ tới."],
	"herbalist": ["Dược thảo phải hái lúc sương tan.", "Đừng nhầm độc thảo với linh thảo."],
	"guard": ["Cổng trại không phận sự miễn vào.", "Đêm nay tuần sơn gấp đôi."],
	"villager_0": ["Mai là ngày khai khiếu rồi...", "Không biết tư chất ta mấy phần?"],
	"villager_1": ["Ta luyện được nguyệt quang cổ rồi!", "Học đường hôm nay đông thật."],
	"villager_2": ["Trà này hái trên Thanh Mao Sơn.", "Uống một chén cho ấm bụng đi."],
	"villager_3": ["Gỗ trúc này làm cán thương tốt.", "Sửa xong mái nhà là tới mùa mưa."],
	"villager_4": ["Sư phụ dặn phơi thuốc ba nắng.", "Cổ trùng cũng cần ăn đúng bữa."],
	"student_a": ["Ngươi đoán tư chất ai cao nhất?", "Ta chỉ mong được ba phần tư chất."],
	"student_b": ["Phương Nguyên chắc chắn là giáp đẳng!", "Đừng nói bậy, khai khiếu mới biết."],
	"herb_vendor": ["Dược thảo tươi, mới hái sáng nay!", "Mua hai bó tặng một bó lá trúc."],
	"gufood_vendor": ["Cổ thực cho nguyệt quang cổ đây!", "Nuôi cổ tốn nguyên thạch lắm..."],
	"herb_customer": ["Cho ta một bó thanh tâm thảo.", "Giá này hơi chát đấy chị Liễu."],
	"tea_guest": ["Trà ở sơn trại vẫn là nhất.", "Nghe nói ngoài trại có sói dữ."],
	"village_child": ["Ta sẽ thành cổ sư mạnh nhất!", "Chạy nhanh lên, sắp tới giờ học!"],
	"chicken_granny": ["Gà ăn no mới đẻ trứng to.", "Hồi trẻ ta cũng từng khai khiếu."],
	"hunter": ["Dấu lợn rừng còn mới lắm.", "Vào rừng nhớ mang theo cổ trùng."],
	"peddler": ["Hàng từ chợ dưới núi đây!", "Đường xa, giá phải chăng thôi."],
	"market_0": ["Đi thêm nửa ngày là tới sơn trại.", "Trời sắp mưa rồi, tìm chỗ trú thôi."],
	"market_1": ["Củi này đốt được cả mùa đông.", "Trên núi dạo này nhiều thú dữ."],
}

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
	_has_base_yaw = data.has("face_yaw")
	_base_yaw = float(data.get("face_yaw", 0.0))
	_wander_radius = float(data.get("wander_radius", 5.5))
	_walk_speed = float(data.get("walk_speed", NPC_WALK_SPEED))
	# Stagger first lines deterministically so neighbours alternate talking.
	_speech_timer = 2.0 + float(absi(str(data.get("id", "")).hash()) % 1000) / 100.0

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
	var visual_scale: float = float(npc_info.get("visual_scale", 1.0))
	if not is_equal_approx(visual_scale, 1.0):
		visual_root.scale = Vector3.ONE * visual_scale
	if _has_base_yaw:
		visual_root.rotation.y = _base_yaw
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
		_add_label_backing(nameplate, display_name, Color("0b1c21bd"))
		speech_bubble = Label3D.new()
		speech_bubble.name = "SpeechBubble"
		speech_bubble.position = Vector3(0.0, 3.32, 0.0)
		speech_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		speech_bubble.fixed_size = true
		speech_bubble.pixel_size = 0.00046
		speech_bubble.font_size = 32
		speech_bubble.outline_size = 8
		speech_bubble.modulate = Color("fff3d6")
		speech_bubble.outline_modulate = Color(0.05, 0.10, 0.10, 0.95)
		speech_bubble.visible = false
		add_child(speech_bubble)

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
func _add_label_backing(label: Label3D, text: String, ink: Color) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x
	var ramp := Gradient.new()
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
	backing.pixel_size = label.pixel_size
	backing.scale = Vector3((width + 88.0) / strip.width, 53.0 / strip.height, 1.0)
	backing.fixed_size = true
	backing.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	backing.render_priority = -2
	backing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.add_child(backing)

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

func _ambient_lines() -> Array:
	var npc_id: String = str(npc_info.get("id", ""))
	if AMBIENT_LINES.has(npc_id):
		return AMBIENT_LINES[npc_id]
	return []

func _update_speech(delta: float) -> void:
	if speech_bubble == null:
		return
	var lines: Array = _ambient_lines()
	if lines.is_empty():
		speech_bubble.visible = false
		_speaking = false
		return
	_speech_timer -= delta
	if _speech_timer > 0.0:
		return
	if _speaking:
		_speaking = false
		speech_bubble.visible = false
		_speech_index = (_speech_index + 1) % lines.size()
		_speech_timer = 9.0 + float((_speech_index * 37 + absi(str(npc_info.get("id", "")).hash())) % 600) / 100.0
		return
	# Only talk when the player is close enough to read it.
	if game != null and game.get("player") != null:
		var p: Node3D = game.player as Node3D
		if p != null and global_position.distance_to(p.global_position) > 16.0:
			_speech_timer = 1.5
			return
	_speaking = true
	speech_bubble.text = str(lines[_speech_index % lines.size()])
	for child in speech_bubble.get_children():
		child.queue_free()
	_add_label_backing(speech_bubble, speech_bubble.text, Color("17332bd9"))
	speech_bubble.visible = true
	_speech_timer = 3.6

func _face_nearest_npc(delta: float) -> void:
	if _turning_to_player or game == null or game.get("active_npcs") == null:
		return
	var best: Node3D = null
	var best_dist: float = 7.0
	for other in game.active_npcs:
		if other == self or not (other is Node3D) or not is_instance_valid(other):
			continue
		var dist: float = global_position.distance_to(other.global_position)
		if dist < best_dist:
			best_dist = dist
			best = other
	if best != null:
		var to_other := Vector3(best.global_position.x - global_position.x, 0.0, best.global_position.z - global_position.z)
		if to_other.length_squared() > 0.04:
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(to_other.x, to_other.z), minf(1.0, delta * 5.0))

func _physics_process(delta: float) -> void:
	_update_nameplate_visibility()
	_update_speech(delta)
	if _turning_to_player:
		var yaw_target: float = atan2(_turn_target.x, _turn_target.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, yaw_target, minf(1.0, delta * 12.0))
		if absf(angle_difference(visual_root.rotation.y, yaw_target)) < 0.05:
			_turning_to_player = false

	if bool(npc_info.get("stationary", false)):
		if _has_base_yaw and not _turning_to_player:
			visual_root.rotation.y = _base_yaw + sin(anim_time * 0.45) * 0.10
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
		_face_nearest_npc(delta)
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
				var radius: float = randf_range(minf(1.8, _wander_radius * 0.5), _wander_radius)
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
	_move_vel = _move_vel.move_toward(dir * _walk_speed, 12.0 * delta)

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
		_animate_npc(delta, true, actual_speed / _walk_speed)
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
		if _speaking:
			# Talk with the hands: raised forearm, small nods.
			arm_r_rot = Vector3(-0.55 + 0.16 * sin(anim_time * 3.4), 0.0, -0.22)
			forearm_r_rot = Vector3(-0.85 + 0.22 * sin(anim_time * 3.4 + 0.6), 0.0, 0.0)
			arm_l_rot = Vector3(-0.18 + 0.08 * sin(anim_time * 2.2), 0.0, 0.16)
			torso_rot = Vector3(0.04 + 0.03 * sin(anim_time * 3.4), 0.06 * sin(anim_time * 1.7), 0.0)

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
