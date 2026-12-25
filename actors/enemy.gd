extends CharacterBody2D
class_name Enemy021

signal defeated(enemy_id: String, location: Vector2)

const FootstepDustScript: GDScript = preload("res://world/footstep_dust.gd")

var game
var revealed: bool = true
var area
var spec: Dictionary = {}
var anchor: Vector2
var hp: float = 20.0
var max_hp: float = 20.0
var speed: float = 64.0
var awareness: float = 200.0
var state: String = "patrol"
var facing: Vector2 = Vector2(0, 1)
var attack_timer: float = 0.0
var telegraph: float = 0.0
var roar_timer: float = 6.0
var patrol_phase: float = 0.0
var flinch_timer: float = 0.0
var path: PackedVector2Array = PackedVector2Array()
var waypoint_idx: int = 0
var repath_timer: float = 0.0
var sprite: DirectionSprite021
var shadow: ActorGroundShadow
var hp_label: Label
var move_velocity: Vector2 = Vector2.ZERO
var _stride_clock: float = 0.0
var _last_step_frame: int = -1
var _base_sprite_scale: Vector2 = Vector2.ONE
var _base_modulate: Color = Color.WHITE
var _hp_bar_shown: bool = false

func _build_shadow(rx: float = 22.0, ry: float = 9.0) -> ActorGroundShadow:
	var ground_shadow := ActorGroundShadow.new()
	ground_shadow.configure(rx, ry, 1.0)
	return ground_shadow

func initialize(data: Dictionary, world_area: Node, main: Node) -> void:
	spec = data.duplicate(true)
	area = world_area
	game = main
	anchor = area.tile_world(Vector2i(int(data.get("x", 0)), int(data.get("y", 0))))
	position = anchor
	max_hp = float(data.get("hp", 20))
	hp = max_hp
	speed = 58.0 if is_boss() else (90.0 if is_elite() else 76.0)
	awareness = 270.0 if is_boss() else (235.0 if is_elite() else 200.0)

func _ready() -> void:
	shadow = _build_shadow(34.0 if is_boss() else 22.0, 13.5 if is_boss() else 9.0)
	add_child(shadow)
	sprite = DirectionSprite021.new()
	add_child(sprite)
	var animal_kind: String = str(spec.get("kind", "wolf"))
	var variant: String = "wolf_king" if animal_kind == "boss" else ("wolf_crazy" if animal_kind in ["crazy_wolf", "frenzied_wolf"] else "wolf")
	sprite.setup_wolf_variant(variant)
	if is_boss():
		var boss_scale: float = 1.45 if is_mini_boss() else 1.65
		_base_sprite_scale = Vector2(boss_scale, boss_scale)
		sprite.scale = _base_sprite_scale
		sprite.modulate = Color(0.94, 0.56, 0.80) if is_mini_boss() else Color(0.84, 0.77, 0.95)
	_base_modulate = sprite.modulate
	hp_label = Label.new()
	hp_label.position = Vector2(-70, -90 if is_boss() else -68)
	hp_label.size = Vector2(140, 18)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_label.add_theme_font_size_override("font_size", 12)
	hp_label.add_theme_color_override("font_color", Color("ffe9d6"))
	hp_label.add_theme_color_override("font_outline_color", Color(0.08, 0.03, 0.02, 0.95))
	hp_label.add_theme_constant_override("outline_size", 4)
	add_child(hp_label)
	_refresh_hp()

func reveal_from_scout(_seconds: float) -> void:
	revealed = true

func is_mini_boss() -> bool:
	return bool(spec.get("mini_boss", false)) and str(spec.get("kind", "wolf")) != "boss"

func is_boss() -> bool:
	return str(spec.get("kind", "wolf")) == "boss" or bool(spec.get("mini_boss", false))

func is_elite() -> bool:
	return str(spec.get("kind", "wolf")) in ["crazy_wolf", "frenzied_wolf"]

func display_title() -> String:
	var custom: String = str(spec.get("name", ""))
	if custom != "":
		return custom
	return "Bách Thú Vương" if is_boss() else ("Cuồng lang" if is_elite() else "Dã lang")

