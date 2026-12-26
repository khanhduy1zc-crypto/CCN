extends Node3D
class_name VillageLife3D

# Living Cổ Nguyệt village dressing: market stalls, lantern strings, tea
# corner, notice boards, kitchen smoke, chickens and drifting pollen.
# Visual only by design: nothing here adds a collider, touches the save or
# changes balance, so every prop sits off the avenues where walking through
# it would never read as a blocked path. Static detail is merged through
# SceneryBatch (one draw per material per cluster); only smoke, banners,
# lantern strings, chickens and motes animate, all from _process.

const SceneryBatch = preload("res://world3d/scenery_batch_3d.gd")
const WuxiaStyleScript: GDScript = preload("res://world3d/wuxia_style_3d.gd")

var _world: Node3D
var _mats: Dictionary = {}
var _paper: Material
var _paper_red: Material
var _time: float = 0.0
var _swayers: Array[Dictionary] = []
var _smokes: Array[Dictionary] = []
var _chickens: Array[Dictionary] = []
var _motes: Array[Dictionary] = []
var _flickers: Array[Dictionary] = []

func build(world: Node3D, mats: Dictionary) -> void:
	_world = world
	_mats = mats
	_paper = WuxiaStyleScript.make_wuxia_prop_material(Color(0.96, 0.90, 0.74), "plaster", 0.9)
	_paper_red = WuxiaStyleScript.make_wuxia_prop_material(Color(0.80, 0.22, 0.16), "plaster", 0.85)

	# Academy front courtyard: lantern string over the avenue, clan banners
	# and khai khiếu notice boards frame the elder and the students.
	_lantern_string("LanternStringAcademy", Vector3(-7.4, 0.0, 30.5), Vector3(7.4, 0.0, 30.5), 9, true)
	_banner_pole("BannerPoleWest", -5.2, 31.6, "cloth_red", 0.35)
	_banner_pole("BannerPoleEast", 5.2, 31.6, "cloth_indigo", -0.35)
	_notice_board(-6.4, 28.2, 0.30)
	_notice_board(6.4, 28.2, -0.30)
	_flower_pots(Vector3(-4.6, 0.0, 27.6), 3)
	_flower_pots(Vector3(4.6, 0.0, 27.6), 3)

	# Plaza quadrants: herb stall SW, gu-food stall SE, tea corner NE,
	# water jars NW. Fronts face south (+z) toward the gameplay camera.
	_stall("HerbStall", -8.8, 47.6, 0.10, "cloth_jade", "cloth_ochre", "herb")
	_stall("GuFoodStall", 8.8, 47.6, -0.10, "cloth_red", "cloth_ochre", "gufood")
	_tea_corner(7.6, 36.2)
	_jar_cluster(-7.6, 36.4)
	_lantern_string("LanternStringPlaza", Vector3(-8.8, 0.0, 51.5), Vector3(8.8, 0.0, 51.5), 9, false)

	# Shop front (east) and shrine front (west): trade goods and offerings.
	_crate_stack(12.6, 38.6, 0.4)
	_barrels(12.9, 45.8)
	_herb_rack(-12.4, 45.6, -PI * 0.5)
	_flower_pots(Vector3(-12.2, 0.0, 36.8), 2)

	# South village: inn kitchen, craft forge, tea house, cottages.
	_firewood(11.8, 55.2, 0.7)
	_clothesline(Vector3(-12.6, 0.0, 67.5), Vector3(-8.2, 0.0, 69.6))
	_barrels(-12.6, 56.4)
	_crate_stack(4.9, 68.6, -0.3)
	_flower_pots(Vector3(-4.4, 0.0, 68.4), 3)
	_smoke(15.0, 7.6, 60.0, Color(0.92, 0.90, 0.86), 0.30)
	_smoke(-16.0, 5.6, 60.0, Color(0.42, 0.40, 0.42), 0.34)
	_smoke(0.0, 5.4, 72.0, Color(0.94, 0.92, 0.88), 0.24)
	_smoke(-11.0, 4.6, 71.0, Color(0.92, 0.90, 0.86), 0.22)

	# Small life: chickens by the water jars, pollen over the plaza flowers.
	_chicken(-6.6, 38.6, 0.0, Color(0.94, 0.90, 0.82))
	_chicken(-8.4, 39.4, 2.1, Color(0.62, 0.40, 0.24))
	_chicken(5.4, 50.8, 4.0, Color(0.88, 0.78, 0.62))
	_pollen(Vector3(0.0, 0.0, 42.0), 7.5, 12)
	_pollen(Vector3(0.0, 0.0, 30.0), 5.5, 7)

func _ground_y(x: float, z: float) -> float:
	return float(_world.get_terrain_height(x, z))

func _root(root_name: String, x: float, z: float, rot_y: float = 0.0) -> Node3D:
	var root := Node3D.new()
	root.name = root_name
	root.position = Vector3(x, _ground_y(x, z), z)
	root.rotation.y = rot_y
	add_child(root)
	return root

