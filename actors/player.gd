extends CharacterBody2D
class_name Player021

var game
var area
var facing: Vector2 = Vector2.DOWN # current visible direction
var move_facing: Vector2 = Vector2.DOWN
var aim_facing: Vector2 = Vector2.DOWN
var aim_lock: float = 0.0
var move_input: Vector2 = Vector2.ZERO
var running: bool = false
var active_action: String = ""
var action_timer: float = 0.0
var hurt_timer: float = 0.0
var death_shown: bool = false
var sprite: DirectionSprite021
var mobility_visual: MobilityVisual023
var wing_front: AnimatedSprite2D
var shadow: ActorGroundShadow
var mouse_aim_enabled: bool = true

# Screenshot feedback (1280x720): at 0.90 the hero read as a small dark
# smudge against isometric houses. 1.15 is render-only: collision uses tile
# traversal and y-sort uses the parent foot pivot, both unchanged.
const ACTOR_SCALE: Vector2 = Vector2(1.15, 1.15)
const IMPACT_BOUNCE_DURATION: float = 0.12
const FootstepDustScript: GDScript = preload("res://world/footstep_dust.gd")
var _dir_name: String = "S"
var _impact_bounce: float = 0.0
var move_velocity: Vector2 = Vector2.ZERO
var _stride_clock: float = 0.0
var _last_step_frame: int = -1
var _breath_clock: float = 0.0
var _facing_cue_visible: bool = false
var _facing_cue_dir: Vector2 = Vector2.DOWN

func _build_shadow() -> ActorGroundShadow:
	var ground_shadow := ActorGroundShadow.new()
	ground_shadow.configure(24.0, 10.5, 1.0)
	return ground_shadow

# Faint ground chevron toward the 360-degree aim facing. The sprite itself is
# 8-direction, so this cue makes the true aim readable between sprite rows
# without touching movement, collision or the aim rules. Drawn by the parent
# node, i.e. behind the body and under the contact shadow.
func _draw() -> void:
	if not _facing_cue_visible:
		return
	var dir: Vector2 = _facing_cue_dir
	var side: Vector2 = Vector2(-dir.y, dir.x)
	var centre: Vector2 = Vector2(0, -2)
	var tip: Vector2 = centre + dir * 31.0
	var base: Vector2 = centre + dir * 22.0
	var points := PackedVector2Array([tip, base + side * 5.5, base - side * 5.5])
	draw_colored_polygon(points, Color(0.62, 0.92, 0.84, 0.30))

func _ready() -> void:
	shadow = _build_shadow()
	add_child(shadow)
	# Add the mobility layer first: same world canvas as the actor (so terrain
	# cannot hide it), but earlier sibling order keeps sword/wings behind body.
	mobility_visual = MobilityVisual023.new()
	mobility_visual.scale = ACTOR_SCALE
	add_child(mobility_visual)
	sprite = DirectionSprite021.new()
	sprite.scale = ACTOR_SCALE
	add_child(sprite)
	sprite.setup_character()
	# Separate foreground wing pieces render AFTER the player sprite, without
	# changing player collision, pose pivot, or the world object's Y-sort.
	wing_front = AnimatedSprite2D.new()
	wing_front.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	wing_front.scale = ACTOR_SCALE
	add_child(wing_front)
	wing_front.visible = false
	mobility_visual.bind_front_layer(wing_front)

