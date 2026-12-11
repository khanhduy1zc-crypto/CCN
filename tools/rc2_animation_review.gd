extends Node2D
# v0.25 RC2 native-review scene. Run THIS scene with F6 inside Godot.
# Actual F5/F6 footage must be captured on a machine with the Godot executable.
const DIRS: Array[String] = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
var actors: Array = []
var npcs: Array = []
var pose: String = "walk"
var mobility_mode: String = "ground"

func _ready() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.055, 0.09, 0.105)
	bg.size = Vector2(1280,720)
	add_child(bg)
	_make_label("CỔ TRÙNG 0.25 RC2 — 8 HƯỚNG · ANIMATION QA",Vector2(24,14),23)
	_make_label("1 Idle    2 Walk    3 Run    4 Cốt Dực    5 Kiếm Độn",Vector2(24,50),17)
	_make_label("PHƯƠNG NGUYÊN",Vector2(25,134),17)
	_make_label("NPC TIỂU NHỊ  ·  gait test",Vector2(25,324),17)
	_make_label("Nhấn phím để chuyển chế độ; khung này là scene Godot, không đổi save game.",Vector2(24,664),15)
	for i in range(8):
		var face: String = DIRS[i]
		var x: float = 90.0 + float(i)*151.0
		_make_label(face,Vector2(x-18,102),16)
		var p: Player021 = Player021.new()
		add_child(p)
		p.position = Vector2(x,278)
		actors.append(p)
		var n: DirectionSprite021 = DirectionSprite021.new()
		add_child(n)
		n.setup_npc("res://assets/waiter.png")
		n.position = Vector2(x,478)
		npcs.append(n)
	_update_pose()

func _make_label(value: String, at: Vector2, font_size: int) -> void:
	var label: Label = Label.new()
	label.text = value
	label.position = at
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",Color(0.9,0.86,0.70))
	add_child(label)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1:
			pose = "idle"
			mobility_mode = "ground"
		KEY_2:
			pose = "walk"
			mobility_mode = "ground"
		KEY_3:
			pose = "run"
			mobility_mode = "ground"
		KEY_4:
			pose = "fly_move"
			mobility_mode = "wings"
		KEY_5:
			pose = "ride_move"
			mobility_mode = "sword"
	_update_pose()

func _update_pose() -> void:
	for i in range(actors.size()):
		var p: Player021 = actors[i]
		p.sprite.offset = Vector2(0,-42) if mobility_mode == "sword" else Vector2(0,-46)
		p.sprite.play_state(pose,DIRS[i])
		var n: DirectionSprite021 = npcs[i]
		n.play_state("idle" if pose == "idle" else "walk",DIRS[i])

func _process(delta: float) -> void:
	for i in range(actors.size()):
		var p: Player021 = actors[i]
		var mode: String = mobility_mode
		p.sprite.position.y = -30.0 if mode != "ground" else 0.0
		p.wing_front.position.y = p.sprite.position.y
		p.mobility_visual.position.y = p.sprite.position.y
		p.mobility_visual.animate(mode,DIRS[i],mode != "ground",delta)
