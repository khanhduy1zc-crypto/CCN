extends SceneTree

# Run with Godot 4: godot --headless --path . --script res://tests/v0232_runtime.gd
# No user save is loaded or written. Covers resource parse, controllers and data.
var failures: Array[String] = []

func check(ok: bool, description: String) -> void:
	if ok:
		print("PASS ", description)
	else:
		failures.append(description)
		push_error("FAIL " + description)

func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
	var fire_script: GDScript = load("res://world/fire_projectile.gd")
	check(fire_script != null and fire_script.can_instantiate(), "Fire projectile parses and can instantiate")
	var projectile: Node2D = fire_script.new() if fire_script != null and fire_script.can_instantiate() else null
	if projectile != null:
		root.add_child(projectile)
	var world: AreaView021 = AreaView021.new()
	root.add_child(world)
	check(world.load_map("ngoai_trai"), "Field JSON scene data loads")
	var gu: GuSystem021 = GuSystem021.new()
	gu.load_database()
	var k: Dictionary = gu.database.get("kiem_don", {})
	var w: Dictionary = gu.database.get("canh_duc", {})
	check(not k.is_empty() and not w.is_empty(), "Both mobility Gu load")
	var mobility: MobilityController023 = MobilityController023.new()
	var at: Vector2 = world.spawn_point()
	check(mobility.launch("sword_flight", k, world, at), "Sword launches")
	var reserve: Cultivation021 = Cultivation021.new()
	reserve.awaken()
	reserve.essence = 30.0
	var before: float = reserve.essence
	mobility.update(0.3, reserve, world, at)
	check(reserve.essence < before and mobility.is_airborne(), "Sword drains and ascends")
	check(not AttackTargeting0232.can_hit(true,"ground"), "Ground bites cannot hit high flight")
	check(AttackTargeting0232.can_hit(true,"both"), "Magic/shockwave can hit flight")
	mobility.end("manual",world,at)
	check(not mobility.active(), "Manual Sword landing")
	check(mobility.launch("wing_flight",w,world,at), "Bone Wings launch")
	reserve.essence = 0.001
	var exhaustion: Dictionary = mobility.update(0.5,reserve,world,at)
	check(bool(exhaustion.get("ended",false)) and mobility.mode=="ground", "Flight stops at zero essence")
	var sprite: DirectionSprite021 = DirectionSprite021.new()
	root.add_child(sprite)
	sprite.setup_character()
	for cardinal in ["S","SE","E","NE","N","NW","W","SW"]:
		check(sprite.sprite_frames.has_animation("walk_"+cardinal),"Hero walk direction "+cardinal)
	if projectile != null:
		projectile.queue_free()
	sprite.queue_free()
	world.queue_free()
	if failures.is_empty():
		print("V0232 RUNTIME SMOKE PASS")
		quit(0)
	else:
		print("V0232 RUNTIME SMOKE FAIL ", failures)
		quit(1)
