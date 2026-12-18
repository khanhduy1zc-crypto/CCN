extends RefCounted

# Profiles run from top to bottom. Each ring gives height, half width, half
# depth and forward displacement. Lateral offsets allow asymmetric curves.
static func loft(profile: Array[Vector4], sides: int = 12, lateral: Array[float] = []) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in profile.size():
		var ring := profile[row]
		var center_x: float = lateral[row] if not lateral.is_empty() else 0.0
		for col in sides:
			var angle := TAU * col / sides
			surface.add_vertex(Vector3(center_x + ring.y * sin(angle), ring.x, ring.w + ring.z * cos(angle)))
			if row > 0:
				var a := (row - 1) * sides + col
				var b := (row - 1) * sides + (col + 1) % sides
				_quad(surface, a, b, a + sides, b + sides)
	var base := (profile.size() - 1) * sides
	for i in range(1, sides - 1):
		surface.add_index(0)
		surface.add_index(i + 1)
		surface.add_index(i)
		surface.add_index(base)
		surface.add_index(base + i)
		surface.add_index(base + i + 1)
	surface.generate_normals()
	return surface.commit()

static func _quad(surface: SurfaceTool, a: int, b: int, c: int, d: int) -> void:
	for vertex in [a, b, c, c, b, d]:
		surface.add_index(vertex)

# Four separate flared panels overlap at rest and part around the thigh
# as it swings. The two woven borders are part of the same draw surface.
static func silk_panel(side: float, front: bool, robe: Color, trim: Color, length: float) -> ArrayMesh:
	const STEPS := 16
	const ROWS := [0.0, 0.25, 0.75, 0.773, 0.799, 0.818, 0.826, 0.875, 0.925, 0.935, 0.954, 0.98, 1.0]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edging := Color("e7bc6b")
	for row in ROWS.size():
		var t: float = ROWS[row]
		for col in STEPS + 1:
			var u := float(col) / STEPS
			var angle := lerpf(-0.065 + (t * 0.28 if front else 0.0), PI * 0.53, u)
			var pleat := cos(u * TAU * 4.0)
			var fold := pleat * t * 0.016
			var drop := length * (0.87 if front else 1.0) * (1.0 - 0.24 * u * u)
			var y := 0.054 - t * drop
			var x := sin(angle) * (0.232 + 0.122 * t * t + fold) * side
			var z := cos(angle) * (0.184 + 0.079 * t + fold) * (1.0 if front else -1.0)
			if not front:
				z -= t * t * 0.078
			var dye := robe.darkened(0.30) if row in [6, 7, 8] else robe
			if row in [4, 5, 9, 10] or col == 0:
				dye = edging
			elif row in [3, 11, 12] or col == 1:
				dye = trim
			elif row == 7 and col % 4 == 0:
				dye = trim.lightened(0.14)
			surface.set_color(dye.darkened(0.14 - 0.13 * pleat))
			surface.add_vertex(Vector3(x, y, z))
			if row > 0 and col > 0:
				var d := row * (STEPS + 1) + col
				var a := d - STEPS - 2
				if (side > 0.0) == front:
					_quad(surface, a, a + 1, d - 1, d)
				else:
					_quad(surface, a, d - 1, a + 1, d)
	surface.generate_normals()
	return surface.commit()
