extends "res://actors3d/enemy_3d.gd"
class_name Boar3D

# Ironhide wild boar / Boar King with forage-alert-charge-recover cycle,
# concealed ambush state, pulsing 3D red telegraph ring + charge lane, and boss shockwave stomp.

const FORAGE_SPEED: float = 3.2
const CHARGE_SPEED: float = 14.5
const CHARGE_SECONDS: float = 0.65
const CHARGE_DAMAGE: int = 13
const BOSS_STOMP_DAMAGE: int = 10
const BOSS_STOMP_RADIUS: float = 4.5
const BOSS_CHARGE_RADIUS := 2.1
const BOSS_CHARGE_DISTANCE := 8.0
const BOSS_WINDUP := 1.0
const LOCK_SECONDS := 0.75
const STOMP_WINDUP := 1.05
const BREAK_SECONDS := 2.4

var ai_clock: float = 0.0
var charge_time: float = 0.0
var recovery_time: float = 0.0
var warning_time: float = 0.0
var attack_gap: float = 0.0
var stomp_flash: float = 0.0
var charge_direction: Vector3 = Vector3(0.0, 0.0, 1.0)
var charge_has_hit: bool = false
var lane_locked := false
var stomp_broken := false
var forage_target: Vector3 = Vector3.ZERO
var concealed: bool = false
var reveal_timer: float = 0.0
var alert_distance: float = 14.0

var _charge_lane: MeshInstance3D
var _stomp_ring: MeshInstance3D
var _stomp_mat: StandardMaterial3D

func is_boss() -> bool:
	return bool(spec.get("is_boar_boss", false)) or super.is_boss()

func display_title() -> String:
	var custom: String = str(spec.get("name", ""))
	if custom != "":
		return custom
	return "Thiết Bì Trư Vương" if is_boss() else "Lợn rừng"

func initialize(data: Dictionary, world_ref: Node, main: Node) -> void:
	super.initialize(data, world_ref, main)
	state = "forage"
	max_hp = float(data.get("hp", 58.0))
	hp = max_hp
	awareness = 18.0 if is_boss() else 14.5
	alert_distance = 17.5 if is_boss() else 13.5
	concealed = bool(data.get("concealed", false))
	revealed = not concealed
	forage_target = anchor

func _build_beast_rig() -> Dictionary:
	_beast_scale = 1.55 if is_boss() else 1.0
	return RigBuilderScript.build_boar_rig(is_boss(), _beast_scale)

func _ready() -> void:
	super._ready()
	if _telegraph_root != null:
		_telegraph_root.queue_free()
	_build_telegraph_ring(BOSS_STOMP_RADIUS if is_boss() else 2.2)

	# Forward charge-direction indicator strip inside telegraph root
	var lane_mat := StandardMaterial3D.new()
	lane_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lane_mat.albedo_color = Color(1.0, 0.30, 0.18, 0.72)
	var lane_len: float = BOSS_CHARGE_DISTANCE if is_boss() else 5.5
	_charge_lane = MeshInstance3D.new()
	_charge_lane.name = "ChargeLane"
	_charge_lane.material_override = lane_mat
	_charge_lane.position = Vector3(0.0, 0.02, lane_len * 0.5)
	_charge_lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_telegraph_root.add_child(_charge_lane)
	if is_boss():
		lane_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_charge_lane.mesh = _build_boss_lane(lane_len)
	else:
		var lane_mesh := BoxMesh.new()
		lane_mesh.size = Vector3(0.45 * _beast_scale, 0.02, lane_len)
		_charge_lane.mesh = lane_mesh

	# Boss shockwave stomp expanding ring
	_stomp_mat = StandardMaterial3D.new()
	_stomp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_stomp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_stomp_mat.albedo_color = Color(1.0, 0.42, 0.18, 0.0)
	var stomp_torus := TorusMesh.new()
	stomp_torus.inner_radius = BOSS_STOMP_RADIUS - 0.25
	stomp_torus.outer_radius = BOSS_STOMP_RADIUS
	stomp_torus.rings = 36
	stomp_torus.ring_segments = 12
	_stomp_ring = MeshInstance3D.new()
	_stomp_ring.name = "StompShockwave"
	_stomp_ring.mesh = stomp_torus
	_stomp_ring.material_override = _stomp_mat
	_stomp_ring.position = Vector3(0.0, 0.08, 0.0)
	_stomp_ring.visible = false
	_stomp_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_stomp_ring)

	hp_label.position = Vector3(0.0, 1.15 * _beast_scale + 0.25, 0.0)
	_refresh_hp()
	_apply_visibility()

