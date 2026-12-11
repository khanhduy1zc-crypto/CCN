extends "res://actors/enemy.gd"
class_name Boar0221

# Foraging -> warning -> locked-direction charge -> recovery -> return home.
# One damage event per charge. The charging hitbox does not teleport through tiles.
const FORAGE_SPEED: float = 51.0
const CHARGE_SPEED: float = 262.0
const CHARGE_SECONDS: float = 0.61
const CHARGE_DAMAGE: int = 13
var ai_clock: float = 0.0
var charge_time: float = 0.0
var recovery_time: float = 0.0
var warning_time: float = 0.0
var attack_gap: float = 0.0
var charge_direction: Vector2 = Vector2.DOWN
var charge_has_hit: bool = false
var forage_target: Vector2 = Vector2.ZERO
var concealed: bool = false
var reveal_timer: float = 0.0
var alert_distance: float = 220.0

func initialize(data: Dictionary, world_area: Node, main: Node) -> void:
	super.initialize(data, world_area, main)
	state = "forage"
	max_hp = float(data.get("hp", 58.0))
	hp = max_hp
	awareness = 215.0
	anchor = position
	concealed = bool(data.get("concealed", false))
	revealed = not concealed
	forage_target = anchor

func _ready() -> void:
	super._ready()
	sprite.setup_boar()
	_base_sprite_scale = Vector2.ONE
	sprite.scale = _base_sprite_scale
	sprite.play_state("idle", sprite.facing(facing))
	hp_label.position = Vector2(-42, -78)
	_refresh_hp()
	_apply_visibility()

func _apply_visibility() -> void:
	if sprite != null:
		sprite.modulate.a = 1.0 if revealed else 0.18
	if shadow != null:
		shadow.modulate.a = 1.0 if revealed else 0.18
	if hp_label != null:
		hp_label.visible = revealed

func reveal_from_scout(seconds: float) -> void:
	revealed = true
	reveal_timer = maxf(reveal_timer, seconds)
	_apply_visibility()

func _physics_process(delta: float) -> void:
	if game == null or game.player == null or area == null or state == "dead":
		return
	if game.player.position.distance_to(position) > 1550.0:
		return
	var distance: float = position.distance_to(game.player.position)
	attack_gap = maxf(0.0, attack_gap - delta)
	if reveal_timer > 0.0:
		reveal_timer = maxf(0.0, reveal_timer - delta)
	if concealed and reveal_timer <= 0.0 and distance > 85.0 and state == "forage":
		revealed = false
	else:
		revealed = true
	_apply_visibility()
	if flinch_timer > 0.0:
		flinch_timer = maxf(0.0, flinch_timer - delta)
		_reset_beast_gait()
		sprite.play_state("hit", sprite.facing(facing))
		return
	if state == "forage" or state == "rest":
		if attack_gap <= 0.0 and distance < alert_distance and _can_notice_player():
			state = "alert"
			warning_time = 0.76
			revealed = true
		elif state == "rest":
			_reset_beast_gait()
			sprite.play_state("idle", sprite.facing(facing))
			ai_clock -= delta
			if ai_clock <= 0.0:
				state = "forage"
				ai_clock = 1.4
		else:
			ai_clock -= delta
			if position.distance_to(forage_target) < 18.0 or ai_clock <= 0.0:
				forage_target = _random_home_point()
				ai_clock = 3.2
			if not _step_towards(forage_target, FORAGE_SPEED, delta):
				state = "rest"
				ai_clock = 1.6
	if state == "alert":
		_reset_beast_gait()
		facing = DirectionResolver0212.normalize_or(game.player.position - position, facing)
		sprite.play_state("idle", sprite.facing(facing))
		warning_time -= delta
		queue_redraw()
		if warning_time <= 0.0:
			charge_direction = DirectionResolver0212.normalize_or(game.player.position - position, facing)
			charge_time = CHARGE_SECONDS
			charge_has_hit = false
			state = "charge"
	elif state == "charge":
		facing = charge_direction
		move_velocity = charge_direction * CHARGE_SPEED
		_apply_beast_gait("charge", CHARGE_SPEED, CHARGE_SPEED, delta, 1.15)
		var travel: float = CHARGE_SPEED * delta
		var pieces: int = maxi(1, ceili(travel / 10.0))
		for n in range(pieces):
			var next_position: Vector2 = position + charge_direction * travel / float(pieces)
			if not area.is_walkable_world(next_position) or not area.can_traverse_segment(position, next_position, "ground"):
				charge_time = 0.0
				break
			position = next_position
			if not charge_has_hit and position.distance_to(game.player.position) < 44.0:
				game.damage_player(CHARGE_DAMAGE)
				charge_has_hit = true
		charge_time -= delta
		if charge_time <= 0.0:
			_reset_beast_gait()
			state = "recover"
			recovery_time = 1.15
	elif state == "recover":
		_reset_beast_gait()
		sprite.play_state("idle", sprite.facing(facing))
		recovery_time -= delta
		if recovery_time <= 0.0:
			attack_gap = 1.8
			state = "return" if distance > alert_distance * 1.55 else "forage"
	elif state == "return":
		if position.distance_to(anchor) < 25.0:
			state = "rest"
			ai_clock = 2.0
		else:
			_step_towards(anchor, FORAGE_SPEED * 1.15, delta)
	if state == "forage" and attack_gap <= 0.0 and distance < alert_distance and _can_notice_player():
		state = "alert"
		warning_time = 0.76

