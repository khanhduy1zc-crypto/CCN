extends Node3D
class_name Pickup3D

const PROMPT_RADIUS: float = 3.8

var pickup_id: String = ""
var item_id: String = "linh_thao"
var amount: int = 1
var label_name: String = ""

var _time: float = 0.0
var _base_visual_y: float = 0.45
var _visual_root: Node3D = null
var _ring_mesh: MeshInstance3D = null
var hint: Label3D = null
var _touch_hint: bool = false

## Configures the 3D pickup with item dictionary data and world position.
func configure(item: Dictionary, world_pos: Vector3) -> void:
	pickup_id = str(item.get("id", ""))
	item_id = str(item.get("item_id", "linh_thao"))
	amount = int(item.get("amount", 1))
	label_name = str(item.get("label", item_id))
	position = world_pos
	_time = randf_range(0.0, TAU)

	_clear_children()
	_build_visual()

func _clear_children() -> void:
	for child in get_children():
		child.queue_free()
	_visual_root = null
	_ring_mesh = null
	hint = null

func _make_mat(color: Color, emission_col: Color, energy: float = 1.4, alpha: float = 1.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	if alpha < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = emission_col
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.35
	return mat

func _accent_color() -> Color:
	match item_id:
		"nguyen_thach":
			return Color(0.36, 0.92, 0.98)
		"linh_thao":
			return Color(0.42, 0.96, 0.56)
		"co_lieu":
			return Color(0.76, 0.56, 1.0)
		"nanh_soi", "nanh_lon_rung":
			return Color(0.98, 0.88, 0.62)
		"go_rung":
			return Color(0.74, 0.54, 0.32)
		_:
			return Color(0.95, 0.66, 0.32)

func _build_visual() -> void:
	var accent: Color = _accent_color()
	_ring_mesh = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.rings = 28
	ring.ring_segments = 6
	ring.inner_radius = 0.36
	ring.outer_radius = 0.44
	_ring_mesh.mesh = ring
	_ring_mesh.position = Vector3(0.0, 0.05, 0.0)
	_ring_mesh.material_override = _make_mat(Color(accent.r, accent.g, accent.b), accent, 1.8, 0.55)
	add_child(_ring_mesh)

	_visual_root = Node3D.new()
	_visual_root.position = Vector3(0.0, _base_visual_y, 0.0)
	add_child(_visual_root)

	match item_id:
		"nguyen_thach":
			_build_crystal(accent)
		"linh_thao":
			_build_herb(accent)
		"co_lieu":
			_build_gu_material(accent)
		"nanh_soi", "nanh_lon_rung":
			_build_fang(accent)
		"go_rung":
			_build_wood(accent)
		_:
			_build_bundle(accent)

	var light := OmniLight3D.new()
	light.light_color = accent
	light.light_energy = 0.85
	light.omni_range = 2.6
	_visual_root.add_child(light)

func _build_crystal(accent: Color) -> void:
	var prism := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.04
	cyl.bottom_radius = 0.22
	cyl.height = 0.62
	cyl.radial_segments = 6
	prism.mesh = cyl
	prism.material_override = _make_mat(accent, accent, 2.1, 0.92)
	_visual_root.add_child(prism)

	var base_cap := MeshInstance3D.new()
	var cap := CylinderMesh.new()
	cap.top_radius = 0.22
	cap.bottom_radius = 0.05
	cap.height = 0.24
	cap.radial_segments = 6
	base_cap.mesh = cap
	base_cap.position = Vector3(0.0, -0.42, 0.0)
	base_cap.material_override = _make_mat(accent * 0.8, accent, 1.5, 0.90)
	_visual_root.add_child(base_cap)

func _build_herb(accent: Color) -> void:
	for i in range(3):
		var a: float = float(i) * (TAU / 3.0)
		var leaf := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.14, 0.44, 0.04)
		leaf.mesh = box
		leaf.position = Vector3(cos(a) * 0.11, 0.0, sin(a) * 0.11)
		leaf.rotation = Vector3(0.42, -a, 0.0)
		leaf.material_override = _make_mat(Color(0.24, 0.78, 0.40), accent, 1.4)
		_visual_root.add_child(leaf)

	var bud := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radial_segments = 12
	sphere.rings = 6
	sphere.radius = 0.12
	sphere.height = 0.24
	bud.mesh = sphere
	bud.position = Vector3(0.0, 0.18, 0.0)
	bud.material_override = _make_mat(Color(0.95, 0.92, 0.44), Color(0.95, 0.92, 0.44), 2.2)
	_visual_root.add_child(bud)

