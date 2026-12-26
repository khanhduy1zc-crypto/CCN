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
var _dogs: Array[Dictionary] = []
var _cats: Array[Dictionary] = []
var _birds: Array[Dictionary] = []
var _butterflies: Array[Dictionary] = []
var _well_buckets: Array[Dictionary] = []

func build(world: Node3D, mats: Dictionary) -> void:
	_world = world
	_mats = mats
	_paper = WuxiaStyleScript.make_wuxia_prop_material(Color(0.90, 0.83, 0.68), "cloth", 0.9)
	_paper_red = WuxiaStyleScript.make_wuxia_prop_material(Color(0.66, 0.30, 0.23), "cloth", 0.88)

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

	# Academy study courtyard: desks with open books, the Khai Khiếu queue
	# of standing stones, couplet scrolls, the class drum and moon-orchid
	# planters (Nguyệt Quang Cổ food) flanking the avenue.
	_study_desk("StudyDeskWestA", -3.5, 32.4, 0.06)
	_study_desk("StudyDeskWestB", -3.5, 34.6, -0.05)
	_study_desk("StudyDeskEast", 3.5, 34.4, -0.08)
	_khai_khieu_queue()
	_couplet_scrolls()
	_academy_drum(6.3, 26.6)
	_moon_orchid_planter("MoonOrchidPlanterWest", -10.1, 32.8, 0.5)
	_moon_orchid_planter("MoonOrchidPlanterEast", 10.3, 29.6, -0.5)

	# Daily rounds: shrine incense, the village well, chopping block.
	_shrine_incense(-11.6, 40.0)
	_village_well(-6.8, 61.0)
	_chopping_block(10.3, 53.7)

	# Animals: a dog trotting its plaza round, a cat on the shop crates,
	# swallows over the academy roof, butterflies over the flower pots.
	_dog(Color(0.72, 0.52, 0.32))
	_cat(-8.15, 36.35)
	_bird_flock(Vector3(0.0, 0.0, 30.0), 5)
	_butterfly_drift(Vector3(-4.6, 0.0, 28.6), 3)
	_butterfly_drift(Vector3(0.0, 0.0, 44.0), 3)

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
		_omni(pivot, Vector3(0.0, -1.1, 0.0), Color(0.96, 0.66, 0.36), 8.0, 0.38, true)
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
	# Trader's balance scale swaying at the left front post, abacus and a
	# stack of paper-wrapped parcels on the counter.
	var scale_pivot := Node3D.new()
	scale_pivot.position = Vector3(-1.85, 2.62, 1.62)
	root.add_child(scale_pivot)
	var scale_batch := SceneryBatch.new()
	scale_batch.cylinder(Vector3(0.0, -0.14, 0.0), 0.015, 0.015, 0.28, _mats["wood_dark"], Vector3.ZERO, 5)
	scale_batch.box(Vector3(0.0, -0.30, 0.0), Vector3(1.15, 0.045, 0.045), _mats["wood_dark"])
	for sx in [-0.52, 0.52]:
		scale_batch.cylinder(Vector3(sx, -0.48, 0.0), 0.012, 0.012, 0.34, _mats["wood_dark"], Vector3.ZERO, 5)
		scale_batch.cylinder(Vector3(sx, -0.68, 0.0), 0.24, 0.13, 0.09, _mats["bronze_lacquer"], Vector3.ZERO, 12)
	scale_batch.commit(scale_pivot)
	_sphere(scale_pivot, Vector3(-0.52, -0.60, 0.0), 0.15, _mats["flower_gold"], Vector3(1.0, 0.55, 1.0))
	_sphere(scale_pivot, Vector3(0.52, -0.60, 0.0), 0.11, _mats["stone_dark"], Vector3(1.0, 0.7, 1.0))
	_swayers.append({"node": scale_pivot, "phase": x * 2.1, "amp": 0.045, "speed": 1.25})
	var abacus := SceneryBatch.new()
	abacus.box(Vector3(0.95, 1.16, 1.28), Vector3(0.72, 0.05, 0.34), _mats["wood_dark"], Vector3(0.0, -0.25, 0.0))
	for row in range(3):
		for bead in range(6):
			var bx := 0.68 + float(bead) * 0.11
			abacus.cylinder(Vector3(bx, 1.215, 1.19 + float(row) * 0.10), 0.035, 0.035, 0.045, _mats["cloth_red"] if (bead + row) % 3 == 0 else _mats["gold_trim"], Vector3.ZERO, 8)
	for parcel in range(3):
		abacus.box(Vector3(-1.62 + float(parcel) * 0.06, 1.24 + float(parcel) * 0.17, 0.42), Vector3(0.52, 0.16, 0.40), _paper if parcel % 2 == 0 else _mats["cloth_jade"], Vector3(0.0, 0.18 * float(parcel - 1), 0.0))
		abacus.box(Vector3(-1.62 + float(parcel) * 0.06, 1.24 + float(parcel) * 0.17, 0.42), Vector3(0.54, 0.05, 0.08), _paper_red, Vector3(0.0, 0.18 * float(parcel - 1), 0.0))
	abacus.commit(root)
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
	batch.box(Vector3(0.0, 0.035, 0.0), Vector3(3.6, 0.07, 3.6), _mats["stone"])
	batch.box(Vector3(0.0, 0.075, 0.0), Vector3(3.2, 0.02, 3.2), _mats["cloth_ochre"])
	batch.box(Vector3(0.0, 0.09, 0.0), Vector3(2.7, 0.015, 2.7), _mats["plaster_warm"])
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