func _can_notice_player() -> bool:
	if game == null or game.player == null:
		return false
	var path_check: Vector2 = game.player.position - position
	if path_check.length() > awareness:
		return false
	var steps: int = maxi(1, ceili(path_check.length() / 24.0))
	for i in range(1, steps):
		if not area.is_walkable_world(position.lerp(game.player.position, float(i) / float(steps))):
			return false
	return true

func _random_home_point() -> Vector2:
	for i in range(12):
		var next: Vector2 = anchor + Vector2(randf_range(-160.0, 160.0), randf_range(-95.0, 95.0))
		if area.is_walkable_world(next):
			return next
	return anchor

func _step_towards(destination: Vector2, move_speed: float, delta: float) -> bool:
	var desired: Vector2 = destination
	repath_timer -= delta
	if repath_timer <= 0.0:
		repath_timer = 0.6
		path = area.find_path(position, destination)
		waypoint_idx = 0
	if waypoint_idx < path.size():
		desired = path[waypoint_idx]
		if position.distance_to(desired) <= 12.0:
			waypoint_idx += 1
			return true
	var direction: Vector2 = desired - position
	if direction.length_squared() <= 3.0:
		return true
	facing = DirectionResolver0212.normalize_or(direction, facing)
	var actual_speed: float = _slide_move(facing * move_speed, 280.0, delta)
	if actual_speed <= 4.0:
		_reset_beast_gait()
		sprite.play_state("idle", sprite.facing(facing))
		return false
	_apply_beast_gait("walk" if state == "forage" or state == "return" else "run", actual_speed, move_speed, delta, 0.90)
	return true

func _draw() -> void:
	if state == "alert" and warning_time > 0.0:
		var tint: Color = Color(0.96, 0.39, 0.26, 0.76)
		draw_line(Vector2(0, -23), facing * 56.0 + Vector2(0, -23), tint, 3.0)
		draw_circle(Vector2(0, -69), 5.0, tint)

func take_hit(amount: float) -> void:
	revealed = true
	reveal_timer = 4.0
	super.take_hit(amount)
	if state != "dead":
		state = "alert"
		warning_time = 0.55
	_apply_visibility()

func _refresh_hp() -> void:
	if hp_label != null:
		hp_label.text = "Lợn rừng  %d/%d" % [int(hp), int(max_hp)]
