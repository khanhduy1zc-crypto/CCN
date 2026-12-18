extends RefCounted
class_name RigBuilder3D

const Shapes := preload("res://actors3d/rig_shapes.gd")
static var _contact_gradient: GradientTexture2D

# Procedural articulated 3D rig builder for humanoids, bone wings, flying swords, wolves, and boars.

static func _make_mat(color: Color, roughness: float = 0.64, metallic: float = 0.05, emission: Color = Color.BLACK, emission_energy: float = 0.0, alpha: float = 1.0, double_sided: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.roughness = roughness
	mat.metallic = metallic
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
	elif alpha >= 0.999:
		mat.rim_enabled = true
		mat.rim = 0.28
		mat.rim_tint = 0.35
	if alpha < 0.999:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if double_sided:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

static func _add_mesh(parent: Node3D, node_name: String, mesh: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, cast_shadow: bool = true, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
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

static func _torus(inner_r: float, outer_r: float, rings: int = 14, segs: int = 8) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner_r
	m.outer_radius = outer_r
	m.rings = rings
	m.ring_segments = segs
	return m

static func _build_shadow_disc(radius_x: float, radius_z: float, alpha: float = 0.34) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.02, 0.03, 0.03, alpha)
	mat.roughness = 1.0
	var disc := MeshInstance3D.new()
	disc.name = "GroundShadow"
	if _contact_gradient == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.34, 0.68, 1.0])
		gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.88), Color(1, 1, 1, 0.36), Color(1, 1, 1, 0)])
		_contact_gradient = GradientTexture2D.new()
		_contact_gradient.width = 64
		_contact_gradient.height = 64
		_contact_gradient.gradient = gradient
		_contact_gradient.fill = GradientTexture2D.FILL_RADIAL
		_contact_gradient.fill_from = Vector2(0.5, 0.5)
		_contact_gradient.fill_to = Vector2(1.0, 0.5)
	mat.albedo_texture = _contact_gradient
	disc.mesh = PlaneMesh.new()
	disc.material_override = mat
	disc.scale = Vector3(radius_x, 1.0, radius_z)
	disc.position = Vector3(0.0, 0.03, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return disc

static func build_humanoid_rig(palette: Dictionary = {}) -> Dictionary:
	var robe_col: Color = palette.get("robe", Color("203754"))
	if robe_col.get_luminance() < 0.14:
		robe_col = robe_col.lightened(0.08)
	var trim_col: Color = palette.get("robe_trim", Color("48c6ae"))
	var sash_col: Color = palette.get("sash", Color("922f38"))
	var trouser_col: Color = palette.get("trousers", Color(0.11, 0.13, 0.16))
	var boot_col: Color = palette.get("boots", Color(0.09, 0.09, 0.11))
	var skin_col: Color = palette.get("skin", Color(0.92, 0.80, 0.70))
	var hair_col: Color = palette.get("hair", Color(0.09, 0.09, 0.12))
	var pin_col: Color = palette.get("hair_pin", Color(0.42, 0.88, 0.76))
	var eye_col: Color = palette.get("eye", Color(0.10, 0.14, 0.20))
	var under_col: Color = palette.get("under_tunic", Color(0.92, 0.95, 0.91))
	var prop_role: String = str(palette.get("prop_role", "hero")).to_lower()

	var robe_mat := _make_mat(robe_col, 0.62, 0.04)
	robe_mat.rim = 0.36
	var robe_dark_mat := _make_mat(robe_col.darkened(0.10), 0.68, 0.03)
	robe_dark_mat.rim = 0.36
	var under_mat := _make_mat(under_col, 0.56, 0.02)
	var trim_mat := _make_mat(trim_col, 0.46, 0.16)
	var sash_mat := _make_mat(sash_col, 0.50, 0.10)
	var gold_mat := _make_mat(Color(0.82, 0.68, 0.30), 0.28, 0.74)
	var jade_mat := _make_mat(Color(0.26, 0.78, 0.64), 0.24, 0.16, Color(0.16, 0.62, 0.50), 0.22)
	var trouser_mat := _make_mat(trouser_col, 0.78, 0.02)
	var boot_mat := _make_mat(boot_col, 0.48, 0.16)
	var wrap_mat := _make_mat(trouser_col.lightened(0.20), 0.74, 0.04)
	var bracer_mat := _make_mat(boot_col.lightened(0.10), 0.42, 0.32)
	var skin_mat := _make_mat(skin_col, 0.62, 0.02)
	var hair_mat := _make_mat(hair_col, 0.76, 0.03)
	var pin_mat := _make_mat(pin_col, 0.24, 0.46, pin_col, 0.35)
	var sclera_mat := _make_mat(Color(0.95, 0.96, 0.97), 0.28, 0.02)
	var iris_mat := _make_mat(eye_col, 0.20, 0.08)
	var pupil_mat := _make_mat(Color(0.02, 0.02, 0.03), 0.12, 0.10)
	var glint_mat := _make_mat(Color(1.0, 1.0, 1.0), 0.10, 0.0, Color.WHITE, 0.95)

	var visual_root := Node3D.new()
	visual_root.name = "VisualRoot"

	var shadow := _build_shadow_disc(0.45, 0.45, 0.34)
	visual_root.add_child(shadow)

	# Hips root (~0.82m above ground so feet touch y = 0.0)
	var hips := Node3D.new()
	hips.name = "Hips"
	hips.position = Vector3(0.0, 0.82, 0.0)
	visual_root.add_child(hips)

	var silk := _make_mat(Color.WHITE, 0.72, 0.0, Color.BLACK, 0.0, 1.0, true)
	silk.vertex_color_use_as_albedo = true
	silk.vertex_color_is_srgb = true
	var panels: Array[MeshInstance3D] = []
	var length := 0.65 if prop_role in ["elder", "hero", "cultivator"] else 0.51
	_add_mesh(hips, "RobePelvisWrap", _cyl(0.205, 0.220, 0.14, 14), robe_dark_mat, Vector3(0.0, 0.015, 0.0), Vector3.ZERO, true, Vector3(1.08, 1.0, 0.85))
	for side: float in [1.0, -1.0]:
		for front: bool in [true, false]:
			var panel := Shapes.silk_panel(side, front, robe_col, trim_col, length)
			var label := ("Front" if front else "Back") + ("L" if side > 0.0 else "R")
			panels.append(_add_mesh(hips, "RobeTail" + label, panel, silk))

	# Layered Waist Sash + Gold/Jade Belt Buckle + Ngoc Bai Token + Twin Silk Sash Ribbons
	_add_mesh(hips, "WaistSash", _cyl(0.218, 0.224, 0.105, 14), sash_mat, Vector3(0.0, 0.085, 0.0), Vector3.ZERO, true, Vector3(1.08, 1.0, 0.86))
	_add_mesh(hips, "WaistSashTrim", _cyl(0.222, 0.222, 0.022, 14), trim_mat, Vector3(0.0, 0.125, 0.0), Vector3.ZERO, true, Vector3(1.09, 1.0, 0.87))
	_add_mesh(hips, "BeltBuckle", _box(Vector3(0.092, 0.072, 0.040)), gold_mat, Vector3(0.0, 0.085, 0.194))
	_add_mesh(hips, "BeltBuckleJade", _cyl(0.022, 0.022, 0.018, 8), jade_mat, Vector3(0.0, 0.085, 0.214), Vector3(PI * 0.5, 0.0, 0.0))

	# Follow the front panels so waist ornaments stay outside the moving silk.
	var left_panel := panels[0]
	var right_panel := panels[2]
	var pendant_mat := jade_mat
	if prop_role == "hero":
		pendant_mat = _make_mat(Color(0.32, 0.88, 0.74), 0.18, 0.20, Color(0.26, 0.86, 0.72), 0.55)
	_add_mesh(left_panel, "NgocBaiCord", _cyl(0.008, 0.008, 0.065, 6), sash_mat, Vector3(0.085, 0.040, 0.196))
	_add_mesh(left_panel, "NgocBaiDisc", _cyl(0.038, 0.038, 0.016, 8), pendant_mat, Vector3(0.085, -0.012, 0.200), Vector3(PI * 0.5, 0.0, 0.0))
	_add_mesh(left_panel, "NgocBaiRim", _torus(0.034, 0.044, 10, 6), gold_mat, Vector3(0.085, -0.012, 0.200), Vector3(PI * 0.5, 0.0, 0.0))
	_add_mesh(left_panel, "NgocBaiTassel", _cyl(0.007, 0.020, 0.085, 8), sash_mat, Vector3(0.085, -0.085, 0.204))

	# Twin Flowing Side Silk Sash Ribbons
	_add_mesh(left_panel, "SashRibbonL", _box(Vector3(0.022, 0.24, 0.068)), sash_mat, Vector3(0.228, -0.045, 0.075), Vector3(0.06, -0.15, 0.18))
	_add_mesh(left_panel, "SashRibbonLTip", _box(Vector3(0.018, 0.19, 0.056)), trim_mat, Vector3(0.262, -0.235, 0.055), Vector3(0.14, -0.18, 0.24))
	_add_mesh(right_panel, "SashRibbonR", _box(Vector3(0.022, 0.24, 0.068)), sash_mat, Vector3(-0.228, -0.045, 0.075), Vector3(0.06, 0.15, -0.18))
	_add_mesh(right_panel, "SashRibbonRTip", _box(Vector3(0.018, 0.19, 0.056)), trim_mat, Vector3(-0.262, -0.235, 0.055), Vector3(0.14, 0.18, -0.24))

	# Torso with layered white/jade under-tunic collar & diagonal V-wrap lapels
	var torso := Node3D.new()
	torso.name = "Torso"
	torso.position = Vector3(0.0, 0.10, 0.0)
	hips.add_child(torso)

	var tunic := Shapes.loft([
		Vector4(0.465, 0.09, 0.085, 0.0), Vector4(0.425, 0.238, 0.151, 0.0),
		Vector4(0.36, 0.246, 0.172, 0.0), Vector4(0.25, 0.223, 0.17, 0.0),
		Vector4(0.08, 0.203, 0.155, 0.0), Vector4(0.01, 0.221, 0.177, 0.0)
	], 18)
	_add_mesh(torso, "ChestRobe", tunic, robe_mat)
	_add_mesh(torso, "StandingCollar", _cyl(0.102, 0.139, 0.09), trim_mat, Vector3(0, 0.45, 0))
	# Follow the neckline down to the sash with overlapping silk lapels.
	var lining := Shapes.loft([
		Vector4(0.47, 0.108, 0.046, 0.071), Vector4(0.421, 0.109, 0.031, 0.139),
		Vector4(0.36, 0.084, 0.026, 0.162), Vector4(0.24, 0.002, 0.012, 0.177)
	])
	_add_mesh(torso, "UnderTunic", lining, under_mat)
	for side: float in [-1.0, 1.0]:
		var lapel := Shapes.loft([
			Vector4(0.459, 0.032, 0.024, 0.068), Vector4(0.418, 0.042, 0.023, 0.14),
			Vector4(0.351, 0.039, 0.019, 0.18), Vector4(0.239, 0.038, 0.018, 0.193 + side * 0.01),
			Vector4(0.137, 0.037, 0.017, 0.157), Vector4(0.01, 0.024, 0.012, 0.061)
		], 10, [side * 0.116, side * 0.103, side * 0.072, 0.0, -side * 0.093, -side * 0.184])
		_add_mesh(torso, "Lapel", lapel, trim_mat)
		_add_mesh(torso, "Shoulder", _sphere(0.098, 0.134, 10), robe_mat, Vector3(side * 0.231, 0.376, 0.0))
	var piping := Shapes.loft([
		Vector4(0.445, 0.006, 0.006, 0.099), Vector4(0.418, 0.007, 0.007, 0.156),
		Vector4(0.351, 0.007, 0.007, 0.195), Vector4(0.239, 0.007, 0.007, 0.219),
		Vector4(0.137, 0.007, 0.007, 0.171), Vector4(0.01, 0.005, 0.005, 0.074)
	], 6, [0.128, 0.121, 0.09, 0.018, -0.075, -0.166])
	_add_mesh(torso, "LapelPiping", piping, gold_mat)
	_add_mesh(torso, "LapelTie", _sphere(0.016, 0.032, 8), sash_mat, Vector3(-0.039, 0.207, 0.208))

	# Sculpted Head + Ears + Nose Bridge + Detailed Eyes + Layered Hair & Crown
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, 0.47, 0.0)
	torso.add_child(head)

	_add_mesh(head, "Neck", _cyl(0.062, 0.076, 0.11, 10), skin_mat, Vector3(0.0, 0.02, 0.0))
	_add_mesh(head, "Cranium", _sphere(0.145, 0.29, 16), skin_mat, Vector3(0.0, 0.165, 0.01), Vector3.ZERO, true, Vector3(0.94, 1.04, 0.98))
	_add_mesh(head, "Jawline", _sphere(0.092, 0.135, 10), skin_mat, Vector3(0.0, 0.105, 0.042), Vector3.ZERO, true, Vector3(0.92, 0.85, 0.94))
	_add_mesh(head, "EarL", _sphere(0.032, 0.068, 8), skin_mat, Vector3(0.136, 0.165, 0.004), Vector3(0.0, 0.15, -0.10), true, Vector3(0.42, 1.0, 0.72))
	_add_mesh(head, "EarR", _sphere(0.032, 0.068, 8), skin_mat, Vector3(-0.136, 0.165, 0.004), Vector3(0.0, -0.15, 0.10), true, Vector3(0.42, 1.0, 0.72))
	_add_mesh(head, "NoseBridge", _box(Vector3(0.020, 0.052, 0.026)), skin_mat, Vector3(0.0, 0.160, 0.142), Vector3(-0.18, 0.0, 0.0))
	_add_mesh(head, "NoseTip", _sphere(0.014, 0.024, 8), skin_mat, Vector3(0.0, 0.138, 0.152))

	for side_i in [1.0, -1.0]:
		var s_tag: String = "L" if side_i > 0.0 else "R"
		_add_mesh(head, "EyeSclera" + s_tag, _sphere(0.022, 0.036, 10), sclera_mat, Vector3(side_i * 0.050, 0.172, 0.130), Vector3.ZERO, false, Vector3(1.15, 0.80, 0.55))
		_add_mesh(head, "EyeIris" + s_tag, _sphere(0.014, 0.028, 10), iris_mat, Vector3(side_i * 0.050, 0.172, 0.138), Vector3.ZERO, false, Vector3(1.0, 1.0, 0.50))
		_add_mesh(head, "EyePupil" + s_tag, _sphere(0.008, 0.016, 8), pupil_mat, Vector3(side_i * 0.050, 0.172, 0.142), Vector3.ZERO, false, Vector3(1.0, 1.0, 0.45))
		_add_mesh(head, "EyeGlint" + s_tag, _sphere(0.0042, 0.0084, 6), glint_mat, Vector3(side_i * 0.055, 0.178, 0.145), Vector3.ZERO, false)
		_add_mesh(head, "Brow" + s_tag, _box(Vector3(0.048, 0.011, 0.016)), hair_mat, Vector3(side_i * 0.050, 0.200, 0.136), Vector3(0.0, 0.0, -side_i * 0.12))

	# Fuller layered crown hair, swept side bangs, ornate topknot crown ring, and multi-tier tapering ponytail
	var crown := Shapes.loft([
		Vector4(0.337, 0.046, 0.062, -0.029), Vector4(0.307, 0.114, 0.127, -0.019),
		Vector4(0.277, 0.14, 0.161, -0.012), Vector4(0.231, 0.157, 0.167, -0.013),
		Vector4(0.19, 0.155, 0.12, -0.061), Vector4(0.098, 0.132, 0.086, -0.077),
		Vector4(0.048, 0.085, 0.045, -0.086)
	], 20)
	_add_mesh(head, "HairCap", crown, hair_mat)
	for side: float in [1.0, -1.0]:
		var lock := Shapes.loft([
			Vector4(0.292, 0.033, 0.025, 0.097), Vector4(0.250, 0.045, 0.027, 0.12),
			Vector4(0.202, 0.028, 0.022, 0.107), Vector4(0.128, 0.017, 0.019, 0.086),
			Vector4(0.033, 0.001, 0.001, 0.10)
		], 8, [side * 0.028, side * 0.068, side * 0.101, side * 0.117, side * 0.105])
		_add_mesh(head, "TempleLock", lock, hair_mat)
	_add_mesh(head, "Mouth", _sphere(0.024, 0.008, 10), _make_mat(Color("985852")), Vector3(0, 0.104, 0.142), Vector3.ZERO, false, Vector3(1, 1, 0.25))
	if prop_role != "herbalist":
		_add_mesh(head, "Topknot", _sphere(0.063, 0.129, 12), hair_mat, Vector3(0.0, 0.348, -0.02))
		_add_mesh(head, "TopknotCrownRing", _cyl(0.068, 0.074, 0.048, 12), gold_mat, Vector3(0.0, 0.334, -0.02))
		_add_mesh(head, "TopknotCrownJade", _torus(0.062, 0.078, 12, 6), jade_mat, Vector3(0.0, 0.346, -0.02))
		_add_mesh(head, "TopknotCrestGem", _sphere(0.016, 0.026, 8), pin_mat, Vector3(0.0, 0.322, 0.052))
		_add_mesh(head, "HairPin", _cyl(0.009, 0.009, 0.23, 8), pin_mat, Vector3(0.0, 0.348, -0.02), Vector3(0.0, 0.0, PI * 0.5))
		_add_mesh(head, "HairPinBeadL", _sphere(0.016, 0.028, 8), gold_mat, Vector3(0.118, 0.348, -0.02))
		_add_mesh(head, "HairPinBeadR", _sphere(0.016, 0.028, 8), gold_mat, Vector3(-0.118, 0.348, -0.02))

	var hair_tail := Node3D.new()
	hair_tail.name = "HairTail"
	if prop_role == "herbalist":
		hair_tail.position = Vector3(0.0, 0.14, -0.11)
		hair_tail.scale = Vector3(0.85, 0.55, 0.85)
	else:
		hair_tail.position = Vector3(0.0, 0.21, -0.12)
	head.add_child(hair_tail)
	for strand in range(-1, 2):
		var x := strand * 0.045
		var lock := Shapes.loft([
			Vector4(0.096, 0.028, 0.018, 0.033), Vector4(-0.04, 0.054, 0.062, -0.045),
			Vector4(-0.22, 0.052, 0.042, -0.114), Vector4(-0.39, 0.039, 0.036, -0.132),
			Vector4(-0.65 + absf(x) * 2.6, 0.001, 0.001, -0.188)
		], 9, [x * 0.34, x * 0.71, x * 1.16, x * 1.22 + 0.02, x * 1.73 - 0.04])
		_add_mesh(hair_tail, "HairStrand", lock, hair_mat)
	# Articulated Arms + Layered Cuffed Sleeves + Forearm Bracers
	var arm_l := Node3D.new()
	arm_l.name = "ArmL"
	arm_l.position = Vector3(0.26, 0.39, 0.0)
	torso.add_child(arm_l)
	_add_mesh(arm_l, "UpperSleeveL", _cyl(0.068, 0.088, 0.25, 10), robe_mat, Vector3(0.0, -0.125, 0.0), Vector3.ZERO, true, Vector3(1.0, 1.0, 1.12))

	var forearm_l := Node3D.new()
	forearm_l.name = "ForearmL"
	forearm_l.position = Vector3(0.0, -0.24, 0.0)
	arm_l.add_child(forearm_l)
	_add_mesh(forearm_l, "SleeveCuffL", _cyl(0.088, 0.068, 0.145, 10), robe_dark_mat, Vector3(0.0, -0.068, 0.0))
	_add_mesh(forearm_l, "SleeveCuffTrimL", _torus(0.064, 0.082, 12, 6), trim_mat, Vector3(0.0, -0.135, 0.0))
	_add_mesh(forearm_l, "BracerL", _cyl(0.054, 0.044, 0.155, 10), bracer_mat, Vector3(0.0, -0.145, 0.0))
	_add_mesh(forearm_l, "BracerRingL", _torus(0.042, 0.054, 10, 6), gold_mat, Vector3(0.0, -0.205, 0.0))
	_add_mesh(forearm_l, "FistL", _sphere(0.048, 0.096, 10), skin_mat, Vector3(0.0, -0.232, 0.0), Vector3.ZERO, true, Vector3(0.86, 1.05, 0.96))

	var arm_r := Node3D.new()
	arm_r.name = "ArmR"
	arm_r.position = Vector3(-0.26, 0.39, 0.0)
	torso.add_child(arm_r)
	_add_mesh(arm_r, "UpperSleeveR", _cyl(0.068, 0.088, 0.25, 10), robe_mat, Vector3(0.0, -0.125, 0.0), Vector3.ZERO, true, Vector3(1.0, 1.0, 1.12))

	var forearm_r := Node3D.new()
	forearm_r.name = "ForearmR"
	forearm_r.position = Vector3(0.0, -0.24, 0.0)
	arm_r.add_child(forearm_r)
	_add_mesh(forearm_r, "SleeveCuffR", _cyl(0.088, 0.068, 0.145, 10), robe_dark_mat, Vector3(0.0, -0.068, 0.0))
	_add_mesh(forearm_r, "SleeveCuffTrimR", _torus(0.064, 0.082, 12, 6), trim_mat, Vector3(0.0, -0.135, 0.0))
	_add_mesh(forearm_r, "BracerR", _cyl(0.054, 0.044, 0.155, 10), bracer_mat, Vector3(0.0, -0.145, 0.0))
	_add_mesh(forearm_r, "BracerRingR", _torus(0.042, 0.054, 10, 6), gold_mat, Vector3(0.0, -0.205, 0.0))
	_add_mesh(forearm_r, "FistR", _sphere(0.048, 0.096, 10), skin_mat, Vector3(0.0, -0.232, 0.0), Vector3.ZERO, true, Vector3(0.86, 1.05, 0.96))

	# Articulated Legs & Sculpted Boots with Ankle Wraps
	var leg_l := Node3D.new()
	leg_l.name = "LegL"
	leg_l.position = Vector3(0.115, -0.04, 0.0)
	hips.add_child(leg_l)
	_add_mesh(leg_l, "ThighL", _cyl(0.080, 0.068, 0.38, 10), trouser_mat, Vector3(0.0, -0.19, 0.0))
	_add_mesh(leg_l, "KneeBandL", _cyl(0.070, 0.066, 0.055, 10), wrap_mat, Vector3(0.0, -0.36, 0.0))

	var shin_l := Node3D.new()
	shin_l.name = "ShinL"
	shin_l.position = Vector3(0.0, -0.38, 0.0)
	leg_l.add_child(shin_l)
	_add_mesh(shin_l, "CalfL", _cyl(0.064, 0.054, 0.18, 10), trouser_mat, Vector3(0.0, -0.09, 0.0))
	_add_mesh(shin_l, "AnkleWrapL", _cyl(0.060, 0.054, 0.16, 10), wrap_mat, Vector3(0.0, -0.22, 0.0))
	_add_mesh(shin_l, "AnkleCordL1", _torus(0.052, 0.062, 10, 6), trim_mat, Vector3(0.0, -0.175, 0.0), Vector3(0.12, 0.0, 0.08))
	_add_mesh(shin_l, "AnkleCordL2", _torus(0.050, 0.060, 10, 6), trim_mat, Vector3(0.0, -0.245, 0.0), Vector3(-0.10, 0.0, -0.08))
	_add_mesh(shin_l, "BootCollarL", _cyl(0.060, 0.058, 0.07, 10), boot_mat, Vector3(0.0, -0.315, 0.005))
	_add_mesh(shin_l, "BootL", _box(Vector3(0.108, 0.075, 0.18)), boot_mat, Vector3(0.0, -0.345, 0.032))
	_add_mesh(shin_l, "BootToeL", _sphere(0.054, 0.078, 10), boot_mat, Vector3(0.0, -0.352, 0.110), Vector3.ZERO, true, Vector3(0.95, 0.72, 1.32))
	_add_mesh(shin_l, "BootSoleL", _box(Vector3(0.114, 0.026, 0.235)), wrap_mat, Vector3(0.0, -0.382, 0.048))

	var leg_r := Node3D.new()
	leg_r.name = "LegR"
	leg_r.position = Vector3(-0.115, -0.04, 0.0)
	hips.add_child(leg_r)
	_add_mesh(leg_r, "ThighR", _cyl(0.080, 0.068, 0.38, 10), trouser_mat, Vector3(0.0, -0.19, 0.0))
	_add_mesh(leg_r, "KneeBandR", _cyl(0.070, 0.066, 0.055, 10), wrap_mat, Vector3(0.0, -0.36, 0.0))

	var shin_r := Node3D.new()
	shin_r.name = "ShinR"
	shin_r.position = Vector3(0.0, -0.38, 0.0)
	leg_r.add_child(shin_r)
	_add_mesh(shin_r, "CalfR", _cyl(0.064, 0.054, 0.18, 10), trouser_mat, Vector3(0.0, -0.09, 0.0))
	_add_mesh(shin_r, "AnkleWrapR", _cyl(0.060, 0.054, 0.16, 10), wrap_mat, Vector3(0.0, -0.22, 0.0))
	_add_mesh(shin_r, "AnkleCordR1", _torus(0.052, 0.062, 10, 6), trim_mat, Vector3(0.0, -0.175, 0.0), Vector3(0.12, 0.0, -0.08))
	_add_mesh(shin_r, "AnkleCordR2", _torus(0.050, 0.060, 10, 6), trim_mat, Vector3(0.0, -0.245, 0.0), Vector3(-0.10, 0.0, 0.08))
	_add_mesh(shin_r, "BootCollarR", _cyl(0.060, 0.058, 0.07, 10), boot_mat, Vector3(0.0, -0.315, 0.005))
	_add_mesh(shin_r, "BootR", _box(Vector3(0.108, 0.075, 0.18)), boot_mat, Vector3(0.0, -0.345, 0.032))
	_add_mesh(shin_r, "BootToeR", _sphere(0.054, 0.078, 10), boot_mat, Vector3(0.0, -0.352, 0.110), Vector3.ZERO, true, Vector3(0.95, 0.72, 1.32))
	_add_mesh(shin_r, "BootSoleR", _box(Vector3(0.114, 0.026, 0.235)), wrap_mat, Vector3(0.0, -0.382, 0.048))

	# Role-specific 3D props
	_attach_humanoid_role_props(prop_role, torso, hips, head, forearm_r, forearm_l, trim_mat, sash_mat, jade_mat, gold_mat, hair_mat)

	# CRITICAL WING MOUNT: parented directly to torso at (0.0, 0.24, -0.24)
	var wing_mount := Node3D.new()
	wing_mount.name = "WingMount"
	wing_mount.position = Vector3(0.0, 0.24, -0.24)
	wing_mount.visible = false
	torso.add_child(wing_mount)

	var bone_mat := _make_mat(Color(0.92, 0.90, 0.84), 0.38, 0.14, Color(0.80, 0.90, 0.94), 0.20)
	var membrane_mat := _make_mat(Color(0.94, 0.96, 0.92), 0.48, 0.04, Color(0.68, 0.90, 0.96), 0.24, 0.72, true)
	var edge_glow_mat := _make_mat(Color(0.76, 0.96, 1.0), 0.20, 0.18, Color(0.45, 0.92, 1.0), 0.85, 0.88, true)
	var wing_l := _build_bone_wing("WingL", 1.0, bone_mat, membrane_mat, edge_glow_mat)
	wing_l.position = Vector3(0.07, 0.02, 0.0)
	wing_mount.add_child(wing_l)
	var wing_r := _build_bone_wing("WingR", -1.0, bone_mat, membrane_mat, edge_glow_mat)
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
		"panels": panels,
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