func _is_outside_arena(margin: float = 3.0) -> bool:
	if not spec.has("arena") or area == null:
		return false
	var arena_val: Variant = spec.get("arena")
	if not (arena_val is Array) or arena_val.size() < 4:
		return false
	var tile_pos: Vector2 = area.world_tile_f(position)
	var min_x: float = float(arena_val[0]) - margin
	var min_y: float = float(arena_val[1]) - margin
	var max_x: float = float(arena_val[2]) + margin
	var max_y: float = float(arena_val[3]) + margin
	return tile_pos.x < min_x or tile_pos.x > max_x or tile_pos.y < min_y or tile_pos.y > max_y

func _slide_move(target_vel: Vector2, accel: float, delta: float) -> float:
	move_velocity = move_velocity.move_toward(target_vel, accel * delta)
	var before: Vector2 = position
	var disp: Vector2 = move_velocity * delta
	var cand_x: Vector2 = position + Vector2(disp.x, 0.0)
	if area.can_traverse_segment(position, cand_x, "ground"):
		position.x = cand_x.x
	else:
		move_velocity.x = 0.0
	var cand_y: Vector2 = position + Vector2(0.0, disp.y)
	if area.can_traverse_segment(position, cand_y, "ground"):
		position.y = cand_y.y
	else:
		move_velocity.y = 0.0
	return position.distance_to(before) / maxf(delta, 0.0001)

func _apply_beast_gait(anim_state: String, actual_speed: float, ref_speed: float, delta: float, dust_scale: float = 0.95) -> void:
	var is_fast: bool = anim_state in ["run", "charge"]
	var cadence_mul: float = 1.25 if is_fast else 0.85
	sprite.speed_scale = clampf((actual_speed / maxf(ref_speed, 1.0)) * cadence_mul, 0.65, 1.65)
	sprite.play_state(anim_state, sprite.facing(facing))
	_stride_clock += delta * (14.5 if is_fast else 7.5)
	var bob_wave: float = absf(sin(_stride_clock))
	sprite.position.y = -bob_wave * (3.2 if is_fast else 1.3)
	var stride_sq: float = (0.045 if is_fast else 0.020) * (bob_wave - 0.5) * 2.0
	sprite.scale = _base_sprite_scale * Vector2(1.0 - stride_sq, 1.0 + stride_sq)
	if shadow != null:
		shadow.set_stride_pulse(bob_wave)
	if is_fast:
		if sprite.frame != _last_step_frame and (sprite.frame == 1 or sprite.frame == 4):
			_last_step_frame = sprite.frame
			var dust_dir: Vector2 = move_velocity.normalized() if move_velocity.length_squared() > 1.0 else facing
			FootstepDustScript.spawn(get_parent(), position + Vector2(0, -1), dust_dir, Color(0.76, 0.72, 0.62, 0.36), dust_scale)
	else:
		_last_step_frame = -1

func _reset_beast_gait() -> void:
	move_velocity = Vector2.ZERO
	_stride_clock = 0.0
	_last_step_frame = -1
	if sprite != null:
		sprite.speed_scale = 1.0
		sprite.position.y = 0.0
		sprite.scale = _base_sprite_scale
	if shadow != null:
		shadow.set_stride_pulse(0.0)

