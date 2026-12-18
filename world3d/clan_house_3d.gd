extends RefCounted

const Batch = preload("res://world3d/scenery_batch_3d.gd")

# Assemble every part relative to the foundation. The door always faces local +Z.
static func build(parent: Node3D, size: Vector3, m: Dictionary, roof: Material, two_tier: bool, landmark: bool) -> void:
	var batch := Batch.new()
	var height := clampf(size.y, 2.65, 3.36)
	var eave := height + 0.5
	var front := size.z * 0.5
	var half := size.x * 0.5
	var beam: Material = m.pillar_red if landmark else m.wood
	batch.box(Vector3(0, 0.5 + height * 0.5, 0), Vector3(size.x, height, size.z), m.plaster_warm if landmark else m.plaster)
	for y in [0.68, eave - 0.28]:
		batch.box(Vector3(0, y, 0), Vector3(size.x + 0.18, 0.21, size.z + 0.18), m.wood_dark)
	for side: float in [-1.0, 1.0]:
		for z: float in [-front, 0.0, front]:
			batch.box(Vector3(side * half, 0.5 + height * 0.5, z), Vector3(0.22, height, 0.22), beam)
		for face: float in [-1.0, 1.0]:
			var bay := Vector3(side * half, 1.95, face * front * 0.5)
			batch.box(bay, Vector3(0.18, 1.44, front * 0.56), m.wood_dark)
			batch.box(bay + Vector3.RIGHT * side * 0.09, Vector3(0.05, 1.24, front * 0.48), m.window_warm)
			for i in range(-1, 2):
				batch.box(bay + Vector3(side * 0.13, 0, i * front * 0.13), Vector3(0.05, 1.25, 0.052), m.wood_dark)
			batch.box(bay + Vector3(side * 0.13, 0.29, 0), Vector3(0.05, 0.06, front * 0.48), m.wood_dark)
		# Paired wood panel doors, brass handles and lintel.
		batch.box(Vector3(side * 0.46, 1.58, front + 0.08), Vector3(0.90, 2.14, 0.16), m.wood)
		batch.box(Vector3(side * 1.03, 0.5 + height * 0.5, front + 0.12), Vector3(0.21, height, 0.25), beam)
		for y in [0.78, 1.46, 2.44]:
			batch.box(Vector3(side * 0.46, y, front + 0.17), Vector3(0.89, 0.1, 0.05), m.wood_dark)
		batch.box(Vector3(side * 0.16, 1.48, front + 0.23), Vector3(0.10, 0.18, 0.12), m.gold_trim)
		var window_w := (half - 1.35) * 0.76
		var x := side * (half + 1.13) * 0.5
		for face: float in [-1.0, 1.0]:
			var z := face * front
			batch.box(Vector3(x, 1.97, z), Vector3(window_w + 0.18, 1.47, 0.18), m.wood_dark)
			batch.box(Vector3(x, 1.97, z + face * 0.10), Vector3(window_w, 1.26, 0.05), m.window_warm)
			for k in range(-2, 3):
				batch.box(Vector3(x + k * window_w * 0.19, 1.97, z + face * 0.14), Vector3(0.052, 1.30, 0.05), m.wood_dark)
			for y in [1.60, 2.34]:
				batch.box(Vector3(x, y, z + face * 0.14), Vector3(window_w, 0.052, 0.05), m.wood_dark)
		var lantern := Vector3(side * 1.32, 2.43, front + 0.56)
		batch.box(lantern + Vector3(0, 0.34, -0.27), Vector3(0.10, 0.10, 0.76), m.wood_dark)
		batch.cylinder(lantern, 0.19, 0.19, 0.53, m.lantern_glow)
		for y in [-0.26, 0.26]:
			batch.cylinder(lantern + Vector3.UP * y, 0.16, 0.16, 0.08, m.gold_trim)
		batch.cylinder(lantern - Vector3.UP * 0.42, 0.025, 0.07, 0.27, m.cloth_red)
	batch.box(Vector3(0, 2.77, front + 0.14), Vector3(2.34, 0.24, 0.27), m.wood_dark)
	if landmark:
		batch.box(Vector3(0, 3.14, front + 0.20), Vector3(1.72, 0.55, 0.14), m.gold_trim)
		batch.box(Vector3(0, 3.14, front + 0.28), Vector3(1.62, 0.45, 0.05), m.wood_dark)
		batch.box(Vector3(0, 3.14, front + 0.32), Vector3(0.23, 0.23, 0.045), m.gold_trim, Vector3(0, 0, PI / 4))
	_roof(batch, m, roof, eave, half + 0.89, front + 0.88, 1.52 if two_tier else 1.85)
	if two_tier:
		var top := eave + size.y * 0.5
		batch.box(Vector3(0, (top + eave) * 0.5, 0), Vector3(size.x * 0.70, top - eave, size.z * 0.57), beam)
		for i in range(-3, 4):
			batch.box(Vector3(i * size.x * 0.09, top - 0.56, front * 0.57), Vector3(size.x * 0.066, 0.62, 0.08), m.window_warm)
		_roof(batch, m, roof, top, half * 0.85, front * 0.85, 1.65)
	batch.commit(parent)