static func animate_silk(rig: Dictionary, phase: float) -> void:
	var panels: Array = rig.panels
	for i in 2:
		var leg: Node3D = rig.leg_l if i == 0 else rig.leg_r
		var swing := leg.rotation.x
		var breeze := sin(phase + i * PI) * 0.022
		panels[i * 2].rotation.x = minf(swing * 0.85, 0.0) - 0.02 + breeze
		panels[i * 2 + 1].rotation.x = maxf(swing * 0.78, 0.0) + 0.04 + breeze

static func _attach_humanoid_role_props(prop_role: String, torso: Node3D, hips: Node3D, head: Node3D, forearm_r: Node3D, forearm_l: Node3D, trim_mat: Material, sash_mat: Material, jade_mat: Material, gold_mat: Material, hair_mat: Material) -> void:
	match prop_role:
		"hero":
			var silver_mat := _make_mat(Color(0.58, 0.71, 0.77), 0.41, 0.52)
			var indigo_mat := _make_mat(Color(0.09, 0.14, 0.24), 0.56, 0.16)
			var pauldron := Shapes.loft([
				Vector4(0.084, 0.028, 0.04, 0), Vector4(0.061, 0.09, 0.101, 0),
				Vector4(0.009, 0.115, 0.124, 0), Vector4(-0.028, 0.117, 0.139, 0)
			], 10)
			for side: float in [-1.0, 1.0]:
				var tilt := Vector3(0, 0, -side * 0.31)
				_add_mesh(torso, "HeroShoulderGuard", pauldron, silver_mat, Vector3(side * 0.249, 0.404, 0), tilt)
				_add_mesh(torso, "HeroShoulderRim", _torus(0.106, 0.123, 12, 6), gold_mat, Vector3(side * 0.241, 0.379, 0), tilt, true, Vector3(1, 1, 1.16))
				_add_mesh(torso, "HeroShoulderJade", _sphere(0.028, 0.065, 8), jade_mat, Vector3(side * 0.251, 0.414, 0.123), tilt, false, Vector3(1, 1, 0.54))
			_add_mesh(forearm_l, "HeroIndigoCuffL", _cyl(0.060, 0.052, 0.125, 10), indigo_mat, Vector3(0.0, -0.142, 0.0))
			_add_mesh(forearm_l, "HeroIndigoTrimL", _torus(0.050, 0.062, 10, 6), jade_mat, Vector3(0.0, -0.105, 0.0))
			_add_mesh(forearm_r, "HeroIndigoCuffR", _cyl(0.060, 0.052, 0.125, 10), indigo_mat, Vector3(0.0, -0.142, 0.0))
			_add_mesh(forearm_r, "HeroIndigoTrimR", _torus(0.050, 0.062, 10, 6), jade_mat, Vector3(0.0, -0.105, 0.0))
		"elder":
			var wood_mat := _make_mat(Color(0.38, 0.25, 0.15), 0.78, 0.04)
			var beard := Node3D.new()
			beard.name = "Beard"
			beard.position = Vector3(0.0, 0.095, 0.132)
			head.add_child(beard)
			_add_mesh(beard, "MustacheL", _box(Vector3(0.048, 0.018, 0.020)), hair_mat, Vector3(0.024, 0.018, 0.012), Vector3(0.0, 0.0, -0.30))
			_add_mesh(beard, "MustacheR", _box(Vector3(0.048, 0.018, 0.020)), hair_mat, Vector3(-0.024, 0.018, 0.012), Vector3(0.0, 0.0, 0.30))
			_add_mesh(beard, "BeardMain", _cyl(0.036, 0.012, 0.24, 8), hair_mat, Vector3(0.0, -0.11, 0.006), Vector3(-0.14, 0.0, 0.0), true, Vector3(1.25, 1.0, 0.55))
			var staff := Node3D.new()
			staff.name = "ElderStaff"
			staff.position = Vector3(-0.035, -0.12, 0.055)
			staff.rotation = Vector3(0.18, 0.0, 0.05)
			forearm_r.add_child(staff)
			_add_mesh(staff, "StaffShaft", _cyl(0.020, 0.016, 1.48, 8), wood_mat, Vector3(0.0, 0.18, 0.0))
			_add_mesh(staff, "StaffCrook", _torus(0.045, 0.064, 10, 6), wood_mat, Vector3(0.0, 0.94, 0.03), Vector3(0.0, PI * 0.5, 0.0))
			_add_mesh(staff, "StaffGourd", _sphere(0.038, 0.072, 8), jade_mat, Vector3(0.0, 0.85, 0.07))
		"guard":
			var iron_mat := _make_mat(Color(0.36, 0.39, 0.44), 0.34, 0.82)
			var bronze_mat := _make_mat(Color(0.72, 0.54, 0.24), 0.32, 0.78)
			for side_i in [1.0, -1.0]:
				var s_tag: String = "L" if side_i > 0.0 else "R"
				var pauldron := Node3D.new()
				pauldron.name = "Pauldron" + s_tag
				pauldron.position = Vector3(side_i * 0.255, 0.415, 0.0)
				pauldron.rotation = Vector3(0.0, 0.0, -side_i * 0.32)
				torso.add_child(pauldron)
				_add_mesh(pauldron, "PauldronUpper", _box(Vector3(0.125, 0.045, 0.165)), iron_mat, Vector3.ZERO)
				_add_mesh(pauldron, "PauldronLower", _box(Vector3(0.115, 0.038, 0.148)), bronze_mat, Vector3(side_i * 0.025, -0.042, 0.0))
			_add_mesh(torso, "ChestArmorPlate", _box(Vector3(0.29, 0.29, 0.055)), iron_mat, Vector3(0.0, 0.275, 0.172))
			_add_mesh(torso, "ChestArmorBoss", _cyl(0.048, 0.052, 0.025, 10), bronze_mat, Vector3(0.0, 0.295, 0.202), Vector3(PI * 0.5, 0.0, 0.0))
			var spear := Node3D.new()
			spear.name = "GuardSpear"
			spear.position = Vector3(-0.035, -0.10, 0.045)
			spear.rotation = Vector3(0.22, 0.0, 0.04)
			forearm_r.add_child(spear)
			var pole_mat := _make_mat(Color(0.30, 0.18, 0.12), 0.68, 0.05)
			_add_mesh(spear, "SpearShaft", _cyl(0.018, 0.018, 1.76, 8), pole_mat, Vector3(0.0, 0.28, 0.0))
			_add_mesh(spear, "SpearCollar", _cyl(0.028, 0.024, 0.065, 8), bronze_mat, Vector3(0.0, 1.15, 0.0))
			_add_mesh(spear, "SpearTassel", _cyl(0.012, 0.034, 0.12, 8), sash_mat, Vector3(0.0, 1.07, 0.0))
			_add_mesh(spear, "SpearHead", _cyl(0.004, 0.034, 0.24, 4), iron_mat, Vector3(0.0, 1.29, 0.0), Vector3.ZERO, true, Vector3(1.1, 1.0, 0.45))
		"herbalist":
			var bamboo_mat := _make_mat(Color(0.68, 0.56, 0.32), 0.76, 0.03)
			var basket_mat := _make_mat(Color(0.48, 0.34, 0.18), 0.82, 0.02)
			var herb_mat := _make_mat(Color(0.24, 0.66, 0.30), 0.66, 0.02)
			var flower_mat := _make_mat(Color(0.92, 0.80, 0.34), 0.48, 0.05)
			var hat := Node3D.new()
			hat.name = "ConicalHat"
			hat.position = Vector3(0.0, 0.33, -0.01)
			hat.rotation = Vector3(-0.08, 0.0, 0.0)
			head.add_child(hat)
			_add_mesh(hat, "HatCone", _cyl(0.016, 0.36, 0.16, 16), bamboo_mat, Vector3(0.0, 0.02, 0.0))
			_add_mesh(hat, "HatRim", _torus(0.345, 0.368, 16, 6), basket_mat, Vector3(0.0, -0.058, 0.0))
			_add_mesh(hat, "HatFinial", _sphere(0.024, 0.036, 8), basket_mat, Vector3(0.0, 0.105, 0.0))
			var basket := Node3D.new()
			basket.name = "HerbBasket"
			basket.position = Vector3(0.0, 0.25, -0.20)
			basket.rotation = Vector3(-0.08, 0.0, 0.0)
			torso.add_child(basket)
			_add_mesh(basket, "BasketBody", _cyl(0.145, 0.105, 0.28, 12), basket_mat, Vector3.ZERO)
			_add_mesh(basket, "BasketRim", _torus(0.132, 0.156, 12, 6), bamboo_mat, Vector3(0.0, 0.135, 0.0))
			_add_mesh(basket, "HerbLeafL", _box(Vector3(0.065, 0.16, 0.022)), herb_mat, Vector3(0.055, 0.19, 0.01), Vector3(0.15, 0.20, -0.25))
			_add_mesh(basket, "HerbLeafC", _box(Vector3(0.070, 0.19, 0.022)), herb_mat, Vector3(0.0, 0.21, -0.02), Vector3(-0.18, 0.0, 0.05))
			_add_mesh(basket, "HerbLeafR", _box(Vector3(0.060, 0.15, 0.022)), herb_mat, Vector3(-0.055, 0.18, 0.02), Vector3(0.12, -0.22, 0.28))
			_add_mesh(basket, "HerbBlossom", _sphere(0.026, 0.026, 8), flower_mat, Vector3(-0.02, 0.26, 0.03))
		"merchant":
			var cap_silk := _make_mat(Color(0.16, 0.24, 0.36), 0.48, 0.12)
			var leather_mat := _make_mat(Color(0.46, 0.28, 0.14), 0.70, 0.06)
			var cap := Node3D.new()
			cap.name = "MerchantCap"
			cap.position = Vector3(0.0, 0.295, -0.005)
			head.add_child(cap)
			_add_mesh(cap, "CapDome", _cyl(0.125, 0.155, 0.095, 14), cap_silk, Vector3.ZERO)
			_add_mesh(cap, "CapBand", _torus(0.142, 0.160, 14, 6), gold_mat, Vector3(0.0, -0.040, 0.0))
			_add_mesh(cap, "CapMedallion", _cyl(0.022, 0.022, 0.014, 8), jade_mat, Vector3(0.0, -0.008, 0.152), Vector3(PI * 0.5, 0.0, 0.0))
			var pouch := Node3D.new()
			pouch.name = "GoldPouch"
			pouch.position = Vector3(-0.185, 0.015, 0.135)
			hips.add_child(pouch)
			_add_mesh(pouch, "PouchSack", _sphere(0.058, 0.105, 10), leather_mat, Vector3(0.0, -0.02, 0.0))
			_add_mesh(pouch, "PouchTie", _torus(0.024, 0.036, 10, 6), sash_mat, Vector3(0.0, 0.034, 0.0))
			_add_mesh(pouch, "CoinSeal", _cyl(0.024, 0.024, 0.010, 8), gold_mat, Vector3(-0.03, -0.02, 0.048), Vector3(PI * 0.5, -0.45, 0.0))
		"smith":
			var apron_mat := _make_mat(Color(0.24, 0.16, 0.12), 0.80, 0.06)
			var iron_mat := _make_mat(Color(0.28, 0.30, 0.34), 0.42, 0.82)
			var handle_mat := _make_mat(Color(0.42, 0.28, 0.16), 0.72, 0.04)
			var apron := Node3D.new()
			apron.name = "ForgeApron"
			apron.position = Vector3(0.0, 0.18, 0.175)
			torso.add_child(apron)
			_add_mesh(apron, "ApronBib", _box(Vector3(0.26, 0.34, 0.032)), apron_mat, Vector3.ZERO)
			_add_mesh(apron, "ApronStrapL", _box(Vector3(0.036, 0.14, 0.034)), apron_mat, Vector3(0.095, 0.21, -0.03), Vector3(-0.22, 0.0, 0.0))
			_add_mesh(apron, "ApronStrapR", _box(Vector3(0.036, 0.14, 0.034)), apron_mat, Vector3(-0.095, 0.21, -0.03), Vector3(-0.22, 0.0, 0.0))
			_add_mesh(hips, "ForgeApronSkirt", _box(Vector3(0.29, 0.32, 0.034)), apron_mat, Vector3(0.0, -0.10, 0.192), Vector3(0.08, 0.0, 0.0))
			var hammer := Node3D.new()
			hammer.name = "Hammer"
			hammer.position = Vector3(-0.02, -0.225, 0.04)
			hammer.rotation = Vector3(1.15, 0.0, 0.0)
			forearm_r.add_child(hammer)
			_add_mesh(hammer, "HammerHandle", _cyl(0.018, 0.016, 0.44, 8), handle_mat, Vector3(0.0, 0.14, 0.0))
			_add_mesh(hammer, "HammerHead", _box(Vector3(0.11, 0.095, 0.19)), iron_mat, Vector3(0.0, 0.34, 0.0))
		"waiter":
			var linen_mat := _make_mat(Color(0.92, 0.90, 0.84), 0.72, 0.01)
			var stripe_mat := _make_mat(Color(0.24, 0.42, 0.60), 0.66, 0.02)
			var towel := Node3D.new()
			towel.name = "ShoulderTowel"
			towel.position = Vector3(0.175, 0.415, 0.0)
			torso.add_child(towel)
			_add_mesh(towel, "TowelTop", _box(Vector3(0.11, 0.028, 0.18)), linen_mat, Vector3(0.0, 0.02, 0.0))
			_add_mesh(towel, "TowelFront", _box(Vector3(0.105, 0.22, 0.024)), linen_mat, Vector3(0.0, -0.09, 0.085), Vector3(0.08, 0.0, 0.0))
			_add_mesh(towel, "TowelStripe", _box(Vector3(0.108, 0.032, 0.026)), stripe_mat, Vector3(0.0, -0.175, 0.092), Vector3(0.08, 0.0, 0.0))
			_add_mesh(hips, "WaiterApron", _box(Vector3(0.28, 0.34, 0.028)), linen_mat, Vector3(0.0, -0.11, 0.190), Vector3(0.08, 0.0, 0.0))
			_add_mesh(hips, "WaiterApronBand", _box(Vector3(0.285, 0.032, 0.032)), stripe_mat, Vector3(0.0, -0.26, 0.202), Vector3(0.08, 0.0, 0.0))
		"cultivator":
			var cloud_mat := _make_mat(Color(0.56, 0.90, 0.92), 0.42, 0.14, Color(0.28, 0.76, 0.84), 0.28)
			var scroll_mat := _make_mat(Color(0.22, 0.36, 0.44), 0.46, 0.24)
			var paper_mat := _make_mat(Color(0.92, 0.88, 0.76), 0.70, 0.02)
			var shawl := Node3D.new()
			shawl.name = "CloudShawl"
			shawl.position = Vector3(0.0, 0.39, 0.0)
			torso.add_child(shawl)
			_add_mesh(shawl, "ShawlCollar", _torus(0.16, 0.245, 14, 8), cloud_mat, Vector3(0.0, 0.015, -0.01), Vector3(0.12, 0.0, 0.0), true, Vector3(1.12, 0.65, 0.92))
			_add_mesh(shawl, "ShawlStreamerL", _box(Vector3(0.032, 0.36, 0.068)), cloud_mat, Vector3(0.24, -0.15, -0.12), Vector3(-0.20, 0.0, 0.16))
			_add_mesh(shawl, "ShawlStreamerR", _box(Vector3(0.032, 0.36, 0.068)), cloud_mat, Vector3(-0.24, -0.15, -0.12), Vector3(-0.20, 0.0, -0.16))
			var scroll := Node3D.new()
			scroll.name = "ScrollTube"
			scroll.position = Vector3(0.02, 0.25, -0.18)
			scroll.rotation = Vector3(0.0, 0.0, 0.62)
			torso.add_child(scroll)
			_add_mesh(scroll, "ScrollCase", _cyl(0.044, 0.044, 0.44, 10), scroll_mat, Vector3.ZERO)
			_add_mesh(scroll, "ScrollCapBot", _cyl(0.048, 0.048, 0.045, 10), gold_mat, Vector3(0.0, -0.21, 0.0))
			_add_mesh(scroll, "ScrollPaper", _cyl(0.034, 0.034, 0.10, 10), paper_mat, Vector3(0.0, 0.24, 0.0))
			_add_mesh(scroll, "ScrollCapTop", _torus(0.038, 0.050, 10, 6), gold_mat, Vector3(0.0, 0.21, 0.0))
			_add_mesh(torso, "CultivatorTrimAccent", _box(Vector3(0.026, 0.12, 0.026)), trim_mat, Vector3(0.0, 0.36, -0.165))
		_:
			pass