func _build_boss_lane(lane_len: float) -> ImmediateMesh:
	# A swept circle, including the two end caps where contact still counts.
	var vertices := PackedVector3Array()
	for i in 34:
		var angle := PI * float(i % 17) / 16.0
		var sign_z := 1.0 if i < 17 else -1.0
		var edge := Vector3(cos(angle), 0, sin(angle)) * BOSS_CHARGE_RADIUS
		vertices.append((edge + Vector3.BACK * lane_len * 0.5) * sign_z)
	var footprint := ImmediateMesh.new()
	footprint.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in vertices.size():
		footprint.surface_add_vertex(Vector3.ZERO)
		footprint.surface_add_vertex(vertices[i])
		footprint.surface_add_vertex(vertices[(i + 1) % vertices.size()])
	footprint.surface_end()
	return footprint

func _apply_visibility() -> void:
	var alpha: float = 1.0 if revealed else 0.20
	for mi in _mesh_nodes:
		var mat := mi.material_override as StandardMaterial3D
		if mat != null:
			if not mi.has_meta("base_albedo"):
				mi.set_meta("base_albedo", mat.albedo_color)
			var base_col: Color = mi.get_meta("base_albedo")
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if alpha < 0.999 else BaseMaterial3D.TRANSPARENCY_DISABLED
			mat.albedo_color = Color(base_col.r, base_col.g, base_col.b, alpha)
	if _shadow != null:
		var smat := _shadow.material_override as StandardMaterial3D
		if smat != null:
			smat.albedo_color.a = 0.38 if revealed else 0.12
	if hp_label != null:
		hp_label.visible = revealed and _should_show_hp_label()

func reveal_from_scout(seconds: float) -> void:
	revealed = true
	reveal_timer = maxf(reveal_timer, seconds)
	_apply_visibility()