# The lintel, plaque and tiles are all supported by the two gate posts.
static func build_gate(parent: Node3D, span: float, m: Dictionary) -> void:
	var batch := Batch.new()
	for side: float in [-1.0, 1.0]:
		var x := span * side * 0.5
		batch.box(Vector3(x, 0.35, 0), Vector3(1.05, 0.86, 1.05), m.stone)
		batch.box(Vector3(x, 0.8, 0), Vector3(1.16, 0.18, 1.16), m.stone_dark)
		batch.cylinder(Vector3(x, 2.45, 0), 0.34, 0.40, 3.30, m.pillar_red)
		for y in [0.94, 3.38]:
			batch.cylinder(Vector3(x, y, 0), 0.42, 0.42, 0.12, m.gold_trim)
		batch.box(Vector3(x, 3.52, 0), Vector3(1.0, 0.21, 1.65), m.wood_dark)
		batch.box(Vector3(x, 3.94, 0), Vector3(1.63, 0.28, 1.93), m.pillar_red)
	batch.box(Vector3(0, 3.80, 0), Vector3(span + 1.36, 0.44, 0.58), m.wood_dark)
	batch.box(Vector3(0, 3.59, 0), Vector3(span + 0.18, 0.12, 0.63), m.pillar_red)
	batch.box(Vector3(0, 3.70, 0.36), Vector3(1.79, 0.72, 0.17), m.gold_trim)
	batch.box(Vector3(0, 3.70, 0.46), Vector3(1.65, 0.58, 0.06), m.wood_dark)
	batch.box(Vector3(0, 3.70, 0.52), Vector3(0.33, 0.33, 0.08), m.gold_trim, Vector3(0, 0, PI / 4))
	_roof(batch, m, m.roof_jade, 4.12, span * 0.5 + 1.42, 1.26, 1.05)
	batch.commit(parent)

# Four sweeping tiled faces, each narrowing towards the ridge. Lift only
# the corners so the low eaves run continuously over the window bays.
static func _roof(batch: Batch, m: Dictionary, tiles: Material, y: float, w: float, d: float, rise: float) -> void:
	var ridge := w * 0.60
	var surface := batch.surface(tiles)
	for face in range(4):
		var along_x := face % 2 == 0
		var yaw := Basis(Vector3.UP, face * PI * 0.5)
		var span := w if along_x else d
		for row in range(5):
			var corners := PackedVector3Array()
			for index in range(2):
				var v := float(row + index) / 5.0
				var width := lerpf(span, ridge if along_x else 0.01, v)
				var depth := lerpf(d if along_x else w, 0.0 if along_x else ridge, v)
				for col in range(13):
					var u := float(col - 6) / 6.0
					var height := y + rise * v * v + 0.38 * pow(absf(u), 5.0) * (1.0 - v)
					corners.append(yaw * Vector3(u * width, height, depth))
			for col in range(12):
				var a := corners[col]
				var b := corners[col + 1]
				var c := corners[col + 13]
				if row == 0:
					var edge := b - a
					batch.box((a + b) * 0.5 - Vector3.UP * 0.065, Vector3(edge.length() + 0.05, 0.15, 0.18), m.wood_dark, Vector3(0, face * PI * 0.5, asin(edge.normalized().y)))
				surface.set_normal((b - a).cross(c - a).normalized())
				for k in [0, 13, 1, 1, 13, 14]:
					surface.set_uv(Vector2(float(col + k % 13) * span / 24.0, float(row + (1 if k >= 13 else 0)) / 5.0))
					surface.add_vertex(corners[col + k])
	batch.box(Vector3(0, y + rise, 0), Vector3(ridge * 2.0 + 0.42, 0.22, 0.26), m.wood_dark)
	for side: float in [-1.0, 1.0]:
		batch.box(Vector3(side * (ridge + 0.16), y + rise + 0.1, 0), Vector3(0.56, 0.19, 0.22), m.gold_trim, Vector3(0, 0, side * 0.56))