static func _build_bone_wing(wing_name: String, side_sign: float, bone_mat: Material, membrane_mat: Material, edge_glow_mat: Material) -> Node3D:
	var wing := Node3D.new()
	wing.name = wing_name
	# Curved shoulder-joint vertebrae + socket
	_add_mesh(wing, "Vertebra1", _cyl(0.034, 0.042, 0.14, 8), bone_mat, Vector3(side_sign * 0.04, 0.04, -0.02), Vector3(0.15, 0.0, side_sign * 0.92))
	_add_mesh(wing, "Vertebra2", _cyl(0.032, 0.038, 0.14, 8), bone_mat, Vector3(side_sign * 0.14, 0.09, -0.04), Vector3(0.10, -side_sign * 0.12, side_sign * 1.05))
	_add_mesh(wing, "ShoulderSocket", _sphere(0.052, 0.095, 8), bone_mat, Vector3(side_sign * 0.22, 0.14, -0.05))
	_add_mesh(wing, "ShoulderSpur", _cyl(0.006, 0.024, 0.13, 6), bone_mat, Vector3(side_sign * 0.20, 0.22, -0.04), Vector3(-0.20, 0.0, side_sign * 0.22))

	# Primary inner spar & elbow claw spur
	_add_mesh(wing, "InnerSpar", _box(Vector3(0.36, 0.052, 0.052)), bone_mat, Vector3(side_sign * 0.36, 0.21, -0.08), Vector3(0.0, -side_sign * 0.18, side_sign * 0.42))
	_add_mesh(wing, "ElbowJoint", _sphere(0.048, 0.088, 8), bone_mat, Vector3(side_sign * 0.52, 0.28, -0.11))
	_add_mesh(wing, "ElbowClaw", _cyl(0.008, 0.028, 0.16, 6), bone_mat, Vector3(side_sign * 0.52, 0.37, -0.11), Vector3(0.16, 0.0, -side_sign * 0.24))
	_add_mesh(wing, "ElbowClawTip", _cyl(0.002, 0.012, 0.09, 6), edge_glow_mat, Vector3(side_sign * 0.54, 0.46, -0.09), Vector3(0.38, 0.0, -side_sign * 0.36), false)

	# Outer leading bone spar
	_add_mesh(wing, "OuterSpar", _box(Vector3(0.66, 0.044, 0.044)), bone_mat, Vector3(side_sign * 0.80, 0.22, -0.16), Vector3(0.0, -side_sign * 0.22, -side_sign * 0.18))
	_add_mesh(wing, "OuterClawTip", _cyl(0.003, 0.020, 0.16, 6), bone_mat, Vector3(side_sign * 1.15, 0.15, -0.24), Vector3(0.0, -side_sign * 0.22, -side_sign * 1.32))

	# 4 layered skeletal feather ribs + 4 sculpted overlapping translucent feather-membrane blades
	var rib_offsets := [0.92, 0.72, 0.50, 0.28]
	var rib_y := [0.06, -0.03, -0.09, -0.11]
	var rib_z := [-0.20, -0.16, -0.13, -0.10]
	var rib_lens := [0.60, 0.56, 0.50, 0.42]
	var rib_angles := [-0.46, -0.78, -1.10, -1.38]
	for i in range(4):
		var idx: int = i + 1
		var ang: float = side_sign * rib_angles[i]
		var cx: float = side_sign * rib_offsets[i]
		var cy: float = rib_y[i]
		var cz: float = rib_z[i]
		_add_mesh(wing, "FeatherRib%d" % idx, _box(Vector3(rib_lens[i], 0.026, 0.026)), bone_mat, Vector3(cx, cy, cz), Vector3(0.0, -side_sign * (0.20 - float(i) * 0.04), ang))
		_add_mesh(wing, "FeatherBlade%d" % idx, _box(Vector3(rib_lens[i] * 0.92, 0.22 - float(i) * 0.02, 0.010)), membrane_mat, Vector3(cx - side_sign * 0.06, cy - 0.08, cz - 0.015 * float(i)), Vector3(0.0, -side_sign * (0.20 - float(i) * 0.04), ang + side_sign * 0.22), false)
		_add_mesh(wing, "FeatherEdgeGlow%d" % idx, _box(Vector3(rib_lens[i] * 0.88, 0.024, 0.012)), edge_glow_mat, Vector3(cx - side_sign * 0.09, cy - 0.17, cz - 0.015 * float(i)), Vector3(0.0, -side_sign * (0.20 - float(i) * 0.04), ang + side_sign * 0.22), false)
	return wing