# Low study desk: open book, ink pot, brush rest, stacked scrolls, stool.
# Local +z is the student's side; the book faces the academy (-z).
func _study_desk(desk_name: String, x: float, z: float, rot_y: float) -> void:
	var root := _root(desk_name, x, z, rot_y)
	var batch := SceneryBatch.new()
	batch.box(Vector3(0.0, 0.035, 0.15), Vector3(2.3, 0.07, 1.9), _mats["cloth_ochre"])
	batch.box(Vector3(0.0, 0.075, 0.15), Vector3(2.0, 0.02, 0.55), _mats["cloth_indigo"])
	batch.box(Vector3(0.0, 0.72, 0.0), Vector3(1.7, 0.09, 0.85), _mats["wood"])
	batch.box(Vector3(0.0, 0.60, 0.0), Vector3(1.5, 0.16, 0.65), _mats["wood_dark"])
	for sx in [-0.72, 0.72]:
		for sz in [-0.30, 0.30]:
			batch.box(Vector3(sx, 0.34, sz), Vector3(0.11, 0.68, 0.11), _mats["wood_dark"])
	# Open book with ink strokes and a red seal.
	batch.box(Vector3(-0.16, 0.79, 0.02), Vector3(0.34, 0.025, 0.46), _paper, Vector3(-0.10, 0.0, 0.05))
	batch.box(Vector3(0.16, 0.79, 0.02), Vector3(0.34, 0.025, 0.46), _paper, Vector3(-0.10, 0.0, -0.05))
	for i in range(3):
		batch.box(Vector3(-0.16, 0.815, -0.12 + float(i) * 0.13), Vector3(0.24, 0.008, 0.035), _mats["wood_dark"])
		batch.box(Vector3(0.16, 0.815, -0.12 + float(i) * 0.13), Vector3(0.24, 0.008, 0.035), _mats["wood_dark"])
	batch.box(Vector3(0.26, 0.82, 0.16), Vector3(0.07, 0.01, 0.07), _paper_red)
	# Ink pot, brush on its rest, rolled scrolls tied with red cord.
	batch.cylinder(Vector3(0.58, 0.80, -0.18), 0.085, 0.10, 0.09, _mats["stone_dark"], Vector3.ZERO, 10)
	batch.cylinder(Vector3(0.58, 0.85, -0.18), 0.062, 0.062, 0.02, _mats["wood_dark"], Vector3.ZERO, 10)
	batch.cylinder(Vector3(0.55, 0.80, 0.16), 0.016, 0.020, 0.42, _mats["wood_dark"], Vector3(PI * 0.5, 0.0, 0.25), 6)
	for i in range(3):
		var sy := 0.80 + float(i) * 0.085
		batch.cylinder(Vector3(-0.60, sy, -0.16 + float(i % 2) * 0.10), 0.042, 0.042, 0.58, _paper, Vector3(0.0, 0.0, PI * 0.5), 9)
		batch.cylinder(Vector3(-0.60, sy, -0.16 + float(i % 2) * 0.10), 0.047, 0.047, 0.06, _paper_red, Vector3(0.0, 0.0, PI * 0.5), 9)
	# Stool behind the desk and a book satchel on the mat.
	batch.cylinder(Vector3(0.0, 0.46, 0.85), 0.36, 0.36, 0.08, _mats["wood"], Vector3.ZERO, 12)
	batch.cylinder(Vector3(0.0, 0.22, 0.85), 0.10, 0.20, 0.44, _mats["wood_dark"], Vector3.ZERO, 10)
	batch.box(Vector3(0.78, 0.24, 0.72), Vector3(0.46, 0.42, 0.30), _mats["cloth_jade"], Vector3(0.0, 0.4, 0.0))
	batch.box(Vector3(0.78, 0.47, 0.72), Vector3(0.48, 0.06, 0.32), _mats["cloth_ochre"], Vector3(0.0, 0.4, 0.0))
	batch.commit(root)

# Flat standing stones where fifteen-year-olds queue for Khai Khiếu,
# each with a small name tablet on a post.
func _khai_khieu_queue() -> void:
	var root := Node3D.new()
	root.name = "KhaiKhieuQueue"
	add_child(root)
	var batch := SceneryBatch.new()
	for i in range(4):
		var qz := 29.2 + float(i) * 1.55
		var gy := _ground_y(2.25, qz)
		batch.cylinder(Vector3(2.25, gy + 0.045, qz), 0.52, 0.60, 0.09, _mats["stone"], Vector3.ZERO, 16)
		batch.cylinder(Vector3(2.25, gy + 0.10, qz), 0.40, 0.40, 0.025, _mats["pool_jade"], Vector3.ZERO, 16)
		batch.cylinder(Vector3(2.25, gy + 0.115, qz), 0.15, 0.15, 0.03, _mats["gold_trim"], Vector3.ZERO, 12)
		batch.cylinder(Vector3(3.05, gy + 0.42, qz), 0.045, 0.055, 0.84, _mats["wood_dark"], Vector3.ZERO, 7)
		batch.box(Vector3(3.05, gy + 0.98, qz), Vector3(0.34, 0.46, 0.05), _paper, Vector3(0.0, -0.35, 0.0))
		batch.box(Vector3(3.05, gy + 1.10, qz + 0.03), Vector3(0.20, 0.07, 0.02), _paper_red, Vector3(0.0, -0.35, 0.0))
		batch.box(Vector3(3.05, gy + 0.92, qz + 0.03), Vector3(0.20, 0.07, 0.02), _mats["wood_dark"], Vector3(0.0, -0.35, 0.0))
	batch.commit(root)

