extends SceneTree

# Regression: hero must FACE the screen direction he moves in, for all 8
# directions, and the pre-rendered atlas rows themselves must depict that
# direction (face-skin centroid on the correct side of the frame). The
# stage4 3D pre-render used negative yaw, mirroring SE/E/NE with SW/W/NW
# while mob renders (positive yaw) were correct.

const DIRS: Array[String] = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
const VECTORS: Dictionary = {
	"S": Vector2(0, 1), "SE": Vector2(1, 1), "E": Vector2(1, 0),
	"NE": Vector2(1, -1), "N": Vector2(0, -1), "NW": Vector2(-1, -1),
	"W": Vector2(-1, 0), "SW": Vector2(-1, 1),
}

func _initialize() -> void:
	call_deferred("_run")

func _skin_centroid_x(image: Image, row: int) -> float:
	var total := 0.0
	var count := 0
	for frame in range(6):
		for y in range(0, 40):
			for x in range(64):
				var c: Color = image.get_pixel(frame * 64 + x, row * 96 + y)
				if c.a > 0.5 and c.r > 0.35 and c.g > 0.18 and c.g < 0.7 and c.b < 0.6 and c.r > c.g + 0.04 and c.g > c.b:
					total += float(x) - 32.0
					count += 1
	if count < 3:
		return 0.0
	return total / float(count)

func _run() -> void:
	var errors: Array[String] = []
	# 1. Atlas content: east-facing rows show the face right of centre,
	# west-facing rows left of centre.
	var atlas: Texture2D = load("res://assets/rc2/hero_walk_8dir.png")
	var image: Image = atlas.get_image()
	for dir_name in ["SE", "E"]:
		var cx: float = _skin_centroid_x(image, DIRS.find(dir_name))
		if cx <= 1.0:
			errors.append("hero_walk row %s face centroid x=%f, expected > 1 (mirrored atlas?)" % [dir_name, cx])
	for dir_name in ["SW", "W"]:
		var cx: float = _skin_centroid_x(image, DIRS.find(dir_name))
		if cx >= -1.0:
			errors.append("hero_walk row %s face centroid x=%f, expected < -1 (mirrored atlas?)" % [dir_name, cx])
	# 2. Runtime movement: sprite animation matches movement vector.
	var main_scene: PackedScene = load("res://scenes/Main.tscn")
	var game: Node = main_scene.instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame
	var p: Player021 = game.player
	# Real keyboard path: the controller polls WASD and mouse aim every
	# frame, so drive it with key events and leave mouse aim enabled
	# (cursor parked wherever headless puts it). Moving must face the
	# movement direction regardless of cursor position.
	var start: Vector2 = p.position
	var keys: Dictionary = {
		"S": [KEY_S], "SE": [KEY_S, KEY_D], "E": [KEY_D],
		"NE": [KEY_W, KEY_D], "N": [KEY_W], "NW": [KEY_W, KEY_A],
		"W": [KEY_A], "SW": [KEY_S, KEY_A],
	}
	for dir_name in DIRS:
		p.position = start
		p.move_velocity = Vector2.ZERO
		for key in keys[dir_name]:
			var ev := InputEventKey.new()
			ev.keycode = key
			ev.pressed = true
			Input.parse_input_event(ev)
		for i in range(25):
			await physics_frame
		var expected: String = "walk_" + dir_name
		if p.sprite.animation != expected:
			errors.append("move %s: animation=%s expected %s" % [dir_name, p.sprite.animation, expected])
		var moved: Vector2 = p.position - start
		if moved.length() > 4.0 and moved.normalized().dot((VECTORS[dir_name] as Vector2).normalized()) < 0.7:
			errors.append("move %s: displacement %s does not match input" % [dir_name, moved])
		print("DIR ", dir_name, " anim=", p.sprite.animation, " moved=", moved)
		for key in keys[dir_name]:
			var ev := InputEventKey.new()
			ev.keycode = key
			ev.pressed = false
			Input.parse_input_event(ev)
		await physics_frame
	if errors.is_empty():
		print("PASS direction_facing_runtime")
		quit(0)
	else:
		for e in errors:
			push_error(e)
		quit(1)