static func _build_flying_sword() -> Node3D:
	var sword := Node3D.new()
	sword.name = "SwordMount"
	var blade_mat := _make_mat(Color(0.76, 0.94, 1.0), 0.16, 0.80, Color(0.28, 0.86, 1.0), 1.15)
	var bevel_mat := _make_mat(Color(0.88, 0.98, 1.0), 0.12, 0.86, Color(0.45, 0.92, 1.0), 0.65)
	var guard_mat := _make_mat(Color(0.78, 0.64, 0.30), 0.28, 0.84, Color(0.24, 0.56, 0.72), 0.32)
	var hilt_mat := _make_mat(Color(0.12, 0.22, 0.28), 0.48, 0.38)
	var gem_mat := _make_mat(Color(0.48, 0.98, 1.0), 0.10, 0.22, Color(0.35, 0.94, 1.0), 1.80)
	var tassel_mat := _make_mat(Color(0.36, 0.92, 1.0), 0.40, 0.10, Color(0.26, 0.85, 0.98), 0.95)

	# Sleek bevelled blade + glowing runic core ridge along +Z under player's boots
	_add_mesh(sword, "BladeCore", _box(Vector3(0.20, 0.028, 1.44)), blade_mat, Vector3(0.0, 0.0, 0.22))
	_add_mesh(sword, "BladeBevelL", _box(Vector3(0.045, 0.014, 1.42)), bevel_mat, Vector3(0.11, 0.0, 0.22), Vector3(0.0, 0.0, -0.22))
	_add_mesh(sword, "BladeBevelR", _box(Vector3(0.045, 0.014, 1.42)), bevel_mat, Vector3(-0.11, 0.0, 0.22), Vector3(0.0, 0.0, 0.22))
	_add_mesh(sword, "RunicCoreRidge", _box(Vector3(0.056, 0.046, 1.38)), gem_mat, Vector3(0.0, 0.0, 0.20))
	for i in range(4):
		_add_mesh(sword, "BladeRune%d" % i, _box(Vector3(0.12, 0.038, 0.045)), gem_mat, Vector3(0.0, 0.0, -0.22 + float(i) * 0.30))

	# Bevelled spear-jian blade tip
	_add_mesh(sword, "BladeTipCenter", _cyl(0.004, 0.11, 0.38, 4), blade_mat, Vector3(0.0, 0.0, 1.13), Vector3(PI * 0.5, PI * 0.25, 0.0))
	_add_mesh(sword, "BladeTipEdge", _cyl(0.002, 0.055, 0.40, 4), bevel_mat, Vector3(0.0, 0.0, 1.14), Vector3(PI * 0.5, PI * 0.25, 0.0))

	# Lotus-shaped bronze crossguard
	_add_mesh(sword, "LotusBase", _box(Vector3(0.42, 0.052, 0.11)), guard_mat, Vector3(0.0, 0.0, -0.52))
	_add_mesh(sword, "LotusPetalL", _box(Vector3(0.18, 0.046, 0.14)), guard_mat, Vector3(0.22, 0.0, -0.47), Vector3(0.0, -0.46, 0.0))
	_add_mesh(sword, "LotusPetalR", _box(Vector3(0.18, 0.046, 0.14)), guard_mat, Vector3(-0.22, 0.0, -0.47), Vector3(0.0, 0.46, 0.0))
	_add_mesh(sword, "LotusCup", _cyl(0.095, 0.065, 0.075, 8), guard_mat, Vector3(0.0, 0.0, -0.51), Vector3(PI * 0.5, 0.0, 0.0))
	_add_mesh(sword, "GuardGem", _sphere(0.042, 0.064, 8), gem_mat, Vector3(0.0, 0.022, -0.51))

	# Hilt + Pommel + Trailing Cyan Tassel
	_add_mesh(sword, "Hilt", _cyl(0.036, 0.042, 0.32, 10), hilt_mat, Vector3(0.0, 0.0, -0.72), Vector3(PI * 0.5, 0.0, 0.0))
	_add_mesh(sword, "PommelGem", _sphere(0.054, 0.108, 10), gem_mat, Vector3(0.0, 0.0, -0.90))
	_add_mesh(sword, "PommelRing", _torus(0.032, 0.048, 10, 6), guard_mat, Vector3(0.0, 0.0, -0.97))
	_add_mesh(sword, "SwordTasselL", _cyl(0.010, 0.024, 0.34, 6), tassel_mat, Vector3(0.035, -0.02, -1.16), Vector3(PI * 0.48, 0.12, 0.0), false)
	_add_mesh(sword, "SwordTasselR", _cyl(0.008, 0.020, 0.28, 6), tassel_mat, Vector3(-0.035, -0.03, -1.13), Vector3(PI * 0.46, -0.14, 0.0), false)
	return sword

