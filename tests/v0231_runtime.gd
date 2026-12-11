extends SceneTree

# Run using installed Godot 4: godot --headless --path . --script res://tests/v0231_runtime.gd
# No player save read or written here.
var failures: Array[String] = []

func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS: ", label)
	else:
		failures.append(label)
		push_error("FAIL: " + label)

func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
	var bank: DirectionSprite021 = DirectionSprite021.new()
	root.add_child(bank)
	bank.setup_character()
	check(bank.sprite_frames.has_animation("walk_W"), "Hero west-facing walk animation")
	for dir in ["S","SE","E","NE","N","NW","W","SW"]:
		check(bank.sprite_frames.get_frame_count("idle_"+dir)==6, "Hero idle direction " + dir)
	bank.setup_wolf()
	check(bank.sprite_frames.has_animation("attack_W"), "Wolf attack west")
	bank.setup_boar()
	check(bank.sprite_frames.has_animation("charge_NE"), "Boar diagonal charge")
	var village: AreaView021 = AreaView021.new()
	root.add_child(village)
	check(village.load_map("co_nguyet_trai"), "Village map loads")
	check(not village.allows_aerial(), "No aerial flight in village")
	var forest: AreaView021 = AreaView021.new()
	root.add_child(forest)
	check(forest.load_map("ngoai_trai"), "Field map loads")
	check(forest.allows_aerial(), "Aerial traversal available in field")
	var gu: GuSystem021 = GuSystem021.new()
	gu.load_database()
	check(gu.database.has("hoa_tien"), "Fire Arrow database registered")
	check(gu.database.has("kiem_don") and gu.database.has("canh_duc"), "Both flying Gu registered")
	var save: SaveData021 = SaveData021.new() # No file IO
	save.cultivation.awaken()
	save.cultivation.rank = 2
	save.cultivation.essence = 50.0
	save.inventory.obtain_gu("hoa_tien")
	save.inventory.equip("hoa_tien", 1, gu.database)
	var mp_before: float = save.cultivation.essence
	var fire: Dictionary = gu.activate(1,save,1.0)
	check(str(fire.get("effect", "")) == "fire_projectile", "Fire ability activates")
	check(save.cultivation.essence < mp_before, "Fire ability consumes essence")
	var blocked: Dictionary = gu.activate(1,save,1.1)
	check(blocked.is_empty(), "Fire cooldown prevents spam")
	var mobility: MobilityController023 = MobilityController023.new()
	var at: Vector2 = forest.spawn_point("start")
	check(mobility.launch("sword_flight",gu.database["kiem_don"],forest,at), "Sword Gu launches")
	check(mobility.mode=="sword" and mobility.speed()>250.0, "Sword burst speed")
	mobility.end("test",forest,at)
	check(mobility.launch("wing_flight",gu.database["canh_duc"],forest,at), "Wings Gu launches")
	check(mobility.mode=="wings" and mobility.flight_upkeep>0.0, "Wings have sustained upkeep")
	check(not village.is_walkable_tile(Vector2i(-1,4),"wings"), "No crossing world bounds")
	var flame: Node2D = load("res://world/fire_projectile.gd").new()
	root.add_child(flame)
	check(is_instance_valid(flame), "Fire projectile instantiates")
	bank.queue_free()
	village.queue_free()
	forest.queue_free()
	flame.queue_free()
	if failures.is_empty():
		print("V0231 RUNTIME CHECKS PASS")
		quit(0)
	else:
		print("V0231 RUNTIME CHECKS FAIL: ",failures)
		quit(1)
