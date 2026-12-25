extends "res://actors/enemy.gd"
class_name Boar0221

# Foraging -> warning -> locked-direction charge -> recovery -> return home.
# One damage event per charge. The charging hitbox does not teleport through tiles.
const FORAGE_SPEED: float = 51.0
const CHARGE_SPEED: float = 262.0
const CHARGE_SECONDS: float = 0.61
const CHARGE_DAMAGE: int = 13
const BOSS_STOMP_DAMAGE: int = 10
const BOSS_STOMP_RADIUS: float = 95.0
var ai_clock: float = 0.0
var charge_time: float = 0.0
var recovery_time: float = 0.0
var warning_time: float = 0.0
var attack_gap: float = 0.0
var stomp_flash: float = 0.0
var charge_direction: Vector2 = Vector2.DOWN
var charge_has_hit: bool = false
var forage_target: Vector2 = Vector2.ZERO
var concealed: bool = false
var reveal_timer: float = 0.0
var alert_distance: float = 220.0

func is_boss() -> bool:
	return bool(spec.get("is_boar_boss", false)) or super.is_boss()

func display_title() -> String:
	var custom: String = str(spec.get("name", ""))
	if custom != "":
		return custom
	return "Thiết Bì Trư Vương" if is_boss() else "Lợn rừng"

func initialize(data: Dictionary, world_area: Node, main: Node) -> void:
	super.initialize(data, world_area, main)
	state = "forage"
	max_hp = float(data.get("hp", 58.0))
	hp = max_hp
	awareness = 265.0 if is_boss() else 215.0
	alert_distance = 260.0 if is_boss() else 220.0
	anchor = position
	concealed = bool(data.get("concealed", false))
	revealed = not concealed
	forage_target = anchor

func _ready() -> void:
	super._ready()
	sprite.setup_boar()
	var boar_scale: float = 1.55 if is_boss() else 1.0
	_base_sprite_scale = Vector2(boar_scale, boar_scale)
	sprite.scale = _base_sprite_scale
	sprite.modulate = Color(0.95, 0.70, 0.56) if is_boss() else Color.WHITE
	_base_modulate = sprite.modulate
	if shadow != null:
		shadow.configure(46.0 if is_boss() else 32.0, 15.0 if is_boss() else 11.0, 1.0)
	sprite.play_state("idle", sprite.facing(facing))
	hp_label.position = Vector2(-70, -92 if is_boss() else -78)
	_refresh_hp()
	_apply_visibility()

func _apply_visibility() -> void:
	if sprite != null:
		sprite.modulate.a = 1.0 if revealed else 0.18
	if shadow != null:
		shadow.modulate.a = 1.0 if revealed else 0.18
	if hp_label != null and hp_label.visible != revealed:
		hp_label.visible = revealed
		queue_redraw() # HP bar follows the same concealment rule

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
	_refresh_hp_bar_visibility()
	attack_gap = maxf(0.0, attack_gap - delta)
	if stomp_flash > 0.0:
		stomp_flash = maxf(0.0, stomp_flash - delta)
		queue_redraw()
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
		_apply_flinch_flash()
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
			queue_redraw()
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
			if is_boss():
				_trigger_boss_stomp()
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

func _trigger_boss_stomp() -> void:
	stomp_flash = 0.28
	queue_redraw()
	if game == null or game.player == null:
		return
	if position.distance_to(game.player.position) <= BOSS_STOMP_RADIUS:
		game.damage_player(BOSS_STOMP_DAMAGE)

func _draw() -> void:
	if state == "alert" and warning_time > 0.0:
		var tint: Color = Color(0.96, 0.39, 0.26, 0.76)
		draw_line(Vector2(0, -23), facing * 56.0 + Vector2(0, -23), tint, 3.0)
		draw_circle(Vector2(0, -69), 5.0, tint)
		if is_boss():
			var progress: float = clampf(1.0 - warning_time / 0.76, 0.0, 1.0)
			var pulse: float = 0.55 + 0.35 * sin(progress * PI * 3.0)
			draw_circle(Vector2.ZERO, BOSS_STOMP_RADIUS, Color(0.95, 0.20, 0.16, 0.13 * pulse))
			draw_arc(Vector2.ZERO, BOSS_STOMP_RADIUS, 0.0, TAU, 36, Color(1.0, 0.28, 0.20, 0.82 * pulse), 2.5)
			draw_line(Vector2(0, -23), facing * 135.0 + Vector2(0, -23), Color(1.0, 0.32, 0.20, 0.86), 3.5)
	elif stomp_flash > 0.0:
		var alpha: float = clampf(stomp_flash / 0.28, 0.0, 1.0)
		draw_circle(Vector2.ZERO, BOSS_STOMP_RADIUS, Color(0.98, 0.34, 0.20, 0.24 * alpha))
		draw_arc(Vector2.ZERO, BOSS_STOMP_RADIUS, 0.0, TAU, 36, Color(1.0, 0.45, 0.22, 0.90 * alpha), 3.0)
	_draw_hp_bar()

func take_hit(amount: float) -> void:
	revealed = true
	reveal_timer = 4.0
	super.take_hit(amount)
	if state != "dead":
		state = "alert"
		warning_time = 0.55
		queue_redraw()
	_apply_visibility()

func _refresh_hp() -> void:
	if hp_label != null:
		hp_label.text = "%s  %d/%d" % [display_title(), int(hp), int(max_hp)]
	_refresh_hp_bar_visibility()
	queue_redraw()