# Red couplet scrolls on poles framing the academy steps.
func _couplet_scrolls() -> void:
	var root := Node3D.new()
	root.name = "CoupletScrolls"
	add_child(root)
	for side in [-1.0, 1.0]:
		var px: float = side * 3.1
		var pz := 26.3
		var gy := _ground_y(px, pz)
		var batch := SceneryBatch.new()
		batch.cylinder(Vector3(px, gy + 0.18, pz), 0.30, 0.38, 0.36, _mats["stone_dark"], Vector3.ZERO, 10)
		batch.cylinder(Vector3(px, gy + 1.95, pz), 0.07, 0.09, 3.9, _mats["pillar_red"], Vector3.ZERO, 8)
		batch.box(Vector3(px, gy + 3.92, pz), Vector3(0.95, 0.10, 0.12), _mats["wood_dark"])
		batch.commit(root)
		_sphere(root, Vector3(px, gy + 4.06, pz), 0.11, _mats["gold_trim"])
		var cloth := Node3D.new()
		cloth.position = Vector3(px, gy + 3.86, pz)
		root.add_child(cloth)
		var cloth_batch := SceneryBatch.new()
		cloth_batch.box(Vector3(0.0, -1.25, 0.0), Vector3(0.72, 2.5, 0.045), _paper_red)
		cloth_batch.box(Vector3(0.0, -0.14, 0.03), Vector3(0.72, 0.16, 0.02), _mats["gold_trim"])
		cloth_batch.box(Vector3(0.0, -2.36, 0.03), Vector3(0.72, 0.16, 0.02), _mats["gold_trim"])
		for i in range(4):
			cloth_batch.box(Vector3(0.0, -0.62 - float(i) * 0.46, 0.035), Vector3(0.34, 0.34, 0.02), _paper, Vector3(0.0, 0.0, PI * 0.25))
		cloth_batch.commit(cloth)
		_swayers.append({"node": cloth, "phase": px * 1.7, "amp": 0.04, "speed": 1.5})

# The academy class drum on a lacquered stand, sticks resting on top.
func _academy_drum(x: float, z: float) -> void:
	var root := _root("AcademyDrum", x, z, -0.5)
	var batch := SceneryBatch.new()
	for sx in [-0.62, 0.62]:
		batch.box(Vector3(sx, 0.45, 0.0), Vector3(0.14, 0.95, 0.80), _mats["pillar_red"], Vector3(0.0, 0.0, sx * 0.18))
		batch.box(Vector3(sx, 0.06, 0.0), Vector3(0.34, 0.12, 1.05), _mats["wood_dark"])
	batch.box(Vector3(0.0, 0.30, 0.0), Vector3(1.45, 0.12, 0.14), _mats["wood_dark"])
	batch.cylinder(Vector3(0.0, 1.28, 0.0), 0.78, 0.78, 0.62, _mats["cloth_red"], Vector3(PI * 0.5, 0.0, 0.0), 20)
	batch.cylinder(Vector3(0.0, 1.28, 0.325), 0.70, 0.70, 0.045, _paper, Vector3(PI * 0.5, 0.0, 0.0), 20)
	batch.cylinder(Vector3(0.0, 1.28, -0.325), 0.70, 0.70, 0.045, _paper, Vector3(PI * 0.5, 0.0, 0.0), 20)
	batch.cylinder(Vector3(0.0, 1.28, 0.30), 0.80, 0.80, 0.07, _mats["gold_trim"], Vector3(PI * 0.5, 0.0, 0.0), 20)
	for i in range(10):
		var a := float(i) * TAU / 10.0
		batch.cylinder(Vector3(cos(a) * 0.62, 1.28 + sin(a) * 0.62, 0.36), 0.045, 0.045, 0.05, _mats["gold_trim"], Vector3(PI * 0.5, 0.0, 0.0), 8)
	for sx in [-0.28, 0.28]:
		batch.cylinder(Vector3(sx, 2.12, 0.10), 0.030, 0.038, 0.62, _mats["wood"], Vector3(1.25, 0.0, sx * 0.7), 7)
	batch.commit(root)

