extends SceneTree

# Pre-renders stage-4 environment props as smooth 3D-style sprites.
# Round 2 matched farmhouse surface detail; round 3 makes detail READ
# at real 1280x720 camera size (user: 'co khac gi luc truoc dau?'):
# bigger tiles/features, stronger light contrast, larger lanterns with
# glow, life details (pots/firewood/vines), props ~8% larger in canvas.
# Procedural textures from tools/make_env_textures_3d.py (roof tiles,
# wood grain, coursed stone/moss, lantern paper, crystal facets, wet
# mud) are applied to stylized models with layered tile roofs, hip
# ridges, eave end-tiles, brackets and railings, photographed by an
# orthographic isometric camera, then downscaled by
# tools/compose_env_props_3d.py. No pixel art.
# Pipeline:
#   python3 tools/make_env_textures_3d.py
#   xvfb-run -a $GODOT_BIN --path . --script res://tools/render_env_props_3d.gd
#   python3 tools/compose_env_props_3d.py
# Raw 6x frames land in .scratch/raw/<name>.png

const OUT_DIR: String = "res://.scratch/raw"
const TEX_DIR: String = "res://.scratch/tex"
const SS: int = 6

# name -> [canvas_w, canvas_h, ortho_size, cam_height_offset]
const PROPS: Dictionary = {
	"nguyet_dinh": [224, 208, 5.4, 1.72],
	"den_da": [64, 104, 2.4, 1.04],
	"nguyet_thach": [104, 96, 1.98, 0.62],
	"bien_chi": [76, 104, 2.24, 1.02],
	"lau_say": [92, 112, 2.28, 0.86],
}

var _world: Node3D
var _tex_cache: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run")