func _physics_process(delta: float) -> void:
	if game == null or game.get("player") == null or state == "dead":
		return
	if _tick_melee_reaction(delta):
		return
	var player_node := game.player as Node3D
	if player_node == null:
		return
	var distance: float = global_position.distance_to(player_node.global_position)
	if is_boss() and distance > 30.0 and state not in ["forage", "rest"]:
		# A defeat/retreat must not leave a half-finished attack frozen on re-entry.
		_update_telegraph_visual(false, 0.0)
		_stomp_ring.visible = false
		stomp_flash = 0.0
		_move_vel = Vector3.ZERO
		velocity = Vector3.ZERO
		global_position = anchor
		state = "rest"
		ai_clock = 2.0
		attack_gap = 0.0
		return
	if distance > 64.0:
		return

	attack_gap = maxf(0.0, attack_gap - delta)
	if stomp_flash > 0.0:
		stomp_flash = maxf(0.0, stomp_flash - delta)
		var st: float = clampf(1.0 - stomp_flash / 0.32, 0.0, 1.0)
		if _stomp_ring != null:
			_stomp_ring.visible = true
			_stomp_ring.scale = Vector3.ONE * lerpf(0.35, 1.10, st)
			_stomp_mat.albedo_color.a = (1.0 - st) * 0.90
	elif _stomp_ring != null:
		_stomp_ring.visible = false

	if reveal_timer > 0.0:
		reveal_timer = maxf(0.0, reveal_timer - delta)
	if concealed and reveal_timer <= 0.0 and distance > 5.0 and state == "forage":
		revealed = false
	else:
		revealed = true
	_apply_visibility()

	var flinching := flinch_timer > 0.0
	flinch_timer = maxf(0.0, flinch_timer - delta)
	if flinching and not is_boss():
		_update_hit_flash()
		_update_telegraph_visual(false, 0.0)
		_move_vel = Vector3.ZERO
		_animate_beast(delta, "hit", 0.0)
		return

	_update_hit_flash()

	if state == "forage" or state == "rest":
		_update_telegraph_visual(false, 0.0)
		if attack_gap <= 0.0 and distance < alert_distance and _can_notice_player(player_node) and not _is_player_dead():
			_begin_alert()
			revealed = true
			_apply_visibility()
		elif state == "rest":
			_move_vel = _move_vel.move_toward(Vector3.ZERO, 14.0 * delta)
			_slide_move_3d(Vector3.ZERO, 14.0, delta)
			_animate_beast(delta, "idle", 0.0)
			ai_clock -= delta
			if ai_clock <= 0.0:
				state = "forage"
				ai_clock = 1.4
		else:
			ai_clock -= delta
			if Vector2(global_position.x, global_position.z).distance_to(Vector2(forage_target.x, forage_target.z)) < 1.2 or ai_clock <= 0.0:
				forage_target = _random_home_point()
				ai_clock = 3.2
			if not _step_towards(forage_target, FORAGE_SPEED, delta):
				state = "rest"
				ai_clock = 1.6

	if state == "alert":
		_move_vel = _move_vel.move_toward(Vector3.ZERO, 22.0 * delta)
		_slide_move_3d(Vector3.ZERO, 22.0, delta)
		if not lane_locked:
			facing = _normalize_xz(player_node.global_position - global_position, facing)
			if is_boss() and warning_time <= LOCK_SECONDS:
				lane_locked = true
				charge_direction = facing
		var yaw: float = atan2(facing.x, facing.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, yaw, minf(1.0, delta * 14.0))
		if _telegraph_root != null:
			_telegraph_root.rotation.y = yaw if is_boss() else visual_root.rotation.y
		warning_time -= delta
		var progress: float = clampf(1.0 - warning_time / (BOSS_WINDUP if is_boss() else 0.76), 0.0, 1.0)
		_update_telegraph_visual(true, progress)
		if is_boss():
			_charge_lane.visible = true
			_telegraph_ring.visible = false
			_telegraph_disc.visible = false
			var paint := _charge_lane.material_override as StandardMaterial3D
			paint.albedo_color = Color(1.0, 0.14, 0.06, 0.38 + 0.25 * progress) if lane_locked else Color(1.0, 0.68, 0.12, 0.40)
		_animate_beast(delta, "attack", 0.0)
		if warning_time <= 0.0:
			_update_telegraph_visual(false, 0.0)
			if not lane_locked:
				charge_direction = _normalize_xz(player_node.global_position - global_position, facing)
			facing = charge_direction
			visual_root.rotation.y = atan2(facing.x, facing.z)
			charge_time = BOSS_CHARGE_DISTANCE / CHARGE_SPEED if is_boss() else CHARGE_SECONDS
			charge_has_hit = false
			state = "charge"
	elif state == "charge":
		_update_telegraph_visual(false, 0.0)
		facing = charge_direction
		visual_root.rotation.y = atan2(facing.x, facing.z)
		# Launch at full speed. The old acceleration started below the obstruction
		# threshold and cancelled the entire charge on its first physics tick.
		var launch_speed := CHARGE_SPEED * minf(1.0, charge_time / delta)
		var accel := CHARGE_SPEED / delta if is_boss() else 60.0
		var actual_speed := _slide_move_3d(charge_direction * launch_speed, accel, delta)
		_animate_beast(delta, "charge", maxf(1.0, actual_speed / CHARGE_SPEED))
		var hit_radius: float = BOSS_CHARGE_RADIUS if is_boss() else 2.0
		if not charge_has_hit and global_position.distance_to(player_node.global_position) < hit_radius:
			if game.has_method("damage_player"):
				game.damage_player(CHARGE_DAMAGE)
			charge_has_hit = true
		if actual_speed < CHARGE_SPEED * 0.20 or (is_boss() and is_on_wall()):
			charge_time = 0.0
		charge_time -= delta
		if charge_time <= 0.0:
			_move_vel = Vector3.ZERO
			velocity = Vector3.ZERO
			state = "stomp" if is_boss() else "recover"
			warning_time = STOMP_WINDUP
			recovery_time = 1.15
			if is_boss():
				_charge_lane.visible = false
				_telegraph_ring.visible = true
				_telegraph_disc.visible = true
				_show_stomp()
	elif state == "stomp":
		warning_time -= delta
		_show_stomp()
		_animate_beast(delta, "attack", 0.0)
		if warning_time <= 0.0:
			_update_telegraph_visual(false, 0.0)
			_trigger_boss_stomp(player_node)
			state = "recover"
			recovery_time = 0.85
	elif state == "recover":
		_update_telegraph_visual(false, 0.0)
		_move_vel = _move_vel.move_toward(Vector3.ZERO, 16.0 * delta)
		_slide_move_3d(Vector3.ZERO, 16.0, delta)
		_animate_beast(delta, "hit" if stomp_broken else "idle", 0.0)
		recovery_time -= delta
		if recovery_time <= 0.0:
			attack_gap = 0.55 if is_boss() else 1.8
			state = "return" if distance > alert_distance * 1.65 or (is_boss() and _is_outside_arena()) else "forage"
	elif state == "return":
		_update_telegraph_visual(false, 0.0)
		if Vector2(global_position.x, global_position.z).distance_to(Vector2(anchor.x, anchor.z)) < 1.5:
			state = "rest"
			ai_clock = 2.0
		else:
			_step_towards(anchor, FORAGE_SPEED * 1.15, delta)

	if state == "forage" and attack_gap <= 0.0 and distance < alert_distance and _can_notice_player(player_node) and not _is_player_dead():
		_begin_alert()
		revealed = true
		_apply_visibility()
	if hp_label != null:
		hp_label.visible = revealed and _should_show_hp_label()