func _physics_process(delta: float) -> void:
	if game == null or game.player == null or area == null or state == "dead":
		return
	if position.distance_to(game.player.position) > 1500.0:
		return
	_refresh_hp_bar_visibility()
	attack_timer = maxf(0.0, attack_timer - delta)
	if flinch_timer > 0.0:
		flinch_timer = maxf(0.0, flinch_timer - delta)
		_reset_beast_gait()
		_apply_flinch_flash()
		sprite.play_state("hit", sprite.facing(facing))
		return
	var distance: float = position.distance_to(game.player.position)
	if state == "windup":
		_reset_beast_gait()
		facing = DirectionResolver0212.normalize_or(game.player.position - position, facing)
		telegraph -= delta
		modulate = Color(1.0, 0.45, 0.38) if int(telegraph * 12.0) % 2 == 0 else Color.WHITE
		queue_redraw()
		if telegraph <= 0.0:
			modulate = Color.WHITE
			_perform_attack(distance)
			state = "chase"
			queue_redraw()
		return
	if state == "patrol" and distance < awareness and not _is_outside_arena(3.0):
		state = "chase"
	if state == "chase" and (distance > awareness * 2.2 or game.save_data.hp <= 0 or _is_outside_arena(3.0)):
		state = "return"
	if state == "return" and position.distance_to(anchor) < 20.0:
		state = "patrol"
	if state == "chase" and distance < (66.0 if is_boss() else 36.0) and attack_timer <= 0.0:
		_reset_beast_gait()
		facing = DirectionResolver0212.normalize_or(game.player.position - position, facing)
		state = "windup"
		telegraph = 0.42 if is_boss() else 0.24
		sprite.play_state("attack", sprite.facing(facing))
		queue_redraw()
		return
	var target: Vector2 = game.player.position if state == "chase" else anchor
	if state == "patrol":
		patrol_phase += delta
		if patrol_phase < 2.4:
			_reset_beast_gait()
			sprite.play_state("idle", sprite.facing(facing))
			return
		if patrol_phase > 5.0:
			patrol_phase = 0.0
		target = anchor + Vector2(cos(patrol_phase * 3.0), sin(patrol_phase * 3.0)) * 55.0
	var destination: Vector2 = target
	repath_timer -= delta
	if repath_timer <= 0.0:
		repath_timer = 0.75 if state == "chase" else 1.2
		path = area.find_path(position, target)
		waypoint_idx = 0
	if waypoint_idx < path.size():
		destination = path[waypoint_idx]
		if position.distance_to(destination) < 15.0:
			waypoint_idx += 1
			return
	facing = DirectionResolver0212.normalize_or(facing.lerp(DirectionResolver0212.normalize_or(destination - position, facing), minf(1.0, delta * 12.0)), facing)
	var rage: float = 1.5 if is_boss() and hp < max_hp * 0.3 else 1.0
	var target_speed: float = speed * rage
	var accel: float = 540.0 if state == "chase" else 340.0
	var actual_speed: float = _slide_move(facing * target_speed, accel, delta)
	if actual_speed > 6.0:
		_apply_beast_gait("run" if state == "chase" else "walk", actual_speed, target_speed, delta, 1.35 if is_boss() else 0.95)
	else:
		_reset_beast_gait()
		sprite.play_state("idle", sprite.facing(facing))

func _perform_attack(distance: float) -> void:
	var enraged: float = 1.5 if is_boss() and hp < max_hp * 0.3 else 1.0
	attack_timer = (2.2 if is_boss() else 1.4) / enraged
	if not is_boss():
		# Ground bite is filtered centrally in damage_player.
		if distance < 42.0:
			game.damage_player(7 if is_elite() else 5)
		return
	var choice: int = randi_range(0, 2)
	if choice == 0 and distance < 87.0:
		game.damage_player(15)
	elif choice == 1:
		var towards: Vector2 = (game.player.position - position).normalized()
		var landing: Vector2 = position + towards * 145.0
		if area.can_traverse_segment(position, landing, "ground"):
			position = landing
		if position.distance_to(game.player.position) < 80.0:
			game.damage_player(12)
			game.apply_stun(0.6)
	elif choice == 2 and distance < 165.0:
		game.damage_player(10, "both") # shockwave/roar affects ground and air

func take_hit(damage: float) -> void:
	if state == "dead":
		return
	hp = maxf(0.0, hp - damage)
	flinch_timer = 0.16
	_apply_flinch_flash()
	sprite.play_state("hit", sprite.facing(facing))
	if game != null:
		game.show_damage_feedback(position, damage, is_boss())
	_refresh_hp()
	if hp <= 0.0:
		state = "dead"
		sprite.modulate = _base_modulate
		_reset_beast_gait()
		queue_redraw()
		sprite.play_state("death", sprite.facing(facing))
		defeated.emit(str(spec.get("id", "unknown")), position)
		var tween: Tween = create_tween()
		tween.tween_property(self, "modulate:a", 0.0, 0.75)
		tween.tween_callback(queue_free)

