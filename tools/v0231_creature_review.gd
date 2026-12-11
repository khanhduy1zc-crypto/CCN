extends Node2D

# Dedicated visual QA: 3 true WORLD sprite atlases, 8 directions shown together.
# Open scenes/V0231CreatureReview.tscn and press F6 (not the main game).
const DIRS: Array[String] = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
var sprites: Array[DirectionSprite021] = []
var state_index: int = 0
var states: Array[String] = ["idle", "walk", "run", "attack", "hit", "death"]

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("15292b"))
	for j in range(3):
		var head: Label = Label.new()
		head.text = ["PHƯƠNG NGUYÊN", "DÃ LANG", "LỢN RỪNG"][j]
		head.position = Vector2(55+j*390, 12)
		head.add_theme_font_size_override("font_size", 19)
		add_child(head)
	for i in range(8):
		var tag: Label = Label.new()
		tag.text = DIRS[i]
		tag.position = Vector2(8, 62+i*78)
		add_child(tag)
		for j in range(3):
			var actor: DirectionSprite021 = DirectionSprite021.new()
			add_child(actor)
			actor.position = Vector2(135+j*390, 111+i*78)
			if j==0:
				actor.setup_character()
			elif j==1:
				actor.setup_wolf()
			else:
				actor.setup_boar()
			actor.play_state("idle", DIRS[i])
			sprites.append(actor)
	var info: Label = Label.new()
	info.text = "1 đứng · 2 đi · 3 chạy · 4 đánh · 5 trúng đòn · 6 gục"
	info.position = Vector2(490, 680)
	add_child(info)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var n: int = int(event.keycode) - int(KEY_1)
	if n<0 or n>=states.size():
		return
	state_index=n
	for i in range(sprites.size()):
		var which: String = states[state_index]
		if i%3==0 and which=="attack":
			which="punch" # Player's fist animation
		sprites[i].play_state(which, DIRS[int(i/3)])
