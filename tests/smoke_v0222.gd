extends SceneTree
# Requires a real Godot 4 editor/runtime. NOT executed in the packaging environment.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	if scene == null:
		push_error("FAIL: Main.tscn could not load")
		quit(1)
		return
	var main: Node = scene.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var hud: Node = main.get("hud")
	if hud == null or not is_instance_valid(hud):
		push_error("FAIL: HUD did not initialize")
		quit(1)
		return
	var portraits: Array = ModelPortraitCatalog0222.all_entries()
	if portraits.size() != 11:
		push_error("FAIL: model pack was not imported")
		quit(1)
		return
	hud.show_model_gallery()
	await process_frame
	if not hud.modal.visible:
		push_error("FAIL: model gallery did not open")
		quit(1)
		return
	hud.close_modal()
	hud.show_dialog("Tiểu nhị", ["Khách quan dùng trà?"], [{"id":"close","label":"Đóng"}], {"role":"waiter", "name":"Tiểu nhị"})
	await process_frame
	if not hud.modal.visible:
		push_error("FAIL: NPC portrait dialogue did not open")
		quit(1)
		return
	hud.close_modal()
	main.get_node("WorldFx").queue_redraw()
	await process_frame
	print("PASS: Main, HUD, portrait gallery, NPC dialog, overlay draw")
	quit(0)