static func build_wolf_rig(variant: String = "wolf", scale_val: float = 1.0) -> Dictionary:
	var coat_col: Color = Color(0.42, 0.45, 0.50)
	var ruff_col: Color = Color(0.66, 0.69, 0.74)
	var eye_col: Color = Color(0.98, 0.72, 0.24)
	var eye_emit: float = 0.95
	if variant == "wolf_crazy":
		coat_col = Color(0.38, 0.22, 0.26)
		ruff_col = Color(0.60, 0.28, 0.28)
		eye_col = Color(1.0, 0.26, 0.18)
		eye_emit = 1.65
	elif variant == "wolf_king":
		coat_col = Color(0.27, 0.24, 0.40)
		ruff_col = Color(0.82, 0.78, 0.94)
		eye_col = Color(1.0, 0.34, 0.66)
		eye_emit = 2.05

	var coat_mat := _make_mat(coat_col, 0.68, 0.05)
	var ruff_mat := _make_mat(ruff_col, 0.60, 0.08)
	var dark_mat := _make_mat(Color(0.09, 0.09, 0.11), 0.56, 0.10)
	var inner_ear_mat := _make_mat(Color(0.46, 0.26, 0.28), 0.72, 0.02)
	var fang_mat := _make_mat(Color(0.96, 0.94, 0.88), 0.26, 0.10)
	var eye_mat := _make_mat(eye_col, 0.18, 0.10, eye_col, eye_emit)
	var spectral_mat := _make_mat(Color(0.68, 0.42, 0.98), 0.22, 0.18, Color(0.76, 0.36, 1.0), 1.45)

	var visual_root := Node3D.new()
	visual_root.name = "VisualRoot"
	visual_root.scale = Vector3.ONE * scale_val

	var shadow := _build_shadow_disc(0.58, 0.78, 0.36)
	visual_root.add_child(shadow)

	var body := Node3D.new()
	body.name = "Body"
	body.position = Vector3(0.0, 0.56, 0.0)
	visual_root.add_child(body)

	# Rotate a single tapered barrel onto the spine, preserving the
	# independently animated neck, haunches and four leg pivots.
	var barrel := Shapes.loft([
		Vector4(0.47, 0.068, 0.09, 0.0), Vector4(0.35, 0.186, 0.183, 0.012),
		Vector4(0.21, 0.197, 0.191, 0.018), Vector4(0.075, 0.157, 0.163, 0.032),
		Vector4(-0.14, 0.209, 0.236, 0.026), Vector4(-0.30, 0.214, 0.244, 0.039),
		Vector4(-0.435, 0.108, 0.152, 0.11)
	], 14)
	_add_mesh(body, "Barrel", barrel, coat_mat, Vector3.ZERO, Vector3(-PI / 2, 0, 0))

	# Layered neck ruff with the grain sweeping away from the muzzle.
	_add_mesh(body, "ChestRuff", _sphere(0.24, 0.50, 12), ruff_mat, Vector3(0.0, 0.082, 0.31), Vector3(-0.45, 0, 0), true, Vector3(1.02, 1.0, 0.87))
	var ruff := Shapes.loft([
		Vector4(0.15, 0.037, 0.057, 0.03), Vector4(0.045, 0.089, 0.141, 0),
		Vector4(-0.066, 0.058, 0.096, -0.054), Vector4(-0.157, 0.001, 0.001, -0.19)
	], 7)
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var scale_factor := 1.13 - 0.11 * i
			_add_mesh(body, "Mane", ruff, ruff_mat, Vector3(side * 0.162, 0.154 - i * 0.102, 0.29), Vector3(0.16, -side * 0.46, side * 0.35), true, Vector3.ONE * scale_factor)

	if variant in ["wolf_crazy", "wolf_king"]:
		var spine_mat: Material = spectral_mat if variant == "wolf_king" else ruff_mat
		for i in range(5):
			var sp_h: float = 0.24 - float(i) * 0.018
			_add_mesh(body, "ManeSpike%d" % i, _cyl(0.006, 0.046, sp_h, 6), spine_mat, Vector3(0.0, 0.23 - float(i) * 0.01, 0.24 - float(i) * 0.14), Vector3(-0.44, 0.0, 0.0))

	# Head + Snout + Articulated Lower Jaw with Fangs + Inner-Ear Cones + Slanted Brows & Glowing Irises
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, 0.14, 0.45)
	body.add_child(head)

	_add_mesh(head, "Skull", _sphere(0.162, 0.28, 12), coat_mat, Vector3(0.0, 0.045, 0.08), Vector3.ZERO, true, Vector3(0.98, 0.94, 1.06))
	var muzzle := Shapes.loft([
		Vector4(-0.103, 0.112, 0.092, 0.045), Vector4(-0.193, 0.094, 0.061, 0.038),
		Vector4(-0.263, 0.072, 0.044, 0.018), Vector4(-0.347, 0.061, 0.046, 0.019),
		Vector4(-0.367, 0.046, 0.034, 0.022)
	])
	_add_mesh(head, "Snout", muzzle, ruff_mat, Vector3.ZERO, Vector3(-PI / 2, 0, 0))
	_add_mesh(head, "Nose", _sphere(0.039, 0.054, 8), dark_mat, Vector3(0, 0.047, 0.363), Vector3.ZERO, true, Vector3(1.25, 1, 0.76))
	for side: float in [-1.0, 1.0]:
		_add_mesh(head, "CheekTuft", ruff, ruff_mat, Vector3(side * 0.115, 0.028, 0.111), Vector3(-0.14, -side * 0.59, side * 0.42), true, Vector3.ONE * 0.62)

	# Articulated Lower Jaw + White Fangs
	var jaw := Node3D.new()
	jaw.name = "LowerJaw"
	jaw.position = Vector3(0.0, -0.028, 0.14)
	jaw.rotation = Vector3(0.16, 0.0, 0.0)
	head.add_child(jaw)
	_add_mesh(jaw, "JawBone", _sphere(0.06, 0.056), dark_mat, Vector3(0.0, -0.015, 0.09), Vector3.ZERO, true, Vector3(1, 1, 1.92))
	_add_mesh(jaw, "FangLowerL", _cyl(0.003, 0.012, 0.042, 6), fang_mat, Vector3(0.036, 0.022, 0.165), Vector3(0.12, 0.0, 0.0))
	_add_mesh(jaw, "FangLowerR", _cyl(0.003, 0.012, 0.042, 6), fang_mat, Vector3(-0.036, 0.022, 0.165), Vector3(0.12, 0.0, 0.0))
	_add_mesh(head, "FangUpperL", _cyl(0.013, 0.003, 0.052, 6), fang_mat, Vector3(0.05, -0.035, 0.32), Vector3(0.08, 0.0, 0.0))
	_add_mesh(head, "FangUpperR", _cyl(0.013, 0.003, 0.052, 6), fang_mat, Vector3(-0.05, -0.035, 0.32), Vector3(0.08, 0.0, 0.0))

	# Fierce slanted brows + glowing irises + dark slit pupils
	for side_i in [1.0, -1.0]:
		var s_tag: String = "L" if side_i > 0.0 else "R"
		_add_mesh(head, "Eye" + s_tag, _sphere(0.025, 0.046, 8), eye_mat, Vector3(side_i * 0.077, 0.078, 0.217))
		_add_mesh(head, "Pupil" + s_tag, _sphere(0.010, 0.026, 6), dark_mat, Vector3(side_i * 0.077, 0.078, 0.239), Vector3.ZERO, false, Vector3(0.45, 1.0, 0.45))
		_add_mesh(head, "Brow" + s_tag, _box(Vector3(0.068, 0.022, 0.036)), coat_mat, Vector3(side_i * 0.070, 0.103, 0.214), Vector3(0.10, -side_i * 0.24, side_i * 0.34))
		_add_mesh(head, "Ear" + s_tag, _cyl(0.008, 0.056, 0.17, 6), coat_mat, Vector3(side_i * 0.095, 0.205, 0.045), Vector3(0.12, 0.0, -side_i * 0.20))
		_add_mesh(head, "InnerEar" + s_tag, _cyl(0.004, 0.032, 0.12, 6), inner_ear_mat, Vector3(side_i * 0.095, 0.195, 0.062), Vector3(0.12, 0.0, -side_i * 0.20))

	# Wolf King ornate spirit-bone crown crest
	if variant == "wolf_king":
		_add_mesh(head, "SpiritCrownCenter", _cyl(0.006, 0.038, 0.22, 6), fang_mat, Vector3(0.0, 0.22, 0.12), Vector3(-0.28, 0.0, 0.0))
		_add_mesh(head, "SpiritCrownHornL", _cyl(0.005, 0.028, 0.19, 6), fang_mat, Vector3(0.075, 0.20, 0.10), Vector3(-0.22, 0.0, -0.44))
		_add_mesh(head, "SpiritCrownHornR", _cyl(0.005, 0.028, 0.19, 6), fang_mat, Vector3(-0.075, 0.20, 0.10), Vector3(-0.22, 0.0, 0.44))
		_add_mesh(head, "SpiritCrownGem", _sphere(0.028, 0.042, 8), spectral_mat, Vector3(0.0, 0.15, 0.18))

	# Multi-segment curved bushy tail
	var tail := Node3D.new()
	tail.name = "Tail"
	tail.position = Vector3(0.0, 0.08, -0.43)
	body.add_child(tail)
	var brush := Shapes.loft([
		Vector4(0.04, 0.05, 0.065, 0.00), Vector4(-0.11, 0.063, 0.073, 0.021),
		Vector4(-0.24, 0.088, 0.096, 0.123), Vector4(-0.37, 0.062, 0.082, 0.19),
		Vector4(-0.54, 0.002, 0.002, 0.139)
	], 10)
	_add_mesh(tail, "Brush", brush, ruff_mat, Vector3.ZERO, Vector3(PI / 2, 0, 0))

	# 4 articulated legs with clawed wolf paws (bottom touches y = 0.0)
	var leg_fl := _build_quadruped_leg("LegFL", Vector3(0.15, -0.06, 0.31), 0.058, 0.26, 0.22, coat_mat, dark_mat, "paw")
	var leg_fr := _build_quadruped_leg("LegFR", Vector3(-0.15, -0.06, 0.31), 0.058, 0.26, 0.22, coat_mat, dark_mat, "paw")
	var leg_bl := _build_quadruped_leg("LegBL", Vector3(0.15, -0.06, -0.31), 0.064, 0.26, 0.22, coat_mat, dark_mat, "paw")
	var leg_br := _build_quadruped_leg("LegBR", Vector3(-0.15, -0.06, -0.31), 0.064, 0.26, 0.22, coat_mat, dark_mat, "paw")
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
	var hide_col: Color = Color(0.34, 0.25, 0.22) if is_boss else Color(0.45, 0.31, 0.22)
	var ridge_col: Color = Color(0.26, 0.23, 0.29) if is_boss else Color(0.28, 0.19, 0.15)
	var tusk_col: Color = Color(0.98, 0.93, 0.80)
	var eye_col: Color = Color(1.0, 0.34, 0.12) if is_boss else Color(0.98, 0.68, 0.22)

	var hide_mat := _make_mat(hide_col, 0.68, 0.10 if is_boss else 0.04)
	var ridge_mat := _make_mat(ridge_col, 0.50, 0.28 if is_boss else 0.08)
	var armor_mat := _make_mat(Color(0.28, 0.30, 0.34), 0.36, 0.80)
	var bronze_mat := _make_mat(Color(0.74, 0.56, 0.26), 0.30, 0.82)
	var snout_mat := _make_mat(Color(0.58, 0.36, 0.34), 0.68, 0.02)
	var dark_mat := _make_mat(Color(0.08, 0.07, 0.07), 0.58, 0.08)
	var tusk_mat := _make_mat(tusk_col, 0.30, 0.14, Color(0.95, 0.84, 0.62), 0.20 if is_boss else 0.0)
	var hoof_mat := _make_mat(Color(0.10, 0.09, 0.09), 0.46, 0.16)
	var eye_mat := _make_mat(eye_col, 0.18, 0.10, eye_col, 2.15 if is_boss else 0.70)

	var visual_root := Node3D.new()
	visual_root.name = "VisualRoot"
	visual_root.scale = Vector3.ONE * scale_val

	var shadow := _build_shadow_disc(0.68, 0.84, 0.38)
	visual_root.add_child(shadow)

	var body := Node3D.new()
	body.name = "Body"
	body.position = Vector3(0.0, 0.52, 0.0)
	visual_root.add_child(body)

	# Broad hunched shoulders + barrel torso + muscular haunches
	_add_mesh(body, "BoarShoulders", _sphere(0.325, 0.58, 14), hide_mat, Vector3(0.0, 0.06, 0.18), Vector3.ZERO, true, Vector3(1.10, 1.05, 1.02))
	_add_mesh(body, "BoarBarrel", _cap(0.285, 0.84, 12), hide_mat, Vector3(0.0, 0.01, -0.04), Vector3(PI * 0.5, 0.0, 0.0), true, Vector3(1.02, 1.0, 1.04))
	_add_mesh(body, "BoarHaunchL", _sphere(0.20, 0.36, 10), hide_mat, Vector3(0.15, -0.01, -0.27), Vector3.ZERO, true, Vector3(0.88, 1.05, 1.12))
	_add_mesh(body, "BoarHaunchR", _sphere(0.20, 0.36, 10), hide_mat, Vector3(-0.15, -0.01, -0.27), Vector3.ZERO, true, Vector3(0.88, 1.05, 1.12))

	# Multi-layered spiky bristle mane along spine
	for i in range(6):
		var z_pos: float = 0.28 - float(i) * 0.13
		var y_pos: float = 0.36 - float(i) * 0.022
		_add_mesh(body, "BristleSpine%d" % i, _cyl(0.008, 0.055, 0.20, 6), ridge_mat, Vector3(0.0, y_pos, z_pos), Vector3(-0.48, 0.0, 0.0))
		if i < 4:
			_add_mesh(body, "BristleSideL%d" % i, _cyl(0.006, 0.042, 0.15, 6), ridge_mat, Vector3(0.065, y_pos - 0.03, z_pos - 0.03), Vector3(-0.42, 0.0, -0.34))
			_add_mesh(body, "BristleSideR%d" % i, _cyl(0.006, 0.042, 0.15, 6), ridge_mat, Vector3(-0.065, y_pos - 0.03, z_pos - 0.03), Vector3(-0.42, 0.0, 0.34))

	# Boss: bronze-iron armored shoulder plates
	if is_boss:
		for side_i in [1.0, -1.0]:
			var s_tag: String = "L" if side_i > 0.0 else "R"
			_add_mesh(body, "IronShoulderPlate" + s_tag, _sphere(0.171, 0.38, 10), armor_mat, Vector3(side_i * 0.275, 0.09, 0.19), Vector3(0.08, side_i * 0.14, -side_i * 0.42))
			_add_mesh(body, "BronzeShoulderTrim" + s_tag, _torus(0.158, 0.181, 12, 6), bronze_mat, Vector3(side_i * 0.291, 0.10, 0.19), Vector3(0.08, side_i * 0.14, side_i * 1.15), true, Vector3(1.12, 1, 1))
		_add_mesh(body, "IronNeckCollar", _torus(0.24, 0.32, 12, 6), armor_mat, Vector3(0.0, 0.08, 0.34), Vector3(0.22, 0.0, 0.0))

	# Boar Head + Heavy Brow Ridges + Snout Nostrils + Doubly-Curved Tusks
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, -0.02, 0.44)
	body.add_child(head)

	_add_mesh(head, "BoarSkull", _sphere(0.215, 0.42, 14), hide_mat, Vector3(0.0, 0.022, 0.081), Vector3.ZERO, true, Vector3(1.05, 1, 1.02))
	_add_mesh(head, "BoarCheekL", _sphere(0.13, 0.20, 8), hide_mat, Vector3(0.14, -0.04, 0.10))
	_add_mesh(head, "BoarCheekR", _sphere(0.13, 0.20, 8), hide_mat, Vector3(-0.14, -0.04, 0.10))
	_add_mesh(head, "SnoutBridge", _cyl(0.098, 0.148, 0.22, 10), hide_mat, Vector3(0.0, -0.04, 0.27), Vector3(PI * 0.5, 0.0, 0.0))
	_add_mesh(head, "SnoutDisc", _cyl(0.098, 0.098, 0.046, 12), snout_mat, Vector3(0.0, -0.04, 0.38), Vector3(PI * 0.5, 0.0, 0.0))
	_add_mesh(head, "NostrilL", _sphere(0.020, 0.026, 8), dark_mat, Vector3(0.036, -0.035, 0.402))
	_add_mesh(head, "NostrilR", _sphere(0.020, 0.026, 8), dark_mat, Vector3(-0.036, -0.035, 0.402))

	for side_i in [1.0, -1.0]:
		var s_tag: String = "L" if side_i > 0.0 else "R"
		_add_mesh(head, "Eye" + s_tag, _sphere(0.028, 0.052, 8), eye_mat, Vector3(side_i * 0.145, 0.075, 0.24))
		_add_mesh(head, "Pupil" + s_tag, _sphere(0.011, 0.028, 6), dark_mat, Vector3(side_i * 0.15, 0.075, 0.267), Vector3.ZERO, false, Vector3(0.5, 1.0, 0.5))
		_add_mesh(head, "BrowRidge" + s_tag, _box(Vector3(0.11, 0.042, 0.13)), ridge_mat, Vector3(side_i * 0.142, 0.118, 0.203), Vector3(0.18, -side_i * 0.20, side_i * 0.28))
		_add_mesh(head, "Ear" + s_tag, _cyl(0.008, 0.071, 0.165, 7), ridge_mat, Vector3(side_i * 0.165, 0.195, 0.045), Vector3(0.15, 0.0, -side_i * 0.36))

	# Boss: armored bronze-iron forehead plate
	if is_boss:
		_add_mesh(head, "BossForeheadPlate", _box(Vector3(0.28, 0.13, 0.22)), armor_mat, Vector3(0.0, 0.155, 0.14), Vector3(0.28, 0.0, 0.0))
		_add_mesh(head, "BossForeheadCrest", _box(Vector3(0.065, 0.065, 0.25)), bronze_mat, Vector3(0.0, 0.195, 0.14), Vector3(0.28, 0.0, 0.0))

	# Doubly-curved ivory tusks (+ metallic bands on boss)
	for side: float in [-1.0, 1.0]:
		var tip_height := 0.23 if is_boss else 0.153
		var ivory := Shapes.loft([
			Vector4(tip_height, 0.001, 0.001, 0.323), Vector4(0.083, 0.015, 0.015, 0.374),
			Vector4(0.016, 0.023, 0.023, 0.378), Vector4(-0.049, 0.032, 0.032, 0.348),
			Vector4(-0.087, 0.038, 0.038, 0.289), Vector4(-0.105, 0.039, 0.039, 0.207)
		], 10, [side * 0.227, side * 0.223, side * 0.212, side * 0.188, side * 0.144, side * 0.108])
		_add_mesh(head, "Tusk", ivory, tusk_mat)
		if is_boss:
			_add_mesh(head, "TuskBand", _torus(0.024, 0.039, 10, 6), bronze_mat, Vector3(side * 0.203, -0.017, 0.367), Vector3(0.46, 0, -side * 0.26))

	var tail := Node3D.new()
	tail.name = "Tail"
	tail.position = Vector3(0.0, 0.06, -0.46)
	body.add_child(tail)
	_add_mesh(tail, "BoarTail", _cyl(0.014, 0.028, 0.22, 6), hide_mat, Vector3(0.0, -0.07, -0.08), Vector3(0.85, 0.0, 0.0))
	_add_mesh(tail, "BoarTailTuft", _cyl(0.028, 0.008, 0.09, 6), ridge_mat, Vector3(0.0, -0.14, -0.17), Vector3(0.95, 0.0, 0.0))

	# 4 sturdy articulated legs with cloven hooves (0.52 - 0.08 - 0.22 - 0.20 - 0.02 = 0.0)
	var leg_fl := _build_quadruped_leg("LegFL", Vector3(0.19, -0.08, 0.29), 0.074, 0.22, 0.20, hide_mat, hoof_mat, "cloven")
	var leg_fr := _build_quadruped_leg("LegFR", Vector3(-0.19, -0.08, 0.29), 0.074, 0.22, 0.20, hide_mat, hoof_mat, "cloven")
	var leg_bl := _build_quadruped_leg("LegBL", Vector3(0.19, -0.08, -0.29), 0.080, 0.22, 0.20, hide_mat, hoof_mat, "cloven")
	var leg_br := _build_quadruped_leg("LegBR", Vector3(-0.19, -0.08, -0.29), 0.080, 0.22, 0.20, hide_mat, hoof_mat, "cloven")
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

