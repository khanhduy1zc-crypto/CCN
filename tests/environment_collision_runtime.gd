extends SceneTree

const OpenMap := preload("res://world3d/open_world_3d.gd")
const Cavern := preload("res://world3d/hoa_tuu_cavern_3d.gd")
const Player := preload("res://actors3d/player_3d.gd")

var failures: Array[String] = []
var actor: Player3D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	actor = Player.new()
	root.add_child(actor)
	actor.set_physics_process(false)
	for map_script in [OpenMap, Cavern, OpenMap]:
		var world: Node3D = map_script.new()
		root.add_child(world)
		actor.world = world
		await physics_frame
		await physics_frame
		if world is OpenMap:
			_check_outdoors(world)
		else:
			var altar := world.find_child("Building_inheritance_altar", true, false) as Node3D
			_check_solid(altar.global_position + Vector3(4.8, 1.2, -1.6), "cavern broken pillar")
			_check_solid(Vector3(4.8, world.get_terrain_height(4.8, 14) + 0.8, 14), "cavern brazier")
		actor.world = null
		world.queue_free()
		await physics_frame
		await physics_frame
		if _blocked(Vector3(6.79, 2.4, 46.67)):
			failures.append("Stale obstacle after map unload")
	if failures.is_empty():
		print("PASS solid columns, trunks, boulders, fences and map rebuild")
	for reason in failures:
		push_error(reason)
	quit(0 if failures.is_empty() else 1)

func _blocked(p: Vector3) -> bool:
	var test := PhysicsPointQueryParameters3D.new()
	test.position = p
	test.collision_mask = actor.collision_mask
	return not actor.get_world_3d().direct_space_state.intersect_point(test, 1).is_empty()

func _check_solid(p: Vector3, label: String) -> void:
	if not _blocked(p):
		failures.append("%s has no solid core at %s" % [label, p])

func _check_outdoors(world: OpenMap) -> void:
	var plaza := world.find_child("ClanPlazaMonument", true, false) as Node3D
	var pillar := plaza.global_position + Vector3(9.6, 0.0, 6.6) * sqrt(0.5)
	_check_solid(pillar + Vector3.UP, "plaza column")
	_check_solid(Vector3(-10.8, world.get_terrain_height(-10.8, 48.7) + 0.4, 48.7), "garden fence")
	var rocks := world.find_child("BoarBossClearing", true, false) as Node3D
	_check_solid(rocks.get_child(0).global_position + Vector3.UP * 0.6, "boulder")
	var bamboo := world.find_child("BambooClump", true, false) as Node3D
	_check_solid(bamboo.global_position + Vector3.UP * 4.9 + Vector3.RIGHT * 0.68, "leaning bamboo")
	var trees := 0
	for tree in world.find_children("*", "MeshInstance3D", true, false):
		if tree.mesh != world._pine_mesh and tree.mesh != world._broadleaf_mesh:
			continue
		var p: Vector3 = tree.global_position
		if absf(p.x) > 101 or absf(p.z) > 101:
			continue
		_check_solid(p + Vector3.UP * 0.8, "trunk")
		trees += 1
	if trees == 0:
		failures.append("No playable forest to test")
	# Sweep the actual player capsule through the column, then through clear air.
	var start := pillar - Vector3.RIGHT * 1.8 + Vector3.UP * 0.12
	var travel := Vector3.RIGHT * 3.6
	if not actor.test_move(Transform3D(Basis.IDENTITY, start), travel):
		failures.append("Player passed through plaza column")
	if actor.test_move(Transform3D(Basis.IDENTITY, start + Vector3.UP * 3), travel):
		failures.append("Column blocks flight above the visible mesh")