# Crescent planter of moon orchids: pale glowing blooms the clan grows
# to feed its Nguyệt Quang Cổ, with a small carved sign.
func _moon_orchid_planter(planter_name: String, x: float, z: float, rot_y: float) -> void:
	var root := _root(planter_name, x, z, rot_y)
	var batch := SceneryBatch.new()
	for i in range(9):
		var a := -1.15 + float(i) * 0.29
		var px := sin(a) * 1.55
		var pz := (1.0 - cos(a)) * 1.15
		batch.box(Vector3(px, 0.26, pz), Vector3(0.52, 0.52, 0.42), _mats["stone"], Vector3(0.0, -a, 0.0))
		batch.box(Vector3(px, 0.55, pz), Vector3(0.56, 0.09, 0.46), _mats["stone_dark"], Vector3(0.0, -a, 0.0))
	batch.cylinder(Vector3(0.0, 0.10, 0.55), 1.15, 1.30, 0.20, _mats["wood_dark"], Vector3.ZERO, 16)
	# Sign post with a moon disc.
	batch.cylinder(Vector3(1.55, 0.55, 0.95), 0.05, 0.06, 1.1, _mats["wood_dark"], Vector3.ZERO, 7)
	batch.box(Vector3(1.55, 1.22, 0.95), Vector3(0.62, 0.42, 0.05), _mats["wood"], Vector3(0.0, -0.4, 0.0))
	batch.commit(root)
	_sphere(root, Vector3(1.55, 1.22, 1.0), 0.13, _mats["window_warm"], Vector3(1.0, 1.0, 0.35))
	for i in range(11):
		var a := -1.05 + float(i) * 0.21
		var px := sin(a) * 1.50
		var pz := (1.0 - cos(a)) * 1.12 + 0.05
		var stem := SceneryBatch.new()
		stem.cylinder(Vector3(px, 0.85, pz), 0.022, 0.030, 0.62, _mats["bamboo_leaf"], Vector3(0.12 * sin(a * 3.0), 0.0, 0.12 * cos(a * 2.0)), 6)
		stem.commit(root)
		_sphere(root, Vector3(px, 0.62, pz), 0.24, _mats["broad_leaf"], Vector3(1.0, 0.55, 1.0))
		var bloom := _sphere(root, Vector3(px + 0.08 * sin(a * 4.0), 1.22 + 0.07 * cos(a * 5.0), pz), 0.115, _mats["window_warm"], Vector3(1.0, 0.8, 1.0))
		bloom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sphere(root, Vector3(px - 0.14, 1.05, pz + 0.08), 0.07, _paper, Vector3(1.0, 0.8, 1.0))
	_omni(root, Vector3(0.0, 1.5, 0.4), Color(1.0, 0.85, 0.55), 5.0, 0.32, true)
	_pollen(Vector3(x, 0.0, z + 0.4), 1.8, 4)

# Bronze incense burner before the shrine: tripod, ash, incense sticks,
# fruit offerings and thin smoke wisps.
func _shrine_incense(x: float, z: float) -> void:
	var root := _root("ShrineIncense", x, z, PI * 0.5)
	var batch := SceneryBatch.new()
	batch.box(Vector3(0.0, 0.04, 0.0), Vector3(2.6, 0.08, 1.7), _mats["stone"])
	batch.cylinder(Vector3(0.0, 0.78, 0.0), 0.62, 0.42, 0.55, _mats["bronze_lacquer"], Vector3.ZERO, 16)
	batch.cylinder(Vector3(0.0, 1.08, 0.0), 0.66, 0.66, 0.09, _mats["gold_trim"], Vector3.ZERO, 16)
	batch.cylinder(Vector3(0.0, 1.10, 0.0), 0.56, 0.56, 0.05, _mats["plaster_warm"], Vector3.ZERO, 16)
	for i in range(3):
		var a := float(i) * TAU / 3.0 + 0.5
		batch.cylinder(Vector3(cos(a) * 0.38, 0.28, sin(a) * 0.38), 0.06, 0.08, 0.56, _mats["bronze_lacquer"], Vector3(sin(a) * 0.22, 0.0, -cos(a) * 0.22), 8)
	for sx in [-0.78, 0.78]:
		batch.cylinder(Vector3(sx, 1.02, 0.0), 0.07, 0.09, 0.42, _mats["bronze_lacquer"], Vector3(0.0, 0.0, sx * 0.8), 8)
	# Offering table with fruit pyramid and two candle cups.
	batch.box(Vector3(0.0, 0.52, 1.05), Vector3(1.7, 0.09, 0.62), _mats["pillar_red"])
	for sx in [-0.72, 0.72]:
		batch.box(Vector3(sx, 0.26, 1.05), Vector3(0.11, 0.52, 0.50), _mats["wood_dark"])
	batch.cylinder(Vector3(0.0, 0.62, 1.05), 0.42, 0.26, 0.12, _mats["ceramic"], Vector3.ZERO, 14)
	for sx in [-0.62, 0.62]:
		batch.cylinder(Vector3(sx, 0.66, 1.05), 0.09, 0.07, 0.20, _paper_red, Vector3.ZERO, 10)
	batch.commit(root)
	for i in range(7):
		var a := float(i) * TAU / 7.0
		_sphere(root, Vector3(cos(a) * 0.24, 0.78, 1.05 + sin(a) * 0.18), 0.115, _mats["flower_gold"] if i % 2 == 0 else _mats["cloth_red"])
	_sphere(root, Vector3(0.0, 0.95, 1.05), 0.12, _mats["flower_gold"])
	for sx in [-0.62, 0.62]:
		var flame := _sphere(root, Vector3(sx, 0.84, 1.05), 0.055, _mats["fire_glow"], Vector3(0.8, 1.5, 0.8))
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_omni(root, Vector3(0.0, 1.1, 0.6), Color(1.0, 0.62, 0.28), 4.5, 0.36, true)
	# Incense sticks with glowing tips and drifting smoke.
	var sticks := SceneryBatch.new()
	for i in range(9):
		var a := float(i) * 2.4
		var r := 0.10 + 0.30 * fmod(float(i) * 0.37, 1.0)
		var at := Vector3(cos(a) * r, 1.32, sin(a) * r)
		sticks.cylinder(at, 0.011, 0.013, 0.46, _paper_red, Vector3(0.10 * cos(a), 0.0, 0.10 * sin(a)), 5)
	sticks.commit(root)
	_smoke_at(root, Vector3(0.0, 1.62, 0.0), Color(0.88, 0.90, 0.94), 0.26, 1.7, 0.16)

