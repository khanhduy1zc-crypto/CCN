extends RefCounted

# The mesh, collision and map share the same heights and triangle diagonal.
# Keep vertex colors for map queries, without repeated noise/slope evaluations.
var _width: int
var _step: float
var _half: float
var _colors := PackedColorArray()

func build(half: float, step: float, height_at: Callable, path_weight: Callable, biome: Callable) -> ArrayMesh:
	_width = roundi(2.0 * half / step) + 1
	_step = step
	_half = half
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var weights := PackedVector2Array()
	var indices := PackedInt32Array()
	var n: int = _width
	verts.resize(n * n)
	normals.resize(n * n)
	_colors.resize(n * n)
	weights.resize(n * n)
	indices.resize((n - 1) * (n - 1) * 6)

	for iz in range(n):
		var z: float = iz * step - half
		for ix in range(n):
			var x: float = ix * step - half
			verts[iz * n + ix] = Vector3(x, height_at.call(x, z), z)

	var ptr: int = 0
	for iz in range(n):
		for ix in range(n):
			var i: int = iz * n + ix
			var p: Vector3 = verts[i]
			var west: Vector3 = verts[i - 1] if ix > 0 else p
			var east: Vector3 = verts[i + 1] if ix < n - 1 else p
			var north: Vector3 = verts[i - n] if iz > 0 else p
			var south: Vector3 = verts[i + n] if iz < n - 1 else p
			normals[i] = (south - north).cross(east - west).normalized()
			var weight: float = path_weight.call(p.x, p.z)
			# Explicit mask keeps road detail off similarly colored rock and gravel.
			weights[i] = Vector2(weight, 0.0)
			_colors[i] = biome.call(p.x, p.z, p.y, normals[i].y, weight)
			if ix == n - 1 or iz == n - 1:
				continue
			indices[ptr] = i
			indices[ptr + 1] = i + 1
			indices[ptr + 2] = i + n
			indices[ptr + 3] = i + 1
			indices[ptr + 4] = i + n + 1
			indices[ptr + 5] = i + n
			ptr += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func sample_color(x: float, z: float) -> Color:
	var gx: float = clampf((x + _half) / _step, 0.0, _width - 1.0)
	var gz: float = clampf((z + _half) / _step, 0.0, _width - 1.0)
	var ix: int = mini(int(gx), _width - 2)
	var iz: int = mini(int(gz), _width - 2)
	var i: int = iz * _width + ix
	var u: float = gx - ix
	var v: float = gz - iz
	if u + v <= 1.0:
		return _colors[i] * (1.0 - u - v) + _colors[i + 1] * u + _colors[i + _width] * v
	return _colors[i + 1 + _width] * (u + v - 1.0) + _colors[i + 1] * (1.0 - v) + _colors[i + _width] * (1.0 - u)
