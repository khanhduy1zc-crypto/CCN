extends CharacterBody2D
class_name Npc021

var area
var game
var npc_info: Dictionary = {}
var anchor: Vector2
var target: Vector2
var think_timer: float = 0.0
var path: PackedVector2Array = PackedVector2Array()
var waypoint_index: int = 0
var sprite: DirectionSprite021
var name_display: NameDisplay0212
const NPC_SCALE: Vector2 = Vector2(0.76, 0.76)
var face: Vector2 = Vector2(0, 1)
var _dir_name: String = "S"

func initialize(data: Dictionary, world_area: Node, main: Node) -> void:
	npc_info = data.duplicate(true)
	area = world_area
	game = main
	anchor = area.tile_world(Vector2i(int(data.get("x", 0)), int(data.get("y", 0))))
	position = anchor
	target = anchor

func _ready() -> void:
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
	name_display.position.y = -76.0

func _physics_process(delta: float) -> void:
	if game == null or area == null:
		return
	if bool(npc_info.get("stationary", false)):
		_dir_name = DirectionResolver0212.resolve_stable(face, _dir_name)
		sprite.play_state("idle", _dir_name)
		return
	if position.distance_to(game.player.position) > 850.0:
		sprite.play_state("idle", _dir_name)
		return # Do not pathfind for off-screen NPCs every frame.
	think_timer -= delta
	if think_timer <= 0.0:
		think_timer = randf_range(1.0, 2.4)
		if position.distance_to(anchor) > 240.0:
			target = anchor
		else:
			var offset: Vector2i = Vector2i(randi_range(-3, 3), randi_range(-3, 3))
			var base: Vector2i = area.world_tile(anchor)
			var desired: Vector2i = base + offset
			if area.is_walkable_tile(desired):
				target = area.tile_world(desired)
		path = area.find_path(position, target)
		waypoint_index = 0
	while waypoint_index < path.size() and position.distance_to(path[waypoint_index]) < 7.0:
		waypoint_index += 1
	var destination: Vector2 = target
	if waypoint_index < path.size():
		destination = path[waypoint_index]
	elif position.distance_to(destination) < 7.0:
		sprite.play_state("idle", _dir_name)
		return
	var direction: Vector2 = (destination - position).normalized()
	# Pathfinding gives SCREEN-space movement; do not smooth the VECTOR across
	# opposite headings: interpolation can temporarily turn a moving NPC backwards.
	face = direction
	_dir_name = DirectionResolver0212.resolve_stable(face, _dir_name)
	var step: Vector2 = direction * 44.0 * delta
	if area.is_walkable_world(position + step):
		position += step
		sprite.speed_scale = 0.64 # 44 px/s NPC walking gait matched to 0.76 scale
		sprite.play_state("walk", _dir_name)
	else:
		think_timer = 0.0
		sprite.play_state("idle", _dir_name)

func turn_to_player() -> void:
	face = (game.player.position - position).normalized()
	_dir_name = DirectionResolver0212.resolve_stable(face, _dir_name)
	sprite.play_state("idle", _dir_name)
