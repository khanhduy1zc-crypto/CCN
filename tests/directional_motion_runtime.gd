extends SceneTree

const DT := 1.0 / 60.0
var errors: Array[String] = []
var game: Node
var actor: Player3D
var start: Vector3
var target: Node3D

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	game = load("res://scenes/Main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	game.start_mobility_qa()
	actor = game.player
	if actor.rig.hips.get_parent().name != "PhuongNguyen" or actor.rig.wing_mount.get_parent() != actor.rig.torso:
		errors.append("Expected Phuong Nguyen with the original wing mount")
	var face := actor.rig.head as MeshInstance3D
	if face == null:
		push_error("Missing Phuong Nguyen head")
		quit(1)
		return
	var skin := face.get_active_material(0) as StandardMaterial3D
	var original := skin.albedo_color
	actor.hit()
	actor._update_hurt_tint()
	if not skin.vertex_color_use_as_albedo or skin.albedo_color == original or skin == face.mesh.surface_get_material(0):
		errors.append("Missing skin colors or per-player damage flash")
	actor.hurt_timer = 0.0
	actor._update_hurt_tint()
	if skin.albedo_color != original:
		errors.append("Damage flash did not reset")
	start = actor.global_position
	actor.mouse_aim_enabled = true
	# Step synchronously inside a physics frame so live camera input cannot replace aim.
	for part in ["FistL", "FistR", "BootL", "BootR"]:
		var node := actor.find_child(part, true, false) as MeshInstance3D
		if not node or not node.mesh or node.mesh is BoxMesh:
			push_error("Missing sculpted player mesh " + part)
			quit(1)
			return
	_check_stride(Vector3.BACK, Vector3.RIGHT, false)
	_check_stride(Vector3.RIGHT, Vector3.BACK, true)
	_check_stride(Vector3.RIGHT, Vector3.LEFT, false)
	_check_stride(Vector3.FORWARD, Vector3.FORWARD, true)
	_check_stride(Vector3.BACK, Vector3(1, 0, -1).normalized(), false)
	_check_turn()
	_reset(Vector3.RIGHT)
	# Isolate one living enemy. The cross hits and both other swings miss.
	for enemy in game.active_enemies:
		if enemy.hp > 9.0:
			target = enemy
			break
	if not target:
		push_error("No live enemy for melee contact test")
		quit(1)
		return
	game.active_enemies = [target]
	for part in [["punch", "FistL"], ["punch_2", "FistR"], ["kick", "BootR"]]:
		_check_strike(part[0], part[1])
	_check_cast(1, "moon")
	_check_cast(6, "fire")
	for message in errors:
		push_error(message)
	if errors.is_empty():
		print("PASS directional gait, melee reach and aimed Gu casts")
	quit(0 if errors.is_empty() else 1)

func _reset(aim: Vector3) -> void:
	actor.reset_motion()
	actor.global_position = start
	actor.running = false
	actor.update_mouse_aim(start + aim * 12.0 + Vector3.UP)
	for i in 36:
		actor._physics_process(DT)

# Lofted meshes have their origin at the parent joint, away from visible geometry.
func _center(mesh: MeshInstance3D) -> Vector3:
	return mesh.to_global(mesh.get_aabb().get_center())

func _check_stride(aim: Vector3, travel: Vector3, run: bool) -> void:
	_reset(aim)
	actor.running = run
	actor.move_input = Vector2(travel.x, travel.z)
	var left: MeshInstance3D = actor.find_child("BootL", true, false)
	var right: MeshInstance3D = actor.find_child("BootR", true, false)
	var low := INF
	var high := -INF
	var previous := Vector3.ZERO
	var swing := 0.0
	for i in 72:
		actor._physics_process(DT)
		var separation := _center(left) - _center(right)
		if i > 18:
			var along := separation.dot(travel)
			low = minf(low, along)
			high = maxf(high, along)
			# The higher foot should advance while the planted foot moves back.
			swing += (separation - previous).dot(travel) * separation.y
		previous = separation
	if high - low < 0.15 or swing <= 0.0:
		errors.append("Missing directional steps for aim %s, travel %s" % [aim, travel])
	if actor.facing.dot(aim) < 0.99 or actor.visual_root.global_basis.z.normalized().dot(aim) < 0.95:
		errors.append("Movement replaced aim while travelling %s" % travel)
	var speed := actor.RUN_SPEED if run else actor.WALK_SPEED
	if actor.velocity.dot(travel) < speed * 0.98:
		errors.append("Incorrect travel speed along %s" % travel)

func _check_turn() -> void:
	_reset(Vector3.BACK)
	actor.move_input = Vector2.DOWN
	for i in 18:
		actor._physics_process(DT)
	actor.update_mouse_aim(actor.global_position + Vector3.RIGHT * 12.0)
	actor._physics_process(DT)
	var marker: Node3D = actor.get_node_or_null("AimMarker")
	if not marker or marker.global_basis.z.dot(Vector3.RIGHT) < 0.99 or actor.facing.dot(Vector3.RIGHT) < 0.99:
		errors.append("Aim marker and gameplay aim must track the cursor immediately")
	var body_direction := actor.visual_root.global_basis.z.normalized()
	if body_direction.dot(Vector3.BACK) < 0.5 or body_direction.dot(Vector3.RIGHT) <= 0.0:
		errors.append("Body snapped or failed to turn toward new aim")
	if actor.velocity.z < actor.WALK_SPEED * 0.98:
		errors.append("Turning aim interrupted movement")

func _check_strike(action: String, part: String) -> void:
	var limb: MeshInstance3D = actor.find_child(part, true, false)
	var hit := action == "punch_2"
	target.global_position = actor.global_position + Vector3.RIGHT * (1.8 if hit else -1.8)
	var hp: float = target.hp
	game.melee_cooldown = 0.0
	if game.perform_melee_combo() != action or not is_equal_approx(actor.action_timer, 0.36):
		errors.append("Unexpected combo action or timing for " + action)
	var expected := hp - (8.5 if hit else 0.0)
	if not is_equal_approx(target.hp, hp) or _contact():
		errors.append("Damage or flash during windup for " + action)
	var peak := -INF
	var flash: GuVfx3D
	var reach := 0.0
	# Allow local hitstop in addition to the 0.36 s action.
	for i in 30:
		actor._physics_process(DT)
		reach = (_center(limb) - actor.global_position).dot(Vector3.RIGHT)
		peak = maxf(peak, reach)
		var impact := _contact()
		if not flash and not impact and not is_equal_approx(target.hp, hp):
			errors.append("Damage preceded impact for " + action)
			return
		if impact and not flash:
			flash = impact
			if not is_equal_approx(target.hp, expected) or i >= 12:
				errors.append("Damage and contact frame out of sync for " + action)
			if reach < 0.5 or impact.global_position.distance_to(target.global_position + Vector3.UP * 0.85) > 0.5:
				errors.append("Impact appeared outside target or before extension for " + action)
	if hit != is_instance_valid(flash) or not is_equal_approx(target.hp, expected):
		errors.append("Ground contact or damage mismatch for " + action)
	if flash:
		flash._process(flash.duration + DT)
		if _contact():
			errors.append("Lingering or duplicated melee contact")
	if peak < 0.50 or peak - reach < 0.25 or actor.active_action != "":
		errors.append("%s failed to extend along aim and recover" % action)

func _contact() -> GuVfx3D:
	for child in game.actors_root.get_children():
		if child is GuVfx3D and child.kind == "melee_contact" and not child.is_queued_for_deletion():
			return child
	return null

func _check_cast(slot: int, kind: String) -> void:
	_reset(Vector3.LEFT)
	actor.move_input = Vector2.DOWN
	for i in 12:
		actor._physics_process(DT)
	game.use_gu(slot)
	var shot := false
	var flash := false
	for child in game.actors_root.get_children():
		if child is Projectile3D and child.kind == kind:
			shot = child.direction.dot(Vector3.LEFT) > 0.99
		if child is GuVfx3D and child.kind == kind + "_muzzle":
			flash = child.direction.dot(Vector3.LEFT) > 0.99 and child.get_child_count() > 0
			child._process(child.duration + DT)
			if not child.is_queued_for_deletion():
				errors.append("Lingering muzzle effect for " + kind)
	if not shot or not flash or actor.active_action != "cast":
		errors.append("Missing or misaligned projectile, muzzle or cast for " + kind)