static func _build_quadruped_leg(leg_name: String, pos: Vector3, radius: float, upper_len: float, lower_len: float, coat_mat: Material, foot_mat: Material, foot_style: String = "paw") -> Node3D:
	var leg := Node3D.new()
	leg.name = leg_name
	leg.position = pos
	var hind := pos.z < 0.0
	var knee := 0.078 if hind else -0.035
	var thigh := Shapes.loft([
		Vector4(upper_len * 0.64, radius, radius, 0.0),
		Vector4(0, radius * 1.44, radius * 1.83, 0.0),
		Vector4(-upper_len * 0.57, radius * 1.16, radius * 1.33, knee),
		Vector4(-upper_len, radius * 0.87, radius * 0.91, 0.0),
		Vector4(-upper_len - 0.029, radius * 0.61, radius * 0.62, -knee * 0.27)
	], 9)
	_add_mesh(leg, "UpperLeg", thigh, coat_mat)
	var paw := Node3D.new()
	paw.name = "Paw"
	paw.position = Vector3(0.0, -upper_len, 0.0)
	leg.add_child(paw)
	var shin := Shapes.loft([
		Vector4(0.027, radius * 0.77, radius * 0.79, 0.0),
		Vector4(-lower_len * 0.24, radius * 0.78, radius * 0.87, -knee * 0.52),
		Vector4(-lower_len * 0.75, radius * 0.53, radius * 0.62, -0.018),
		Vector4(-lower_len, radius * 0.71, radius * 0.78, 0.0)
	], 9)
	_add_mesh(paw, "LowerLeg", shin, coat_mat)
	if foot_style == "cloven":
		_add_mesh(paw, "HoofInner", _cyl(radius * 0.35, radius * 0.48, 0.064, 8), foot_mat, Vector3(radius * 0.52, -lower_len, radius * 0.35), Vector3(0.0, -0.06, 0.0), true, Vector3(1, 1, 2.1))
		_add_mesh(paw, "HoofOuter", _cyl(radius * 0.35, radius * 0.48, 0.064, 8), foot_mat, Vector3(-radius * 0.52, -lower_len, radius * 0.35), Vector3(0.0, 0.06, 0.0), true, Vector3(1, 1, 2.1))
	else:
		_add_mesh(paw, "FootPad", _sphere(radius, 0.075, 9), foot_mat, Vector3(0.0, -lower_len + 0.008, radius * 0.41), Vector3.ZERO, true, Vector3(1.04, 1, 1.46))
		for c_i in [-1.0, 0.0, 1.0]:
			_add_mesh(paw, "PawClaw%d" % int(c_i + 1.0), _cyl(0.003, 0.011, radius * 0.9, 5), foot_mat, Vector3(c_i * radius * 0.58, -lower_len - 0.005, radius * 1.65), Vector3(PI * 0.45, 0.0, 0.0))
	return leg
