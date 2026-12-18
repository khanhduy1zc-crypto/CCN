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
	for side in ["L", "R"]:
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