# Stone village well: ring wall, posts, tiled cap, windlass and a bucket
# that slowly rises and dips on its rope.
func _village_well(x: float, z: float) -> void:
	var root := _root("VillageWell", x, z, 0.35)
	var batch := SceneryBatch.new()
	batch.cylinder(Vector3(0.0, 0.06, 0.0), 1.45, 1.60, 0.12, _mats["stone"], Vector3.ZERO, 18)
	batch.cylinder(Vector3(0.0, 0.52, 0.0), 1.02, 1.14, 0.92, _mats["stone_dark"], Vector3.ZERO, 18)
	batch.cylinder(Vector3(0.0, 1.02, 0.0), 1.10, 1.10, 0.12, _mats["stone"], Vector3.ZERO, 18)
	batch.cylinder(Vector3(0.0, 0.96, 0.0), 0.88, 0.88, 0.06, _mats["pool_jade"], Vector3.ZERO, 18)
	for sx in [-1.18, 1.18]:
		batch.cylinder(Vector3(sx, 1.35, 0.0), 0.09, 0.11, 2.7, _mats["wood_dark"], Vector3.ZERO, 8)
		batch.box(Vector3(sx, 0.16, 0.0), Vector3(0.42, 0.32, 0.42), _mats["stone_dark"])
	batch.cylinder(Vector3(0.0, 2.42, 0.0), 0.11, 0.11, 2.5, _mats["wood"], Vector3(0.0, 0.0, PI * 0.5), 10)
	batch.cylinder(Vector3(0.0, 2.42, 0.0), 0.16, 0.16, 0.55, _mats["wood_dark"], Vector3(0.0, 0.0, PI * 0.5), 10)
	# Crank handle on the east post.
	batch.box(Vector3(1.42, 2.42, 0.22), Vector3(0.07, 0.07, 0.48), _mats["wood_dark"])
	batch.cylinder(Vector3(1.42, 2.42, 0.48), 0.035, 0.035, 0.30, _mats["wood"], Vector3(0.0, 0.0, PI * 0.5), 7)
	# Little tiled cap over the windlass.
	batch.box(Vector3(0.0, 3.06, -0.52), Vector3(3.1, 0.09, 1.35), _mats["roof_jade"], Vector3(0.42, 0.0, 0.0))
	batch.box(Vector3(0.0, 3.06, 0.52), Vector3(3.1, 0.09, 1.35), _mats["roof_jade"], Vector3(-0.42, 0.0, 0.0))
	batch.box(Vector3(0.0, 3.34, 0.0), Vector3(3.2, 0.12, 0.24), _mats["wood_dark"])
	batch.box(Vector3(0.0, 2.80, -1.08), Vector3(3.15, 0.09, 0.12), _mats["wood_dark"])
	batch.box(Vector3(0.0, 2.80, 1.08), Vector3(3.15, 0.09, 0.12), _mats["wood_dark"])
	batch.commit(root)
	# Hanging bucket on its rope, animated in _process.
	var bucket := Node3D.new()
	bucket.name = "WellBucket"
	bucket.position = Vector3(0.0, 1.55, 0.0)
	root.add_child(bucket)
	var bucket_batch := SceneryBatch.new()
	bucket_batch.cylinder(Vector3(0.0, 0.44, 0.0), 0.018, 0.018, 0.88, _mats["wood_dark"], Vector3.ZERO, 5)
	bucket_batch.cylinder(Vector3(0.0, -0.22, 0.0), 0.30, 0.23, 0.48, _mats["wood"], Vector3.ZERO, 12)
	bucket_batch.cylinder(Vector3(0.0, -0.05, 0.0), 0.315, 0.315, 0.05, _mats["wood_dark"], Vector3.ZERO, 12)
	bucket_batch.cylinder(Vector3(0.0, -0.40, 0.0), 0.27, 0.27, 0.05, _mats["wood_dark"], Vector3.ZERO, 12)
	bucket_batch.cylinder(Vector3(0.0, 0.0, 0.0), 0.26, 0.26, 0.03, _mats["pool_jade"], Vector3.ZERO, 12)
	bucket_batch.commit(bucket)
	_well_buckets.append({"node": bucket, "phase": x})
	# A spare bucket and dipper resting on the rim stones.
	var spare := SceneryBatch.new()
	spare.cylinder(Vector3(1.55, 0.26, 0.85), 0.32, 0.25, 0.52, _mats["wood"], Vector3.ZERO, 12)
	spare.cylinder(Vector3(1.55, 0.50, 0.85), 0.28, 0.28, 0.03, _mats["pool_jade"], Vector3.ZERO, 12)
	spare.commit(root)

