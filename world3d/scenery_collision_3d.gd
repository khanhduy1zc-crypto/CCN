extends RefCounted

# Keep the solid core with its model so a map unload removes both. Bake the
# model scale into the primitive, avoiding non-uniformly scaled physics bodies.
static func attach(model: Node3D, shape: Shape3D, center: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "SceneryCollider"
	body.collision_layer = 1
	body.collision_mask = 0
	body.scale = model.scale.inverse()
	model.add_child(body)
	var col := CollisionShape3D.new()
	col.position = center
	col.shape = shape
	body.add_child(col)
	return body

static func trunk(model: Node3D, radius: float, height: float) -> StaticBody3D:
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius * model.scale.x
	# Embed the foot slightly so sloping ground cannot expose a gap.
	cylinder.height = height * model.scale.y + 0.25
	return attach(model, cylinder, Vector3.UP * (cylinder.height * 0.5 - 0.25))

static func packed_prop(model: Node3D, path: String) -> void:
	# Dimensions in the source model's local axes, excluding rubble, vines
	# and the wagon shafts. Leave gates, stairs and decorative props open.
	var box := BoxShape3D.new()
	var center := Vector3.ZERO
	match path.get_file():
		"MR_Column_Whole.gltf":
			trunk(model, 1.0, 5.05)
			return
		"MR_Column_Broken_Mid.gltf":
			trunk(model, 1.0, 3.1)
			return
		"MR_Wall_Short.gltf":
			box.size = Vector3(6.8, 4.1, 2.1)
			center = Vector3(0, 1.85, -0.25)
		"Prop_WoodenFence_Single.gltf":
			box.size = Vector3(2.06, 0.85, 0.15)
			center.y = 0.39
		"Prop_Wagon.gltf":
			box.size = Vector3(1.86, 1.5, 1.95)
			center = Vector3(0, 0.75, -0.15)
		_:
			return
	box.size *= model.scale
	attach(model, box, center * model.scale)
