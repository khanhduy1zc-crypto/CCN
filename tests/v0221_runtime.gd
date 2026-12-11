extends SceneTree

# Run with Godot 4.x:
# godot --headless --path . --script res://tests/v0221_runtime.gd
# This is an OPTIONAL runtime test, not a claim it has been executed here.
var errors: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, explanation: String) -> void:
	if not condition:
		errors.append(explanation)

func _run() -> void:
	var save: SaveData021 = SaveData021.new()
	save.cultivation.awaken()
	save.cultivation.essence = 44.0
	var g: GuSystem021 = GuSystem021.new()
	g.load_database()
	save.inventory.obtain_gu("ngoc_bi")
	check(save.inventory.equip("ngoc_bi", 3, g.database), "Cannot equip Jade Skin")
	var cast: Dictionary = g.activate(3, save, 0.0)
	check(str(cast.get("effect", "")) == "defense_buff", "Jade Skin did not cast")
	check(is_equal_approx(g.shield_hp, 35.0), "Incorrect shield capacity")
	var mp_before: float = save.cultivation.essence
	g.tick(1.0, save, 1.0)
	check(is_equal_approx(mp_before - save.cultivation.essence, 0.75), "Shield upkeep incorrect")
	var hit: Dictionary = g.absorb_damage(40.0, save, 1.0)
	check(is_equal_approx(float(hit["absorbed"]), 35.0), "Shield overflow absorb mismatch")
	check(is_equal_approx(float(hit["hp_damage"]), 5.0), "Shield overflow damage mismatch")
	check(not g.shield_active and g.shield_cooldown > 11.0, "Cooldown must start on break")
	check(g.activate(3, save, 1.1).is_empty(), "Jade Skin should not recast during cooldown")
	var state: Dictionary = g.export_defense_state()
	var loaded: GuSystem021 = GuSystem021.new()
	loaded.load_database()
	loaded.restore_defense_state(state, save, 0.0)
	check(loaded.shield_cooldown > 11.0, "Cooldown not restored")
	var sheet: DirectionSprite021 = DirectionSprite021.new()
	sheet.setup_boar()
	for compass in DirectionSprite021.DIRECTIONS:
		check(sheet.sprite_frames.has_animation("charge_%s" % compass), "Boar charge missing " + compass)
	check(ResourceLoader.exists("res://assets/world_pickups/boar_meat.png"), "Boar meat image missing")
	check(ResourceLoader.exists("res://assets/world_pickups/boar_hide.png"), "Boar hide image missing")
	check(ResourceLoader.exists("res://assets/world_pickups/boar_tusk.png"), "Boar tusk image missing")
	var scene: PackedScene = load("res://scenes/Main.tscn")
	check(scene != null, "Main.tscn missing")
	if scene != null:
		var game: Variant = scene.instantiate()
		root.add_child(game)
		await process_frame
		await physics_frame
		game.save_data.defeated.clear()
		game._open_area("ngoai_trai", "start", true)
		var boars: int = 0
		for enemy in game.active_enemies:
			if str(enemy.spec.get("kind", "")) == "boar":
				boars += 1
		check(boars >= 1, "No boar spawned in outer forest")
		if not game.active_enemies.is_empty():
			var target = game.active_enemies[0]
			game.player.position = target.position + Vector2(22, 0)
			game.scout_tracker.begin(game, 12.0)
			check(game.scout_tracker.visible_markers(game).size() > 0, "Scouting did not discover near target")
			target.state = "dead"
			game.scout_tracker.refresh(game)
			for marked in game.scout_tracker.visible_markers(game):
				check(marked["position"] != target.position, "Dead target marker survived")
		game._open_area("co_nguyet_trai", "start", true)
		check(game.scout_tracker.markers.is_empty(), "Markers survived area transition")
		game.queue_free()
	if errors.is_empty():
		print("PASS v0.22.1 runtime: jade shield, atlas, scouting, scene lifecycle")
	else:
		for problem in errors:
			push_error(problem)
	quit(0 if errors.is_empty() else 1)
