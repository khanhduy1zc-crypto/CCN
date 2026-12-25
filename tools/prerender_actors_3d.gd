extends SceneTree
## Pre-render pipeline: stylized low-poly 3D models -> smooth isometric
## sprites. Run under Xvfb (headless dummy driver never draws):
##   xvfb-run -a godot --path . --rendering-driver opengl3 \
##     --script res://tools/prerender_actors_3d.gd
## Frames land in .scratch3d/frames/ at 4x atlas resolution; the Python
## companion downscales and assembles atlases/previews.

const OUT_DIR := "res://.scratch3d/frames"
const DIRS := ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
# Yaw so the model's +Z forward faces the named screen direction. Camera
# sits south, elevated 30 degrees (matches the 42x24 isometric tile).
# Godot rotation Y is positive toward +X (screen right), so east-facing
# rows need POSITIVE yaw (same convention as tools/render_mobs_3d.gd).
# The original negative list mirrored SE/E/NE with SW/W/NW in game.
const YAWS := [0.0, 45.0, 90.0, 135.0, 180.0, -135.0, -90.0, -45.0]

var viewport: SubViewport
var world: Node3D
var camera: Camera3D
var mats: Dictionary = {}

func _init() -> void:
	_run.call_deferred()

func _mat(name: String, color: Color, roughness: float = 0.62, metallic: float = 0.0, emission: float = 0.0) -> StandardMaterial3D:
	if mats.has(name):
		return mats[name]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	mats[name] = m
	return m

