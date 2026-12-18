extends SceneTree

const Pickup := preload("res://world3d/pickup_3d.gd")

func _initialize() -> void:
	var pickup := Pickup.new()
	root.add_child(pickup)
	pickup.configure({"item_id": "nguyen_thach", "amount": 12, "label": "Nguyên thạch"}, Vector3.ZERO)
	pickup.show_near_player(false)
	if pickup.hint != null and pickup.hint.visible:
		push_error("Distant pickup displayed a prompt")
		quit(1)
		return
	pickup.show_near_player(true)
	if not pickup.hint.visible or not pickup.hint.fixed_size or pickup.hint.text != "[E] Nhặt Nguyên thạch ×12":
		push_error("Keyboard prompt missing key, quantity or readable scaling")
		quit(1)
		return
	pickup.show_near_player(true, true)
	if pickup.hint.text != "[Nhặt] Nguyên thạch ×12":
		push_error("Prompt did not switch to touch controls")
		quit(1)
		return
	pickup.show_near_player(false)
	if pickup.hint.visible:
		push_error("Pickup prompt remained visible after leaving range")
		quit(1)
		return
	print("PASS pickup_prompt_runtime")
	quit()
