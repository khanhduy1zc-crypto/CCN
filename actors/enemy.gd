extends CharacterBody2D
class_name Enemy021

signal defeated(enemy_id: String, location: Vector2)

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
var hp_label: Label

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
	sprite = DirectionSprite021.new()
	add_child(sprite)
	var animal_kind: String = str(spec.get("kind", "wolf"))
	sprite.setup_wolf_variant("wolf_king" if is_boss() else ("wolf_crazy" if animal_kind in ["crazy_wolf", "frenzied_wolf"] else "wolf"))
	if is_boss():
		sprite.scale = Vector2(1.65, 1.65)
		sprite.modulate = Color(0.84, 0.77, 0.95)
	hp_label = Label.new()
	hp_label.position = Vector2(-34, -90 if is_boss() else -68)
	hp_label.add_theme_font_size_override("font_size", 12)
	add_child(hp_label)
	_refresh_hp()

func reveal_from_scout(_seconds: float) -> void:
	revealed = true

func is_boss() -> bool:
	return str(spec.get("kind", "wolf")) == "boss"

func is_elite() -> bool:
	return str(spec.get("kind", "wolf")) in ["crazy_wolf", "frenzied_wolf"]

func _physics_process(delta: float) -> void:
	if game == null or game.player == null or area == null or state == "dead":
		return
	if position.distance_to(game.player.position) > 1500.0:
		return
	attack_timer = maxf(0.0, attack_timer - delta)
	if flinch_timer > 0.0:
		flinch_timer = maxf(0.0, flinch_timer - delta)
		sprite.play_state("hit", sprite.facing(facing))
		return
	var distance: float = position.distance_to(game.player.position)
	if state == "windup":
		facing = DirectionResolver0212.normalize_or(game.player.position - position, facing)
		telegraph -= delta
		modulate = Color(1.0, 0.45, 0.38) if int(telegraph * 12.0) % 2 == 0 else Color.WHITE
		if telegraph <= 0.0:
			modulate = Color.WHITE
			_perform_attack(distance)
			state = "chase"
		return
	if state == "patrol" and distance < awareness:
		state = "chase"
	if state == "chase" and (distance > awareness * 2.2 or game.save_data.hp <= 0):
		state = "return"
	if state == "return" and position.distance_to(anchor) < 20.0:
		state = "patrol"
	if state == "chase" and distance < (66.0 if is_boss() else 36.0) and attack_timer <= 0.0:
		facing = DirectionResolver0212.normalize_or(game.player.position - position, facing)
		state = "windup"
		telegraph = 0.42 if is_boss() else 0.24
		sprite.play_state("attack", sprite.facing(facing))
		return
	var target: Vector2 = game.player.position if state == "chase" else anchor
	if state == "patrol":
		patrol_phase += delta
		if patrol_phase < 2.4:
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
	var step: Vector2 = facing * speed * rage * delta
	if area.is_walkable_world(position + step):
		position += step
		sprite.play_state("run" if state == "chase" else "walk", sprite.facing(facing))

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
		if area.is_walkable_world(landing):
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
	sprite.play_state("hit", sprite.facing(facing))
	if game != null:
		game.show_damage_feedback(position, damage, is_boss())
	_refresh_hp()
	if hp <= 0.0:
		state = "dead"
		sprite.play_state("death", sprite.facing(facing))
		defeated.emit(str(spec.get("id", "unknown")), position)
		var tween: Tween = create_tween()
		tween.tween_property(self, "modulate:a", 0.0, 0.75)
		tween.tween_callback(queue_free)

func _refresh_hp() -> void:
	if hp_label != null:
		hp_label.text = "%s %d/%d" % ["Bách Thú Vương" if is_boss() else ("Cuồng lang" if is_elite() else "Dã lang"), int(hp), int(max_hp)]
