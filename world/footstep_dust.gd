extends Node2D
class_name FootstepDust025

const LIFETIME: float = 0.26

var age: float = 0.0
var base_color: Color = Color(0.80, 0.76, 0.66, 0.38)
var puffs: Array[Dictionary] = []

static func spawn(parent: Node, at: Vector2, move_dir: Vector2 = Vector2.ZERO, tint: Color = Color(0.80, 0.76, 0.66, 0.38), scale_mul: float = 1.0) -> Node2D:
	if parent == null:
		return null
	var dust: Node2D = new()
	dust.position = at
	dust.call("setup", move_dir, tint, scale_mul)
	parent.add_child(dust)
	return dust

func setup(move_dir: Vector2, tint: Color = Color(0.80, 0.76, 0.66, 0.38), scale_mul: float = 1.0) -> void:
	base_color = tint
	puffs.clear()
	var back_dir: Vector2 = -move_dir.normalized() if move_dir.length_squared() > 0.01 else Vector2.ZERO
	var count: int = randi_range(2, 4)
	for i in range(count):
		var spread: Vector2 = Vector2(randf_range(-5.5, 5.5), randf_range(-2.5, 2.5)) * scale_mul
		var vel: Vector2 = back_dir * randf_range(10.0, 22.0) + Vector2(randf_range(-8.0, 8.0), randf_range(-14.0, -5.0))
		puffs.append({
			"offset": spread,
			"vel": vel,
			"radius": randf_range(2.4, 4.0) * scale_mul
		})

func _process(delta: float) -> void:
	age += delta
	if age >= LIFETIME:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var t: float = clampf(age / LIFETIME, 0.0, 1.0)
	var fade: float = (1.0 - t) * (1.0 - t)
	var c: Color = Color(base_color.r, base_color.g, base_color.b, base_color.a * fade)
	for puff in puffs:
		var pos: Vector2 = puff["offset"] + puff["vel"] * age
		var rad: float = float(puff["radius"]) * (1.0 + t * 0.75)
		draw_circle(pos, rad, c)
