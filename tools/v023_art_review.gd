extends Node2D

# Scene-only atlas inspector; run with F6. 1: idle, 2: walk, 3: run,
# 4: attack, 5: cast (characters), 6: hit, 7: death, 8: charge (beasts).
const DIRECTIONS: Array[String] = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
const NPC_ROLES: Array[String] = ["villager", "female", "elder", "smith", "waiter", "merchant", "guard", "cultivator"]
var subjects: Array[DirectionSprite021] = []
var family_index: int = 0
var active_state: String = "walk"
var label: Label

func _ready() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = Color("182d30")
	backdrop.position = Vector2.ZERO
	backdrop.size = Vector2(1280, 720)
	add_child(backdrop)
	label = Label.new()
	label.position = Vector2(32, 25)
	label.add_theme_font_size_override("font_size", 22)
	add_child(label)
	for i in range(8):
		var node: DirectionSprite021 = DirectionSprite021.new()
		node.position = Vector2(100 + i*150, 390)
		add_child(node)
		subjects.append(node)
		var name_label: Label = Label.new()
		name_label.text = DIRECTIONS[i]
		name_label.position = node.position + Vector2(-12, 56)
		add_child(name_label)
	_refresh_family()

func _refresh_family() -> void:
	var is_animal: bool = family_index >= NPC_ROLES.size() + 1
	var title: String = "Phương Nguyên" if family_index == 0 else ("NPC " + NPC_ROLES[family_index-1] if not is_animal else "Thú " + str(family_index-NPC_ROLES.size()))
	for node in subjects:
		if family_index == 0:
			node.setup_character()
		elif not is_animal:
			node.setup_npc(NPC_ROLES[family_index-1] + ".png")
		elif family_index == NPC_ROLES.size()+4:
			node.setup_boar()
		else:
			var variants: Array[String] = ["wolf", "wolf_crazy", "wolf_king"]
			node.setup_wolf_variant(variants[clampi(family_index-NPC_ROLES.size()-1,0,2)])
	label.text = "CỔ TRÙNG v0.23   |   " + title + "   |   " + active_state + "\nTAB: đổi nhân vật  ·  1–8: đổi hoạt ảnh  ·  F6: chạy scene"
	for i in range(subjects.size()):
		var action: String = active_state
		if active_state == "attack" and family_index == 0:
			action = "punch"
		if active_state == "charge" and family_index <= NPC_ROLES.size():
			action = "run"
		subjects[i].play_state(action, DIRECTIONS[i])

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	if event.keycode == KEY_TAB:
		family_index = (family_index + 1) % (NPC_ROLES.size() + 5)
		_refresh_family()
	elif event.keycode >= KEY_1 and event.keycode <= KEY_8:
		var states: Array[String] = ["idle", "walk", "run", "attack", "cast", "hit", "death", "charge"]
		active_state = states[event.keycode - KEY_1]
		_refresh_family()