# Red-white hit flash that preserves the variant/boss tint (and the boar's
# concealment alpha) instead of stomping sprite.modulate back to white.
func _apply_flinch_flash() -> void:
	if sprite == null:
		return
	if flinch_timer <= 0.0:
		var restored: Color = _base_modulate
		restored.a = sprite.modulate.a
		sprite.modulate = restored
		return
	var flash: Color = _base_modulate.lerp(Color(1.6, 0.55, 0.45), 0.75)
	flash.a = sprite.modulate.a
	sprite.modulate = flash

func _hp_bar_wanted() -> bool:
	return state != "dead" and (hp < max_hp or is_boss() or is_elite() or state in ["chase", "windup", "alert", "charge", "recover"])

func _refresh_hp_bar_visibility() -> void:
	var wanted: bool = _hp_bar_wanted()
	if wanted != _hp_bar_shown:
		_hp_bar_shown = wanted
		queue_redraw()

func _draw_hp_bar() -> void:
	if not revealed or not _hp_bar_wanted() or hp_label == null:
		return
	var bar_w: float = 76.0 if is_boss() else 48.0
	var bar_y: float = hp_label.position.y + 17.0
	var ratio: float = clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
	var fill: Color = Color(0.85, 0.25, 0.18).lerp(Color(0.45, 0.85, 0.35), ratio) if ratio > 0.35 else Color(0.90, 0.30, 0.16)
	if ratio > 0.35 and ratio <= 0.65:
		fill = Color(0.92, 0.68, 0.22)
	# Gold-rimmed jade track with gloss + segment ticks, matching HUD meters.
	draw_rect(Rect2(-bar_w * 0.5 - 2.0, bar_y - 2.0, bar_w + 4.0, 9.0), Color(0.79, 0.64, 0.32, 0.85))
	draw_rect(Rect2(-bar_w * 0.5 - 1.0, bar_y - 1.0, bar_w + 2.0, 7.0), Color(0.02, 0.07, 0.06, 0.88))
	draw_rect(Rect2(-bar_w * 0.5, bar_y, bar_w * ratio, 5.0), fill)
	draw_rect(Rect2(-bar_w * 0.5, bar_y, bar_w * ratio, 2.0), Color(1, 1, 1, 0.35))
	for tick in range(1, 4):
		var tick_x: float = -bar_w * 0.5 + bar_w * float(tick) / 4.0
		draw_line(Vector2(tick_x, bar_y), Vector2(tick_x, bar_y + 5.0), Color(0.02, 0.07, 0.06, 0.7), 1.0)

func _draw() -> void:
	if state == "windup" and telegraph > 0.0:
		var total_telegraph: float = 0.42 if is_boss() else 0.24
		var progress: float = clampf(1.0 - telegraph / total_telegraph, 0.0, 1.0)
		var pulse: float = 0.55 + 0.35 * sin(progress * PI * 3.0)
		if is_boss():
			draw_circle(Vector2.ZERO, 86.0, Color(0.95, 0.16, 0.14, 0.14 * pulse))
			draw_arc(Vector2.ZERO, 86.0, 0.0, TAU, 36, Color(1.0, 0.24, 0.18, 0.80 * pulse), 2.5)
			draw_arc(Vector2.ZERO, 24.0 + 62.0 * progress, 0.0, TAU, 32, Color(1.0, 0.52, 0.28, 0.85), 2.0)
			draw_arc(Vector2.ZERO, 155.0, 0.0, TAU, 40, Color(0.95, 0.20, 0.22, 0.44 * pulse), 1.8)
			draw_line(Vector2(0, -14), facing * 96.0 + Vector2(0, -14), Color(1.0, 0.32, 0.20, 0.85), 3.0)
		else:
			draw_circle(Vector2.ZERO, 40.0, Color(0.95, 0.20, 0.16, 0.14 * pulse))
			draw_arc(Vector2.ZERO, 40.0, 0.0, TAU, 24, Color(1.0, 0.28, 0.20, 0.78 * pulse), 2.0)
			draw_line(Vector2(0, -12), facing * 42.0 + Vector2(0, -12), Color(1.0, 0.35, 0.22, 0.80), 2.5)
	_draw_hp_bar()

func _refresh_hp() -> void:
	if hp_label != null:
		hp_label.text = "%s %d/%d" % [display_title(), int(hp), int(max_hp)]
	_refresh_hp_bar_visibility()
	queue_redraw()
