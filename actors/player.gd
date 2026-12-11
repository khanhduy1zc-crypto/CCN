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

const ACTOR_SCALE: Vector2 = Vector2(0.76, 0.76)
var _dir_name: String = "S"

func _ready() -> void:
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
	wing_front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	# Walking controls facing in SCREEN/WORLD space. Aim is used only during an
	# active directional cast, never as a persistent override of movement input.
	if input_dir.length_squared() > 0.015:
		move_facing = input_dir.normalized()
	var directional_cast: bool = action_timer > 0.0 and active_action in ["cast"]
	if directional_cast:
		facing = aim_facing
	elif input_dir.length_squared() > 0.015:
		facing = move_facing
	# When stationary retain the previous direction, including the last cast.
	var speed: float = 156.0 if running else 105.0
	if game.gu_system.has_buff("speed"):
		speed *= 1.75
	var travel_mode: String = game.mobility.mode if game.mobility.active() else "ground"
	var collision_mode: String = travel_mode if game.mobility.is_airborne() else "ground"
	if travel_mode != "ground":
		speed = game.mobility.speed()
	var before_move: Vector2 = position
	var displacement: Vector2 = input_dir * speed * delta
	var candidate_x: Vector2 = position + Vector2(displacement.x, 0.0)
	if area.can_traverse_segment(position, candidate_x, collision_mode):
		position.x = candidate_x.x
	var candidate_y: Vector2 = position + Vector2(0.0, displacement.y)
	if area.can_traverse_segment(position, candidate_y, collision_mode):
		position.y = candidate_y.y
	var actually_moved: bool = position.distance_squared_to(before_move) > 0.12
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
	# Tune animation cadence against *actual movement speed*, never position bob.
	# State FPS is 10 (walk), 14 (run); 105/156 are reference movement speeds.
	sprite.speed_scale = clampf(speed / (156.0 if move_action == "run" else 105.0), 0.65, 1.5) if move_action in ["walk", "run"] else 1.0
	# Render-only anchor: feet and collision remain fixed. Flight altitude is
	# applied to body AND wing/sword rig on the exact same frame.
	sprite.offset = Vector2(0, -42) if travel_mode == "sword" else Vector2(0, -46)
	_dir_name = DirectionResolver0212.resolve_stable(facing, _dir_name)
	sprite.play_state(move_action, _dir_name)
	sprite.position.y = -game.mobility.altitude if travel_mode != "ground" else 0.0
	if mobility_visual != null:
		# Keep wings/sword aligned with the ascending character, not on the floor.
		mobility_visual.position.y = sprite.position.y
		mobility_visual.animate(travel_mode, _dir_name, actually_moved, delta)
		if wing_front != null:
			wing_front.position.y = sprite.position.y

func face_aim(direction: Vector2) -> void:
	aim_facing = DirectionResolver0212.normalize_or(direction, facing)
	facing = aim_facing
	aim_lock = 0.70

func action(which: String) -> void:
	if action_timer > 0.08:
		return
	active_action = which
	action_timer = 0.42 if which in ["punch", "kick"] else 0.65
	sprite.play_state(which, sprite.facing(facing))

func hit() -> void:
	hurt_timer = 0.30