func _fabric_texture(base: Color, accent: Color, kind: String) -> ImageTexture:
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in range(size):
		for x in range(size):
			var c := base
			var weave := 0.94 + 0.06 * sin(float(x) * 1.7) * sin(float(y) * 1.7)
			c = Color(c.r * weave, c.g * weave, c.b * weave)
			if kind == "brocade":
				# Fine woven brocade: subtle vertical sheen stripes and a
				# faint dot motif. No large geometric blocks.
				var stripe := 0.96 + 0.07 * sin(float(x) * 0.55)
				c = Color(c.r * stripe, c.g * stripe, c.b * stripe)
				var motif := (x % 64 - 32) * (x % 64 - 32) + (y % 64 - 32) * (y % 64 - 32)
				if motif < 55:
					c = c.lerp(accent, 0.42)
				var motif2 := (x % 64) * (x % 64) + (y % 64) * (y % 64)
				if motif2 < 30:
					c = c.lerp(accent, 0.25)
			elif kind == "hair":
				var strand := 0.82 + 0.28 * sin(float(x) * 2.6 + sin(float(y) * 0.05) * 3.0)
				c = Color(c.r * strand + 0.02, c.g * strand + 0.035, c.b * strand + 0.05)
			elif kind == "armor":
				# Overlapping scale rows.
				var row := y / 24
				var offset := 16 if row % 2 == 0 else 0
				var cell_x := (x + offset) % 32
				var cell_y := y % 24
				if cell_y < 3 or cell_x < 2:
					c = c.darkened(0.45)
				elif cell_y > 18:
					c = c.lightened(0.18)
			elif kind == "wood":
				var grain := 0.85 + 0.22 * sin(float(x) * 0.9 + sin(float(y) * 0.11) * 4.0)
				c = Color(c.r * grain, c.g * grain, c.b * grain)
			elif kind == "skin":
				var blush := exp(-pow(float(x - 128) / 70.0, 2.0)) * 0.05
				c = Color(minf(c.r + blush, 1.0), c.g, c.b)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _palette() -> void:
	_mat("skin", Color(0.76, 0.55, 0.42), 0.55)
	_mat("hair", Color(0.05, 0.08, 0.10), 0.42)
	_mat("hero_robe", Color(0.03, 0.16, 0.16), 0.58)
	_mat("hero_cloak", Color(0.03, 0.13, 0.15), 0.66)
	_mat("silver", Color(0.82, 0.90, 0.94), 0.28, 0.85)
	_mat("jade", Color(0.05, 0.62, 0.42), 0.35, 0.0, 0.55)
	_mat("elder_robe", Color(0.30, 0.10, 0.26), 0.60)
	_mat("gold", Color(0.92, 0.70, 0.25), 0.32, 0.8)
	_mat("beard", Color(0.88, 0.90, 0.92), 0.8)
	_mat("guard_armor", Color(0.16, 0.34, 0.22), 0.45, 0.35)
	_mat("steel", Color(0.62, 0.70, 0.76), 0.30, 0.9)
	_mat("leather", Color(0.38, 0.23, 0.13), 0.75)
	_mat("red", Color(0.72, 0.14, 0.12), 0.6)
	_mat("bone", Color(0.92, 0.88, 0.78), 0.55)
	_mat("membrane", Color(0.45, 0.38, 0.62), 0.7)
	_mat("blade", Color(0.75, 0.92, 1.0), 0.18, 0.9, 0.35)
	_mat("dark", Color(0.08, 0.08, 0.10), 0.6)
	var textured := {
		"hero_robe": ["brocade", Color(0.35, 0.85, 0.70)],
		"hero_cloak": ["brocade", Color(0.30, 0.70, 0.62)],
		"elder_robe": ["brocade", Color(0.95, 0.75, 0.35)],
		"guard_armor": ["armor", Color(0.80, 0.85, 0.88)],
		"hair": ["hair", Color(0.4, 0.6, 0.7)],
		"leather": ["wood", Color(0.8, 0.6, 0.4)],
		"skin": ["skin", Color(1, 0.8, 0.7)],
		"membrane": ["brocade", Color(0.75, 0.65, 1.0)],
	}
	for mat_name in textured:
		var spec: Array = textured[mat_name]
		var material: StandardMaterial3D = mats[mat_name]
		material.albedo_texture = _fabric_texture(material.albedo_color, spec[1], spec[0])
		material.albedo_color = Color.WHITE  # texture already carries the base colour
		material.uv1_scale = Vector3(2, 2, 2)
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _add(parent: Node3D, mesh: Mesh, mat_name: String, pos: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mats[mat_name]
	inst.position = pos
	inst.rotation_degrees = rot
	inst.scale = scl
	parent.add_child(inst)
	return inst

func _sphere(parent: Node3D, mat_name: String, pos: Vector3, radius: float, scl: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 24
	mesh.rings = 16
	return _add(parent, mesh, mat_name, pos, rot, scl)

func _capsule(parent: Node3D, mat_name: String, pos: Vector3, radius: float, height: float, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 20
	return _add(parent, mesh, mat_name, pos, rot, scl)

func _box(parent: Node3D, mat_name: String, pos: Vector3, size: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(parent, mesh, mat_name, pos, rot)

func _cyl(parent: Node3D, mat_name: String, pos: Vector3, top_r: float, bottom_r: float, height: float, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bottom_r
	mesh.height = height
	mesh.radial_segments = 28
	return _add(parent, mesh, mat_name, pos, rot, scl)

func _torus(parent: Node3D, mat_name: String, pos: Vector3, inner: float, outer: float, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 32
	mesh.ring_segments = 12
	return _add(parent, mesh, mat_name, pos, rot, scl)

func _node(parent: Node3D, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees = rot
	parent.add_child(n)
	return n

# Stylized humanoid. Forward is +Z. Returns dict of pivots for posing.
func _humanoid(identity: String) -> Dictionary:
	var robe := "hero_robe"
	var cloak_mat := "hero_cloak"
	var trim := "silver"
	if identity == "elder":
		robe = "elder_robe"
		cloak_mat = "elder_robe"
		trim = "gold"
	elif identity == "guard":
		robe = "guard_armor"
		cloak_mat = "leather"
		trim = "steel"
	var root := Node3D.new()
	var slim := identity == "hero"
	var hips_y := 1.00 if slim else 0.92
	var hips := _node(root, Vector3(0, hips_y, 0))
	# Robe skirt: wide cone to the ground, slight forward flare.
	_cyl(hips, robe, Vector3(0, -0.46, 0.02), 0.175 if slim else 0.20, 0.33 if slim else 0.38, 0.96 if slim else 0.88, Vector3(4, 0, 0), Vector3(1, 1, 0.80))
	_torus(hips, trim, Vector3(0, -0.90 if slim else -0.84, 0.05), 0.30 if slim else 0.345, 0.33 if slim else 0.38, Vector3.ZERO, Vector3(1, 1, 0.80))
	_cyl(hips, cloak_mat, Vector3(0, -0.32, 0.035), 0.19 if slim else 0.215, 0.29 if slim else 0.335, 0.68 if slim else 0.62, Vector3(5, 0, 0), Vector3(1, 1, 0.80))
	_box(hips, trim, Vector3(0, -0.48, 0.30), Vector3(0.035, 0.62, 0.025), Vector3(9, 0, 0))
	# Robe fold ridges around the skirt.
	for i in range(9):
		var ang := deg_to_rad(-70.0 + float(i) * 17.5)
		_box(hips, cloak_mat, Vector3(sin(ang) * 0.33, -0.48, cos(ang) * 0.27),
			Vector3(0.028, 0.66, 0.028), Vector3(cos(ang) * 10.0, 0, -sin(ang) * 10.0))
	# Cloak behind.
	_box(hips, cloak_mat, Vector3(0, -0.18, -0.27), Vector3(0.54, 1.05, 0.06), Vector3(10, 0, 0))
	# Torso.
	var torso := _node(hips, Vector3(0, 0.08, 0))
	_capsule(torso, robe, Vector3(0, 0.30 if slim else 0.26, 0), 0.195 if slim else 0.23, 0.82 if slim else 0.72, Vector3.ZERO, Vector3(1.18, 1, 0.70))
	# Belt + buckle.
	_torus(torso, "dark", Vector3(0, 0.02, 0), 0.21, 0.26, Vector3.ZERO, Vector3(1.05, 1, 0.75))
	_sphere(torso, trim, Vector3(0, 0.02, 0.20), 0.045, Vector3(1, 1, 0.5))
	# Collar + chest V trim.
	_torus(torso, trim, Vector3(0, 0.55, 0), 0.15, 0.21, Vector3(12, 0, 0), Vector3(1, 1, 0.8))
	_box(torso, trim, Vector3(-0.085, 0.38, 0.17), Vector3(0.035, 0.32, 0.025), Vector3(0, 0, 26))
	_box(torso, trim, Vector3(0.085, 0.38, 0.17), Vector3(0.035, 0.32, 0.025), Vector3(0, 0, -26))
	# Head.
	var head := _node(torso, Vector3(0, 0.80 if slim else 0.72, 0))
	_sphere(head, "skin", Vector3(0, 0.09, 0.035), 0.138 if slim else 0.16, Vector3(0.86, 1.14, 0.90))
	_sphere(head, "dark", Vector3(-0.055, 0.11, 0.175), 0.017)
	_sphere(head, "dark", Vector3(0.055, 0.11, 0.175), 0.017)
	# Hair cap + long back hair.
	_sphere(head, "hair", Vector3(0, 0.20, -0.065), 0.15 if slim else 0.175, Vector3(0.98, 0.95, 0.95))
	_box(head, "hair", Vector3(0, -0.28, -0.16), Vector3(0.30, 0.78, 0.08), Vector3(6, 0, 0))
	_sphere(head, "hair", Vector3(0, 0.24, 0.07), 0.145, Vector3(1.02, 0.62, 0.85))
	for side in [-1.0, 1.0]:
		_box(head, "hair", Vector3(side * 0.145, -0.08, 0.055), Vector3(0.07, 0.52, 0.07), Vector3(4, 0, side * 4))
		_box(head, "dark", Vector3(side * 0.058, 0.165, 0.175), Vector3(0.055, 0.012, 0.012), Vector3(0, 0, side * -10))
	_box(head, "dark", Vector3(0, -0.02, 0.165), Vector3(0.04, 0.010, 0.010))
	_sphere(head, "skin", Vector3(0, 0.045, 0.185), 0.028, Vector3(0.8, 1.15, 0.8))
	for side in [-1.0, 1.0]:
		_sphere(head, "skin", Vector3(side * 0.082, 0.015, 0.125), 0.030, Vector3(1, 0.8, 0.5))
		for strand in range(3):
			_capsule(head, "hair", Vector3(side * (0.10 + float(strand) * 0.035), -0.16, 0.02 - float(strand) * 0.045),
				0.020, 0.55, Vector3(5, 0, side * (3.0 + float(strand) * 3.0)))
	# Arms with wide sleeves.
	var arms: Array = []
	for side in [-1.0, 1.0]:
		var shoulder := _node(torso, Vector3(side * (0.24 if slim else 0.27), 0.52 if slim else 0.46, 0))
		_capsule(shoulder, robe, Vector3(side * 0.04, -0.22, 0), 0.072 if slim else 0.088, 0.58 if slim else 0.52, Vector3(0, 0, side * 7))
		_cyl(shoulder, robe, Vector3(side * 0.07, -0.48, 0.02), 0.072 if slim else 0.085, 0.115 if slim else 0.135, 0.34 if slim else 0.30, Vector3(0, 0, side * 9))
		_torus(shoulder, trim, Vector3(side * 0.10, -0.57, 0.03), 0.105, 0.135, Vector3(0, 0, side * 10))
		_torus(shoulder, trim, Vector3(side * 0.09, -0.50, 0.03), 0.115, 0.14, Vector3(0, 0, side * 10))
		_sphere(shoulder, "skin", Vector3(side * 0.11, -0.62, 0.04), 0.055)
		arms.append(shoulder)
	# Legs/boots peeking under the robe.
	var legs: Array = []
	for side in [-1.0, 1.0]:
		var leg := _node(hips, Vector3(side * 0.14, -0.55, 0))
		_capsule(leg, "dark", Vector3(0, -0.18, 0), 0.085, 0.42)
		_box(leg, "dark", Vector3(0, -0.40, 0.07), Vector3(0.115, 0.085, 0.30))
		_box(leg, "dark", Vector3(0, -0.355, 0.22), Vector3(0.115, 0.05, 0.10), Vector3(-24, 0, 0))
		_box(leg, trim, Vector3(0, -0.345, 0.10), Vector3(0.12, 0.018, 0.20))
		legs.append(leg)
	# Identity dressing.
	if identity == "hero":
		_sphere(head, "hair", Vector3(0, 0.35, -0.06), 0.082)
		_cyl(head, "silver", Vector3(0, 0.37, -0.04), 0.016, 0.016, 0.34, Vector3(0, 0, 90))
		_sphere(head, "jade", Vector3(0.18, 0.37, -0.04), 0.038)
		for side in [-1.0, 1.0]:
			_box(head, "hero_cloak", Vector3(side * 0.18, -0.12, -0.10), Vector3(0.05, 0.52, 0.02), Vector3(8, 0, side * 9))
		_sphere(torso, "jade", Vector3(0, 0.30, 0.19), 0.04, Vector3(0.8, 1.25, 0.45))
		# Layered lapels, inner robe, sash knot and hem embroidery studs.
		_box(torso, "hero_cloak", Vector3(-0.075, 0.36, 0.155), Vector3(0.07, 0.42, 0.025), Vector3(0, -12, 18))
		_box(torso, "hero_cloak", Vector3(0.075, 0.36, 0.155), Vector3(0.07, 0.42, 0.025), Vector3(0, 12, -18))
		_cyl(torso, "hero_cloak", Vector3(0, 0.34, 0.145), 0.055, 0.09, 0.30, Vector3(6, 0, 0), Vector3(1, 1, 0.45))
		_sphere(hips, "silver", Vector3(0.10, 0.0, 0.19), 0.045, Vector3(1.2, 0.8, 0.6))
		_box(hips, "hero_cloak", Vector3(0.14, -0.24, 0.20), Vector3(0.055, 0.42, 0.02), Vector3(7, 0, -7))
		_sphere(hips, "jade", Vector3(0.14, -0.46, 0.22), 0.032)
		for i in range(11):
			var ang := deg_to_rad(-75.0 + float(i) * 15.0)
			_sphere(hips, "silver", Vector3(sin(ang) * 0.315, -0.86, cos(ang) * 0.255 + 0.05), 0.016)
		# Swept fringe and silver hair crown.
		_box(head, "hair", Vector3(-0.045, 0.235, 0.085), Vector3(0.16, 0.055, 0.06), Vector3(0, 0, 14))
		_box(head, "hair", Vector3(0.055, 0.225, 0.08), Vector3(0.13, 0.05, 0.055), Vector3(0, 0, -18))
		_torus(head, "silver", Vector3(0, 0.30, -0.05), 0.075, 0.095, Vector3(18, 0, 0))
		# Gu gourd at the hip.
		var gourd := _node(hips, Vector3(-0.31, -0.02, 0.10))
		_sphere(gourd, "jade", Vector3(0, -0.05, 0), 0.07)
		_sphere(gourd, "hero_robe", Vector3(0, -0.18, 0), 0.095)
		_cyl(gourd, "gold", Vector3(0, 0.05, 0), 0.03, 0.04, 0.07)
	elif identity == "elder":
		_cyl(head, "elder_robe", Vector3(0, 0.34, -0.02), 0.10, 0.17, 0.24)
		_torus(head, "gold", Vector3(0, 0.24, -0.02), 0.15, 0.185)
		_sphere(head, "jade", Vector3(0, 0.48, -0.02), 0.05)
		# Long silver beard.
		_cyl(head, "beard", Vector3(0, -0.28, 0.13), 0.13, 0.02, 0.72, Vector3(7, 0, 0), Vector3(1, 1, 0.62))
		_sphere(head, "beard", Vector3(0, 0.02, 0.12), 0.13, Vector3(1.05, 0.8, 0.7))
		for yy in [0.30, -0.18, -0.55]:
			_torus(torso if yy > 0.0 else hips, "gold", Vector3(0, yy, 0.24 if yy > 0.0 else 0.34), 0.055, 0.075, Vector3.ZERO, Vector3(1, 1, 0.4))
		# Staff with jade orb in the right hand area.
		var staff := _node(root, Vector3(0.52, 0, 0.12))
		_cyl(staff, "leather", Vector3(0, 0.85, 0), 0.028, 0.034, 1.7)
		_sphere(staff, "jade", Vector3(0, 1.78, 0), 0.085)
		_torus(staff, "gold", Vector3(0, 1.66, 0), 0.055, 0.075)
	elif identity == "guard":
		_sphere(head, "steel", Vector3(0, 0.20, -0.02), 0.21, Vector3(1, 0.82, 1))
		_cyl(head, "steel", Vector3(0, 0.16, 0), 0.24, 0.25, 0.05)
		_box(head, "red", Vector3(0, 0.40, -0.02), Vector3(0.05, 0.16, 0.30))
		for side in [-1.0, 1.0]:
			_sphere(torso, "steel", Vector3(side * 0.34, 0.50, 0), 0.17, Vector3(1.15, 0.75, 1.15))
			_torus(torso, "red", Vector3(side * 0.34, 0.42, 0), 0.13, 0.16)
		for yy in [0.38, 0.26, 0.14]:
			_box(torso, "steel", Vector3(0, yy, 0.20), Vector3(0.40, 0.035, 0.03))
		_sphere(torso, "red", Vector3(0, 0.26, 0.23), 0.055, Vector3(0.8, 1.2, 0.45))
		for row in range(3):
			for col in range(5):
				_sphere(torso, "steel", Vector3(-0.16 + float(col) * 0.08, 0.42 - float(row) * 0.11, 0.185),
					0.042, Vector3(1, 0.85, 0.38))
		_box(head, "steel", Vector3(0, 0.34, -0.02), Vector3(0.035, 0.10, 0.34))
		var spear := _node(root, Vector3(0.55, 0, 0.10))
		_cyl(spear, "leather", Vector3(0, 0.95, 0), 0.026, 0.03, 1.9)
		_cyl(spear, "steel", Vector3(0, 2.02, 0), 0.0, 0.07, 0.34, Vector3.ZERO, Vector3(1, 1, 0.35))
		_box(spear, "red", Vector3(0.07, 1.72, 0), Vector3(0.16, 0.30, 0.02), Vector3(0, 0, 8))
	return {"root": root, "hips": hips, "torso": torso, "head": head, "arms": arms, "legs": legs}

func _pose(rig: Dictionary, state: String, frame: int) -> void:
	var t := float(frame) / 6.0 * TAU
	var hips: Node3D = rig["hips"]
	var torso: Node3D = rig["torso"]
	var arms: Array = rig["arms"]
	var legs: Array = rig["legs"]
	match state:
		"idle":
			hips.position.y = 0.92 + sin(t) * 0.012
			arms[0].rotation_degrees.x = sin(t) * 4.0
			arms[1].rotation_degrees.x = -sin(t) * 4.0
		"walk":
			hips.position.y = 0.92 + absf(sin(t)) * 0.035
			legs[0].rotation_degrees.x = sin(t) * 34.0
			legs[1].rotation_degrees.x = -sin(t) * 34.0
			arms[0].rotation_degrees.x = -sin(t) * 26.0
			arms[1].rotation_degrees.x = sin(t) * 26.0
			torso.rotation_degrees.y = sin(t) * 5.0
		"run":
			hips.position.y = 0.94 + absf(sin(t)) * 0.06
			torso.rotation_degrees.x = 13.0
			legs[0].rotation_degrees.x = sin(t) * 52.0
			legs[1].rotation_degrees.x = -sin(t) * 52.0
			arms[0].rotation_degrees.x = -sin(t) * 44.0
			arms[1].rotation_degrees.x = sin(t) * 44.0
		"cast":
			var raise := 0.5 + 0.5 * sin(t - PI * 0.5)
			hips.position.y = 0.90 + raise * 0.05
			arms[0].rotation_degrees = Vector3(-118.0 * raise, 0, -24.0 * raise)
			arms[1].rotation_degrees = Vector3(-118.0 * raise, 0, 24.0 * raise)
			torso.rotation_degrees.x = -7.0 * raise
			# Glowing Gu rune ring around the caster.
			_torus(rig["root"], "jade", Vector3(0, 0.06, 0), 0.52, 0.58, Vector3.ZERO, Vector3(1, 1, 0.72))
			for i in range(6):
				var a := t + float(i) * TAU / 6.0
				_sphere(rig["root"], "jade", Vector3(cos(a) * 0.55, 0.35 + 0.3 * raise + sin(a * 2.0) * 0.08, sin(a) * 0.40), 0.045)

func _sword(state: String, frame: int) -> Node3D:
	var root := Node3D.new()
	var bob := sin(float(frame) / 6.0 * TAU) * 0.03
	var blade := _node(root, Vector3(0, 0.55 + bob, 0), Vector3(0, 0, 0))
	# Blade points +Z (facing), flat and wide like a flying sword platform.
	_box(blade, "blade", Vector3(0, 0, 0.35), Vector3(0.30, 0.045, 1.35))
	_cyl(blade, "blade", Vector3(0, 0, 1.22), 0.0, 0.15, 0.42, Vector3(90, 0, 0), Vector3(1, 1, 0.16))
	_box(blade, "jade", Vector3(0, 0.035, 0.35), Vector3(0.055, 0.02, 1.25))
	_box(blade, "gold", Vector3(0, 0, -0.38), Vector3(0.52, 0.09, 0.10))
	_cyl(blade, "dark", Vector3(0, 0, -0.62), 0.055, 0.055, 0.42, Vector3(90, 0, 0))
	_sphere(blade, "jade", Vector3(0, 0.02, -0.38), 0.075, Vector3(1, 0.7, 1))
	_sphere(blade, "gold", Vector3(0, 0, -0.88), 0.07)
	for side in [-1.0, 1.0]:
		_box(blade, "silver", Vector3(side * 0.20, -0.01, 0.30), Vector3(0.05, 0.03, 1.1))
	return root

func _wings(layer: String, state: String, frame: int) -> Node3D:
	var root := Node3D.new()
	var flap := sin(float(frame) / 6.0 * TAU) * (16.0 if state == "move" else 7.0)
	for side in [-1.0, 1.0]:
		var wing := _node(root, Vector3(side * 0.08, 1.42, -0.16), Vector3(0, side * -14.0, side * (18.0 + flap)))
		# Bone arm segments.
		_cyl(wing, "bone", Vector3(side * 0.34, 0.10, 0), 0.035, 0.05, 0.72, Vector3(0, 0, 90 - side * 16))
		_cyl(wing, "bone", Vector3(side * 0.78, 0.26, 0), 0.02, 0.035, 0.62, Vector3(0, 0, 90 - side * 38))
		_sphere(wing, "bone", Vector3(side * 0.66, 0.20, 0), 0.07)
		# Layered membrane feathers.
		for i in range(5):
			var fx: float = side * (0.28 + float(i) * 0.17)
			var fy: float = -0.08 - float(i) * 0.055
			var length: float = 0.62 - float(i) * 0.055
			_sphere(wing, "membrane" if i % 2 == 0 else "bone", Vector3(fx, fy, -0.02), 0.16,
				Vector3(0.55, length / 0.32, 0.16), Vector3(0, 0, side * (12.0 + float(i) * 7.0)))
		_sphere(wing, "jade", Vector3(side * 0.66, 0.20, 0.05), 0.04)
	if layer == "front":
		root.scale = Vector3(0.82, 0.82, 0.82)
		root.position = Vector3(0, -0.18, 0.10)
	return root

func _setup_stage() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(256, 384)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_4X
	root.add_child(viewport)
	world = Node3D.new()
	viewport.add_child(world)
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.72, 0.82, 0.88)
	environment.ambient_light_energy = 0.50
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = environment
	world.add_child(env)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.35
	world.add_child(camera)
	camera.look_at_from_position(Vector3(0, 3.4, 5.9), Vector3(0, 0.92, 0), Vector3.UP)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_energy = 1.55
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.shadow_enabled = true
	world.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-35, 145, 0)
	rim.light_energy = 0.95
	rim.light_color = Color(0.55, 0.95, 0.90)
	world.add_child(rim)

func _render_one(model: Node3D, yaw: float, path: String) -> void:
	var holder := Node3D.new()
	holder.rotation_degrees.y = yaw
	holder.add_child(model)
	world.add_child(holder)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img := viewport.get_texture().get_image()
	img.save_png(path)
	holder.queue_free()
	await process_frame

func _run() -> void:
	_palette()
	_setup_stage()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var jobs := [
		["hero", ["idle", "walk", "run", "cast"]],
		["elder", ["idle", "walk"]],
		["guard", ["idle", "walk"]],
	]
	var filter := OS.get_cmdline_user_args()
	for job in jobs:
		var identity: String = job[0]
		if filter.size() > 0 and filter[0] != identity:
			continue
		for state in job[1]:
			if filter.size() > 1 and filter[1] != state:
				continue
			for dir_index in range(8):
				for frame in range(6):
					var rig := _humanoid(identity)
					_pose(rig, state, frame)
					await _render_one(rig["root"], YAWS[dir_index],
						"%s/%s_%s_%s_%d.png" % [OUT_DIR, identity, state, DIRS[dir_index], frame])
			print("done ", identity, " ", state)
	for state in ["idle", "move"]:
		if filter.size() > 0 and filter[0] != "sword":
			break
		for dir_index in range(8):
			for frame in range(6):
				await _render_one(_sword(state, frame), YAWS[dir_index],
					"%s/sword_%s_%s_%d.png" % [OUT_DIR, state, DIRS[dir_index], frame])
		print("done sword ", state)
	for layer in (["back", "front"] if filter.size() == 0 or filter[0] == "wings" else []):
		for state in ["idle", "move"]:
			for dir_index in range(8):
				for frame in range(6):
					await _render_one(_wings(layer, state, frame), YAWS[dir_index],
						"%s/wings_%s_%s_%s_%d.png" % [OUT_DIR, layer, state, DIRS[dir_index], frame])
			print("done wings ", layer, " ", state)
	print("PRERENDER COMPLETE")
	quit()