func _sphere(parent: Node3D, pos: Vector3, radius: float, mat: Material, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 8
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = pos
	inst.scale = scl
	parent.add_child(inst)
	return inst

func _omni(parent: Node3D, pos: Vector3, col: Color, omni_range: float, energy: float, flicker: bool = false) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = col
	light.omni_range = omni_range
	light.light_energy = energy
	light.shadow_enabled = false
	parent.add_child(light)
	if flicker:
		_flickers.append({"light": light, "base": energy, "phase": randf() * TAU})

# A sagging string of glowing paper lanterns between two timber poles.
# The whole string hangs from a midpoint pivot so it can sway as one piece.
func _lantern_string(holder_name: String, a: Vector3, b: Vector3, count: int, add_light: bool) -> void:
	var holder := Node3D.new()
	holder.name = holder_name
	add_child(holder)
	var batch := SceneryBatch.new()
	for end_pos in [a, b]:
		var gy := _ground_y(end_pos.x, end_pos.z)
		batch.cylinder(Vector3(end_pos.x, gy + 0.22, end_pos.z), 0.34, 0.42, 0.44, _mats["stone_dark"], Vector3.ZERO, 10)
		batch.cylinder(Vector3(end_pos.x, gy + 2.35, end_pos.z), 0.09, 0.12, 4.7, _mats["wood_dark"], Vector3.ZERO, 8)
		batch.box(Vector3(end_pos.x, gy + 4.72, end_pos.z), Vector3(0.55, 0.10, 0.55), _mats["wood_dark"])
	batch.commit(holder)

	var top_a := Vector3(a.x, _ground_y(a.x, a.z) + 4.65, a.z)
	var top_b := Vector3(b.x, _ground_y(b.x, b.z) + 4.65, b.z)
	var pivot := Node3D.new()
	pivot.position = (top_a + top_b) * 0.5
	holder.add_child(pivot)
	var rope := SceneryBatch.new()
	var prev := top_a - pivot.position
	for i in range(count):
		var t := (float(i) + 0.5) / float(count)
		var sag := sin(t * PI) * 0.85
		var at: Vector3 = top_a.lerp(top_b, t) - Vector3(0.0, sag, 0.0) - pivot.position
		_rope_segment(rope, prev, at)
		prev = at
		var glow: Material = _mats["lantern_glow"] if i % 2 == 0 else _mats["window_warm"]
		rope.cylinder(at + Vector3(0.0, -0.10, 0.0), 0.02, 0.02, 0.20, _mats["wood_dark"], Vector3.ZERO, 5)
		_sphere(pivot, at + Vector3(0.0, -0.42, 0.0), 0.27, glow, Vector3(1.0, 0.82, 1.0))
		rope.cylinder(at + Vector3(0.0, -0.42, 0.0), 0.285, 0.285, 0.045, _mats["gold_trim"], Vector3.ZERO, 12)
		rope.cylinder(at + Vector3(0.0, -0.17, 0.0), 0.15, 0.15, 0.07, _mats["gold_trim"], Vector3.ZERO, 10)
		rope.cylinder(at + Vector3(0.0, -0.68, 0.0), 0.13, 0.13, 0.06, _mats["gold_trim"], Vector3.ZERO, 10)
		rope.cylinder(at + Vector3(0.0, -0.86, 0.0), 0.015, 0.05, 0.30, _mats["cloth_red"], Vector3.ZERO, 6)
	_rope_segment(rope, prev, top_b - pivot.position)
	rope.commit(pivot)
	if add_light:
		_omni(pivot, Vector3(0.0, -1.1, 0.0), Color(1.0, 0.66, 0.30), 9.0, 0.55, true)
	_swayers.append({"node": pivot, "phase": a.x * 0.7 + a.z, "amp": 0.016, "speed": 0.9})

func _rope_segment(batch: SceneryBatch, from: Vector3, to: Vector3) -> void:
	var mid := (from + to) * 0.5
	var delta := to - from
	var length := delta.length()
	if length < 0.01:
		return
	# Cylinder axis is +y; tilt it onto the segment in the string's plane.
	var tilt := atan2(delta.x, delta.y)
	batch.cylinder(mid, 0.022, 0.022, length, _mats["wood_dark"], Vector3(0.0, 0.0, -tilt), 5)

# Tall clan banner on a pole; the cloth hangs from a top pivot and flutters.
func _banner_pole(pole_name: String, x: float, z: float, cloth_key: String, rot_y: float) -> void:
	var root := _root(pole_name, x, z, rot_y)
	var batch := SceneryBatch.new()
	batch.cylinder(Vector3(0.0, 0.20, 0.0), 0.36, 0.46, 0.40, _mats["stone_dark"], Vector3.ZERO, 10)
	batch.cylinder(Vector3(0.0, 2.30, 0.0), 0.08, 0.11, 4.6, _mats["wood_dark"], Vector3.ZERO, 8)
	batch.box(Vector3(0.42, 4.42, 0.0), Vector3(1.05, 0.09, 0.09), _mats["wood_dark"])
	batch.commit(root)
	_sphere(root, Vector3(0.0, 4.72, 0.0), 0.13, _mats["gold_trim"])
	var cloth := Node3D.new()
	cloth.position = Vector3(0.42, 4.38, 0.0)
	root.add_child(cloth)
	var cloth_batch := SceneryBatch.new()
	cloth_batch.box(Vector3(0.0, -1.20, 0.0), Vector3(1.02, 2.40, 0.05), _mats[cloth_key])
	cloth_batch.box(Vector3(0.0, -0.16, 0.035), Vector3(1.02, 0.20, 0.02), _mats["gold_trim"])
	cloth_batch.box(Vector3(0.0, -1.20, 0.04), Vector3(0.40, 0.40, 0.02), _paper, Vector3(0.0, 0.0, PI * 0.25))
	cloth_batch.box(Vector3(0.0, -2.24, 0.035), Vector3(1.02, 0.16, 0.02), _mats["gold_trim"])
	cloth_batch.commit(cloth)
	_swayers.append({"node": cloth, "phase": x, "amp": 0.055, "speed": 1.6})

# Academy notice board with posted paper sheets and red clan seals.
func _notice_board(x: float, z: float, rot_y: float) -> void:
	var root := _root("NoticeBoard", x, z, rot_y)
	var batch := SceneryBatch.new()
	for sx in [-1.05, 1.05]:
		batch.cylinder(Vector3(sx, 1.05, 0.0), 0.09, 0.11, 2.1, _mats["wood_dark"], Vector3.ZERO, 8)
	batch.box(Vector3(0.0, 1.55, 0.0), Vector3(2.6, 1.5, 0.10), _mats["wood"])
	batch.box(Vector3(0.0, 1.55, 0.06), Vector3(2.36, 1.26, 0.04), _mats["wood_dark"])
	batch.box(Vector3(0.0, 2.48, 0.10), Vector3(3.0, 0.12, 0.85), _mats["roof_jade"], Vector3(0.22, 0.0, 0.0))
	batch.box(Vector3(0.0, 2.34, 0.42), Vector3(3.0, 0.08, 0.10), _mats["gold_trim"])
	for i in range(4):
		var px := -0.84 + float(i) * 0.56
		var py := 1.72 - float(i % 2) * 0.42
		batch.box(Vector3(px, py, 0.10), Vector3(0.44, 0.62, 0.02), _paper, Vector3(0.0, 0.0, 0.03 * float(i - 1)))
		batch.box(Vector3(px + 0.12, py - 0.20, 0.12), Vector3(0.11, 0.11, 0.02), _paper_red)
		batch.box(Vector3(px, py + 0.16, 0.115), Vector3(0.30, 0.05, 0.01), _mats["wood_dark"])
		batch.box(Vector3(px, py + 0.02, 0.115), Vector3(0.30, 0.05, 0.01), _mats["wood_dark"])
	batch.commit(root)

# Striped-awning market stall with goods, jars, sacks and a hanging lantern.
# Front faces local +z; the vendor stands in the open space behind the counter.
func _stall(stall_name: String, x: float, z: float, rot_y: float, cloth_a: String, cloth_b: String, goods: String) -> void:
	var root := _root(stall_name, x, z, rot_y)
	var batch := SceneryBatch.new()
	# Woven ground mat anchors the stall on the plaza stone.
	batch.box(Vector3(0.0, 0.035, 0.55), Vector3(4.5, 0.07, 3.4), _mats["cloth_ochre"])
	batch.box(Vector3(0.0, 0.075, 0.55), Vector3(4.1, 0.02, 3.0), _mats[cloth_a])
	# Counter with plank front and top board.
	batch.box(Vector3(0.0, 0.52, 0.85), Vector3(3.6, 1.04, 1.05), _mats["wood"])
	batch.box(Vector3(0.0, 1.08, 0.85), Vector3(3.85, 0.09, 1.25), _mats["wood_dark"])
	for px in [-1.5, -0.5, 0.5, 1.5]:
		batch.box(Vector3(px, 0.52, 1.40), Vector3(0.10, 0.96, 0.04), _mats["wood_dark"])
	# Posts and striped sloped awning with scalloped front valance.
	for sx in [-1.85, 1.85]:
		for sz in [-0.85, 1.55]:
			batch.cylinder(Vector3(sx, 1.45, sz), 0.08, 0.10, 2.9, _mats["wood_dark"], Vector3.ZERO, 8)
	for i in range(7):
		var strip_x := -1.95 + float(i) * 0.65
		var strip_mat: Material = _mats[cloth_a] if i % 2 == 0 else _mats[cloth_b]
		batch.box(Vector3(strip_x, 3.02, 0.35), Vector3(0.66, 0.09, 3.1), strip_mat, Vector3(0.24, 0.0, 0.0))
		batch.box(Vector3(strip_x, 2.58, 1.82), Vector3(0.66, 0.42, 0.05), strip_mat)
	batch.box(Vector3(0.0, 2.34, 1.84), Vector3(4.55, 0.07, 0.06), _mats["gold_trim"])
	# Goods on the counter: baskets, jars and produce mounds.
	if goods == "herb":
		_basket(batch, root, Vector3(-1.25, 1.13, 0.85), _mats["bamboo_leaf"])
		_basket(batch, root, Vector3(-0.35, 1.13, 0.95), _mats["flower_plum"])
		_jar(batch, Vector3(0.55, 1.13, 0.80), 0.62)
		_jar(batch, Vector3(1.15, 1.13, 0.95), 0.48)
		_basket(batch, root, Vector3(1.55, 1.13, 0.65), _mats["flower_gold"])
	else:
		_basket(batch, root, Vector3(-1.35, 1.13, 0.85), _mats["flower_gold"])
		_jar(batch, Vector3(-0.55, 1.13, 0.90), 0.72)
		_basket(batch, root, Vector3(0.35, 1.13, 0.95), _mats["cloth_red"])
		_basket(batch, root, Vector3(1.15, 1.13, 0.80), _mats["bamboo_leaf"])
		_jar(batch, Vector3(1.62, 1.13, 1.05), 0.44)
	# Sacks and a barrel beside the counter.
	_sphere(root, Vector3(-2.25, 0.38, 1.15), 0.46, _mats["plaster_warm"], Vector3(1.0, 0.85, 1.0))
	_sphere(root, Vector3(-2.15, 0.30, 0.35), 0.38, _mats["cloth_ochre"], Vector3(1.0, 0.85, 1.0))
	_barrel(batch, Vector3(2.3, 0.0, 0.9), 1.0)
	# Hanging sign cloth and lantern at the front corners.
	batch.box(Vector3(-1.85, 1.95, 1.62), Vector3(0.52, 0.95, 0.05), _paper)
	batch.box(Vector3(-1.85, 2.22, 1.66), Vector3(0.34, 0.10, 0.02), _paper_red)
	batch.box(Vector3(-1.85, 1.92, 1.66), Vector3(0.34, 0.10, 0.02), _mats["wood_dark"])
	batch.commit(root)
	var lantern := Node3D.new()
	lantern.position = Vector3(1.85, 2.72, 1.62)
	root.add_child(lantern)
	_sphere(lantern, Vector3(0.0, -0.34, 0.0), 0.27, _mats["lantern_glow"], Vector3(1.0, 0.85, 1.0))
	_omni(lantern, Vector3(0.0, -0.34, 0.0), Color(1.0, 0.66, 0.30), 6.5, 0.5, true)
	_swayers.append({"node": lantern, "phase": x * 1.3, "amp": 0.07, "speed": 1.4})
	# Reused models3d crates stacked at the side (no collider on crates).
	_world._spawn_packed_model(root, "res://assets/models3d/village/Prop_Crate.gltf", Vector3(2.35, 0.0, -0.35), 0.3, Vector3(0.85, 0.85, 0.85), Color(0.82, 0.77, 0.68))
	_world._spawn_packed_model(root, "res://assets/models3d/village/Prop_Crate.gltf", Vector3(2.30, 0.78, -0.30), -0.2, Vector3(0.68, 0.68, 0.68), Color(0.76, 0.72, 0.64))

func _basket(batch: SceneryBatch, root: Node3D, pos: Vector3, fill_mat: Material) -> void:
	batch.cylinder(pos + Vector3(0.0, 0.14, 0.0), 0.34, 0.24, 0.28, _mats["bronze_lacquer"], Vector3.ZERO, 10)
	batch.cylinder(pos + Vector3(0.0, 0.29, 0.0), 0.36, 0.36, 0.05, _mats["wood_dark"], Vector3.ZERO, 10)
	_sphere(root, pos + Vector3(0.0, 0.34, 0.0), 0.27, fill_mat, Vector3(1.0, 0.55, 1.0))
	for i in range(5):
		var a := float(i) * TAU / 5.0
		_sphere(root, pos + Vector3(cos(a) * 0.17, 0.44, sin(a) * 0.17), 0.09, fill_mat)

func _jar(batch: SceneryBatch, pos: Vector3, jar_scale: float) -> void:
	batch.cylinder(pos + Vector3(0.0, 0.30 * jar_scale, 0.0), 0.30 * jar_scale, 0.40 * jar_scale, 0.60 * jar_scale, _mats["ceramic"], Vector3.ZERO, 12)
	batch.cylinder(pos + Vector3(0.0, 0.66 * jar_scale, 0.0), 0.20 * jar_scale, 0.28 * jar_scale, 0.16 * jar_scale, _mats["ceramic"], Vector3.ZERO, 12)
	batch.cylinder(pos + Vector3(0.0, 0.77 * jar_scale, 0.0), 0.24 * jar_scale, 0.24 * jar_scale, 0.06 * jar_scale, _mats["wood_dark"], Vector3.ZERO, 12)
	batch.cylinder(pos + Vector3(0.0, 0.38 * jar_scale, 0.0), 0.42 * jar_scale, 0.42 * jar_scale, 0.07 * jar_scale, _paper_red, Vector3.ZERO, 12)

func _barrel(batch: SceneryBatch, pos: Vector3, barrel_scale: float) -> void:
	batch.cylinder(pos + Vector3(0.0, 0.48 * barrel_scale, 0.0), 0.40 * barrel_scale, 0.40 * barrel_scale, 0.96 * barrel_scale, _mats["wood"], Vector3.ZERO, 12)
	batch.cylinder(pos + Vector3(0.0, 0.48 * barrel_scale, 0.0), 0.46 * barrel_scale, 0.46 * barrel_scale, 0.30 * barrel_scale, _mats["wood"], Vector3.ZERO, 12)
	for band_y in [0.16, 0.82]:
		batch.cylinder(pos + Vector3(0.0, band_y * barrel_scale, 0.0), 0.44 * barrel_scale, 0.44 * barrel_scale, 0.07 * barrel_scale, _mats["wood_dark"], Vector3.ZERO, 12)
	batch.cylinder(pos + Vector3(0.0, 0.98 * barrel_scale, 0.0), 0.38 * barrel_scale, 0.38 * barrel_scale, 0.05 * barrel_scale, _mats["wood_dark"], Vector3.ZERO, 12)

func _barrels(x: float, z: float) -> void:
	var root := _root("Barrels", x, z, 0.4)
	var batch := SceneryBatch.new()
	_barrel(batch, Vector3(0.0, 0.0, 0.0), 1.05)
	_barrel(batch, Vector3(0.95, 0.0, 0.35), 0.9)
	_jar(batch, Vector3(-0.85, 0.0, 0.45), 1.15)
	batch.commit(root)

func _crate_stack(x: float, z: float, rot_y: float) -> void:
	var root := _root("CrateStack", x, z, rot_y)
	_world._spawn_packed_model(root, "res://assets/models3d/village/Prop_Crate.gltf", Vector3(0.0, 0.0, 0.0), 0.25, Vector3(0.95, 0.95, 0.95), Color(0.82, 0.77, 0.68))
	_world._spawn_packed_model(root, "res://assets/models3d/village/Prop_Crate.gltf", Vector3(0.95, 0.0, 0.30), -0.3, Vector3(0.80, 0.80, 0.80), Color(0.74, 0.70, 0.62))
	_world._spawn_packed_model(root, "res://assets/models3d/village/Prop_Crate.gltf", Vector3(0.15, 0.88, 0.10), 0.55, Vector3(0.70, 0.70, 0.70), Color(0.82, 0.77, 0.68))
	var batch := SceneryBatch.new()
	_jar(batch, Vector3(-0.95, 0.0, 0.55), 1.0)
	batch.commit(root)
	_sphere(root, Vector3(1.05, 0.34, -0.55), 0.42, _mats["plaster_warm"], Vector3(1.0, 0.85, 1.0))

# Tea corner: parasol, round table with teapot and cups, stools, steam.
func _tea_corner(x: float, z: float) -> void:
	var root := _root("TeaCorner", x, z, -0.4)
	var batch := SceneryBatch.new()
	batch.box(Vector3(0.0, 0.035, 0.0), Vector3(3.6, 0.07, 3.6), _mats["cloth_red"])
	batch.box(Vector3(0.0, 0.075, 0.0), Vector3(3.2, 0.02, 3.2), _mats["plaster_warm"])
	batch.cylinder(Vector3(0.0, 1.55, 0.0), 0.07, 0.09, 3.1, _mats["wood_dark"], Vector3.ZERO, 8)
	batch.cylinder(Vector3(0.0, 0.78, 0.0), 0.85, 0.85, 0.09, _mats["wood"], Vector3.ZERO, 14)
	batch.cylinder(Vector3(0.0, 0.40, 0.0), 0.12, 0.30, 0.76, _mats["wood_dark"], Vector3.ZERO, 10)
	for i in range(3):
		var a := float(i) * TAU / 3.0 + 0.5
		var stool := Vector3(cos(a) * 1.35, 0.0, sin(a) * 1.35)
		batch.cylinder(stool + Vector3(0.0, 0.46, 0.0), 0.34, 0.34, 0.08, _mats["wood"], Vector3.ZERO, 10)
		batch.cylinder(stool + Vector3(0.0, 0.22, 0.0), 0.09, 0.16, 0.44, _mats["wood_dark"], Vector3.ZERO, 8)
	batch.commit(root)
	# Striped parasol canopy as flattened cones.
	for i in range(2):
		var cone := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.06
		mesh.bottom_radius = 1.55 - float(i) * 0.55
		mesh.height = 0.55
		mesh.radial_segments = 12
		cone.mesh = mesh
		cone.material_override = _mats["cloth_jade"] if i == 0 else _mats["cloth_ochre"]
		cone.position = Vector3(0.0, 3.05 + float(i) * 0.34, 0.0)
		root.add_child(cone)
	_sphere(root, Vector3(0.0, 3.62, 0.0), 0.11, _mats["gold_trim"])
	# Teapot and cups on the table.
	_sphere(root, Vector3(0.18, 0.98, 0.10), 0.21, _mats["ceramic"], Vector3(1.0, 0.82, 1.0))
	var spout := SceneryBatch.new()
	spout.cylinder(Vector3(0.42, 1.02, 0.10), 0.035, 0.06, 0.30, _mats["ceramic"], Vector3(0.0, 0.0, -1.05), 8)
	spout.cylinder(Vector3(0.18, 1.17, 0.10), 0.09, 0.11, 0.07, _mats["wood_dark"], Vector3.ZERO, 10)
	for cup_pos in [Vector3(-0.35, 0.87, 0.35), Vector3(-0.10, 0.87, -0.42), Vector3(0.48, 0.87, -0.28)]:
		spout.cylinder(cup_pos, 0.09, 0.065, 0.10, _paper, Vector3.ZERO, 10)
	spout.commit(root)
	_smoke_at(root, Vector3(0.18, 1.28, 0.10), Color(0.96, 0.95, 0.92), 0.30, 0.55, 0.10)

# Big water chum with dipper, bucket and smaller jars.
func _jar_cluster(x: float, z: float) -> void:
	var root := _root("WaterJars", x, z, 0.3)
	var batch := SceneryBatch.new()
	batch.box(Vector3(0.0, 0.035, 0.0), Vector3(3.2, 0.07, 2.6), _mats["stone"])
	_jar(batch, Vector3(-0.55, 0.07, 0.0), 1.85)
	_jar(batch, Vector3(0.95, 0.07, 0.45), 1.15)
	_jar(batch, Vector3(1.05, 0.07, -0.65), 0.85)
	# Wooden bucket with rope handle beside the chum.
	batch.cylinder(Vector3(-1.55, 0.32, 0.75), 0.34, 0.27, 0.55, _mats["wood"], Vector3.ZERO, 12)
	batch.cylinder(Vector3(-1.55, 0.62, 0.75), 0.30, 0.30, 0.04, _mats["pool_jade"], Vector3.ZERO, 12)
	batch.cylinder(Vector3(-1.55, 0.52, 0.75), 0.36, 0.36, 0.06, _mats["wood_dark"], Vector3.ZERO, 12)
	batch.commit(root)
	_sphere(root, Vector3(-0.55, 1.52, 0.0), 0.52, _mats["pool_jade"], Vector3(1.0, 0.16, 1.0))

# Drying herb rack: frame with hanging green bundles and flower strings.
func _herb_rack(x: float, z: float, rot_y: float) -> void:
	var root := _root("HerbRack", x, z, rot_y)
	var batch := SceneryBatch.new()
	for sx in [-1.5, 1.5]:
		batch.cylinder(Vector3(sx, 1.15, 0.0), 0.08, 0.10, 2.3, _mats["wood_dark"], Vector3.ZERO, 8)
		batch.box(Vector3(sx, 0.10, 0.0), Vector3(0.18, 0.20, 1.1), _mats["wood_dark"])
	batch.cylinder(Vector3(0.0, 2.28, 0.0), 0.06, 0.06, 3.3, _mats["bamboo_stalk"], Vector3(0.0, 0.0, PI * 0.5), 8)
	batch.cylinder(Vector3(0.0, 1.55, 0.0), 0.05, 0.05, 3.3, _mats["bamboo_stalk"], Vector3(0.0, 0.0, PI * 0.5), 8)
	batch.commit(root)
	for row in range(2):
		var top_y := 2.28 - float(row) * 0.73
		for i in range(6):
			var hx := -1.35 + float(i) * 0.54
			var bundle := Node3D.new()
			bundle.position = Vector3(hx, top_y, 0.0)
			root.add_child(bundle)
			var green: Material = _mats["bamboo_leaf"] if (i + row) % 2 == 0 else _mats["broad_leaf_bright"]
			_sphere(bundle, Vector3(0.0, -0.34, 0.0), 0.20, green, Vector3(0.8, 1.5, 0.8))
			if (i + row) % 3 == 0:
				_sphere(bundle, Vector3(0.0, -0.58, 0.0), 0.09, _mats["flower_plum"])
			_swayers.append({"node": bundle, "phase": hx * 2.0 + float(row), "amp": 0.06, "speed": 1.8})

func _firewood(x: float, z: float, rot_y: float) -> void:
	var root := _root("Firewood", x, z, rot_y)
	var batch := SceneryBatch.new()
	for layer in range(3):
		var count := 5 - layer
		for i in range(count):
			var lx := (float(i) - float(count - 1) * 0.5) * 0.34
			batch.cylinder(Vector3(lx, 0.18 + float(layer) * 0.30, 0.0), 0.15, 0.15, 1.5, _mats["wood"], Vector3(PI * 0.5, 0.0, 0.0), 9)
			batch.cylinder(Vector3(lx, 0.18 + float(layer) * 0.30, 0.76), 0.13, 0.13, 0.03, _mats["plaster_warm"], Vector3(PI * 0.5, 0.0, 0.0), 9)
	batch.commit(root)
	_world._spawn_packed_model(root, "res://assets/models3d/village/Prop_Vine1.gltf", Vector3(1.15, 0.35, 0.2), 0.4, Vector3(0.7, 0.7, 0.7), Color(0.55, 0.68, 0.52))

func _clothesline(a: Vector3, b: Vector3) -> void:
	var holder := Node3D.new()
	holder.name = "Clothesline"
	add_child(holder)
	var batch := SceneryBatch.new()
	for end_pos in [a, b]:
		var gy := _ground_y(end_pos.x, end_pos.z)
		batch.cylinder(Vector3(end_pos.x, gy + 1.35, end_pos.z), 0.07, 0.09, 2.7, _mats["bamboo_stalk"], Vector3.ZERO, 8)
	batch.commit(holder)
	var top_a := Vector3(a.x, _ground_y(a.x, a.z) + 2.62, a.z)
	var top_b := Vector3(b.x, _ground_y(b.x, b.z) + 2.62, b.z)
	var pivot := Node3D.new()
	pivot.position = (top_a + top_b) * 0.5
	holder.add_child(pivot)
	var rope := SceneryBatch.new()
	_rope_segment(rope, top_a - pivot.position, top_b - pivot.position)
	rope.commit(pivot)
	var cloth_keys: Array[String] = ["cloth_indigo", "paper", "cloth_red", "cloth_jade", "cloth_ochre"]
	for i in range(5):
		var t := 0.14 + float(i) * 0.18
		var at: Vector3 = top_a.lerp(top_b, t) - pivot.position
		var cloth := Node3D.new()
		cloth.position = at
		cloth.rotation.y = atan2(top_b.x - top_a.x, top_b.z - top_a.z) + PI * 0.5
		pivot.add_child(cloth)
		var cloth_batch := SceneryBatch.new()
		var cloth_mat: Material = _paper if cloth_keys[i] == "paper" else _mats[cloth_keys[i]]
		cloth_batch.box(Vector3(0.0, -0.48, 0.0), Vector3(0.72, 0.95, 0.04), cloth_mat)
		cloth_batch.box(Vector3(0.0, -0.06, 0.0), Vector3(0.72, 0.10, 0.05), _mats["wood_dark"])
		cloth_batch.commit(cloth)
		_swayers.append({"node": cloth, "phase": float(i) * 1.4, "amp": 0.09, "speed": 2.0})

func _flower_pots(at: Vector3, count: int) -> void:
	var root := _root("FlowerPots", at.x, at.z, 0.0)
	var batch := SceneryBatch.new()
	for i in range(count):
		var px := (float(i) - float(count - 1) * 0.5) * 0.95
		batch.cylinder(Vector3(px, 0.26, 0.0), 0.40, 0.30, 0.52, _mats["ceramic"], Vector3.ZERO, 12)
		batch.cylinder(Vector3(px, 0.54, 0.0), 0.43, 0.43, 0.08, _mats["ceramic"], Vector3.ZERO, 12)
	batch.commit(root)
	for i in range(count):
		var px := (float(i) - float(count - 1) * 0.5) * 0.95
		_sphere(root, Vector3(px, 0.78, 0.0), 0.38, _mats["broad_leaf"], Vector3(1.0, 0.72, 1.0))
		for k in range(6):
			var a := float(k) * TAU / 6.0 + float(i)
			var bloom_mat: Material = _mats["flower_plum"] if (k + i) % 2 == 0 else _mats["flower_gold"]
			_sphere(root, Vector3(px + cos(a) * 0.30, 0.92 + 0.08 * sin(a * 2.0), sin(a) * 0.30), 0.11, bloom_mat)

# Looping translucent smoke puffs rising, swelling and fading.
func _smoke(x: float, y: float, z: float, tint: Color, alpha: float) -> void:
	var holder := Node3D.new()
	holder.name = "KitchenSmoke"
	holder.position = Vector3(x, _ground_y(x, z) + y, z)
	add_child(holder)
	_smoke_at(holder, Vector3.ZERO, tint, alpha, 2.6, 0.42)

func _smoke_at(parent: Node3D, at: Vector3, tint: Color, alpha: float, rise: float, base_radius: float) -> void:
	for i in range(6):
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(tint, alpha)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.no_depth_test = false
		var puff := _sphere(parent, at, base_radius, mat, Vector3(1.0, 0.78, 1.0))
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_smokes.append({
			"node": puff, "mat": mat, "at": at, "tint": tint, "alpha": alpha,
			"rise": rise, "radius": base_radius, "offset": float(i) / 6.0,
			"drift": 0.35 + 0.12 * float(i % 3),
		})

# Pecking chicken wandering a small patch around its anchor.
func _chicken(x: float, z: float, phase: float, tint: Color) -> void:
	var root := _root("Chicken", x, z, phase)
	var body_mat: Material = WuxiaStyleScript.make_wuxia_prop_material(tint, "plaster", 0.9)
	_sphere(root, Vector3(0.0, 0.34, 0.0), 0.30, body_mat, Vector3(0.9, 0.85, 1.15))
	var tail := MeshInstance3D.new()
	var tail_mesh := CylinderMesh.new()
	tail_mesh.top_radius = 0.03
	tail_mesh.bottom_radius = 0.17
	tail_mesh.height = 0.42
	tail_mesh.radial_segments = 8
	tail.mesh = tail_mesh
	tail.material_override = body_mat
	tail.position = Vector3(0.0, 0.52, -0.32)
	tail.rotation.x = -0.7
	root.add_child(tail)
	var head := Node3D.new()
	head.position = Vector3(0.0, 0.52, 0.26)
	root.add_child(head)
	_sphere(head, Vector3(0.0, 0.10, 0.04), 0.16, body_mat)
	_sphere(head, Vector3(0.0, 0.28, 0.02), 0.09, _paper_red, Vector3(0.55, 1.0, 1.1))
	var beak := MeshInstance3D.new()
	var beak_mesh := CylinderMesh.new()
	beak_mesh.top_radius = 0.01
	beak_mesh.bottom_radius = 0.06
	beak_mesh.height = 0.18
	beak_mesh.radial_segments = 6
	beak.mesh = beak_mesh
	beak.material_override = _mats["cloth_ochre"]
	beak.position = Vector3(0.0, 0.08, 0.24)
	beak.rotation.x = PI * 0.5
	head.add_child(beak)
	var legs := SceneryBatch.new()
	for sx in [-0.11, 0.11]:
		legs.cylinder(Vector3(sx, 0.10, 0.02), 0.025, 0.025, 0.20, _mats["cloth_ochre"], Vector3.ZERO, 5)
	legs.commit(root)
	_chickens.append({"node": root, "head": head, "anchor": Vector2(x, z), "phase": phase})

# Warm pollen motes drifting over flowers and plaza.
func _pollen(center: Vector3, radius: float, count: int) -> void:
	var holder := Node3D.new()
	holder.name = "PollenMotes"
	add_child(holder)
	for i in range(count):
		var a := float(i) * 2.39996
		var r := radius * (0.35 + 0.6 * fmod(float(i) * 0.37, 1.0))
		var at := Vector3(center.x + cos(a) * r, 0.0, center.z + sin(a) * r)
		at.y = _ground_y(at.x, at.z) + 1.1 + fmod(float(i) * 0.53, 1.6)
		var mote := _sphere(holder, at, 0.055, _mats["window_warm"])
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_motes.append({"node": mote, "at": at, "phase": float(i) * 1.71})

func _process(delta: float) -> void:
	_time += delta
	for entry in _swayers:
		var node: Node3D = entry["node"]
		if is_instance_valid(node):
			node.rotation.z = sin(_time * float(entry["speed"]) + float(entry["phase"])) * float(entry["amp"])
			node.rotation.x = sin(_time * float(entry["speed"]) * 0.77 + float(entry["phase"]) * 1.3) * float(entry["amp"]) * 0.6
	for entry in _smokes:
		var puff: MeshInstance3D = entry["node"]
		if not is_instance_valid(puff):
			continue
		var t := fmod(_time * 0.14 + float(entry["offset"]), 1.0)
		var at: Vector3 = entry["at"]
		puff.position = at + Vector3(sin(t * 5.0 + float(entry["offset"]) * TAU) * 0.22 + t * float(entry["drift"]), t * float(entry["rise"]), cos(t * 4.0) * 0.14)
		var grow := 0.55 + t * 1.5
		puff.scale = Vector3(grow, grow * 0.78, grow)
		var mat: StandardMaterial3D = entry["mat"]
		var tint: Color = entry["tint"]
		mat.albedo_color = Color(tint, float(entry["alpha"]) * sin(t * PI))
	for entry in _chickens:
		var chicken: Node3D = entry["node"]
		if not is_instance_valid(chicken):
			continue
		var phase := float(entry["phase"])
		var anchor: Vector2 = entry["anchor"]
		# Short hops between pecking spots on a slow lissajous wander.
		var wx := anchor.x + sin(_time * 0.23 + phase) * 1.5
		var wz := anchor.y + sin(_time * 0.31 + phase * 1.7) * 1.2
		var hop := maxf(0.0, sin(_time * 2.6 + phase)) * 0.05
		chicken.position = Vector3(wx, _ground_y(wx, wz) + hop, wz)
		chicken.rotation.y = atan2(cos(_time * 0.23 + phase), cos(_time * 0.31 + phase * 1.7) * 1.35)
		var head: Node3D = entry["head"]
		head.rotation.x = maxf(0.0, sin(_time * 3.1 + phase * 2.0)) * 0.75
	for entry in _motes:
		var mote: Node3D = entry["node"]
		if is_instance_valid(mote):
			var at: Vector3 = entry["at"]
			var phase := float(entry["phase"])
			mote.position = at + Vector3(sin(_time * 0.5 + phase) * 0.8, sin(_time * 0.9 + phase * 1.4) * 0.35, cos(_time * 0.4 + phase) * 0.8)
	for entry in _flickers:
		var light: OmniLight3D = entry["light"]
		if is_instance_valid(light):
			light.light_energy = float(entry["base"]) * (0.92 + 0.08 * sin(_time * 7.0 + float(entry["phase"])) + 0.04 * sin(_time * 13.0 + float(entry["phase"])))