func _mat(color: Color, roughness: float = 0.85, emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m


func _tex(name: String, tint: Color = Color.WHITE, roughness: float = 0.9,
		uv_scale: float = 1.0, emission: float = 0.0) -> StandardMaterial3D:
	if not _tex_cache.has(name):
		var path: String = ProjectSettings.globalize_path(
			TEX_DIR + "/" + name + ".png")
		var image: Image = Image.load_from_file(path)
		_tex_cache[name] = ImageTexture.create_from_image(image)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex_cache[name]
	m.albedo_color = tint
	m.roughness = roughness
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = tint
		m.emission_texture = _tex_cache[name]
		m.emission_energy_multiplier = emission
	return m


func _add(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3,
		rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3,
		rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(parent, mesh, mat, pos, rot)


func _cyl(parent: Node3D, r_top: float, r_bottom: float, height: float,
		mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO,
		sides: int = 24) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bottom
	mesh.height = height
	mesh.radial_segments = sides
	return _add(parent, mesh, mat, pos, rot)


func _sphere(parent: Node3D, radius: float, mat: Material, pos: Vector3,
		scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 32
	mesh.rings = 16
	return _add(parent, mesh, mat, pos, Vector3.ZERO, scl)


func _pyramid(parent: Node3D, radius: float, height: float, mat: Material,
		pos: Vector3) -> MeshInstance3D:
	# 4-sided cone rotated 45 degrees = square hip roof.
	return _cyl(parent, 0.02, radius, height, mat, pos, Vector3(0, 45, 0), 4)


func _beam_between(parent: Node3D, a: Vector3, b: Vector3, radius: float,
		mat: Material, sides: int = 10) -> MeshInstance3D:
	var dir: Vector3 = b - a
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = dir.length()
	mesh.radial_segments = sides
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = (a + b) * 0.5
	mi.basis = Basis(Quaternion(Vector3.UP, dir.normalized()))
	parent.add_child(mi)
	return mi


func _tiled_roof(parent: Node3D, half: float, base_y: float, height: float,
		layers: int, tint: Color) -> void:
	# Layered hip roof: stacked shrinking tile tiers (real stepped
	# silhouette), hip ridge rolls, eave end-tiles on camera sides.
	var tile_mat := _tex("roof_tiles", tint, 0.55, 1.35)
	var ridge_mat := _tex("roof_tiles", tint.darkened(0.38), 0.55, 0.9)
	var top_half: float = half * 0.16
	for i in layers:
		var t0: float = float(i) / layers
		var t1: float = float(i + 1) / layers
		var r_bottom: float = lerpf(half, top_half, t0) * sqrt(2.0)
		var r_top: float = lerpf(half, top_half, t1) * sqrt(2.0)
		var tier_h: float = height / layers * 1.55
		var y: float = base_y + height * (t0 + t1) * 0.5
		_cyl(parent, r_top, r_bottom, tier_h, tile_mat,
			Vector3(0, y, 0), Vector3(0, 45, 0), 4)
	# Hip ridges from eave corners to the top.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_beam_between(parent,
				Vector3(sx * half * 0.99, base_y + 0.02, sz * half * 0.99),
				Vector3(sx * top_half, base_y + height, sz * top_half),
				half * 0.07, ridge_mat, 10)
	# Ridge cap + eave end-tile rows (front + right, camera-facing).
	_box(parent, Vector3(top_half * 2.5, half * 0.09, top_half * 2.5),
		ridge_mat, Vector3(0, base_y + height + half * 0.03, 0))
	var ends: int = maxi(5, int(half * 6.5))
	for i in ends:
		var t: float = -half + 2.0 * half * (float(i) + 0.5) / ends
		_cyl(parent, half * 0.068, half * 0.068, half * 0.2, ridge_mat,
			Vector3(t, base_y - half * 0.02, half * 1.0),
			Vector3(90, 0, 0), 10)
		_cyl(parent, half * 0.068, half * 0.068, half * 0.2, ridge_mat,
			Vector3(half * 1.0, base_y - half * 0.02, t),
			Vector3(0, 0, 90), 10)


func _lantern(parent: Node3D, pos: Vector3, scale_f: float) -> void:
	var paper := _tex("lantern_paper", Color(1.18, 0.6, 0.26), 0.45, 1.0, 0.62)
	var cap := _tex("wood_dark", Color.WHITE, 0.8, 1.0)
	_cyl(parent, 0.02 * scale_f, 0.02 * scale_f, 0.3 * scale_f, cap,
		pos + Vector3(0, 0.34 * scale_f, 0))
	_cyl(parent, 0.13 * scale_f, 0.16 * scale_f, 0.07 * scale_f, cap,
		pos + Vector3(0, 0.2 * scale_f, 0))
	_sphere(parent, 0.26 * scale_f, paper, pos, Vector3(1, 0.92, 1))
	_cyl(parent, 0.16 * scale_f, 0.12 * scale_f, 0.07 * scale_f, cap,
		pos + Vector3(0, -0.2 * scale_f, 0))
	_cyl(parent, 0.015 * scale_f, 0.05 * scale_f, 0.22 * scale_f,
		_mat(Color("a33b2e"), 0.8), pos + Vector3(0, -0.34 * scale_f, 0),
		Vector3.ZERO, 8)


func _potted_plant(parent: Node3D, pos: Vector3, scale_f: float) -> void:
	# Terracotta pot + dense leafy ball, farmhouse life detail.
	_cyl(parent, 0.17 * scale_f, 0.12 * scale_f, 0.24 * scale_f,
		_mat(Color("9a5a3c"), 0.85), pos + Vector3(0, 0.12 * scale_f, 0),
		Vector3.ZERO, 12)
	_cyl(parent, 0.19 * scale_f, 0.19 * scale_f, 0.06 * scale_f,
		_mat(Color("7c4630"), 0.85), pos + Vector3(0, 0.26 * scale_f, 0),
		Vector3.ZERO, 12)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pos.x * 100.0) + 31
	for i in 9:
		var a: float = rng.randf_range(0.0, TAU)
		var r: float = rng.randf_range(0.0, 0.17) * scale_f
		_sphere(parent, rng.randf_range(0.1, 0.17) * scale_f,
			_mat(Color("3d7a36").lightened(rng.randf_range(0.0, 0.35)), 0.9),
			pos + Vector3(cos(a) * r,
				(0.42 + rng.randf_range(0.0, 0.22)) * scale_f,
				sin(a) * r), Vector3(1, 0.82, 1))


func _firewood(parent: Node3D, pos: Vector3, yaw: float) -> void:
	# Stacked log pile with pale cut ends, like beside the farmhouse.
	var bark := _tex("wood_dark", Color.WHITE, 0.9, 0.7)
	var cut := _mat(Color("d8b98a"), 0.85)
	var dir := Vector3(sin(deg_to_rad(yaw)), 0, cos(deg_to_rad(yaw)))
	var side := Vector3(dir.z, 0, -dir.x)
	for row in 3:
		for i in 4 - row:
			var c: Vector3 = pos + side * (float(i) - (3.0 - row) * 0.5) \
				* 0.17 + Vector3(0, 0.09 + row * 0.15, 0)
			_beam_between(parent, c - dir * 0.34, c + dir * 0.34,
				0.082, bark, 10)
			_sphere(parent, 0.082, cut, c + dir * 0.35, Vector3(1, 1, 0.35))


func _vine(parent: Node3D, base: Vector3, height: float,
		seed_v: int) -> void:
	# Climbing vine: dark stem + bright leaf blobs, reads at 1x.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var prev: Vector3 = base
	for i in 7:
		var t: float = float(i + 1) / 7.0
		var p: Vector3 = base + Vector3(sin(t * 9.0 + seed_v) * 0.13,
			height * t, cos(t * 7.0 + seed_v) * 0.13)
		_beam_between(parent, prev, p, 0.025, _mat(Color("2e4d26"), 0.9), 6)
		for j in 3:
			_sphere(parent, rng.randf_range(0.06, 0.1),
				_mat(Color("47863c").lightened(rng.randf_range(0.0, 0.4)),
					0.9),
				p + Vector3(rng.randf_range(-0.11, 0.11),
					rng.randf_range(-0.05, 0.08),
					rng.randf_range(-0.11, 0.11)), Vector3(1, 0.7, 1))
		prev = p


func _build_nguyet_dinh() -> Node3D:
	var n := Node3D.new()
	var stone := _tex("stone", Color.WHITE, 0.95, 1.6)
	var stone_mossy := _tex("stone_mossy", Color.WHITE, 0.95, 1.4)
	var floor_mat := _tex("flagstone", Color.WHITE, 0.92, 1.5)
	var wood := _tex("wood", Color.WHITE, 0.82, 1.0)
	var wood_dark := _tex("wood_dark", Color.WHITE, 0.85, 1.0)
	var moon := _mat(Color("eaf6ff"), 0.3, 1.15)
	# Stone platform: coursed base, flagstone floor, front/side steps.
	_box(n, Vector3(3.55, 0.3, 3.55), stone_mossy, Vector3(0, 0.15, 0))
	_box(n, Vector3(3.2, 0.16, 3.2), floor_mat, Vector3(0, 0.38, 0))
	for i in 3:
		var inset: float = 0.16 * i
		_box(n, Vector3(1.15 - inset, 0.13, 0.34), stone,
			Vector3(0, 0.07 + 0.12 * i, 1.92 - 0.17 * i))
		_box(n, Vector3(0.34, 0.13, 1.15 - inset), stone,
			Vector3(1.92 - 0.17 * i, 0.07 + 0.12 * i, 0))
	# Timber pillars on stone plinths, with bracket blocks.
	for sx in [-1.28, 1.28]:
		for sz in [-1.28, 1.28]:
			_cyl(n, 0.19, 0.23, 0.2, stone, Vector3(sx, 0.55, sz), Vector3.ZERO, 8)
			_cyl(n, 0.115, 0.135, 1.62, wood, Vector3(sx, 1.42, sz))
			_box(n, Vector3(0.34, 0.13, 0.34), wood_dark,
				Vector3(sx, 2.24, sz))
			_box(n, Vector3(0.5, 0.1, 0.16), wood_dark,
				Vector3(sx, 2.13, sz))
			_box(n, Vector3(0.16, 0.1, 0.5), wood_dark,
				Vector3(sx, 2.13, sz))
	# Beams on all sides + carved beam ends.
	for sz in [-1.28, 1.28]:
		_box(n, Vector3(3.0, 0.17, 0.15), wood_dark, Vector3(0, 2.18, sz))
	for sx in [-1.28, 1.28]:
		_box(n, Vector3(0.15, 0.17, 3.0), wood_dark, Vector3(sx, 2.18, 0))
	# Railing: top/bottom rails + dense balusters, camera sides.
	for side in 2:
		var fixed: float = 1.28
		if side == 0:
			_box(n, Vector3(2.7, 0.09, 0.11), wood, Vector3(0, 1.08, fixed))
			_box(n, Vector3(2.7, 0.07, 0.09), wood_dark,
				Vector3(0, 0.58, fixed))
		else:
			_box(n, Vector3(0.11, 0.09, 2.7), wood, Vector3(fixed, 1.08, 0))
			_box(n, Vector3(0.09, 0.07, 2.7), wood_dark,
				Vector3(fixed, 0.58, 0))
		for i in 11:
			var t: float = -1.2 + 0.24 * i
			if absf(t) < 0.34:
				continue  # entrance gap
			var pos := Vector3(t, 0.83, fixed) if side == 0 \
				else Vector3(fixed, 0.83, t)
			_cyl(n, 0.032, 0.038, 0.5, wood_dark, pos, Vector3.ZERO, 8)
			_sphere(n, 0.05, wood, pos + Vector3(0, 0.12, 0))
	# Two-tier tiled roof, grey-blue like the farmhouse.
	_box(n, Vector3(3.5, 0.13, 3.5), wood_dark, Vector3(0, 2.34, 0))
	_tiled_roof(n, 1.9, 2.42, 1.02, 5, Color(0.74, 0.8, 0.86))
	_box(n, Vector3(1.45, 0.3, 1.45), wood_dark, Vector3(0, 3.5, 0))
	for sx in [-0.55, 0.55]:
		for sz in [-0.55, 0.55]:
			_cyl(n, 0.07, 0.08, 0.34, wood, Vector3(sx, 3.55, sz))
	_tiled_roof(n, 1.0, 3.72, 0.66, 4, Color(0.78, 0.84, 0.9))
	_cyl(n, 0.05, 0.09, 0.22, _tex("stone", Color.WHITE, 0.9, 1.0),
		Vector3(0, 4.48, 0))
	_sphere(n, 0.17, moon, Vector3(0, 4.72, 0))
	# Paper lanterns + central moon orb on carved stone pedestal.
	for sx in [-0.92, 0.92]:
		_lantern(n, Vector3(sx, 1.68, 1.38), 1.45)
		_lantern(n, Vector3(1.38, 1.68, sx), 1.45)
	_cyl(n, 0.3, 0.42, 0.22, stone, Vector3(0, 0.56, 0), Vector3.ZERO, 8)
	_cyl(n, 0.17, 0.26, 0.44, stone_mossy, Vector3(0, 0.88, 0),
		Vector3.ZERO, 8)
	_cyl(n, 0.3, 0.22, 0.14, stone, Vector3(0, 1.16, 0), Vector3.ZERO, 8)
	_sphere(n, 0.38, moon, Vector3(0, 1.6, 0))
	# Round 3 life details, farmhouse-style: hanging plaque with moon
	# glyph, potted plants, firewood, vines, moss patches on the roof.
	var plaque := _box(n, Vector3(0.72, 0.42, 0.06), wood_dark,
		Vector3(0, 1.98, 1.36))
	plaque.rotation_degrees = Vector3(6, 0, 0)
	_cyl(n, 0.13, 0.13, 0.04, moon, Vector3(-0.14, 1.98, 1.41),
		Vector3(90, 0, 0))
	_cyl(n, 0.11, 0.11, 0.045, wood_dark, Vector3(-0.07, 2.0, 1.41),
		Vector3(90, 0, 0))
	_potted_plant(n, Vector3(-1.52, 0.42, 1.52), 1.15)
	_potted_plant(n, Vector3(1.58, 0.42, 1.1), 0.9)
	_potted_plant(n, Vector3(1.1, 0.42, 1.58), 0.8)
	_firewood(n, Vector3(-1.62, 0.3, 0.55), 90.0)
	_vine(n, Vector3(1.42, 0.45, 1.42), 1.75, 5)
	_vine(n, Vector3(-1.42, 0.45, 1.3), 1.3, 9)
	var moss_rng := RandomNumberGenerator.new()
	moss_rng.seed = 17
	for i in 12:
		var a: float = moss_rng.randf_range(-0.4, 1.9)
		var r: float = moss_rng.randf_range(1.05, 1.75)
		_sphere(n, moss_rng.randf_range(0.09, 0.17),
			_mat(Color("466e3a").lightened(moss_rng.randf_range(0.0, 0.18)),
				0.95),
			Vector3(cos(a) * r, 3.28 - r * 0.42, sin(a) * r),
			Vector3(1, 0.28, 1))
	return n


func _build_den_da() -> Node3D:
	var n := Node3D.new()
	var stone := _tex("stone", Color.WHITE, 0.95, 1.1)
	var stone_mossy := _tex("stone_mossy", Color.WHITE, 0.95, 1.1)
	var paper := _tex("lantern_paper", Color(1.22, 0.82, 0.42), 0.45, 1.0, 1.15)
	# Stacked stone base + shaft with collar rings.
	_cyl(n, 0.46, 0.56, 0.18, stone_mossy, Vector3(0, 0.09, 0),
		Vector3(0, 15, 0), 6)
	_cyl(n, 0.34, 0.44, 0.16, stone, Vector3(0, 0.26, 0), Vector3.ZERO, 6)
	_cyl(n, 0.15, 0.2, 0.58, stone, Vector3(0, 0.62, 0))
	_cyl(n, 0.24, 0.24, 0.09, stone_mossy, Vector3(0, 0.44, 0),
		Vector3.ZERO, 12)
	_cyl(n, 0.23, 0.23, 0.09, stone, Vector3(0, 0.86, 0), Vector3.ZERO, 12)
	_box(n, Vector3(0.62, 0.11, 0.62), stone, Vector3(0, 0.96, 0))
	# Firebox: corner posts, warm paper panels, lattice bars.
	_box(n, Vector3(0.46, 0.46, 0.46), paper, Vector3(0, 1.24, 0))
	for sx in [-0.22, 0.22]:
		for sz in [-0.22, 0.22]:
			_box(n, Vector3(0.09, 0.48, 0.09), stone, Vector3(sx, 1.24, sz))
	for t in [-0.11, 0.0, 0.11]:
		_box(n, Vector3(0.035, 0.42, 0.03), stone_mossy,
			Vector3(t, 1.24, 0.215))
		_box(n, Vector3(0.03, 0.42, 0.035), stone_mossy,
			Vector3(0.215, 1.24, t))
	_box(n, Vector3(0.58, 0.1, 0.58), stone, Vector3(0, 1.5, 0))
	# Mini tiled roof + moon jewel.
	_tiled_roof(n, 0.52, 1.56, 0.36, 4, Color(0.74, 0.8, 0.86))
	_cyl(n, 0.07, 0.1, 0.12, stone, Vector3(0, 1.97, 0))
	_sphere(n, 0.11, _mat(Color("cdeeff"), 0.3, 1.1), Vector3(0, 2.12, 0))
	# Moss tufts + pebbles at the foot.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 9:
		var a: float = rng.randf_range(0.0, TAU)
		var r: float = rng.randf_range(0.42, 0.62)
		_sphere(n, rng.randf_range(0.05, 0.1),
			_mat(Color("5d8148"), 0.95),
			Vector3(cos(a) * r, 0.03, sin(a) * r), Vector3(1, 0.45, 1))
	_vine(n, Vector3(0.2, 0.12, 0.2), 0.85, 23)
	_potted_plant(n, Vector3(0.52, 0.0, 0.42), 0.62)
	return n


func _build_nguyet_thach() -> Node3D:
	var n := Node3D.new()
	var rock := _tex("stone_mossy", Color(0.82, 0.88, 0.86), 0.95, 1.2)
	var crystal := _tex("crystal", Color(0.62, 0.85, 1.02, 0.96), 0.14, 1.0, 0.42)
	var crystal_deep := _tex("crystal", Color(0.42, 0.68, 0.98, 0.96),
		0.16, 1.0, 0.34)
	# Mossy rock bed: overlapping boulders + pebbles.
	_sphere(n, 0.66, rock, Vector3(0, -0.05, 0), Vector3(1.25, 0.32, 1.05))
	_sphere(n, 0.42, rock, Vector3(0.58, 0.0, 0.3), Vector3(1.1, 0.42, 1))
	_sphere(n, 0.36, rock, Vector3(-0.55, -0.02, 0.38), Vector3(1, 0.4, 1))
	_sphere(n, 0.3, rock, Vector3(0.1, -0.04, -0.5), Vector3(1.15, 0.38, 1))
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	for i in 14:
		var a: float = rng.randf_range(0.0, TAU)
		var r: float = rng.randf_range(0.55, 0.92)
		_sphere(n, rng.randf_range(0.05, 0.11),
			rock if i % 3 else _mat(Color("5d8148"), 0.95),
			Vector3(cos(a) * r, 0.02, sin(a) * r * 0.8),
			Vector3(1, 0.5, 1))
	# Faceted shards, big + small cluster.
	var shards: Array = [
		[0.0, 0.0, 1.42, 0.31, 0.0, 0.0],
		[-0.44, 0.2, 1.0, 0.23, 0.0, 14.0],
		[0.47, -0.1, 1.1, 0.25, -10.0, -12.0],
		[-0.22, -0.4, 0.74, 0.18, 12.0, 8.0],
		[0.3, 0.44, 0.66, 0.16, -14.0, -6.0],
		[-0.62, -0.18, 0.5, 0.12, 6.0, 20.0],
		[0.66, 0.28, 0.44, 0.11, -8.0, -18.0],
		[0.12, -0.58, 0.4, 0.1, 16.0, 4.0],
	]
	for i in shards.size():
		var s: Array = shards[i]
		var mat: Material = crystal if i % 2 == 0 else crystal_deep
		_cyl(n, 0.012, s[3], s[2], mat,
			Vector3(s[0], s[2] * 0.5 + 0.08, s[1]),
			Vector3(s[4], i * 24.0, s[5]), 6)
		# Bright core sliver inside the big shards.
		if i < 3:
			_cyl(n, 0.008, s[3] * 0.42, s[2] * 0.82,
				_mat(Color(0.8, 0.94, 1.0, 0.95), 0.08, 0.65),
				Vector3(s[0], s[2] * 0.45 + 0.08, s[1]),
				Vector3(s[4], i * 24.0 + 12.0, s[5]), 6)
	return n


func _build_bien_chi() -> Node3D:
	var n := Node3D.new()
	var wood := _tex("wood", Color.WHITE, 0.86, 0.8)
	var wood_dark := _tex("wood_dark", Color.WHITE, 0.88, 0.8)
	var stone := _tex("stone_mossy", Color.WHITE, 0.95, 1.0)
	var moon := _mat(Color("f2fbff"), 0.25, 1.6)
	# Post with grain, stone cairn base, moss.
	_cyl(n, 0.09, 0.125, 1.95, wood_dark, Vector3(0, 0.98, 0))
	_cyl(n, 0.14, 0.14, 0.08, wood, Vector3(0, 1.86, 0), Vector3.ZERO, 12)
	var rng := RandomNumberGenerator.new()
	rng.seed = 19
	for i in 11:
		var a: float = rng.randf_range(0.0, TAU)
		var r: float = rng.randf_range(0.14, 0.42)
		_sphere(n, rng.randf_range(0.09, 0.17),
			stone if i % 3 else _mat(Color("5d8148"), 0.95),
			Vector3(cos(a) * r, 0.04, sin(a) * r),
			Vector3(1.15, 0.55, 1))
	# Two carved planks with arrow tips, battens and nail heads.
	var planks: Array = [
		[Vector3(0.26, 1.66, -0.26), -3.0, 1.42],
		[Vector3(-0.24, 1.26, 0.24), 3.0, 1.26],
	]
	for p in planks:
		var pos: Vector3 = p[0]
		var tilt: float = p[1]
		var len_f: float = p[2]
		var plank := _box(n, Vector3(len_f, 0.31, 0.07), wood, pos)
		plank.rotation_degrees = Vector3(0, 45, tilt)
		var dir := Vector3(0.707, 0, -0.707) * signf(pos.x)
		var tip_pos: Vector3 = pos + dir * (len_f * 0.5 + 0.13)
		tip_pos.y -= 0.03 * signf(tilt)
		var tip := _cyl(n, 0.01, 0.22, 0.36, wood, tip_pos,
			Vector3(0, 45, -90.0 * signf(pos.x)), 4)
		tip.scale = Vector3(1, 1, 0.32)
		# Batten + nails near the post.
		var batten := _box(n, Vector3(0.09, 0.36, 0.1), wood_dark,
			pos - dir * (len_f * 0.32))
		batten.rotation_degrees = Vector3(0, 45, tilt)
		for dy in [-0.09, 0.09]:
			_sphere(n, 0.028, _mat(Color("3c3f45"), 0.45),
				pos - dir * (len_f * 0.32) + Vector3(0.05, dy, 0.05)
				* signf(pos.x))
	# Moon disc finial with crescent shadow disc.
	_cyl(n, 0.18, 0.18, 0.055, moon, Vector3(0, 2.12, 0), Vector3(55, 45, 0))
	_cyl(n, 0.15, 0.15, 0.06, _tex("wood_dark", Color.WHITE, 0.85, 1.0),
		Vector3(0.055, 2.15, 0.055), Vector3(55, 45, 0))
	# Small hanging lantern under the top plank.
	_lantern(n, Vector3(0.52, 1.3, -0.52), 0.85)
	return n


func _build_lau_say() -> Node3D:
	var n := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261225
	var greens: Array = [Color("2e6b2e"), Color("4da33c"), Color("265c28"),
		Color("63b84a"), Color("86c95a")]
	var cattail := _tex("wood_dark", Color(0.85, 0.62, 0.42), 0.9, 0.6)
	# Wet mud mound with ripple texture + stones.
	_sphere(n, 0.52, _tex("mud", Color(0.72, 0.8, 0.72), 0.7, 1.2),
		Vector3(0, -0.07, 0), Vector3(1.3, 0.24, 1.05))
	for i in 7:
		var a: float = rng.randf_range(0.0, TAU)
		var r: float = rng.randf_range(0.5, 0.72)
		_sphere(n, rng.randf_range(0.05, 0.1),
			_tex("stone_mossy", Color.WHITE, 0.95, 1.0),
			Vector3(cos(a) * r, 0.02, sin(a) * r * 0.8),
			Vector3(1.1, 0.5, 1))
	# Dense two-segment bent blades + wide leaves + cattails.
	for i in 42:
		var angle: float = rng.randf_range(0.0, TAU)
		var dist: float = rng.randf_range(0.04, 0.52)
		var x: float = cos(angle) * dist
		var z: float = sin(angle) * dist * 0.8
		var height: float = rng.randf_range(1.05, 1.9)
		var lean := Vector3(rng.randf_range(-8, 8), 0, rng.randf_range(-8, 8))
		var mat := _mat(greens[i % greens.size()], 0.78)
		var lower_h: float = height * 0.58
		_cyl(n, 0.03, 0.05, lower_h, mat,
			Vector3(x, lower_h * 0.5, z), lean, 7)
		var bend := lean + Vector3(rng.randf_range(-13, 13), 0,
			rng.randf_range(-13, 13))
		var upper_h: float = height * 0.46
		var joint := Vector3(x - lean.z * 0.009, lower_h,
			z + lean.x * 0.009)
		_cyl(n, 0.006, 0.028, upper_h, mat,
			joint + Vector3(-bend.z * 0.004, upper_h * 0.48,
				bend.x * 0.004), bend, 6)
		if i % 4 == 0:
			var top := Vector3(x - lean.z * 0.014, height * 0.9, z)
			_cyl(n, 0.06, 0.07, 0.44, cattail, top, lean, 10)
			_cyl(n, 0.006, 0.012, 0.22, mat,
				top + Vector3(0, 0.28, 0), lean, 6)
		if i % 2 == 0:
			var leaf_h: float = height * rng.randf_range(0.5, 0.78)
			var leaf := _cyl(n, 0.003, 0.065, leaf_h, mat,
				Vector3(x * 1.45, leaf_h * 0.4, z * 1.45),
				Vector3(rng.randf_range(-20, 20), rng.randf_range(0, 180),
					rng.randf_range(-20, 20)), 6)
			leaf.scale = Vector3(1, 1, 0.32)
	return n


func _setup_stage() -> void:
	_world = Node3D.new()
	root.add_child(_world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("bcd3e0")
	e.ambient_light_energy = 0.3
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	_world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_energy = 1.45
	sun.light_color = Color("fff1d8")
	sun.shadow_enabled = true
	_world.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30, 120, 0)
	fill.light_energy = 0.22
	fill.light_color = Color("bfe0ff")
	_world.add_child(fill)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path(OUT_DIR))
	root.transparent_bg = true
	root.msaa_3d = Viewport.MSAA_4X
	RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))
	_setup_stage()
	var builders: Dictionary = {
		"nguyet_dinh": _build_nguyet_dinh,
		"den_da": _build_den_da,
		"nguyet_thach": _build_nguyet_thach,
		"bien_chi": _build_bien_chi,
		"lau_say": _build_lau_say,
	}
	for prop_name in PROPS:
		var spec: Array = PROPS[prop_name]
		root.size = Vector2i(spec[0] * SS, spec[1] * SS)
		var model: Node3D = builders[prop_name].call()
		_world.add_child(model)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = spec[2]
		cam.position = Vector3(9, 7.4, 9) + Vector3(0, spec[3], 0)
		_world.add_child(cam)
		cam.look_at(Vector3(0, spec[3], 0), Vector3.UP)
		cam.current = true
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		var path: String = ProjectSettings.globalize_path(
			OUT_DIR + "/" + prop_name + ".png")
		image.save_png(path)
		print("rendered ", prop_name, " ", image.get_size())
		model.queue_free()
		cam.queue_free()
		await process_frame
	quit(0)
