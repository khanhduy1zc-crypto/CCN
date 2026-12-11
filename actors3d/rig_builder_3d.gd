extends RefCounted
class_name RigBuilder3D

# Procedural articulated 3D rig builder for humanoids, bone wings, flying swords, wolves, and boars.

static func _make_mat(color: Color, roughness: float = 0.68, metallic: float = 0.05, emission: Color = Color.BLACK, emission_energy: float = 0.0, alpha: float = 1.0, double_sided: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.roughness = roughness
	mat.metallic = metallic
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
	if alpha < 0.999:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if double_sided:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

static func _add_mesh(parent: Node3D, node_name: String, mesh: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m

static func _cyl(top_r: float, bottom_r: float, height: float, segs: int = 12) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bottom_r
	m.height = height
	m.radial_segments = segs
	return m

static func _sphere(radius: float, height: float = -1.0, segs: int = 12) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = height if height > 0.0 else radius * 2.0
	m.radial_segments = segs
	m.rings = maxi(6, segs / 2)
	return m

static func _cap(radius: float, height: float, segs: int = 10) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = segs
	return m

static func _build_shadow_disc(radius_x: float, radius_z: float, alpha: float = 0.34) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.02, 0.03, 0.03, alpha)
	mat.roughness = 1.0
	var disc := MeshInstance3D.new()
	disc.name = "GroundShadow"
	disc.mesh = _cyl(1.0, 1.0, 0.012, 20)
	disc.material_override = mat
	disc.scale = Vector3(radius_x, 1.0, radius_z)
	disc.position = Vector3(0.0, 0.03, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return disc

static func build_humanoid_rig(palette: Dictionary = {}) -> Dictionary:
	var robe_col: Color = palette.get("robe", Color(0.11, 0.17, 0.19))
	var trim_col: Color = palette.get("robe_trim", Color(0.24, 0.50, 0.43))
	var sash_col: Color = palette.get("sash", Color(0.56, 0.18, 0.16))
	var trouser_col: Color = palette.get("trousers", Color(0.08, 0.09, 0.11))
	var boot_col: Color = palette.get("boots", Color(0.06, 0.06, 0.07))
	var skin_col: Color = palette.get("skin", Color(0.90, 0.78, 0.68))
	var hair_col: Color = palette.get("hair", Color(0.08, 0.08, 0.10))
	var pin_col: Color = palette.get("hair_pin", Color(0.42, 0.84, 0.72))
	var eye_col: Color = palette.get("eye", Color(0.08, 0.09, 0.12))

	var robe_mat := _make_mat(robe_col, 0.72, 0.04)
	var trim_mat := _make_mat(trim_col, 0.58, 0.12)
	var sash_mat := _make_mat(sash_col, 0.62, 0.08)
	var trouser_mat := _make_mat(trouser_col, 0.78, 0.02)
	var boot_mat := _make_mat(boot_col, 0.52, 0.15)
	var skin_mat := _make_mat(skin_col, 0.64, 0.02)
	var hair_mat := _make_mat(hair_col, 0.55, 0.06)
	var pin_mat := _make_mat(pin_col, 0.25, 0.45, pin_col, 0.35)
	var eye_mat := _make_mat(eye_col, 0.25, 0.1)

	var visual_root := Node3D.new()
	visual_root.name = "VisualRoot"

	var shadow := _build_shadow_disc(0.44, 0.44, 0.34)
	visual_root.add_child(shadow)

	# Hips root (~0.82m above ground so feet touch y = 0.0)
	var hips := Node3D.new()
	hips.name = "Hips"
	hips.position = Vector3(0.0, 0.82, 0.0)
	visual_root.add_child(hips)

	_add_mesh(hips, "RobeSkirt", _cyl(0.20, 0.27, 0.30, 12), robe_mat, Vector3(0.0, -0.06, 0.0))
	_add_mesh(hips, "WaistSash", _cyl(0.215, 0.215, 0.095, 12), sash_mat, Vector3(0.0, 0.08, 0.0))
	_add_mesh(hips, "SashPendant", _box(Vector3(0.075, 0.17, 0.035)), trim_mat, Vector3(0.0, -0.02, 0.205))

	# Torso
	var torso := Node3D.new()
	torso.name = "Torso"
	torso.position = Vector3(0.0, 0.10, 0.0)
	hips.add_child(torso)

	_add_mesh(torso, "ChestRobe", _cyl(0.225, 0.185, 0.44, 12), robe_mat, Vector3(0.0, 0.22, 0.0))
	_add_mesh(torso, "CollarLeft", _box(Vector3(0.065, 0.28, 0.05)), trim_mat, Vector3(0.055, 0.28, 0.175), Vector3(0.0, 0.0, -0.26))
	_add_mesh(torso, "CollarRight", _box(Vector3(0.065, 0.28, 0.05)), trim_mat, Vector3(-0.055, 0.28, 0.175), Vector3(0.0, 0.0, 0.26))
	_add_mesh(torso, "ShoulderL", _sphere(0.095, 0.14, 10), trim_mat, Vector3(0.225, 0.39, 0.0))
	_add_mesh(torso, "ShoulderR", _sphere(0.095, 0.14, 10), trim_mat, Vector3(-0.225, 0.39, 0.0))

	# Head + face + topknot + flowing hair tail
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, 0.47, 0.0)
	torso.add_child(head)

	_add_mesh(head, "Neck", _cyl(0.065, 0.075, 0.10, 10), skin_mat, Vector3(0.0, 0.02, 0.0))
	var cranium := _add_mesh(head, "Cranium", _sphere(0.145, 0.29, 14), skin_mat, Vector3(0.0, 0.16, 0.01))
	cranium.scale = Vector3(0.95, 1.04, 0.98)
	_add_mesh(head, "EyeL", _sphere(0.018, 0.036, 8), eye_mat, Vector3(0.050, 0.168, 0.132))
	_add_mesh(head, "EyeR", _sphere(0.018, 0.036, 8), eye_mat, Vector3(-0.050, 0.168, 0.132))
	_add_mesh(head, "BrowL", _box(Vector3(0.044, 0.012, 0.016)), hair_mat, Vector3(0.050, 0.198, 0.134), Vector3(0.0, 0.0, -0.10))
	_add_mesh(head, "BrowR", _box(Vector3(0.044, 0.012, 0.016)), hair_mat, Vector3(-0.050, 0.198, 0.134), Vector3(0.0, 0.0, 0.10))
	var hair_cap := _add_mesh(head, "HairCap", _sphere(0.153, 0.25, 12), hair_mat, Vector3(0.0, 0.19, -0.022))
	hair_cap.scale = Vector3(0.98, 0.92, 1.0)
	_add_mesh(head, "Topknot", _cyl(0.052, 0.062, 0.11, 10), hair_mat, Vector3(0.0, 0.34, -0.02))
	_add_mesh(head, "HairPin", _cyl(0.010, 0.010, 0.21, 8), pin_mat, Vector3(0.0, 0.34, -0.02), Vector3(0.0, 0.0, PI * 0.5))

	var hair_tail := Node3D.new()
	hair_tail.name = "HairTail"
	hair_tail.position = Vector3(0.0, 0.21, -0.12)
	head.add_child(hair_tail)
	_add_mesh(hair_tail, "HairStrandMain", _box(Vector3(0.13, 0.36, 0.045)), hair_mat, Vector3(0.0, -0.18, -0.03), Vector3(0.14, 0.0, 0.0))
	_add_mesh(hair_tail, "HairStrandTip", _box(Vector3(0.09, 0.22, 0.035)), hair_mat, Vector3(0.0, -0.40, -0.06), Vector3(0.22, 0.0, 0.0))

	# Articulated Arms (character left = +X, right = -X when facing +Z)
	var arm_l := Node3D.new()
	arm_l.name = "ArmL"
	arm_l.position = Vector3(0.26, 0.39, 0.0)
	torso.add_child(arm_l)
	_add_mesh(arm_l, "UpperSleeveL", _cyl(0.066, 0.082, 0.25, 10), robe_mat, Vector3(0.0, -0.125, 0.0))

	var forearm_l := Node3D.new()
	forearm_l.name = "ForearmL"
	forearm_l.position = Vector3(0.0, -0.24, 0.0)
	arm_l.add_child(forearm_l)
	_add_mesh(forearm_l, "SleeveCuffL", _cyl(0.076, 0.058, 0.21, 10), trim_mat, Vector3(0.0, -0.10, 0.0))
	_add_mesh(forearm_l, "FistL", _sphere(0.052, 0.104, 10), skin_mat, Vector3(0.0, -0.225, 0.0))

	var arm_r := Node3D.new()
	arm_r.name = "ArmR"
	arm_r.position = Vector3(-0.26, 0.39, 0.0)
	torso.add_child(arm_r)
	_add_mesh(arm_r, "UpperSleeveR", _cyl(0.066, 0.082, 0.25, 10), robe_mat, Vector3(0.0, -0.125, 0.0))

	var forearm_r := Node3D.new()
	forearm_r.name = "ForearmR"
	forearm_r.position = Vector3(0.0, -0.24, 0.0)
	arm_r.add_child(forearm_r)
	_add_mesh(forearm_r, "SleeveCuffR", _cyl(0.076, 0.058, 0.21, 10), trim_mat, Vector3(0.0, -0.10, 0.0))
	_add_mesh(forearm_r, "FistR", _sphere(0.052, 0.104, 10), skin_mat, Vector3(0.0, -0.225, 0.0))

	# Articulated Legs & Boots
	var leg_l := Node3D.new()
	leg_l.name = "LegL"
	leg_l.position = Vector3(0.115, -0.04, 0.0)
	hips.add_child(leg_l)
	_add_mesh(leg_l, "ThighL", _cyl(0.075, 0.065, 0.38, 10), trouser_mat, Vector3(0.0, -0.19, 0.0))

	var shin_l := Node3D.new()
	shin_l.name = "ShinL"
	shin_l.position = Vector3(0.0, -0.38, 0.0)
	leg_l.add_child(shin_l)
	_add_mesh(shin_l, "CalfL", _cyl(0.062, 0.050, 0.32, 10), trouser_mat, Vector3(0.0, -0.16, 0.0))
	_add_mesh(shin_l, "BootL", _box(Vector3(0.11, 0.10, 0.22)), boot_mat, Vector3(0.0, -0.34, 0.045))

	var leg_r := Node3D.new()
	leg_r.name = "LegR"
	leg_r.position = Vector3(-0.115, -0.04, 0.0)
	hips.add_child(leg_r)
	_add_mesh(leg_r, "ThighR", _cyl(0.075, 0.065, 0.38, 10), trouser_mat, Vector3(0.0, -0.19, 0.0))

	var shin_r := Node3D.new()
	shin_r.name = "ShinR"
	shin_r.position = Vector3(0.0, -0.38, 0.0)
	leg_r.add_child(shin_r)
	_add_mesh(shin_r, "CalfR", _cyl(0.062, 0.050, 0.32, 10), trouser_mat, Vector3(0.0, -0.16, 0.0))
	_add_mesh(shin_r, "BootR", _box(Vector3(0.11, 0.10, 0.22)), boot_mat, Vector3(0.0, -0.34, 0.045))

	# CRITICAL WING MOUNT: parented directly to torso at (0.0, 0.24, -0.20)
	var wing_mount := Node3D.new()
	wing_mount.name = "WingMount"
	wing_mount.position = Vector3(0.0, 0.24, -0.20)
	wing_mount.visible = false
	torso.add_child(wing_mount)

	var bone_mat := _make_mat(Color(0.91, 0.89, 0.82), 0.42, 0.12, Color(0.85, 0.88, 0.90), 0.18)
	var membrane_mat := _make_mat(Color(0.95, 0.94, 0.88), 0.55, 0.02, Color(0.82, 0.90, 0.92), 0.20, 0.74, true)
	var wing_l := _build_bone_wing("WingL", 1.0, bone_mat, membrane_mat)
	wing_l.position = Vector3(0.07, 0.02, 0.0)
	wing_mount.add_child(wing_l)
	var wing_r := _build_bone_wing("WingR", -1.0, bone_mat, membrane_mat)
	wing_r.position = Vector3(-0.07, 0.02, 0.0)
	wing_mount.add_child(wing_r)

	# FLYING SWORD MOUNT: parented to visual_root near y = 0.06
	var sword_mount := _build_flying_sword()
	sword_mount.position = Vector3(0.0, 0.06, 0.0)
	sword_mount.visible = false
	visual_root.add_child(sword_mount)

	return {
		"visual_root": visual_root,
		"shadow": shadow,
		"hips": hips,
		"torso": torso,
		"head": head,
		"hair_tail": hair_tail,
		"arm_l": arm_l,
		"forearm_l": forearm_l,
		"arm_r": arm_r,
		"forearm_r": forearm_r,
		"leg_l": leg_l,
		"shin_l": shin_l,
		"leg_r": leg_r,
		"shin_r": shin_r,
		"wing_mount": wing_mount,
		"wing_l": wing_l,
		"wing_r": wing_r,
		"sword_mount": sword_mount
	}

static func _build_bone_wing(wing_name: String, side_sign: float, bone_mat: Material, membrane_mat: Material) -> Node3D:
	var wing := Node3D.new()
	wing.name = wing_name
	# Primary inner spar angling up & outward
	_add_mesh(wing, "InnerSpar", _box(Vector3(0.54, 0.055, 0.055)), bone_mat, Vector3(side_sign * 0.26, 0.14, -0.06), Vector3(0.0, -side_sign * 0.18, side_sign * 0.45))
	# Wing elbow claw crest
	_add_mesh(wing, "JointSpike", _cyl(0.008, 0.032, 0.16, 8), bone_mat, Vector3(side_sign * 0.50, 0.29, -0.10), Vector3(0.0, 0.0, -side_sign * 0.25))
	# Outer leading spar sweeping out and slightly back
	_add_mesh(wing, "OuterSpar", _box(Vector3(0.68, 0.046, 0.046)), bone_mat, Vector3(side_sign * 0.78, 0.20, -0.16), Vector3(0.0, -side_sign * 0.22, -side_sign * 0.18))
	# Radiating bone finger spars
	_add_mesh(wing, "FingerSpar1", _box(Vector3(0.56, 0.030, 0.030)), bone_mat, Vector3(side_sign * 0.68, -0.03, -0.15), Vector3(0.0, -side_sign * 0.15, -side_sign * 0.62))
	_add_mesh(wing, "FingerSpar2", _box(Vector3(0.52, 0.028, 0.028)), bone_mat, Vector3(side_sign * 0.46, -0.12, -0.13), Vector3(0.0, -side_sign * 0.10, -side_sign * 1.05))
	_add_mesh(wing, "FingerSpar3", _box(Vector3(0.42, 0.024, 0.024)), bone_mat, Vector3(side_sign * 0.22, -0.14, -0.10), Vector3(0.0, -side_sign * 0.05, -side_sign * 1.38))
	# Translucent parchment-white wing membranes
	_add_mesh(wing, "MembraneInner", _box(Vector3(0.46, 0.34, 0.010)), membrane_mat, Vector3(side_sign * 0.24, -0.02, -0.08), Vector3(0.0, -side_sign * 0.14, side_sign * 0.18), false)
	_add_mesh(wing, "MembraneMid", _box(Vector3(0.48, 0.42, 0.010)), membrane_mat, Vector3(side_sign * 0.56, 0.02, -0.14), Vector3(0.0, -side_sign * 0.18, -side_sign * 0.22), false)
	_add_mesh(wing, "MembraneOuter", _box(Vector3(0.44, 0.28, 0.010)), membrane_mat, Vector3(side_sign * 0.84, 0.05, -0.18), Vector3(0.0, -side_sign * 0.22, -side_sign * 0.34), false)
	return wing

static func _build_flying_sword() -> Node3D:
	var sword := Node3D.new()
	sword.name = "SwordMount"
	var blade_mat := _make_mat(Color(0.76, 0.94, 1.0), 0.18, 0.78, Color(0.28, 0.86, 1.0), 1.15)
	var guard_mat := _make_mat(Color(0.74, 0.62, 0.32), 0.30, 0.82, Color(0.20, 0.55, 0.72), 0.35)
	var hilt_mat := _make_mat(Color(0.14, 0.24, 0.30), 0.50, 0.35)
	var gem_mat := _make_mat(Color(0.45, 0.96, 1.0), 0.12, 0.20, Color(0.35, 0.92, 1.0), 1.65)
	# Sleek blade aligned along +Z under player's boots
	_add_mesh(sword, "BladeCore", _box(Vector3(0.22, 0.036, 1.48)), blade_mat, Vector3(0.0, 0.0, 0.24))
	_add_mesh(sword, "BladeSpine", _box(Vector3(0.08, 0.052, 1.42)), guard_mat, Vector3(0.0, 0.0, 0.20))
	_add_mesh(sword, "BladeTip", _cyl(0.005, 0.115, 0.36, 4), blade_mat, Vector3(0.0, 0.0, 1.15), Vector3(PI * 0.5, PI * 0.25, 0.0))
	_add_mesh(sword, "Crossguard", _box(Vector3(0.42, 0.055, 0.095)), guard_mat, Vector3(0.0, 0.0, -0.52))
	_add_mesh(sword, "Hilt", _cyl(0.036, 0.042, 0.32, 10), hilt_mat, Vector3(0.0, 0.0, -0.72), Vector3(PI * 0.5, 0.0, 0.0))
	_add_mesh(sword, "PommelGem", _sphere(0.056, 0.112, 10), gem_mat, Vector3(0.0, 0.0, -0.90))
	return sword

static func build_wolf_rig(variant: String = "wolf", scale_val: float = 1.0) -> Dictionary:
	var coat_col: Color = Color(0.36, 0.38, 0.42)
	var ruff_col: Color = Color(0.56, 0.57, 0.60)
	var eye_col: Color = Color(0.95, 0.68, 0.22)
	var eye_emit: float = 0.75
	if variant == "wolf_crazy":
		coat_col = Color(0.28, 0.18, 0.22)
		ruff_col = Color(0.46, 0.22, 0.24)
		eye_col = Color(1.0, 0.22, 0.16)
		eye_emit = 1.45
	elif variant == "wolf_king":
		coat_col = Color(0.22, 0.20, 0.32)
		ruff_col = Color(0.72, 0.68, 0.84)
		eye_col = Color(0.96, 0.30, 0.58)
		eye_emit = 1.85

	var coat_mat := _make_mat(coat_col, 0.78, 0.04)
	var ruff_mat := _make_mat(ruff_col, 0.72, 0.06)
	var dark_mat := _make_mat(Color(0.10, 0.10, 0.12), 0.60, 0.10)
	var eye_mat := _make_mat(eye_col, 0.20, 0.10, eye_col, eye_emit)

	var visual_root := Node3D.new()
	visual_root.name = "VisualRoot"
	visual_root.scale = Vector3.ONE * scale_val

	var shadow := _build_shadow_disc(0.58, 0.76, 0.36)
	visual_root.add_child(shadow)

	var body := Node3D.new()
	body.name = "Body"
	body.position = Vector3(0.0, 0.56, 0.0)
	visual_root.add_child(body)

	var torso_mesh := _add_mesh(body, "TorsoMesh", _cap(0.22, 0.86, 12), coat_mat, Vector3(0.0, 0.0, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
	torso_mesh.scale = Vector3(0.94, 1.0, 1.05)
	_add_mesh(body, "ChestRuff", _sphere(0.24, 0.44, 12), ruff_mat, Vector3(0.0, 0.03, 0.25))
	if variant in ["wolf_crazy", "wolf_king"]:
		for i in range(4):
			_add_mesh(body, "ManeSpike%d" % i, _cyl(0.008, 0.055, 0.20, 6), ruff_mat, Vector3(0.0, 0.23, 0.24 - float(i) * 0.15), Vector3(-0.35, 0.0, 0.0))

	# Head + Snout + Ears + Eyes
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, 0.14, 0.45)
	body.add_child(head)

	_add_mesh(head, "Skull", _sphere(0.165, 0.29, 12), coat_mat, Vector3(0.0, 0.04, 0.08))
	_add_mesh(head, "Snout", _box(Vector3(0.13, 0.10, 0.24)), ruff_mat, Vector3(0.0, 0.0, 0.25))
	_add_mesh(head, "Nose", _sphere(0.036, 0.06, 8), dark_mat, Vector3(0.0, 0.025, 0.37))
	_add_mesh(head, "EyeL", _sphere(0.024, 0.048, 8), eye_mat, Vector3(0.075, 0.078, 0.20))
	_add_mesh(head, "EyeR", _sphere(0.024, 0.048, 8), eye_mat, Vector3(-0.075, 0.078, 0.20))
	_add_mesh(head, "EarL", _cyl(0.008, 0.052, 0.16, 6), coat_mat, Vector3(0.09, 0.20, 0.05), Vector3(0.12, 0.0, -0.18))
	_add_mesh(head, "EarR", _cyl(0.008, 0.052, 0.16, 6), coat_mat, Vector3(-0.09, 0.20, 0.05), Vector3(0.12, 0.0, 0.18))

	# Tail
	var tail := Node3D.new()
	tail.name = "Tail"
	tail.position = Vector3(0.0, 0.08, -0.43)
	body.add_child(tail)
	_add_mesh(tail, "TailBrush", _cap(0.065, 0.44, 8), ruff_mat, Vector3(0.0, -0.06, -0.20), Vector3(1.12, 0.0, 0.0))

	# 4 articulated legs with paw joints (bottom touches y = 0.0)
	var leg_fl := _build_quadruped_leg("LegFL", Vector3(0.15, -0.06, 0.31), 0.058, 0.26, 0.22, coat_mat, dark_mat)
	var leg_fr := _build_quadruped_leg("LegFR", Vector3(-0.15, -0.06, 0.31), 0.058, 0.26, 0.22, coat_mat, dark_mat)
	var leg_bl := _build_quadruped_leg("LegBL", Vector3(0.15, -0.06, -0.31), 0.064, 0.26, 0.22, coat_mat, dark_mat)
	var leg_br := _build_quadruped_leg("LegBR", Vector3(-0.15, -0.06, -0.31), 0.064, 0.26, 0.22, coat_mat, dark_mat)
	body.add_child(leg_fl)
	body.add_child(leg_fr)
	body.add_child(leg_bl)
	body.add_child(leg_br)

	return {
		"visual_root": visual_root,
		"shadow": shadow,
		"body": body,
		"head": head,
		"tail": tail,
		"leg_fl": leg_fl,
		"paw_fl": leg_fl.get_node("Paw"),
		"leg_fr": leg_fr,
		"paw_fr": leg_fr.get_node("Paw"),
		"leg_bl": leg_bl,
		"paw_bl": leg_bl.get_node("Paw"),
		"leg_br": leg_br,
		"paw_br": leg_br.get_node("Paw")
	}

static func build_boar_rig(is_boss: bool = false, scale_val: float = 1.0) -> Dictionary:
	var hide_col: Color = Color(0.29, 0.20, 0.18) if is_boss else Color(0.37, 0.25, 0.18)
	var ridge_col: Color = Color(0.18, 0.17, 0.20) if is_boss else Color(0.22, 0.15, 0.12)
	var tusk_col: Color = Color(0.95, 0.90, 0.76)
	var eye_col: Color = Color(1.0, 0.26, 0.14) if is_boss else Color(0.95, 0.65, 0.20)

	var hide_mat := _make_mat(hide_col, 0.80, 0.12 if is_boss else 0.04)
	var ridge_mat := _make_mat(ridge_col, 0.56, 0.32 if is_boss else 0.08)
	var snout_mat := _make_mat(Color(0.56, 0.36, 0.34), 0.68, 0.02)
	var tusk_mat := _make_mat(tusk_col, 0.32, 0.14, Color(0.95, 0.85, 0.65), 0.18 if is_boss else 0.0)
	var hoof_mat := _make_mat(Color(0.10, 0.09, 0.09), 0.48, 0.15)
	var eye_mat := _make_mat(eye_col, 0.20, 0.10, eye_col, 1.75 if is_boss else 0.65)

	var visual_root := Node3D.new()
	visual_root.name = "VisualRoot"
	visual_root.scale = Vector3.ONE * scale_val

	var shadow := _build_shadow_disc(0.66, 0.82, 0.38)
	visual_root.add_child(shadow)

	var body := Node3D.new()
	body.name = "Body"
	body.position = Vector3(0.0, 0.52, 0.0)
	visual_root.add_child(body)

	var barrel := _add_mesh(body, "BoarBarrel", _cap(0.30, 0.92, 12), hide_mat, Vector3(0.0, 0.02, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
	barrel.scale = Vector3(1.02, 1.0, 1.08)
	_add_mesh(body, "BristleRidge", _box(Vector3(0.12, 0.16, 0.72)), ridge_mat, Vector3(0.0, 0.30, 0.02))
	if is_boss:
		_add_mesh(body, "IronShoulderPlate", _cyl(0.33, 0.34, 0.34, 10), ridge_mat, Vector3(0.0, 0.04, 0.20), Vector3(PI * 0.5, 0.0, 0.0))

	# Boar Head + Flat Snout + Curved Ivory Tusks
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, -0.02, 0.44)
	body.add_child(head)

	_add_mesh(head, "BoarSkull", _box(Vector3(0.36, 0.32, 0.34)), hide_mat, Vector3(0.0, 0.02, 0.08))
	_add_mesh(head, "SnoutBridge", _cyl(0.095, 0.145, 0.22, 10), hide_mat, Vector3(0.0, -0.04, 0.27), Vector3(PI * 0.5, 0.0, 0.0))
	_add_mesh(head, "SnoutDisc", _cyl(0.095, 0.095, 0.045, 10), snout_mat, Vector3(0.0, -0.04, 0.38), Vector3(PI * 0.5, 0.0, 0.0))
	_add_mesh(head, "EyeL", _sphere(0.026, 0.052, 8), eye_mat, Vector3(0.135, 0.08, 0.22))
	_add_mesh(head, "EyeR", _sphere(0.026, 0.052, 8), eye_mat, Vector3(-0.135, 0.08, 0.22))
	_add_mesh(head, "EarL", _box(Vector3(0.08, 0.12, 0.05)), ridge_mat, Vector3(0.16, 0.19, 0.05), Vector3(0.15, 0.0, -0.35))
	_add_mesh(head, "EarR", _box(Vector3(0.08, 0.12, 0.05)), ridge_mat, Vector3(-0.16, 0.19, 0.05), Vector3(0.15, 0.0, 0.35))
	# Curved Ivory Tusks
	var tusk_len: float = 0.28 if is_boss else 0.20
	_add_mesh(head, "TuskBaseL", _cyl(0.020, 0.032, tusk_len, 8), tusk_mat, Vector3(0.12, -0.08, 0.27), Vector3(0.85, 0.0, -0.45))
	_add_mesh(head, "TuskTipL", _cyl(0.006, 0.020, tusk_len * 0.65, 8), tusk_mat, Vector3(0.18, 0.02, 0.35), Vector3(0.25, 0.0, -0.25))
	_add_mesh(head, "TuskBaseR", _cyl(0.020, 0.032, tusk_len, 8), tusk_mat, Vector3(-0.12, -0.08, 0.27), Vector3(0.85, 0.0, 0.45))
	_add_mesh(head, "TuskTipR", _cyl(0.006, 0.020, tusk_len * 0.65, 8), tusk_mat, Vector3(-0.18, 0.02, 0.35), Vector3(0.25, 0.0, 0.25))

	var tail := Node3D.new()
	tail.name = "Tail"
	tail.position = Vector3(0.0, 0.06, -0.46)
	body.add_child(tail)
	_add_mesh(tail, "BoarTail", _cyl(0.018, 0.028, 0.22, 6), ridge_mat, Vector3(0.0, -0.07, -0.08), Vector3(0.85, 0.0, 0.0))

	# 4 sturdy articulated legs (0.52 - 0.08 - 0.22 - 0.20 - 0.02 = 0.0)
	var leg_fl := _build_quadruped_leg("LegFL", Vector3(0.19, -0.08, 0.29), 0.074, 0.22, 0.20, hide_mat, hoof_mat)
	var leg_fr := _build_quadruped_leg("LegFR", Vector3(-0.19, -0.08, 0.29), 0.074, 0.22, 0.20, hide_mat, hoof_mat)
	var leg_bl := _build_quadruped_leg("LegBL", Vector3(0.19, -0.08, -0.29), 0.080, 0.22, 0.20, hide_mat, hoof_mat)
	var leg_br := _build_quadruped_leg("LegBR", Vector3(-0.19, -0.08, -0.29), 0.080, 0.22, 0.20, hide_mat, hoof_mat)
	body.add_child(leg_fl)
	body.add_child(leg_fr)
	body.add_child(leg_bl)
	body.add_child(leg_br)

	return {
		"visual_root": visual_root,
		"shadow": shadow,
		"body": body,
		"head": head,
		"tail": tail,
		"leg_fl": leg_fl,
		"paw_fl": leg_fl.get_node("Paw"),
		"leg_fr": leg_fr,
		"paw_fr": leg_fr.get_node("Paw"),
		"leg_bl": leg_bl,
		"paw_bl": leg_bl.get_node("Paw"),
		"leg_br": leg_br,
		"paw_br": leg_br.get_node("Paw")
	}

static func _build_quadruped_leg(leg_name: String, pos: Vector3, radius: float, upper_len: float, lower_len: float, coat_mat: Material, foot_mat: Material) -> Node3D:
	var leg := Node3D.new()
	leg.name = leg_name
	leg.position = pos
	_add_mesh(leg, "UpperLeg", _cyl(radius, radius * 0.85, upper_len, 8), coat_mat, Vector3(0.0, -upper_len * 0.5, 0.0))
	var paw := Node3D.new()
	paw.name = "Paw"
	paw.position = Vector3(0.0, -upper_len, 0.0)
	leg.add_child(paw)
	_add_mesh(paw, "LowerLeg", _cyl(radius * 0.80, radius * 0.68, lower_len, 8), coat_mat, Vector3(0.0, -lower_len * 0.5, 0.0))
	_add_mesh(paw, "FootPad", _box(Vector3(radius * 1.9, 0.06, radius * 2.5)), foot_mat, Vector3(0.0, -lower_len, radius * 0.35))
	return leg
