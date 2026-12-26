extends SceneTree

# Loop-2 VFX caps: live-effect ceiling, shared flash-light budget, and
# unchanged projectile damage after the sparkle pass.
# godot --headless --fixed-fps 60 --path . --script res://tests/loop2_vfx_caps_runtime.gd
const Fx: GDScript = preload("res://world3d/gu_vfx_3d.gd")
const Projectile: GDScript = preload("res://world3d/projectile_3d.gd")

var _errors: Array[String] = []

func _initialize() -> void:
	call_deferred("_run_checks")

func _check(ok: bool, message: String) -> void:
	if not ok:
		_errors.append(message)

func _run_checks() -> void:
	var main_scene: PackedScene = load("res://scenes/Main.tscn")
	var game: Node = main_scene.instantiate()
	game.save_data.save_path = "user://qa-loop2-caps-%d.json" % OS.get_process_id()
	root.add_child(game)
	await process_frame
	await physics_frame
	game.hud.touch_mode = true
	game.hud.close_modal()
	for enemy in game.active_enemies:
		enemy.set_physics_process(false)
		enemy.global_position += Vector3(80.0, 0.0, 80.0)
	if not game.save_data.cultivation.awakened:
		game.save_data.cultivation.awaken()
	game.save_data.cultivation.rank = 3
	game.player.global_position = Vector3(36.0, game.world.get_walkable_height(36.0, 22.0), 22.0)
	game.player.face_aim(Vector3.RIGHT)
	game._snap_camera_to_player()
	var at: Vector3 = game.player.global_position + Vector3(0.0, 0.9, 0.0)

	# Trail flood: live effects never pass the cap.
	for i in range(70):
		Fx.spawn(game.actors_root, at + Vector3(float(i % 7), 0.0, 0.0), "moon_trail", Vector3.RIGHT)
		Fx.spawn(game.actors_root, at, "wing_trail", Vector3.RIGHT)
	var live: int = get_node_count_in_group(&"gu_vfx")
	_check(live <= Fx.MAX_LIVE_EFFECTS, "live VFX %d exceeds cap %d" % [live, Fx.MAX_LIVE_EFFECTS])
	print("live VFX after trail flood: ", live)

	# Impact flood: flash lights stay inside the shared four-light budget.
	for i in range(10):
		Fx.spawn(game.actors_root, at + Vector3(float(i), 0.0, 2.0), "moon_impact", Vector3.RIGHT, false, at.y - 0.9)
	var lights: int = get_node_count_in_group(&"gu_flash")
	_check(lights <= 4, "flash lights %d exceeds budget 4" % lights)
	print("flash lights after impact flood: ", lights)

	# Piece counts stay bounded per effect (sparkle pass included).
	for kind in ["moon_muzzle", "moon_trail", "moon_impact", "song_nguyet_cast", "cultivation_aura", "wing_trail", "flight_trail", "wing_launch"]:
		var fx: Node = Fx.spawn(game.actors_root, at, kind, Vector3.RIGHT, true, at.y - 0.9)
		if fx == null:
			# Cap may still be saturated by the floods; count pieces off-tree.
			fx = Fx.new()
			game.actors_root.add_child(fx)
			fx.configure(at, kind, Vector3.RIGHT, true, at.y - 0.9)
		var pieces: int = (fx.get("_pieces") as Array).size()
		_check(pieces <= 26, "%s has %d pieces (bound 26)" % [kind, pieces])
		print(kind, " pieces: ", pieces)

	# Damage unchanged: Song Nguyet twins still carry 17, Nguyet Quang its spec power.
	for i in range(50):
		await physics_frame
	game.save_data.cultivation.essence = game.save_data.cultivation.max_essence()
	game.save_data.inventory.cooldown_until.clear()
	for slot in range(2):
		var gu_id: String = ["nguyet_quang", "song_nguyet"][slot]
		game.save_data.inventory.obtain_gu(gu_id)
		game.save_data.inventory.equip(gu_id, slot, game.gu_system.database)
	var spawned: Array[Node] = []
	game.actors_root.child_entered_tree.connect(func(n: Node) -> void: spawned.append(n))
	game.use_gu(1)
	var twin_damage: Array = []
	for n in spawned:
		if is_instance_valid(n) and n.get_script() == Projectile:
			twin_damage.append(float(n.get("damage")))
	_check(twin_damage.size() == 2 and twin_damage.all(func(d: float) -> bool: return d == 17.0),
		"Song Nguyet twin damage changed: %s" % str(twin_damage))
	print("song nguyet twin damage: ", twin_damage)

	if _errors.is_empty():
		print("PASS loop2 VFX caps (live<=40, lights<=4, pieces bounded, damage unchanged)")
	else:
		for msg in _errors:
			push_error(msg)
	quit(0 if _errors.is_empty() else 1)
