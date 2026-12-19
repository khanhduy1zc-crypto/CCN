extends RefCounted

# One vertex-coloured surface per garden or crossing. Separate random stream
# keeps the placement of pickups, obstacles and enemies independent of foliage.
var _rng := RandomNumberGenerator.new()
var _mesh := SurfaceTool.new()

func _init(seed_value: int) -> void:
	_rng.seed = seed_value
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)

func _triangle(a: Vector3, b: Vector3, c: Vector3, base: Color, tip: Color) -> void:
	_mesh.set_normal(Vector3.UP)
	_mesh.set_color(base.srgb_to_linear())
	_mesh.add_vertex(a)
	_mesh.set_color(tip.srgb_to_linear())
	if (c - a).cross(b - a).y >= 0.0:
		_mesh.add_vertex(b)
		_mesh.add_vertex(c)
	else:
		_mesh.add_vertex(c)
		_mesh.add_vertex(b)

# Bowed, tapering blades. A dark heart and pale tips keep the clumps legible
# from above without alpha cards, shadow casters or individual plant nodes.
func tussock(at: Vector3, height: float, rush: bool) -> void:
	var tint := Color("3b8468") if rush else Color("669743")
	var sun := tint.lerp(Color("e1cf70"), _rng.randf_range(0.1, 0.55))
	var spin := _rng.randf_range(0.0, TAU)
	for i in 11:
		var angle := spin + i * 2.40
		var direction := Vector3(cos(angle), 0, sin(angle))
		var width := direction.cross(Vector3.UP) * (0.048 if rush else 0.072)
		var root := at + direction * 0.07
		var bend := root + direction * 0.15 + Vector3.UP * height * 0.58
		var end := root + direction * _rng.randf_range(0.17, 0.49) + Vector3.UP * height * _rng.randf_range(0.65, 1.20)
		_triangle(root, bend + width, bend - width, tint.darkened(0.52), tint)
		_triangle(end, bend - width, bend + width, sun, tint)

func bloom(at: Vector3, radius: float, pink: bool) -> void:
	var blush := Color("e55b78") if pink else Color("eea733")
	var light := Color("ffd9de") if pink else Color("ffefb8")
	var center := at + Vector3.UP * radius * 0.23
	for i in 7:
		var angle := i * TAU / 7.0
		var axis := Vector3(cos(angle), 0.0, sin(angle)) * radius
		var side := axis.cross(Vector3.UP) * 0.33
		var middle := at + axis * 0.65 + Vector3.UP * radius * 0.24
		_triangle(at, middle + side, middle - side, blush, blush.lerp(light, 0.6))
		_triangle(at + axis + Vector3.UP * radius * 0.55, middle - side, middle + side, light, blush.lerp(light, 0.6))
		_triangle(center, at + axis * 0.48 + side * 0.7, at + axis * 0.48 - side * 0.7, Color("fff0a9"), Color("e78c21"))

func lotus(at: Vector3) -> void:
	var rotation := _rng.randf_range(0.0, TAU)
	for i in 4:
		var angle := rotation + i * TAU / 3.0
		var center := at if i == 0 else at + Vector3(cos(angle), 0, sin(angle)) * 0.62
		var radius := 0.39 if i == 0 else _rng.randf_range(0.18, 0.31)
		var rim := Color("70af6a") if i % 2 == 0 else Color("438762")
		# Leave one sector open for the notch at the leaf's edge.
		for j in 12:
			var phase := angle + j * TAU / 13.0
			var next := phase + TAU / 13.0
			var edge := center + Vector3.UP * 0.034
			var a := edge + Vector3(cos(phase), 0, sin(phase)) * radius
			var b := edge + Vector3(cos(next), 0, sin(next)) * radius
			_triangle(center, a, b, Color("225845"), rim)
	bloom(at + Vector3.UP * 0.05, 0.30, true)

func commit(parent: Node3D, label: String) -> void:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 1.0
	var patch := MeshInstance3D.new()
	patch.name = label
	patch.mesh = _mesh.commit()
	patch.material_override = material
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.visibility_range_end = 46.0
	patch.visibility_range_end_margin = 4.0
	parent.add_child(patch)