func _begin_alert() -> void:
	state = "alert"
	lane_locked = false
	stomp_broken = false
	warning_time = BOSS_WINDUP if is_boss() else 0.76

func _show_stomp() -> void:
	var progress := clampf(1.0 - warning_time / STOMP_WINDUP, 0.0, 1.0)
	_update_telegraph_visual(true, progress)
	_telegraph_ring.scale = Vector3.ONE
	_telegraph_ring_mat.albedo_color.a = 0.95
	_telegraph_disc_mat.albedo_color.a = 0.16 + progress * 0.38

func on_moon_contact() -> void:
	if not is_boss() or state != "stomp":
		return
	_update_telegraph_visual(false, 0.0)
	stomp_broken = true
	state = "recover"
	recovery_time = BREAK_SECONDS

func _can_notice_player(player_node: Node3D) -> bool:
	if global_position.distance_to(player_node.global_position) > awareness:
		return false
	if _is_outside_arena(1.5):
		return false
	return true

func _random_home_point() -> Vector3:
	for _i in range(10):
		var angle: float = randf_range(0.0, TAU)
		var rad: float = randf_range(2.0, 6.5)
		var nx: float = anchor.x + cos(angle) * rad
		var nz: float = anchor.z + sin(angle) * rad
		if _is_point_walkable(nx, nz):
			return Vector3(nx, _sample_terrain_height(nx, nz), nz)
	return anchor

func _step_towards(destination: Vector3, move_speed: float, delta: float) -> bool:
	var to_dest := Vector3(destination.x - global_position.x, 0.0, destination.z - global_position.z)
	if to_dest.length_squared() <= 0.04:
		return true
	facing = to_dest.normalized()
	visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(facing.x, facing.z), minf(1.0, delta * 10.0))
	var actual_speed: float = _slide_move_3d(facing * move_speed, 16.0, delta)
	if actual_speed <= 0.25:
		_animate_beast(delta, "idle", 0.0)
		return false
	_animate_beast(delta, "walk", actual_speed / maxf(move_speed, 0.1))
	return true

func _trigger_boss_stomp(player_node: Node3D) -> void:
	stomp_flash = 0.32
	if player_node != null and global_position.distance_to(player_node.global_position) <= BOSS_STOMP_RADIUS:
		if game != null and game.has_method("damage_player"):
			game.damage_player(BOSS_STOMP_DAMAGE)

func take_hit(amount: float) -> void:
	revealed = true
	reveal_timer = 4.0
	super.take_hit(amount)
	if is_boss():
		if state in ["forage", "rest"] and attack_gap <= 0.0 and not _is_outside_arena():
			_begin_alert()
	elif state != "dead" and state != "charge":
		state = "alert"
		warning_time = 0.55
	_apply_visibility()

func react_to_melee(direction: Vector3, action: String, stop: float) -> void:
	super.react_to_melee(direction, action, stop)
	if is_boss() and state in ["alert", "charge", "stomp", "recover"]:
		# Preserve contact feedback without pushing the locked lane or stomp.
		stagger_timer = 0.0
		_move_vel = Vector3.ZERO
	if action == "kick" and state == "charge" and not is_boss():
		state = "alert"
		charge_time = 0.0
		warning_time = 0.65
		_update_telegraph_visual(false, 0.0)

func _refresh_hp() -> void:
	if hp_label == null:
		return
	var ratio: float = clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
	var filled: int = roundi(ratio * 8.0)
	var bar: String = ""
	for i in range(8):
		bar += "█" if i < filled else "░"
	hp_label.text = "%s\n[%s] %d/%d" % [display_title(), bar, int(hp), int(max_hp)]
	hp_label.visible = revealed and _should_show_hp_label()