# Chopping block with an axe left in the log and split firewood.
func _chopping_block(x: float, z: float) -> void:
	var root := _root("ChoppingBlock", x, z, 0.6)
	var batch := SceneryBatch.new()
	batch.cylinder(Vector3(0.0, 0.30, 0.0), 0.52, 0.58, 0.60, _mats["wood_dark"], Vector3.ZERO, 14)
	batch.cylinder(Vector3(0.0, 0.62, 0.0), 0.50, 0.50, 0.05, _mats["plaster_warm"], Vector3.ZERO, 14)
	batch.cylinder(Vector3(0.05, 0.85, 0.0), 0.30, 0.32, 0.42, _mats["wood"], Vector3.ZERO, 12)
	batch.cylinder(Vector3(0.05, 1.07, 0.0), 0.29, 0.29, 0.04, _mats["plaster_warm"], Vector3.ZERO, 12)
	# Axe buried in the log, handle leaning toward the camera.
	batch.cylinder(Vector3(0.22, 1.42, 0.18), 0.035, 0.045, 0.95, _mats["wood"], Vector3(0.55, 0.0, -0.35), 7)
	batch.box(Vector3(0.10, 1.12, 0.05), Vector3(0.10, 0.24, 0.34), _mats["stone_dark"], Vector3(0.2, 0.0, -0.2))
	for i in range(5):
		var a := float(i) * 1.35 + 0.4
		var lx := cos(a) * 0.95
		var lz := sin(a) * 0.85
		batch.cylinder(Vector3(lx, 0.16, lz), 0.14, 0.14, 0.78, _mats["wood"], Vector3(PI * 0.5, a, 0.0), 9)
		batch.box(Vector3(lx * 0.82, 0.10, lz * 0.82), Vector3(0.20, 0.12, 0.42), _mats["plaster_warm"], Vector3(0.0, a + 0.5, 0.0))
	batch.commit(root)

# Village dog trotting an ellipse round the plaza monument, tail up.
func _dog(tint: Color) -> void:
	var root := Node3D.new()
	root.name = "VillageDog"
	add_child(root)
	var body_mat: Material = WuxiaStyleScript.make_wuxia_prop_material(tint, "plaster", 0.9)
	var cream: Material = WuxiaStyleScript.make_wuxia_prop_material(Color(0.94, 0.88, 0.76), "plaster", 0.9)
	_sphere(root, Vector3(0.0, 0.52, 0.0), 0.34, body_mat, Vector3(0.82, 0.82, 1.35))
	_sphere(root, Vector3(0.0, 0.44, 0.18), 0.27, cream, Vector3(0.78, 0.72, 1.1))
	var head := Node3D.new()
	head.position = Vector3(0.0, 0.72, 0.48)
	root.add_child(head)
	_sphere(head, Vector3.ZERO, 0.21, body_mat, Vector3(0.9, 0.9, 1.0))
	_sphere(head, Vector3(0.0, -0.06, 0.20), 0.12, cream, Vector3(0.75, 0.65, 1.15))
	_sphere(head, Vector3(0.0, -0.02, 0.34), 0.045, _mats["wood_dark"])
	for sx in [-0.13, 0.13]:
		var ear := MeshInstance3D.new()
		var ear_mesh := CylinderMesh.new()
		ear_mesh.top_radius = 0.015
		ear_mesh.bottom_radius = 0.085
		ear_mesh.height = 0.26
		ear_mesh.radial_segments = 7
		ear.mesh = ear_mesh
		ear.material_override = body_mat
		ear.position = Vector3(sx, 0.20, -0.02)
		ear.rotation.z = -sx * 1.6
		head.add_child(ear)
		_sphere(head, Vector3(sx * 0.62, 0.05, 0.17), 0.032, _mats["wood_dark"])
	var collar := SceneryBatch.new()
	collar.cylinder(Vector3(0.0, 0.64, 0.40), 0.20, 0.20, 0.09, _paper_red, Vector3(0.5, 0.0, 0.0), 12)
	collar.commit(root)
	_sphere(root, Vector3(0.0, 0.48, 0.58), 0.05, _mats["gold_trim"])
	var tail := Node3D.new()
	tail.position = Vector3(0.0, 0.62, -0.44)
	root.add_child(tail)
	var tail_mesh := MeshInstance3D.new()
	var tail_cyl := CylinderMesh.new()
	tail_cyl.top_radius = 0.035
	tail_cyl.bottom_radius = 0.065
	tail_cyl.height = 0.52
	tail_cyl.radial_segments = 7
	tail_mesh.mesh = tail_cyl
	tail_mesh.material_override = body_mat
	tail_mesh.position = Vector3(0.0, 0.20, -0.10)
	tail_mesh.rotation.x = -0.65
	tail.add_child(tail_mesh)
	_sphere(tail, Vector3(0.0, 0.42, -0.26), 0.075, cream)
	var legs: Array[Node3D] = []
	for leg_pos in [Vector3(-0.16, 0.42, 0.30), Vector3(0.16, 0.42, 0.30), Vector3(-0.16, 0.42, -0.32), Vector3(0.16, 0.42, -0.32)]:
		var leg := Node3D.new()
		leg.position = leg_pos
		root.add_child(leg)
		var leg_batch := SceneryBatch.new()
		leg_batch.cylinder(Vector3(0.0, -0.20, 0.0), 0.055, 0.045, 0.42, body_mat, Vector3.ZERO, 7)
		leg_batch.box(Vector3(0.0, -0.42, 0.05), Vector3(0.11, 0.07, 0.20), cream)
		leg_batch.commit(leg)
		legs.append(leg)
	_dogs.append({"node": root, "head": head, "tail": tail, "legs": legs, "phase": 0.7})

