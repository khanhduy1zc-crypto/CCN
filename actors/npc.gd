extends CharacterBody2D
class_name Npc021

var area
var game
var npc_info: Dictionary = {}
var anchor: Vector2
var target: Vector2
var think_timer: float = 0.0
var dwell_timer: float = 0.0
var path: PackedVector2Array = PackedVector2Array()
var waypoint_index: int = 0
var sprite: DirectionSprite021
var name_display: NameDisplay0212
var shadow: Polygon2D
const NPC_SCALE: Vector2 = Vector2(0.90, 0.90)
const NPC_WALK_SPEED: float = 46.0
const FootstepDustScript: GDScript = preload("res://world/footstep_dust.gd")
var face: Vector2 = Vector2(0, 1)
var _dir_name: String = "S"
var move_velocity: Vector2 = Vector2.ZERO
var _stride_clock: float = 0.0
var _last_step_frame: int = -1

func _build_shadow() -> Polygon2D:
	var poly := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(16):
		var a: float = float(i) * TAU / 16.0
		pts.append(Vector2(cos(a) * 15.0, sin(a) * 7.0))
	poly.polygon = pts
	poly.color = Color(0.03, 0.05, 0.04, 0.28)
	return poly

func initialize(data: Dictionary, world_area: Node, main: Node) -> void:
	npc_info = data.duplicate(true)
	area = world_area
	game = main
	anchor = area.tile_world(Vector2i(int(data.get("x", 0)), int(data.get("y", 0))))
	position = anchor
	target = anchor

func _ready() -> void:
	shadow = _build_shadow()
	add_child(shadow)
	sprite = DirectionSprite021.new()
	add_child(sprite)
	var role: String = str(npc_info.get("role", "villager"))
	var model_id: String = ModelPortraitCatalog0222.npc_id(npc_info)
	var skins: Dictionary = {
		"02_NPC_Dan_Thuong_Nam": "villager",
		"03_NPC_Dan_Thuong_Nu": "female",
		"04_NPC_Tho_Moc": "smith",
		"05_NPC_Tieu_Nhi": "waiter",
		"06_NPC_Tiem_Co_Trung": "merchant",
		"07_NPC_Ho_Ve": "guard",
		"08_NPC_Co_Su": "cultivator"
	}
	var skin: String = "elder" if role == "elder" else str(skins.get(model_id, "villager"))
	# Use the SAME approved model identifier for the world sprite and portrait.
	# The mapping is data-driven in ModelPortraitCatalog0222.
	sprite.setup_npc("res://assets/%s.png" % skin)
	sprite.scale = NPC_SCALE
	name_display = NameDisplay0212.new()
	add_child(name_display)
	name_display.configure(npc_info, game)
	name_display.position.y = -88.0

func _reset_gait() -> void:
	move_velocity = Vector2.ZERO
	_stride_clock = 0.0
	_last_step_frame = -1
	if sprite != null:
		sprite.speed_scale = 1.0
		sprite.position.y = 0.0
		sprite.scale = NPC_SCALE

func _physics_process(delta: float) -> void:
	if game == null or area == null:
		return
	if bool(npc_info.get("stationary", false)):
		_reset_gait()
		_dir_name = DirectionResolver0212.resolve_stable(face, _dir_name)
		sprite.play_state("idle", _dir_name)
		return
	if position.distance_to(game.player.position) > 850.0:
		_reset_gait()
		sprite.play_state("idle", _dir_name)
		return # Do not pathfind for off-screen NPCs every frame.
	if dwell_timer > 0.0:
		dwell_timer = maxf(0.0, dwell_timer - delta)
		_reset_gait()
		sprite.play_state("idle", _dir_name)
		return
	think_timer -= delta
	if think_timer <= 0.0:
		think_timer = randf_range(1.4, 2.8)
		if position.distance_to(anchor) > 220.0:
			target = anchor
		else:
			var offset: Vector2i = Vector2i(randi_range(-3, 3), randi_range(-3, 3))
			var base: Vector2i = area.world_tile(anchor)
			var desired: Vector2i = base + offset
			if area.is_walkable_tile(desired):
				target = area.tile_world(desired)
		path = area.find_path(position, target)
		waypoint_index = 0
	while waypoint_index < path.size() and position.distance_to(path[waypoint_index]) < 8.0:
		waypoint_index += 1
	var destination: Vector2 = target
	if waypoint_index < path.size():
		destination = path[waypoint_index]
	elif position.distance_to(destination) < 8.0:
		dwell_timer = randf_range(1.4, 3.2)
		_reset_gait()
		sprite.play_state("idle", _dir_name)
		return
	var direction: Vector2 = (destination - position).normalized()
	face = direction
	_dir_name = DirectionResolver0212.resolve_stable(face, _dir_name)
	move_velocity = move_velocity.move_toward(direction * NPC_WALK_SPEED, 260.0 * delta)
	var before_move: Vector2 = position
	var displacement: Vector2 = move_velocity * delta
	var cand_x: Vector2 = position + Vector2(displacement.x, 0.0)
	if area.can_traverse_segment(position, cand_x, "ground"):
		position.x = cand_x.x
	else:
		move_velocity.x = 0.0
	var cand_y: Vector2 = position + Vector2(0.0, displacement.y)
	if area.can_traverse_segment(position, cand_y, "ground"):
		position.y = cand_y.y
	else:
		move_velocity.y = 0.0
	var actual_speed: float = position.distance_to(before_move) / maxf(delta, 0.0001)
	if actual_speed > 6.0:
		sprite.speed_scale = clampf(actual_speed / 82.0, 0.5, 0.85)
		sprite.play_state("walk", _dir_name)
		_stride_clock += delta * 6.5
		var bob_wave: float = absf(sin(_stride_clock))
		sprite.position.y = -bob_wave * 0.9
		var stride_sq: float = 0.015 * (bob_wave - 0.5) * 2.0
		sprite.scale = NPC_SCALE * Vector2(1.0 - stride_sq, 1.0 + stride_sq)
		if sprite.frame != _last_step_frame and (sprite.frame == 1 or sprite.frame == 4):
			_last_step_frame = sprite.frame
			FootstepDustScript.spawn(get_parent(), position + Vector2(0, -1), face, Color(0.76, 0.72, 0.62, 0.24), 0.70)
	else:
		path.clear()
		dwell_timer = randf_range(0.8, 1.6)
		_reset_gait()
		sprite.play_state("idle", _dir_name)

func turn_to_player() -> void:
	face = (game.player.position - position).normalized()
	_dir_name = DirectionResolver0212.resolve_stable(face, _dir_name)
	sprite.play_state("idle", _dir_name)
