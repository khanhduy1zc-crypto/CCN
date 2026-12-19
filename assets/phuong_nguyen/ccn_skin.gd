extends RefCounted

# CCN Player3D uses local rotations around articulated Node3D pivots.
# Keep the original ground shadow, wing mounts and flying sword.
const MODEL := preload("res://assets/phuong_nguyen/PhuongNguyen.glb")
const JOINTS := {
	"hips": "Hips", "torso": "Torso", "head": "Head", "hair_tail": "HairTail",
	"arm_l": "ArmL", "arm_r": "ArmR", "forearm_l": "ForearmL", "forearm_r": "ForearmR",
	"leg_l": "LegL", "leg_r": "LegR", "shin_l": "ShinL", "shin_r": "ShinR"
}

# Call once during _ready(), before collecting the meshes and joint references.
static func apply(rig: Dictionary) -> Dictionary:
	var model: Node3D = MODEL.instantiate()
	var previous: Node3D = rig.hips
	var parts := {}
	for key in JOINTS:
		parts[key] = model.find_child(JOINTS[key], true, false)
		assert(parts[key] != null)
	rig.visual_root.add_child(model)
	rig.wing_mount.reparent(parts.torso, false)
	previous.free()
	rig.merge(parts, true)
	rig.panels = []
	rig.ribbons = []
	rig.sleeves = []
	rig.tail_mesh = rig.hair_tail
	rig.hair_tail = _cloth_pivot(rig.tail_mesh)
	for side in ["L", "R"]:
		var key := "forearm_" + str(side).to_lower()
		var sleeve: Node3D = rig[key]
		rig.sleeves.append(sleeve)
		var hand := sleeve.get_node("Fist" + side)
		hand.owner = null
		rig[key] = _cloth_pivot(sleeve)
		# Roll the cuff independently, without moving the fist or changing reach.
		hand.reparent(rig[key], false)
		for panel in ["Front", "Back"]:
			rig.panels.append(model.find_child(panel + side, true, false))
		rig.ribbons.append(model.find_child("Sash" + side, true, false))
	# Share copies within this character, never tint the imported GLB resource.
	var copies := {}
	for node in model.find_children("*", "MeshInstance3D", true, false):
		if node.material_override != null:
			continue
		for i in node.mesh.get_surface_count():
			var surface: Material = node.get_active_material(i)
			if surface == null:
				continue
			if not copies.has(surface):
				copies[surface] = surface.duplicate()
			node.set_surface_override_material(i, copies[surface])
	return rig

# Keep the original mesh names and separate the animator's rotation from cloth
# corrections. This avoids accumulating corrections in the next frame's blend.
static func _cloth_pivot(mesh: Node3D) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = str(mesh.name) + "Pivot"
	mesh.get_parent().add_child(pivot)
	pivot.transform = mesh.transform
	mesh.owner = null
	mesh.reparent(pivot, false)
	mesh.transform = Transform3D.IDENTITY
	return pivot

static func animate_silk(rig: Dictionary, phase: float) -> void:
	# Follow the shoulders more than the chin so a head turn can't drag the
	# long tail through the upper back. Leave room for the wing roots.
	var head: Node3D = rig.head
	var tail: Node3D = rig.tail_mesh
	var lift := 0.17 if rig.wing_mount.visible else 0.04
	tail.rotation = Vector3(lift - head.rotation.x * 0.78, -head.rotation.y * 0.72, -head.rotation.z * 0.65)
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var elbow: Node3D = rig.forearm_l if i == 0 else rig.forearm_r
		var sleeve: Node3D = rig.sleeves[i]
		var guard := smoothstep(0.25, 1.75, -elbow.rotation.x)
		# Fold the bell towards the outside of the elbow as the arm drops
		# next to the ribs. The cuff clears the belt without driving the hand.
		var arm: Node3D = rig.arm_l if i == 0 else rig.arm_r
		var close := 1.0 - smoothstep(0.12, 0.56, arm.rotation.z * side)
		var fold := close * (1.0 - smoothstep(0.45, 1.46, absf(arm.rotation.x)))
		sleeve.rotation = Vector3(0.0, -side * (0.22 + guard * 0.58), side * (0.08 + fold * 0.12))
		sleeve.scale = Vector3(1.0 - 0.215 * fold, 1.0, 1.0 - guard * 0.32)
		sleeve.position.x = side * fold * 0.033

		# The knee drives the front split. A folded shin can still catch the
		# rear hem even when its thigh is already moving forward.
		var leg: Node3D = rig.leg_l if i == 0 else rig.leg_r
		var shin: Node3D = rig.shin_l if i == 0 else rig.shin_r
		var knee := maxf(0.0, -leg.rotation.x)
		var heel := maxf(0.0, leg.rotation.x + 0.46 * shin.rotation.x)
		var opening := maxf(0.0, leg.rotation.z * side - 0.06)
		var gust := side * sin(phase) * 0.019
		var front: Node3D = rig.panels[i * 2]
		var back: Node3D = rig.panels[i * 2 + 1]
		var split := smoothstep(0.7, 1.6, knee)
		front.rotation = Vector3(-0.05 - knee * 0.92 + gust, side * split * 0.27, side * (opening + split * 0.26))
		back.rotation = Vector3(0.06 + heel * 0.90 + gust, 0.0, side * opening)
		var ribbon: Node3D = rig.ribbons[i]
		ribbon.rotation = Vector3(0.16 + heel + gust * 2.0, 0.0, side * (0.13 + opening))
