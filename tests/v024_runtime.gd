extends SceneTree

var failures: Array[String] = []
func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		failures.append(label)
		push_error("FAIL " + label)

func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
	var root_node := Node2D.new()
	root.add_child(root_node)
	var hero := DirectionSprite021.new()
	root_node.add_child(hero)
	hero.setup_character()
	for d in ["S","SE","E","NE","N","NW","W","SW"]:
		for s in ["idle","walk","run","punch","kick","cast","hit","death"]:
			check(hero.sprite_frames.has_animation(s+"_"+d),"hero "+s+" "+d)
	var player_actor := Player021.new()
	root_node.add_child(player_actor)
	await process_frame
	check(player_actor.mobility_visual.get_index() < player_actor.sprite.get_index(), "mobility renders before hero body")
	var mobility_visual := MobilityVisual023.new()
	root_node.add_child(mobility_visual)
	await process_frame
	mobility_visual.animate("sword","S",true,0.1)
	check(mobility_visual.visual.visible,"sword layer visible")
	check(mobility_visual.visual.sprite_frames.has_animation("move_S"),"sword animation")
	mobility_visual.animate("wings","SE",true,0.1)
	check(mobility_visual.visual.visible,"wings layer visible")
	check(mobility_visual.visual.sprite_frames.has_animation("move_SE"),"wings animation")
	var area := AreaView021.new()
	root_node.add_child(area)
	check(area.load_map("ngoai_trai"), "field loads")
	var db := GuSystem021.new()
	db.load_database()
	var model := MobilityController023.new()
	var reserve := Cultivation021.new()
	reserve.awaken()
	reserve.essence = 20.0
	check(model.launch("wing_flight",db.database["canh_duc"],area,area.spawn_point()),"wings launch")
	for i in range(120):
		model.update(0.1, reserve, area, area.spawn_point())
	check(model.active() and reserve.essence<20.0,"flight persists and drains without timer")
	check(not AttackTargeting0232.can_hit(true,"ground"),"ground attack blocked in flight")
	check(AttackTargeting0232.can_hit(true,"both"),"aerial-capable attack still hits")
	model.end("manual", area, area.spawn_point())
	check(not model.active(), "manual landing")
	print("V024 RUNTIME ", "PASS" if failures.is_empty() else "FAIL")
	quit(0 if failures.is_empty() else 1)
