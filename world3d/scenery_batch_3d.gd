extends RefCounted

# Combine small static details per object, keeping local culling and one draw
# per material. All transforms are in the object's own coordinate system.
var _surfaces: Dictionary = {}

func surface(mat: Material) -> SurfaceTool:
	if not _surfaces.has(mat):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(mat)
		_surfaces[mat] = tool
	return _surfaces[mat]

func box(at: Vector3, size: Vector3, mat: Material, rot := Vector3.ZERO) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	surface(mat).append_from(mesh, 0, Transform3D(Basis.from_euler(rot), at))

func cylinder(at: Vector3, top: float, bottom: float, height: float, mat: Material, rot := Vector3.ZERO, sides: int = 8) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 0
	surface(mat).append_from(mesh, 0, Transform3D(Basis.from_euler(rot), at))

# Flat-shaded triangle in Godot's clockwise winding, for leaf blades and boughs.
func triangle(a: Vector3, b: Vector3, c: Vector3, mat: Material) -> void:
	var tool := surface(mat)
	tool.set_normal((c - a).cross(b - a).normalized())
	tool.set_uv(Vector2.ZERO)
	tool.add_vertex(a)
	tool.set_uv(Vector2.RIGHT)
	tool.add_vertex(b)
	tool.set_uv(Vector2.DOWN)
	tool.add_vertex(c)

func build() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for tool: SurfaceTool in _surfaces.values():
		tool.commit(mesh)
	_surfaces.clear()
	return mesh

func commit(parent: Node3D) -> void:
	var inst := MeshInstance3D.new()
	inst.mesh = build()
	parent.add_child(inst)