# Cat sitting on the shop crates, tail curling, ears twitching.
func _cat(x: float, z: float) -> void:
	var root := _root("VillageCat", x, z, -0.7)
	root.position.y += 1.42
	var fur: Material = WuxiaStyleScript.make_wuxia_prop_material(Color(0.88, 0.62, 0.34), "plaster", 0.9)
	var cream: Material = WuxiaStyleScript.make_wuxia_prop_material(Color(0.96, 0.90, 0.80), "plaster", 0.9)
	_sphere(root, Vector3(0.0, 0.30, -0.05), 0.27, fur, Vector3(0.9, 1.15, 0.95))
	_sphere(root, Vector3(0.0, 0.26, 0.14), 0.19, cream, Vector3(0.8, 1.05, 0.7))
	var head := Node3D.new()
	head.position = Vector3(0.0, 0.68, 0.06)
	root.add_child(head)
	_sphere(head, Vector3.ZERO, 0.19, fur)
	for sx in [-0.11, 0.11]:
		var ear := MeshInstance3D.new()
		var ear_mesh := CylinderMesh.new()
		ear_mesh.top_radius = 0.01
		ear_mesh.bottom_radius = 0.075
		ear_mesh.height = 0.20
		ear_mesh.radial_segments = 6
		ear.mesh = ear_mesh
		ear.material_override = fur
		ear.position = Vector3(sx, 0.18, 0.0)
		ear.rotation.z = -sx * 1.4
		head.add_child(ear)
		_sphere(head, Vector3(sx * 0.55, 0.03, 0.16), 0.030, _mats["wood_dark"])
	_sphere(head, Vector3(0.0, -0.05, 0.17), 0.035, _paper_red, Vector3(1.0, 0.7, 0.7))
	var paws := SceneryBatch.new()
	for sx in [-0.11, 0.11]:
		paws.cylinder(Vector3(sx, 0.16, 0.20), 0.05, 0.055, 0.34, fur, Vector3.ZERO, 7)
		paws.box(Vector3(sx, 0.025, 0.28), Vector3(0.11, 0.05, 0.20), cream)
	paws.commit(root)
	var tail := Node3D.new()
	tail.position = Vector3(0.22, 0.10, -0.18)
	root.add_child(tail)
	var tail_batch := SceneryBatch.new()
	tail_batch.cylinder(Vector3(0.10, 0.10, -0.08), 0.040, 0.052, 0.55, fur, Vector3(0.5, 0.0, -0.7), 7)
	tail_batch.commit(tail)
	_sphere(tail, Vector3(0.30, 0.34, -0.20), 0.065, cream)
	_cats.append({"node": root, "head": head, "tail": tail, "phase": 1.9})

# Swallows circling over the academy roof, wings flapping.
func _bird_flock(center: Vector3, count: int) -> void:
	var holder := Node3D.new()
	holder.name = "AcademyBirds"
	add_child(holder)
	var dark: Material = WuxiaStyleScript.make_wuxia_prop_material(Color(0.16, 0.20, 0.30), "plaster", 0.85)
	for i in range(count):
		var bird := Node3D.new()
		holder.add_child(bird)
		_sphere(bird, Vector3.ZERO, 0.16, dark, Vector3(0.8, 0.75, 1.5))
		_sphere(bird, Vector3(0.0, -0.04, 0.05), 0.10, _paper, Vector3(0.75, 0.6, 1.3))
		var beak := MeshInstance3D.new()
		var beak_mesh := CylinderMesh.new()
		beak_mesh.top_radius = 0.008
		beak_mesh.bottom_radius = 0.035
		beak_mesh.height = 0.14
		beak_mesh.radial_segments = 6
		beak.mesh = beak_mesh
		beak.material_override = _mats["cloth_ochre"]
		beak.position = Vector3(0.0, 0.02, 0.26)
		beak.rotation.x = PI * 0.5
		bird.add_child(beak)
		var wings: Array[Node3D] = []
		for side in [-1.0, 1.0]:
			var wing := Node3D.new()
			wing.position = Vector3(side * 0.08, 0.05, 0.0)
			bird.add_child(wing)
			var wing_batch := SceneryBatch.new()
			wing_batch.box(Vector3(side * 0.42, 0.0, -0.04), Vector3(0.84, 0.025, 0.30), dark, Vector3(0.0, side * 0.35, 0.0))
			wing_batch.commit(wing)
			wings.append(wing)
		var tail_batch := SceneryBatch.new()
		tail_batch.box(Vector3(0.0, 0.0, -0.30), Vector3(0.20, 0.025, 0.26), dark)
		tail_batch.commit(bird)
		_birds.append({
			"node": bird, "wings": wings, "center": center,
			"radius": 7.0 + float(i) * 1.3, "height": 6.6 + float(i % 3) * 0.9,
			"speed": 0.16 + float(i) * 0.022, "phase": float(i) * 1.37,
		})

