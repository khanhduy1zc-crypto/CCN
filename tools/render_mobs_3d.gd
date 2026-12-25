extends SceneTree
## Pre-render pipeline: stylized low-poly 3D mobs (wolf / wolf king / boar)
## rendered with an orthographic isometric camera into smooth sprite frames.
## Run under a virtual display so the Compatibility renderer can draw:
##   xvfb-run -a godot --path . --resolution 384x288 \
##     -s tools/render_mobs_3d.gd -- --out=/abs/frames [--only=wolf:idle]
## Frames are then composited into 128x96-cell atlases by
## tools/compose_mobs_3d.py. Model forward is +Z; direction rows are
## S, SE, E, NE, N, NW, W, SW (yaw = row * 45 degrees).

const RENDER_W := 384
const RENDER_H := 288
const STATES := {
	"wolf": ["idle", "walk", "run", "attack", "hit", "death"],
	"wolf_crazy": ["idle", "walk", "run", "attack", "hit", "death"],
	"wolf_king": ["idle", "walk", "run", "attack", "hit", "death"],
	"boar": ["idle", "walk", "run", "charge", "attack", "hit", "death"],
}

var _mats: Dictionary = {}
var _fur_tex: ImageTexture = null


func _fur_texture() -> ImageTexture:
	if _fur_tex != null:
		return _fur_tex
	# Streaky grayscale fur grain multiplied over albedo so surfaces read as
	# layered hair instead of smooth plastic. Deterministic LCG noise.
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var seed_value := 1234567
	var columns: Array = []
	for x in range(size):
		seed_value = (seed_value * 1103515245 + 12345) % 2147483648
		columns.append(0.68 + float(seed_value % 1000) / 1000.0 * 0.48)
	for y in range(size):
		for x in range(size):
			seed_value = (seed_value * 1103515245 + 12345) % 2147483648
			var streak: float = columns[(x + y / 6) % size]
			var grain := 0.92 + float(seed_value % 1000) / 1000.0 * 0.16
			var v := clampf(streak * grain, 0.5, 1.18)
			img.set_pixel(x, y, Color(v, v, v))
	_fur_tex = ImageTexture.create_from_image(img)
	return _fur_tex