func _build_gu_material(accent: Color) -> void:
	var core_albedo: Color = accent.lerp(Color(0.32, 0.14, 0.56), 0.55)
	var core_emit: Color = accent.lerp(Color(0.42, 0.20, 0.68), 0.50)
	var orb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radial_segments = 12
	sphere.rings = 6
	sphere.radius = 0.20
	sphere.height = 0.40
	orb.mesh = sphere
	orb.material_override = _make_mat(core_albedo, core_emit, 1.15, 0.94)
	_visual_root.add_child(orb)

	var rune_col := Color(0.34, 0.78, 0.58).lerp(Color(0.84, 0.68, 0.28), 0.45)
	var halo := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.rings = 24
	torus.ring_segments = 6
	torus.inner_radius = 0.26
	torus.outer_radius = 0.31
	halo.mesh = torus
	halo.rotation = Vector3(0.65, 0.0, 0.35)
	halo.material_override = _make_mat(rune_col, Color(0.28, 0.70, 0.52), 1.15)
	_visual_root.add_child(halo)

func _build_fang(accent: Color) -> void:
	var tusk := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.015
	cone.bottom_radius = 0.12
	cone.height = 0.56
	cone.radial_segments = 8
	tusk.mesh = cone
	tusk.rotation = Vector3(0.0, 0.0, -0.35)
	tusk.material_override = _make_mat(Color(0.96, 0.93, 0.84), accent, 1.2)
	_visual_root.add_child(tusk)

func _build_wood(accent: Color) -> void:
	for i in range(3):
		var log_mesh := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.09
		cyl.bottom_radius = 0.09
		cyl.height = 0.52
		log_mesh.mesh = cyl
		log_mesh.rotation = Vector3(PI * 0.5, 0.0, 0.0)
		log_mesh.position = Vector3((float(i) - 1.0) * 0.12, 0.08 if i == 1 else -0.04, 0.0)
		log_mesh.material_override = _make_mat(Color(0.48, 0.32, 0.18), accent * 0.45, 0.8)
		_visual_root.add_child(log_mesh)

func _build_bundle(accent: Color) -> void:
	var sack := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.36, 0.32, 0.36)
	sack.mesh = box
	sack.material_override = _make_mat(Color(0.58, 0.34, 0.22), accent * 0.5, 1.0)
	_visual_root.add_child(sack)

	var band := MeshInstance3D.new()
	var band_box := BoxMesh.new()
	band_box.size = Vector3(0.39, 0.08, 0.39)
	band.mesh = band_box
	band.material_override = _make_mat(accent, accent, 1.8)
	_visual_root.add_child(band)

func _build_hint(touch_mode: bool) -> void:
	hint = Label3D.new()
	_update_hint_text(touch_mode)
	hint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hint.no_depth_test = true
	hint.position = Vector3(0.0, 1.65, 0.0)
	hint.fixed_size = true
	hint.font_size = 34
	hint.pixel_size = 0.00051
	hint.outline_size = 11
	hint.modulate = Color("ffedac")
	hint.outline_modulate = Color("081c1e")
	hint.visible = false
	add_child(hint)

func _update_hint_text(touch_mode: bool) -> void:
	_touch_hint = touch_mode
	var suffix := " ×%d" % amount if amount > 1 else ""
	var action := "[Nhặt]" if touch_mode else "[E] Nhặt"
	hint.text = "%s %s%s" % [action, label_name, suffix]

func _process(delta: float) -> void:
	_time += delta
	if _visual_root != null:
		_visual_root.position.y = _base_visual_y + sin(_time * 2.4) * 0.12
		_visual_root.rotation.y += delta * 1.45
	if _ring_mesh != null:
		var pulse: float = 1.0 + sin(_time * 3.0) * 0.08
		_ring_mesh.scale = Vector3(pulse, 1.0, pulse)

## Only allocate a billboard once this item becomes the interaction target.
func show_near_player(near: bool, touch_mode: bool = false) -> void:
	if near:
		if hint == null:
			_build_hint(touch_mode)
		elif _touch_hint != touch_mode:
			_update_hint_text(touch_mode)
	if hint != null:
		hint.visible = near