func _physics_process(delta: float) -> void:
	if game == null or area == null:
		return
	if action_timer > 0.0:
		action_timer = maxf(0.0, action_timer - delta)
	aim_lock = maxf(0.0, aim_lock - delta)
	if hurt_timer > 0.0:
		hurt_timer = maxf(0.0, hurt_timer - delta)
		sprite.modulate = Color(1, 0.5, 0.45) if int(hurt_timer * 20.0) % 2 == 0 else Color.WHITE
	else:
		sprite.modulate = Color.WHITE
	var cult: Cultivation021 = game.save_data.cultivation
	if cult.absorbing or game.is_dialog_open():
		move_input = Vector2.ZERO
	var input_dir: Vector2 = move_input.normalized() if move_input.length_squared() > 1.0 else move_input
	# Movement direction is tracked separately from 360-degree cursor facing.
	if input_dir.length_squared() > 0.015:
		move_facing = input_dir.normalized()
	var directional_cast: bool = action_timer > 0.0 and active_action in ["cast"]
	# While actually moving, the sprite faces the movement direction; mouse
	# aim only steers the idle/cast pose (and skills aim at the cursor
	# independently). Facing the cursor mid-walk read as "walking the wrong
	# way" in playtest. An explicit aim lock (click/cast) still wins.
	var flying_now: bool = game.mobility.active()
	if directional_cast or (aim_lock > 0.0 and not (flying_now and input_dir.length_squared() > 0.015)):
		facing = aim_facing
	elif input_dir.length_squared() > 0.015:
		facing = move_facing
	elif mouse_aim_enabled and not game.is_dialog_open():
		facing = aim_facing
	# When stationary retain the previous direction, including the last cast.
	var speed: float = 156.0 if running else 105.0
	if game.gu_system.has_buff("speed"):
		speed *= 1.75
	var travel_mode: String = game.mobility.mode if game.mobility.active() else "ground"
	var collision_mode: String = travel_mode if game.mobility.is_airborne() else "ground"
	if travel_mode != "ground":
		speed = game.mobility.speed()
	var target_vel: Vector2 = input_dir * speed
	var accel_rate: float = (850.0 if input_dir.length_squared() > 0.015 else 650.0) if travel_mode != "ground" else (1150.0 if input_dir.length_squared() > 0.015 else 1350.0)
	move_velocity = move_velocity.move_toward(target_vel, accel_rate * delta)
	var before_move: Vector2 = position
	var displacement: Vector2 = move_velocity * delta
	# Slide along obstacles: axis-separated moves alone stick on isometric
	# tile edges when walking straight (W/A/S/D), so fall back to sliding
	# along the four iso edge directions that still progress toward input.
	var applied: Vector2 = Vector2.ZERO
	var candidates: Array[Vector2] = [displacement, Vector2(displacement.x, 0.0), Vector2(0.0, displacement.y)]
	if displacement.length_squared() > 0.01:
		for edge_dir in [Vector2(2, -1), Vector2(2, 1), Vector2(-2, 1), Vector2(-2, -1)]:
			var slide: Vector2 = edge_dir.normalized() * displacement.length()
			if slide.dot(displacement) > 0.3 * displacement.length_squared() / maxf(displacement.length(), 0.001):
				candidates.append(slide)
		candidates.append(displacement * 0.5)
	for cand in candidates:
		if cand.length_squared() < 0.0001:
			continue
		if area.can_traverse_segment(position, position + cand, collision_mode):
			applied = cand
			break
	position += applied
	if applied.length_squared() < 0.0001 and displacement.length_squared() > 0.01:
		move_velocity = Vector2.ZERO
	elif applied != displacement and delta > 0.0:
		move_velocity = applied / delta
	var actual_speed: float = position.distance_to(before_move) / maxf(delta, 0.0001)
	# Animation follows held input even when briefly blocked, so the hero
	# never shows idle while the player holds a direction (incl. flight).
	var actually_moved: bool = input_dir.length_squared() > 0.015 or (move_velocity.length_squared() > 64.0 and actual_speed > 8.0)
	var move_action: String = "walk" if actually_moved else "idle"
	if move_action == "walk" and running:
		move_action = "run"
	match travel_mode:
		"sword": move_action = "ride_move" if actually_moved else "ride_idle"
		"wings": move_action = "fly_move" if actually_moved else "fly_idle"
	# Only true ground-based action states may supersede the airborne pose.
	if action_timer > 0.0 and travel_mode == "ground":
		move_action = active_action
	elif hurt_timer > 0.0:
		move_action = "hit"
	# Tune animation cadence against *actual movement speed* and add subtle stride gait.
	var stride_bob_y: float = 0.0
	var desired_scale: Vector2 = ACTOR_SCALE
	if move_action in ["walk", "run"] and actually_moved:
		var ref_speed: float = 156.0 if move_action == "run" else 105.0
		var backpedal: float = 0.9 if move_facing.dot(facing) < -0.35 else 1.0
		sprite.speed_scale = clampf((actual_speed / ref_speed) * backpedal, 0.65, 1.5)
		_stride_clock += delta * (12.0 if move_action == "run" else 8.5)
		var bob_wave: float = absf(sin(_stride_clock))
		stride_bob_y = -bob_wave * (2.2 if move_action == "run" else 1.2)
		var stride_sq: float = (0.035 if move_action == "run" else 0.020) * (bob_wave - 0.5) * 2.0
		desired_scale = ACTOR_SCALE * Vector2(1.0 - stride_sq, 1.0 + stride_sq)
	else:
		sprite.speed_scale = 1.0
		_stride_clock = 0.0
	if _impact_bounce > 0.0:
		_impact_bounce = maxf(0.0, _impact_bounce - delta)
		var bounce_t: float = _impact_bounce / IMPACT_BOUNCE_DURATION
		sprite.scale = ACTOR_SCALE * Vector2.ONE.lerp(Vector2(1.06, 0.94), bounce_t * bounce_t)
	elif sprite.scale != desired_scale:
		sprite.scale = desired_scale
	# Render-only anchor: feet and collision remain fixed. Flight altitude is
	# applied to body AND wing/sword rig on the exact same frame.
	sprite.offset = Vector2(0, -42) if travel_mode == "sword" else Vector2(0, -46)
	_dir_name = DirectionResolver0212.resolve_stable(facing, _dir_name)
	sprite.play_state(move_action, _dir_name)
	if travel_mode == "ground" and move_action in ["walk", "run"] and actually_moved:
		if sprite.frame != _last_step_frame and (sprite.frame == 1 or sprite.frame == 4):
			_last_step_frame = sprite.frame
			var step_dir: Vector2 = move_velocity.normalized() if move_velocity.length_squared() > 1.0 else move_facing
			FootstepDustScript.spawn(get_parent(), position + Vector2(0, -1), step_dir, Color(0.80, 0.76, 0.66, 0.40 if move_action == "run" else 0.30), 1.05 if move_action == "run" else 0.85)
	else:
		_last_step_frame = -1
	var altitude: float = game.mobility.altitude if travel_mode != "ground" else 0.0
	# Gentle idle breathing (render offset only; feet anchor and scale stay
	# exact) so a standing hero does not look frozen between idle frames.
	var breath_y: float = 0.0
	if travel_mode == "ground" and move_action == "idle" and action_timer <= 0.0:
		_breath_clock += delta
		breath_y = -0.45 + 0.45 * sin(_breath_clock * 2.1)
	sprite.position.y = -altitude + stride_bob_y + breath_y
	if shadow != null:
		shadow.set_altitude_ratio(clampf(altitude / 72.0, 0.0, 0.45))
		shadow.set_stride_pulse(absf(sin(_stride_clock)) if move_action in ["walk", "run"] and actually_moved else 0.0)
	var cue_visible: bool = travel_mode == "ground" and not game.is_dialog_open()
	if cue_visible != _facing_cue_visible or (cue_visible and facing.distance_squared_to(_facing_cue_dir) > 0.002):
		_facing_cue_visible = cue_visible
		_facing_cue_dir = facing
		queue_redraw()
	if mobility_visual != null:
		# Keep wings/sword aligned with the ascending character, not on the floor.
		mobility_visual.position.y = sprite.position.y
		mobility_visual.scale = sprite.scale
		mobility_visual.animate(travel_mode, _dir_name, actually_moved, delta, facing)
		if wing_front != null:
			wing_front.position.y = sprite.position.y
			wing_front.scale = sprite.scale