# Butterflies drifting over flower pots, wings beating.
func _butterfly_drift(center: Vector3, count: int) -> void:
	var holder := Node3D.new()
	holder.name = "Butterflies"
	add_child(holder)
	for i in range(count):
		var fly := Node3D.new()
		holder.add_child(fly)
		var body_batch := SceneryBatch.new()
		body_batch.cylinder(Vector3.ZERO, 0.025, 0.035, 0.30, _mats["wood_dark"], Vector3(PI * 0.5, 0.0, 0.0), 6)
		body_batch.commit(fly)
		var wing_mat: Material = _mats["flower_plum"] if i % 2 == 0 else _mats["flower_gold"]
		var wings: Array[Node3D] = []
		for side in [-1.0, 1.0]:
			var wing := Node3D.new()
			fly.add_child(wing)
			_sphere(wing, Vector3(side * 0.21, 0.02, 0.05), 0.20, wing_mat, Vector3(1.25, 0.16, 0.95))
			_sphere(wing, Vector3(side * 0.17, 0.01, -0.17), 0.15, wing_mat, Vector3(1.15, 0.16, 0.9))
			wings.append(wing)
		_butterflies.append({
			"node": fly, "wings": wings, "center": center,
			"phase": float(i) * 2.13 + center.x,
		})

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
	for entry in _dogs:
		var dog: Node3D = entry["node"]
		if not is_instance_valid(dog):
			continue
		var dphase := float(entry["phase"])
		# Trot an ellipse round the plaza monument, pausing to sniff.
		var ang := _time * 0.14 + dphase
		var dx := cos(ang) * 5.9
		var dz := 43.6 + sin(ang) * 4.3
		var trot := 0.5 + 0.5 * sin(_time * 0.45 + dphase)
		dog.position = Vector3(dx, _ground_y(dx, dz) + absf(sin(_time * 6.2)) * 0.045 * trot, dz)
		dog.rotation.y = atan2(-sin(ang) * 5.9, cos(ang) * 4.3)
		var legs: Array = entry["legs"]
		for li in range(legs.size()):
			var leg: Node3D = legs[li]
			leg.rotation.x = sin(_time * 6.2 + float(li % 2) * PI + float(li / 2) * 0.7) * 0.55 * trot
		var dog_head: Node3D = entry["head"]
		dog_head.rotation.x = 0.35 * (1.0 - trot) + 0.06 * sin(_time * 6.2)
		var dog_tail: Node3D = entry["tail"]
		dog_tail.rotation.y = 0.55 * sin(_time * 7.5)
	for entry in _cats:
		var cat_head: Node3D = entry["head"]
		if is_instance_valid(cat_head):
			var cphase := float(entry["phase"])
			cat_head.rotation.y = 0.55 * sin(_time * 0.42 + cphase)
			cat_head.rotation.x = 0.10 * sin(_time * 0.9 + cphase)
			var cat_tail: Node3D = entry["tail"]
			cat_tail.rotation.y = 0.35 * sin(_time * 1.6 + cphase)
	for entry in _birds:
		var bird: Node3D = entry["node"]
		if not is_instance_valid(bird):
			continue
		var bphase := float(entry["phase"])
		var bang := _time * float(entry["speed"]) + bphase
		var bcenter: Vector3 = entry["center"]
		var brad := float(entry["radius"])
		var bx := bcenter.x + cos(bang) * brad
		var bz := bcenter.z + sin(bang) * brad * 0.72
		bird.position = Vector3(bx, _ground_y(bcenter.x, bcenter.z) + float(entry["height"]) + sin(_time * 0.8 + bphase) * 0.55, bz)
		bird.rotation.y = atan2(-sin(bang), cos(bang) * 0.72)
		bird.rotation.z = 0.28
		var flap := sin(_time * 9.0 + bphase * 3.0) * (0.25 + 0.55 * maxf(0.0, sin(_time * 0.7 + bphase)))
		var bwings: Array = entry["wings"]
		(bwings[0] as Node3D).rotation.z = flap
		(bwings[1] as Node3D).rotation.z = -flap
	for entry in _butterflies:
		var fly: Node3D = entry["node"]
		if not is_instance_valid(fly):
			continue
		var fphase := float(entry["phase"])
		var fcenter: Vector3 = entry["center"]
		var fx := fcenter.x + sin(_time * 0.55 + fphase) * 2.1 + sin(_time * 1.7 + fphase) * 0.35
		var fz := fcenter.z + cos(_time * 0.42 + fphase * 1.3) * 1.7
		fly.position = Vector3(fx, _ground_y(fx, fz) + 1.25 + 0.38 * sin(_time * 1.9 + fphase), fz)
		fly.rotation.y = atan2(cos(_time * 0.55 + fphase), -sin(_time * 0.42 + fphase * 1.3))
		var beat := 0.25 + 0.85 * absf(sin(_time * 11.0 + fphase * 4.0))
		var fwings: Array = entry["wings"]
		(fwings[0] as Node3D).rotation.z = beat
		(fwings[1] as Node3D).rotation.z = -beat
	for entry in _well_buckets:
		var bucket: Node3D = entry["node"]
		if is_instance_valid(bucket):
			var wphase := float(entry["phase"])
			bucket.position.y = 1.55 + 0.34 * sin(_time * 0.38 + wphase)
			bucket.rotation.z = 0.06 * sin(_time * 1.1 + wphase)
	for entry in _flickers:
		var light: OmniLight3D = entry["light"]
		if is_instance_valid(light):
			light.light_energy = float(entry["base"]) * (0.92 + 0.08 * sin(_time * 7.0 + float(entry["phase"])) + 0.04 * sin(_time * 13.0 + float(entry["phase"])))