func _mat(color: Color, rough: float = 0.82, emission: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%f|%f" % [color.to_html(), rough, emission]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.albedo_texture = _fur_texture()
	m.uv1_scale = Vector3(3.0, 3.0, 3.0)
	m.roughness = rough
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	_mats[key] = m
	return m


func _add(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3,
		rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 24
	s.rings = 16
	return s


func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 18
	c.rings = 8
	return c


func _cyl(r_top: float, r_bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bottom
	c.height = h
	c.radial_segments = 20
	return c


func _cone(r: float, h: float) -> CylinderMesh:
	return _cyl(0.001, r, h)


func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.position = pos
	parent.add_child(p)
	return p


func _leg(parent: Node3D, pos: Vector3, fur: Material, paw: Material,
		claw: Material, upper_r: float, length: float, thick: float) -> Node3D:
	var hip := _pivot(parent, pos)
	_add(hip, _capsule(upper_r, length), fur, Vector3(0, -length * 0.42, 0),
		Vector3.ZERO, Vector3(thick, 1.0, thick))
	var foot_y := -length + 0.045
	_add(hip, _sphere(0.085), paw, Vector3(0, foot_y, 0.045), Vector3.ZERO,
		Vector3(1.0, 0.55, 1.45))
	for i in range(-1, 2):
		_add(hip, _cone(0.02, 0.09), claw, Vector3(i * 0.05, foot_y - 0.01, 0.16),
			Vector3(105, 0, 0))
	# feathering fur down the back of the leg + toe separations
	for i in range(3):
		_add(hip, _cone(0.055, 0.2), fur, Vector3(0, -length * (0.35 + i * 0.22), -upper_r * 0.95),
			Vector3(155, 0, 0), Vector3(0.7, 1.0, 0.6))
	for i in range(-1, 2):
		_add(hip, _sphere(0.042), paw, Vector3(i * 0.055, foot_y + 0.005, 0.11),
			Vector3.ZERO, Vector3(0.9, 0.6, 1.2))
	return hip


func _build_wolf(pal: Dictionary) -> Dictionary:
	var root := Node3D.new()
	var body := _pivot(root, Vector3(0, 0.66, 0))
	var fur: Material = _mat(pal.fur)
	var dark: Material = _mat(pal.dark)
	var light: Material = _mat(pal.light)
	var mane: Material = _mat(pal.mane)
	var glow: Material = _mat(pal.glow, 0.4, pal.glow_energy)
	# torso: chest + hips + belly shading
	_add(body, _sphere(0.5), fur, Vector3(0, 0.02, 0.18), Vector3.ZERO, Vector3(0.66, 0.72, 1.05))
	_add(body, _sphere(0.5), fur, Vector3(0, 0.05, -0.42), Vector3.ZERO, Vector3(0.62, 0.68, 0.85))
	_add(body, _sphere(0.5), light, Vector3(0, -0.16, 0.05), Vector3.ZERO, Vector3(0.52, 0.5, 1.25))
	_add(body, _sphere(0.5), dark, Vector3(0, 0.22, -0.08), Vector3.ZERO, Vector3(0.58, 0.5, 1.5))
	# spine mane spikes
	for i in range(7):
		var z := 0.48 - i * 0.19
		var h: float = 0.34 - abs(i - 2) * 0.035
		_add(body, _cone(0.11, h), mane, Vector3(0, 0.42, z), Vector3(-38, 0, 0),
			Vector3(0.55, 1.0, 1.0))
		if pal.get("royal", false):
			_add(body, _cone(0.045, h * 0.55), glow, Vector3(0, 0.52, z - 0.07),
				Vector3(-38, 0, 0), Vector3(0.5, 1.0, 1.0))
	# neck ruff
	for i in range(8):
		var a := TAU * i / 8.0
		_add(body, _cone(0.13, 0.42), mane,
			Vector3(sin(a) * 0.3, 0.16 + cos(a) * 0.3, 0.52),
			Vector3(90 + cos(a) * 55, 0, -sin(a) * 55), Vector3(0.7, 1.0, 0.7))
	# head
	var head := _pivot(body, Vector3(0, 0.3, 0.72))
	_add(head, _sphere(0.5), fur, Vector3.ZERO, Vector3.ZERO, Vector3(0.52, 0.5, 0.58))
	_add(head, _sphere(0.5), light, Vector3(0, -0.13, 0.1), Vector3.ZERO, Vector3(0.4, 0.34, 0.48))
	for sx in [-1.0, 1.0]:
		_add(head, _cone(0.16, 0.44), mane, Vector3(sx * 0.24, -0.08, -0.05),
			Vector3(160, 0, sx * 28), Vector3(0.6, 1.0, 0.8))
		_add(head, _cone(0.1, 0.3), dark, Vector3(sx * 0.15, 0.3, -0.04),
			Vector3(-12, 0, sx * -14), Vector3(0.75, 1.0, 0.55))
		_add(head, _cone(0.05, 0.18), _mat(Color(0.85, 0.62, 0.62)),
			Vector3(sx * 0.15, 0.29, 0.01), Vector3(-12, 0, sx * -14), Vector3(0.7, 1.0, 0.4))
		_add(head, _sphere(0.042), glow, Vector3(sx * 0.14, 0.07, 0.235))
		_add(head, _sphere(0.016), _mat(Color(0.05, 0.05, 0.08)), Vector3(sx * 0.14, 0.07, 0.265))
	# snout + nose + jaw + teeth
	_add(head, _cyl(0.1, 0.17, 0.42), fur, Vector3(0, -0.05, 0.36), Vector3(96, 0, 0),
		Vector3(0.95, 1.0, 0.8))
	_add(head, _sphere(0.075), _mat(Color(0.08, 0.07, 0.1), 0.35), Vector3(0, -0.01, 0.57),
		Vector3.ZERO, Vector3(1.1, 0.8, 0.8))
	var jaw := _pivot(head, Vector3(0, -0.16, 0.14))
	_add(jaw, _cyl(0.07, 0.12, 0.38), light, Vector3(0, -0.02, 0.2), Vector3(94, 0, 0),
		Vector3(0.9, 1.0, 0.6))
	_add(jaw, _sphere(0.09), _mat(Color(0.72, 0.3, 0.38), 0.5), Vector3(0, 0.015, 0.24),
		Vector3.ZERO, Vector3(0.75, 0.32, 1.5))
	var tooth: Material = _mat(Color(0.96, 0.94, 0.88), 0.35)
	for sx in [-1.0, 1.0]:
		_add(head, _cone(0.028, 0.13), tooth, Vector3(sx * 0.09, -0.17, 0.48), Vector3(180, 0, 0))
		_add(jaw, _cone(0.024, 0.1), tooth, Vector3(sx * 0.07, 0.05, 0.4))
	if pal.get("royal", false):
		_add(head, _sphere(0.055), glow, Vector3(0, 0.24, 0.2), Vector3.ZERO, Vector3(0.8, 1.25, 0.6))
		var ring := TorusMesh.new()
		ring.inner_radius = 0.3
		ring.outer_radius = 0.345
		ring.rings = 28
		ring.ring_segments = 10
		_add(body, ring, glow, Vector3(0, 0.05, 0.42), Vector3(18, 0, 0))
	# tail: three tapering segments
	var tail := _pivot(body, Vector3(0, 0.14, -0.78))
	var seg := tail
	var tail_segs: Array = []
	for i in range(3):
		var p := _pivot(seg, Vector3(0, 0.02, -0.2) if i > 0 else Vector3.ZERO)
		var r := 0.15 - i * 0.03
		_add(p, _sphere(0.5), mane if i == 2 else fur, Vector3(0, 0, -0.13),
			Vector3.ZERO, Vector3(r * 1.5, r * 1.5, 0.55))
		tail_segs.append(p)
		seg = p
	# muscle masses: shoulders, thighs, chest
	for sx in [-1.0, 1.0]:
		_add(body, _sphere(0.5), fur, Vector3(sx * 0.24, -0.08, 0.4), Vector3.ZERO, Vector3(0.34, 0.62, 0.55))
		_add(body, _sphere(0.5), fur, Vector3(sx * 0.25, -0.04, -0.52), Vector3.ZERO, Vector3(0.38, 0.7, 0.62))
		# flank stripes + scar (thin raised bands hugging the coat)
		for i in range(3):
			_add(body, _cyl(0.02, 0.02, 0.34), dark, Vector3(sx * 0.335, 0.12, 0.05 - i * 0.24),
				Vector3(18, 0, sx * 24), Vector3(0.5, 1.0, 1.0))
		_add(body, _cyl(0.014, 0.014, 0.3), _mat(Color(0.82, 0.74, 0.68), 0.6),
			Vector3(sx * 0.36, 0.02, 0.42), Vector3(-32, 0, sx * 18), Vector3(0.5, 1.0, 1.0))
		_add(body, _cyl(0.011, 0.011, 0.16), _mat(Color(0.82, 0.74, 0.68), 0.6),
			Vector3(sx * 0.365, 0.02, 0.42), Vector3(58, 0, sx * 18), Vector3(0.5, 1.0, 1.0))
	# layered mane: second offset row of spikes + chest/cheek tufts
	for i in range(8):
		var z2 := 0.56 - i * 0.18
		for sx in [-1.0, 1.0]:
			_add(body, _cone(0.09, 0.3), dark, Vector3(sx * 0.13, 0.36, z2),
				Vector3(-42, 0, sx * 26), Vector3(0.5, 1.0, 0.9))
	for i in range(5):
		_add(body, _cone(0.1, 0.34), mane, Vector3((i - 2) * 0.11, -0.34, 0.52),
			Vector3(168, 0, (i - 2) * 9), Vector3(0.6, 1.0, 0.7))
	# brow ridges, nostrils, tooth rows
	for sx in [-1.0, 1.0]:
		_add(head, _cyl(0.035, 0.05, 0.2), dark, Vector3(sx * 0.14, 0.16, 0.22),
			Vector3(78, 0, sx * 38), Vector3(0.8, 1.0, 0.7))
		_add(head, _sphere(0.026), _mat(Color(0.04, 0.03, 0.05), 0.4),
			Vector3(sx * 0.045, -0.015, 0.63))
		for i in range(3):
			_add(head, _cone(0.016, 0.07), tooth, Vector3(sx * (0.05 + i * 0.035), -0.155, 0.42 - i * 0.07), Vector3(180, 0, 0))
			_add(jaw, _cone(0.014, 0.055), tooth, Vector3(sx * (0.04 + i * 0.03), 0.045, 0.34 - i * 0.06))
	if pal.get("royal", false):
		for i in range(6):
			_add(body, _sphere(0.032), glow, Vector3(0, 0.47, 0.4 - i * 0.2))
	# legs
	var legs := {}
	legs.fl = _leg(body, Vector3(-0.21, -0.18, 0.42), fur, dark, tooth, 0.088, 0.52, 0.92)
	legs.fr = _leg(body, Vector3(0.21, -0.18, 0.42), fur, dark, tooth, 0.088, 0.52, 0.92)
	legs.bl = _leg(body, Vector3(-0.22, -0.16, -0.5), fur, dark, tooth, 0.11, 0.54, 1.05)
	legs.br = _leg(body, Vector3(0.22, -0.16, -0.5), fur, dark, tooth, 0.11, 0.54, 1.05)
	return {"root": root, "body": body, "head": head, "jaw": jaw,
		"tail_segs": tail_segs, "legs": legs, "kind": "wolf"}


func _build_boar(pal: Dictionary) -> Dictionary:
	var root := Node3D.new()
	var body := _pivot(root, Vector3(0, 0.64, 0))
	var fur: Material = _mat(pal.fur)
	var dark: Material = _mat(pal.dark)
	var light: Material = _mat(pal.light)
	var bristle: Material = _mat(pal.mane)
	var mud: Material = _mat(Color(0.32, 0.24, 0.16), 0.95)
	var glow: Material = _mat(pal.glow, 0.4, pal.glow_energy)
	# bulky barrel body + shoulder hump
	_add(body, _sphere(0.5), fur, Vector3(0, 0, -0.05), Vector3.ZERO, Vector3(0.85, 0.82, 1.35))
	_add(body, _sphere(0.5), fur, Vector3(0, 0.16, 0.34), Vector3.ZERO, Vector3(0.8, 0.78, 0.85))
	_add(body, _sphere(0.5), light, Vector3(0, -0.24, -0.02), Vector3.ZERO, Vector3(0.68, 0.55, 1.2))
	_add(body, _sphere(0.5), dark, Vector3(0, 0.26, -0.1), Vector3.ZERO, Vector3(0.72, 0.55, 1.35))
	# mud patches
	var mud_spots := [Vector3(0.36, -0.18, 0.25), Vector3(-0.38, -0.1, -0.3),
		Vector3(0.3, 0.12, -0.55), Vector3(-0.33, -0.26, 0.05)]
	for spot in mud_spots:
		_add(body, _sphere(0.16), mud, spot, Vector3.ZERO, Vector3(0.45, 0.8, 1.1))
	# spine bristles
	for i in range(9):
		var z := 0.55 - i * 0.16
		var h: float = 0.4 - abs(i - 3) * 0.03
		_add(body, _cone(0.11, h), bristle, Vector3(0, 0.48 - abs(z) * 0.12, z),
			Vector3(-30, 0, 0), Vector3(0.45, 1.0, 1.0))
	# head low and heavy
	var head := _pivot(body, Vector3(0, 0.0, 0.72))
	_add(head, _sphere(0.5), fur, Vector3.ZERO, Vector3.ZERO, Vector3(0.62, 0.6, 0.72))
	_add(head, _sphere(0.5), dark, Vector3(0, 0.2, -0.05), Vector3.ZERO, Vector3(0.55, 0.42, 0.6))
	for sx in [-1.0, 1.0]:
		_add(head, _cone(0.11, 0.26), dark, Vector3(sx * 0.24, 0.3, -0.08),
			Vector3(-20, 0, sx * -32), Vector3(0.8, 1.0, 0.5))
		_add(head, _sphere(0.05), glow, Vector3(sx * 0.2, 0.08, 0.26))
		_add(head, _sphere(0.019), _mat(Color(0.05, 0.03, 0.03)), Vector3(sx * 0.2, 0.08, 0.3))
		_add(head, _cone(0.13, 0.36), bristle, Vector3(sx * 0.3, -0.12, 0.02),
			Vector3(155, 0, sx * 35), Vector3(0.55, 1.0, 0.8))
	# snout disc + nostrils
	_add(head, _cyl(0.17, 0.21, 0.34), light, Vector3(0, -0.1, 0.4), Vector3(92, 0, 0),
		Vector3(1.05, 1.0, 0.85))
	_add(head, _cyl(0.16, 0.17, 0.07), _mat(Color(0.55, 0.38, 0.34), 0.55),
		Vector3(0, -0.11, 0.58), Vector3(92, 0, 0), Vector3(1.05, 1.0, 0.85))
	for sx in [-1.0, 1.0]:
		_add(head, _sphere(0.035), _mat(Color(0.16, 0.1, 0.1)), Vector3(sx * 0.07, -0.1, 0.62))
	var jaw := _pivot(head, Vector3(0, -0.3, 0.12))
	_add(jaw, _cyl(0.1, 0.15, 0.34), light, Vector3(0, -0.02, 0.2), Vector3(94, 0, 0),
		Vector3(1.0, 1.0, 0.6))
	# curved tusks: two angled ivory cones per side
	var tusk: Material = _mat(Color(1.0, 0.96, 0.85), 0.35)
	for sx in [-1.0, 1.0]:
		_add(head, _cone(0.058, 0.4), tusk, Vector3(sx * 0.21, -0.14, 0.46),
			Vector3(-18, 0, sx * -38))
		_add(head, _cone(0.035, 0.24), tusk, Vector3(sx * 0.3, 0.02, 0.44),
			Vector3(8, 0, sx * -18))
		var tusk_ring := TorusMesh.new()
		tusk_ring.inner_radius = 0.045
		tusk_ring.outer_radius = 0.062
		tusk_ring.rings = 14
		tusk_ring.ring_segments = 8
		_add(head, tusk_ring, _mat(Color(0.78, 0.7, 0.55), 0.5),
			Vector3(sx * 0.2, -0.2, 0.45), Vector3(24, 0, sx * -30))
	# curly tail
	var tail := _pivot(body, Vector3(0, 0.18, -0.72))
	var curl := TorusMesh.new()
	curl.inner_radius = 0.07
	curl.outer_radius = 0.1
	curl.rings = 16
	curl.ring_segments = 8
	_add(tail, curl, dark, Vector3(0, 0.06, -0.1), Vector3(0, 70, 0))
	# second bristle row, jowls, forehead wrinkles, mud splatter, scar
	for i in range(9):
		var z3 := 0.47 - i * 0.16
		for sx in [-1.0, 1.0]:
			_add(body, _cone(0.085, 0.34), dark, Vector3(sx * 0.14, 0.44 - abs(z3) * 0.12, z3),
				Vector3(-34, 0, sx * 30), Vector3(0.45, 1.0, 0.9))
	for sx in [-1.0, 1.0]:
		_add(head, _sphere(0.5), fur, Vector3(sx * 0.26, -0.2, 0.18), Vector3.ZERO, Vector3(0.36, 0.44, 0.5))
		_add(body, _sphere(0.5), fur, Vector3(sx * 0.3, -0.12, 0.4), Vector3.ZERO, Vector3(0.36, 0.66, 0.58))
		_add(body, _cyl(0.015, 0.015, 0.34), _mat(Color(0.8, 0.7, 0.62), 0.6),
			Vector3(sx * 0.43, 0.06, -0.15), Vector3(-26, 0, sx * 16), Vector3(0.5, 1.0, 1.0))
		for i in range(5):
			var a2 := i * 1.7 + (0.6 if sx > 0 else 0.0)
			_add(body, _sphere(0.05 + (i % 3) * 0.02), mud,
				Vector3(sx * 0.42, -0.28 + sin(a2) * 0.16, 0.3 - i * 0.18),
				Vector3.ZERO, Vector3(0.4, 0.8, 1.0))
	for i in range(3):
		var wrinkle := TorusMesh.new()
		wrinkle.inner_radius = 0.2 - i * 0.03
		wrinkle.outer_radius = 0.225 - i * 0.03
		wrinkle.rings = 20
		wrinkle.ring_segments = 8
		_add(head, wrinkle, dark, Vector3(0, 0.14 - i * 0.02, 0.3 - i * 0.1),
			Vector3(72, 0, 0), Vector3(1.0, 1.0, 0.55))
	# short thick legs
	var legs := {}
	legs.fl = _leg(body, Vector3(-0.26, -0.26, 0.42), fur, dark, tusk, 0.115, 0.42, 1.05)
	legs.fr = _leg(body, Vector3(0.26, -0.26, 0.42), fur, dark, tusk, 0.115, 0.42, 1.05)
	legs.bl = _leg(body, Vector3(-0.27, -0.26, -0.48), fur, dark, tusk, 0.125, 0.42, 1.1)
	legs.br = _leg(body, Vector3(0.27, -0.26, -0.48), fur, dark, tusk, 0.125, 0.42, 1.1)
	return {"root": root, "body": body, "head": head, "jaw": jaw,
		"tail_segs": [tail], "legs": legs, "kind": "boar"}


func _palette(skin: String) -> Dictionary:
	match skin:
		"wolf_king":
			return {"fur": Color(0.34, 0.22, 0.54), "dark": Color(0.12, 0.07, 0.26),
				"light": Color(0.66, 0.54, 0.92), "mane": Color(0.2, 0.12, 0.42),
				"glow": Color(0.2, 1.0, 0.88), "glow_energy": 1.6, "royal": true}
		"wolf_crazy":
			return {"fur": Color(0.48, 0.26, 0.27), "dark": Color(0.3, 0.16, 0.17),
				"light": Color(0.72, 0.5, 0.46), "mane": Color(0.38, 0.19, 0.2),
				"glow": Color(1.0, 0.32, 0.22), "glow_energy": 1.2}
		"boar":
			return {"fur": Color(0.46, 0.31, 0.2), "dark": Color(0.18, 0.11, 0.07),
				"light": Color(0.72, 0.54, 0.38), "mane": Color(0.12, 0.08, 0.05),
				"glow": Color(1.0, 0.2, 0.12), "glow_energy": 2.0}
		_:
			return {"fur": Color(0.36, 0.42, 0.56), "dark": Color(0.13, 0.16, 0.25),
				"light": Color(0.78, 0.84, 0.95), "mane": Color(0.16, 0.2, 0.32),
				"glow": Color(1.0, 0.68, 0.15), "glow_energy": 1.7}


func _pose(model: Dictionary, state: String, frame: int) -> void:
	var body: Node3D = model.body
	var head: Node3D = model.head
	var jaw: Node3D = model.jaw
	var legs: Dictionary = model.legs
	var base_y := 0.66 if model.kind == "wolf" else 0.64
	var t := frame / 6.0
	var ph := t * TAU
	body.position = Vector3(0, base_y, 0)
	body.rotation_degrees = Vector3.ZERO
	head.rotation_degrees = Vector3.ZERO
	jaw.rotation_degrees = Vector3(4, 0, 0)
	for key in legs:
		legs[key].rotation_degrees = Vector3.ZERO
	for i in range(model.tail_segs.size()):
		model.tail_segs[i].rotation_degrees = Vector3(-8, sin(ph + i * 0.9) * 10.0, 0)
	match state:
		"idle":
			body.position.y += sin(ph) * 0.015
			head.rotation_degrees = Vector3(sin(ph * 0.5) * 3.0, sin(ph) * 6.0, 0)
		"walk", "run", "charge":
			var amp := 26.0 if state == "walk" else 42.0
			var bob := 0.03 if state == "walk" else 0.07
			if state == "walk":
				legs.fl.rotation_degrees.x = sin(ph) * amp
				legs.br.rotation_degrees.x = sin(ph) * amp
				legs.fr.rotation_degrees.x = sin(ph + PI) * amp
				legs.bl.rotation_degrees.x = sin(ph + PI) * amp
			else:
				legs.fl.rotation_degrees.x = sin(ph) * amp
				legs.fr.rotation_degrees.x = sin(ph + 0.5) * amp
				legs.bl.rotation_degrees.x = sin(ph + PI) * amp
				legs.br.rotation_degrees.x = sin(ph + PI + 0.5) * amp
				body.rotation_degrees.x = sin(ph + 0.6) * 7.0
			body.position.y += abs(sin(ph)) * bob
			head.rotation_degrees.x = 6.0 if state == "charge" else sin(ph * 2.0) * 3.0
			if state == "charge":
				body.rotation_degrees.x = 9.0
				body.position.y -= 0.05
				jaw.rotation_degrees.x = 14.0
		"attack":
			var lunge := sin(t * PI)
			body.position.z += lunge * 0.24
			body.position.y += lunge * 0.1 - (1.0 - lunge) * 0.04
			body.rotation_degrees.x = -lunge * 10.0
			head.rotation_degrees.x = lunge * 16.0
			jaw.rotation_degrees.x = 6.0 + lunge * 34.0
			legs.fl.rotation_degrees.x = -lunge * 55.0
			legs.fr.rotation_degrees.x = -lunge * 45.0
			legs.bl.rotation_degrees.x = lunge * 30.0
			legs.br.rotation_degrees.x = lunge * 30.0
		"hit":
			var recoil := sin(t * PI)
			body.position.z -= recoil * 0.16
			body.rotation_degrees = Vector3(recoil * 9.0, 0, recoil * 7.0)
			head.rotation_degrees = Vector3(-recoil * 14.0, recoil * 18.0, 0)
			jaw.rotation_degrees.x = 6.0 + recoil * 22.0
		"death":
			var fall := clampf(t * 1.6, 0.0, 1.0)
			fall = fall * fall * (3.0 - 2.0 * fall)
			body.rotation_degrees.z = fall * 82.0
			body.position.y = lerpf(base_y, 0.34, fall)
			head.rotation_degrees.z = fall * 20.0
			jaw.rotation_degrees.x = 6.0 + fall * 18.0
			for key in legs:
				legs[key].rotation_degrees.x = fall * (24.0 if key in ["fl", "bl"] else -18.0)


func _init() -> void:
	var out_dir := OS.get_environment("HOME") + "/workspace/tmp-mobs3d/frames"
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var win := get_root()
	win.transparent_bg = true
	win.size = Vector2i(RENDER_W, RENDER_H)
	var scene := Node3D.new()
	win.add_child(scene)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.7, 0.85)
	e.ambient_light_energy = 0.85
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	scene.add_child(env)
	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-52, -38, 0)
	key_light.light_color = Color(1.0, 0.94, 0.84)
	key_light.light_energy = 1.7
	scene.add_child(key_light)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-30, 140, 0)
	rim.light_color = Color(0.55, 0.85, 1.0)
	rim.light_energy = 1.05
	scene.add_child(rim)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.5
	cam.look_at_from_position(Vector3(0, 2.35, 4.6), Vector3(0, 0.52, 0), Vector3.UP)
	scene.add_child(cam)
	var count := 0
	for skin in STATES:
		var pal := _palette(skin)
		var model: Dictionary = _build_boar(pal) if skin == "boar" else _build_wolf(pal)
		scene.add_child(model.root)
		for state in STATES[skin]:
			if only != "" and only != skin + ":" + state:
				continue
			for row in range(8):
				for frame in range(6):
					model.root.rotation_degrees = Vector3(0, row * 45.0, 0)
					_pose(model, state, frame)
					await process_frame
					await RenderingServer.frame_post_draw
					var img := win.get_texture().get_image()
					var path := "%s/%s_%s_%d_%d.png" % [out_dir, skin, state, row, frame]
					img.save_png(path)
					count += 1
		scene.remove_child(model.root)
		model.root.queue_free()
	print("rendered ", count, " frames to ", out_dir)
	quit()