func update_mouse_aim(mouse_world: Vector2) -> void:
	var delta_pos: Vector2 = mouse_world - global_position
	if delta_pos.length_squared() > 16.0:
		aim_facing = delta_pos.normalized()

func face_aim(direction: Vector2) -> void:
	aim_facing = DirectionResolver0212.normalize_or(direction, facing)
	facing = aim_facing
	aim_lock = 0.70

func apply_attack_lunge(direction: Vector2, distance: float = 8.0) -> void:
	if area == null:
		return
	var dir: Vector2 = DirectionResolver0212.normalize_or(direction, facing)
	var travel_mode: String = game.mobility.mode if (game != null and game.mobility.active()) else "ground"
	var collision_mode: String = travel_mode if (game != null and game.mobility.is_airborne()) else "ground"
	var cand_x: Vector2 = position + Vector2(dir.x * distance, 0.0)
	if area.can_traverse_segment(position, cand_x, collision_mode):
		position.x = cand_x.x
	var cand_y: Vector2 = position + Vector2(0.0, dir.y * distance)
	if area.can_traverse_segment(position, cand_y, collision_mode):
		position.y = cand_y.y

func action(which: String, force_restart: bool = false) -> void:
	if not force_restart and action_timer > 0.16:
		return
	active_action = which
	action_timer = 0.375 if which in ["punch", "kick"] else (0.55 if which == "cast" else 0.65)
	_impact_bounce = IMPACT_BOUNCE_DURATION
	sprite.scale = ACTOR_SCALE * Vector2(1.06, 0.94)
	_dir_name = DirectionResolver0212.resolve_stable(facing, _dir_name)
	sprite.stop()
	sprite.play_state(which, _dir_name)

func hit() -> void:
	hurt_timer = 0.30
