extends SceneTree
## Actors v2 pre-render: stylized 3D models -> smooth isometric sprites.
## Run under Xvfb (headless dummy driver never draws):
##   xvfb-run -a godot --path . --rendering-driver opengl3 \
##     --script res://tools/prerender_actors_v2.gd
## Then: python3 tools/prerender_actors_v2.py
##
## DIRECTION CONTRACT (the v1 bug): atlas rows are SCREEN-space compass
## S,SE,E,NE,N,NW,W,SW (actors/directional_sprite.gd). Camera sits south
## (+Z) looking north, screen-right is +X. Model forward is +Z, and a Godot
## yaw of +theta rotates +Z toward +X, so SE/E/NE need POSITIVE yaw.
## v1 used negative yaw, mirroring E<->W: characters walked sideways/backward
## relative to movement. YAWS below is the verified mapping; the runtime
## test tests/actors_v2_direction_runtime.gd guards it.

const OUT_DIR := "res://.scratch3d/frames_v2"
const DIRS := ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
const YAWS := [0.0, 45.0, 90.0, 135.0, 180.0, -135.0, -90.0, -45.0]

# identity: robe, cloak, trim, build(slim/broad/female), hair, prop
const IDENTITIES := {
	"hero": ["hero_robe", "hero_cloak", "silver", "slim", "bun", "gourd"],
	"elder": ["elder_robe", "elder_robe", "gold", "broad", "beard", "staff"],
	"guard": ["guard_armor", "leather", "steel", "broad", "helmet", "spear"],
	"merchant": ["merchant_robe", "merchant_cloak", "gold", "broad", "cap", "pack"],
	"waiter": ["waiter_robe", "waiter_cloak", "cloth", "slim", "cap", "tray"],
	"cultivator": ["cult_robe", "cult_cloak", "silver", "slim", "bun", "backsword"],
	"smith": ["smith_robe", "leather", "steel", "broad", "bandana", "hammer"],
	"villager": ["villager_robe", "villager_cloak", "cloth", "broad", "strawhat", "basket"],
	"female": ["female_robe", "female_cloak", "silver", "female", "longpin", "pouch"],
}
const HERO_STATES := ["idle", "walk", "run", "punch", "kick", "cast", "hit",
	"death", "ride_idle", "ride_move", "fly_idle", "fly_move"]
const NPC_STATES := ["idle", "walk", "run", "attack", "cast", "hit", "death"]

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
				var stripe := 0.96 + 0.07 * sin(float(x) * 0.55)
				c = Color(c.r * stripe, c.g * stripe, c.b * stripe)
				var motif := (x % 64 - 32) * (x % 64 - 32) + (y % 64 - 32) * (y % 64 - 32)
				if motif < 55:
					c = c.lerp(accent, 0.16)
				var motif2 := (x % 64) * (x % 64) + (y % 64) * (y % 64)
				if motif2 < 30:
					c = c.lerp(accent, 0.10)
			elif kind == "hair":
				var strand := 0.82 + 0.28 * sin(float(x) * 2.6 + sin(float(y) * 0.05) * 3.0)
				c = Color(c.r * strand + 0.02, c.g * strand + 0.035, c.b * strand + 0.05)
			elif kind == "armor":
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
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _palette() -> void:
	_mat("skin", Color(0.76, 0.55, 0.42), 0.55)
	_mat("hair", Color(0.05, 0.08, 0.10), 0.42)
	_mat("hero_robe", Color(0.05, 0.23, 0.22), 0.58)
	_mat("hero_cloak", Color(0.04, 0.18, 0.19), 0.66)
	_mat("elder_robe", Color(0.30, 0.10, 0.26), 0.60)
	_mat("guard_armor", Color(0.16, 0.34, 0.22), 0.45, 0.35)
	_mat("merchant_robe", Color(0.42, 0.24, 0.08), 0.60)
	_mat("merchant_cloak", Color(0.30, 0.16, 0.06), 0.66)
	_mat("waiter_robe", Color(0.18, 0.30, 0.42), 0.62)
	_mat("waiter_cloak", Color(0.12, 0.20, 0.30), 0.66)
	_mat("cult_robe", Color(0.10, 0.22, 0.34), 0.58)
	_mat("cult_cloak", Color(0.07, 0.16, 0.26), 0.66)
	_mat("smith_robe", Color(0.32, 0.18, 0.10), 0.70)
	_mat("villager_robe", Color(0.34, 0.36, 0.20), 0.68)
	_mat("villager_cloak", Color(0.24, 0.26, 0.14), 0.70)
	_mat("female_robe", Color(0.36, 0.14, 0.24), 0.58)
	_mat("female_cloak", Color(0.26, 0.10, 0.18), 0.64)
	_mat("silver", Color(0.82, 0.90, 0.94), 0.28, 0.85)
	_mat("gold", Color(0.92, 0.70, 0.25), 0.32, 0.8)
	_mat("steel", Color(0.62, 0.70, 0.76), 0.30, 0.9)
	_mat("jade", Color(0.05, 0.62, 0.42), 0.35, 0.0, 0.55)
	_mat("beard", Color(0.88, 0.90, 0.92), 0.8)
	_mat("leather", Color(0.38, 0.23, 0.13), 0.75)
	_mat("cloth", Color(0.78, 0.74, 0.64), 0.8)
	_mat("straw", Color(0.76, 0.62, 0.30), 0.85)
	_mat("red", Color(0.72, 0.14, 0.12), 0.6)
	_mat("bone", Color(0.92, 0.88, 0.78), 0.55)
	_mat("membrane", Color(0.45, 0.38, 0.62), 0.7)
	_mat("blade", Color(0.75, 0.92, 1.0), 0.18, 0.9, 0.35)
	_mat("dark", Color(0.08, 0.08, 0.10), 0.6)
	var brocade := {
		"hero_robe": Color(0.35, 0.85, 0.70), "hero_cloak": Color(0.30, 0.70, 0.62),
		"elder_robe": Color(0.95, 0.75, 0.35), "merchant_robe": Color(0.95, 0.75, 0.35),
		"merchant_cloak": Color(0.90, 0.70, 0.30), "waiter_robe": Color(0.70, 0.85, 1.0),
		"waiter_cloak": Color(0.60, 0.75, 0.95), "cult_robe": Color(0.55, 0.85, 1.0),
		"cult_cloak": Color(0.45, 0.75, 0.95), "smith_robe": Color(0.85, 0.55, 0.30),
		"villager_robe": Color(0.85, 0.85, 0.55), "villager_cloak": Color(0.75, 0.75, 0.45),
		"female_robe": Color(0.95, 0.65, 0.80), "female_cloak": Color(0.90, 0.55, 0.70),
		"membrane": Color(0.75, 0.65, 1.0),
	}
	for mat_name in brocade:
		var material: StandardMaterial3D = mats[mat_name]
		material.albedo_texture = _fabric_texture(material.albedo_color, brocade[mat_name], "brocade")
		material.albedo_color = Color.WHITE
		material.uv1_scale = Vector3(2, 2, 2)
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for spec in [["guard_armor", "armor", Color(0.8, 0.85, 0.88)],
			["hair", "hair", Color(0.4, 0.6, 0.7)],
			["leather", "wood", Color(0.8, 0.6, 0.4)],
			["straw", "wood", Color(0.9, 0.8, 0.5)]]:
		var material: StandardMaterial3D = mats[spec[0]]
		material.albedo_texture = _fabric_texture(material.albedo_color, spec[2], spec[1])
		material.albedo_color = Color.WHITE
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

# Stylized adult humanoid. Forward is +Z. Feet at y=0, head top ~1.92.
# Returns pivots for posing. hips_base is the neutral hips height; poses
# offset from it (v1 hardcoded 0.92 for every build, sinking the hero).
func _humanoid(identity: String) -> Dictionary:
	var spec: Array = IDENTITIES[identity]
	var robe: String = spec[0]
	var cloak_mat: String = spec[1]
	var trim: String = spec[2]
	var build: String = spec[3]
	var slim := build != "broad"
	var hips_y := 0.98 if slim else 0.92
	var root := Node3D.new()
	var hips := _node(root, Vector3(0, hips_y, 0))
	# Robe skirt: wide cone to the ground, slight forward flare.
	_cyl(hips, robe, Vector3(0, -0.46, 0.02), 0.175 if slim else 0.20, 0.33 if slim else 0.38, 0.96 if slim else 0.88, Vector3(4, 0, 0), Vector3(1, 1, 0.80))
	_torus(hips, trim, Vector3(0, -0.90 if slim else -0.84, 0.05), 0.30 if slim else 0.345, 0.33 if slim else 0.38, Vector3.ZERO, Vector3(1, 1, 0.80))
	_cyl(hips, cloak_mat, Vector3(0, -0.32, 0.035), 0.19 if slim else 0.215, 0.29 if slim else 0.335, 0.68 if slim else 0.62, Vector3(5, 0, 0), Vector3(1, 1, 0.80))
	_box(hips, trim, Vector3(0, -0.48, 0.30), Vector3(0.035, 0.62, 0.025), Vector3(9, 0, 0))
	for i in range(9):
		var ang := deg_to_rad(-70.0 + float(i) * 17.5)
		_box(hips, cloak_mat, Vector3(sin(ang) * 0.33, -0.48, cos(ang) * 0.27),
			Vector3(0.028, 0.66, 0.028), Vector3(cos(ang) * 10.0, 0, -sin(ang) * 10.0))
	# Cloak behind.
	_box(hips, cloak_mat, Vector3(0, -0.18, -0.27), Vector3(0.54, 1.05, 0.06), Vector3(10, 0, 0))
	# Torso.
	var torso := _node(hips, Vector3(0, 0.08, 0))
	_capsule(torso, robe, Vector3(0, 0.28 if slim else 0.25, 0), 0.19 if slim else 0.225, 0.78 if slim else 0.70, Vector3.ZERO, Vector3(1.18, 1, 0.70))
	_torus(torso, "dark", Vector3(0, 0.02, 0), 0.21, 0.26, Vector3.ZERO, Vector3(1.05, 1, 0.75))
	_sphere(torso, trim, Vector3(0, 0.02, 0.20), 0.045, Vector3(1, 1, 0.5))
	_torus(torso, trim, Vector3(0, 0.47, 0), 0.14, 0.19, Vector3(12, 0, 0), Vector3(1, 1, 0.8))
	_box(torso, trim, Vector3(-0.085, 0.36, 0.17), Vector3(0.035, 0.32, 0.025), Vector3(0, 0, 26))
	_box(torso, trim, Vector3(0.085, 0.36, 0.17), Vector3(0.035, 0.32, 0.025), Vector3(0, 0, -26))
	_box(torso, cloak_mat, Vector3(-0.075, 0.34, 0.155), Vector3(0.07, 0.42, 0.025), Vector3(0, -12, 18))
	_box(torso, cloak_mat, Vector3(0.075, 0.34, 0.155), Vector3(0.07, 0.42, 0.025), Vector3(0, 12, -18))
	# Head: adult proportions, cold face, no blush.
	var head := _node(torso, Vector3(0, 0.74 if slim else 0.68, 0))
	_sphere(head, "skin", Vector3(0, 0.09, 0.035), 0.132 if slim else 0.152, Vector3(0.86, 1.14, 0.90))
	_sphere(head, "dark", Vector3(-0.052, 0.11, 0.168), 0.016)
	_sphere(head, "dark", Vector3(0.052, 0.11, 0.168), 0.016)
	_sphere(head, "hair", Vector3(0, 0.19, -0.062), 0.144 if slim else 0.166, Vector3(0.98, 0.95, 0.95))
	_box(head, "hair", Vector3(0, -0.28, -0.155), Vector3(0.29, 0.78, 0.08), Vector3(6, 0, 0))
	_sphere(head, "hair", Vector3(0, 0.23, 0.065), 0.14, Vector3(1.02, 0.62, 0.85))
	for side in [-1.0, 1.0]:
		_box(head, "hair", Vector3(side * 0.14, -0.08, 0.052), Vector3(0.068, 0.52, 0.068), Vector3(4, 0, side * 4))
		_box(head, "dark", Vector3(side * 0.055, 0.163, 0.168), Vector3(0.055, 0.012, 0.012), Vector3(0, 0, side * -10))
		_sphere(head, "skin", Vector3(side * 0.08, 0.015, 0.12), 0.029, Vector3(1, 0.8, 0.5))
		for strand in range(3):
			_capsule(head, "hair", Vector3(side * (0.098 + float(strand) * 0.034), -0.16, 0.02 - float(strand) * 0.044),
				0.019, 0.55, Vector3(5, 0, side * (3.0 + float(strand) * 3.0)))
	_box(head, "dark", Vector3(0, -0.02, 0.158), Vector3(0.04, 0.010, 0.010))
	_sphere(head, "skin", Vector3(0, 0.045, 0.178), 0.027, Vector3(0.8, 1.15, 0.8))
	# Arms with wide sleeves.
	var arms: Array = []
	for side in [-1.0, 1.0]:
		var shoulder := _node(torso, Vector3(side * (0.235 if slim else 0.265), 0.50 if slim else 0.44, 0))
		_capsule(shoulder, robe, Vector3(side * 0.04, -0.22, 0), 0.07 if slim else 0.086, 0.58 if slim else 0.52, Vector3(0, 0, side * 7))
		_cyl(shoulder, robe, Vector3(side * 0.07, -0.48, 0.02), 0.07 if slim else 0.083, 0.112 if slim else 0.132, 0.34 if slim else 0.30, Vector3(0, 0, side * 9))
		_torus(shoulder, trim, Vector3(side * 0.10, -0.57, 0.03), 0.102, 0.132, Vector3(0, 0, side * 10))
		_sphere(shoulder, "skin", Vector3(side * 0.11, -0.62, 0.04), 0.053)
		arms.append(shoulder)
	# Legs/boots peeking under the robe.
	var legs: Array = []
	for side in [-1.0, 1.0]:
		var leg := _node(hips, Vector3(side * 0.14, -0.55, 0))
		_capsule(leg, "dark", Vector3(0, -0.18, 0), 0.082, 0.42)
		_box(leg, "dark", Vector3(0, -0.40, 0.07), Vector3(0.112, 0.085, 0.30))
		_box(leg, "dark", Vector3(0, -0.355, 0.22), Vector3(0.112, 0.05, 0.10), Vector3(-24, 0, 0))
		_box(leg, trim, Vector3(0, -0.345, 0.10), Vector3(0.118, 0.018, 0.20))
		legs.append(leg)
	_dress(identity, spec, root, hips, torso, head)
	return {"root": root, "hips": hips, "torso": torso, "head": head,
		"arms": arms, "legs": legs, "hips_base": hips_y}

func _dress(identity: String, spec: Array, root: Node3D, hips: Node3D, torso: Node3D, head: Node3D) -> void:
	var hair_style: String = spec[4]
	var prop: String = spec[5]
	match hair_style:
		"bun":
			_sphere(head, "hair", Vector3(0, 0.33, -0.055), 0.078)
			_cyl(head, "silver", Vector3(0, 0.35, -0.04), 0.015, 0.015, 0.34, Vector3(0, 0, 90))
			_sphere(head, "jade", Vector3(0.175, 0.35, -0.04), 0.036)
			_torus(head, "silver", Vector3(0, 0.285, -0.05), 0.072, 0.09, Vector3(18, 0, 0))
			_box(head, "hair", Vector3(-0.045, 0.225, 0.082), Vector3(0.16, 0.055, 0.06), Vector3(0, 0, 14))
			_box(head, "hair", Vector3(0.055, 0.215, 0.078), Vector3(0.13, 0.05, 0.055), Vector3(0, 0, -18))
		"longpin":
			_sphere(head, "hair", Vector3(0, 0.32, -0.07), 0.072)
			_cyl(head, "gold", Vector3(0.05, 0.36, -0.05), 0.012, 0.012, 0.30, Vector3(0, 0, 65))
			_sphere(head, "red", Vector3(0.19, 0.43, -0.05), 0.032)
			_box(head, "hair", Vector3(0, -0.42, -0.17), Vector3(0.26, 0.95, 0.07), Vector3(5, 0, 0))
		"beard":
			_cyl(head, "elder_robe", Vector3(0, 0.32, -0.02), 0.10, 0.165, 0.24)
			_torus(head, "gold", Vector3(0, 0.23, -0.02), 0.145, 0.18)
			_sphere(head, "jade", Vector3(0, 0.46, -0.02), 0.048)
			_cyl(head, "beard", Vector3(0, -0.28, 0.125), 0.125, 0.02, 0.72, Vector3(7, 0, 0), Vector3(1, 1, 0.62))
			_sphere(head, "beard", Vector3(0, 0.02, 0.115), 0.125, Vector3(1.05, 0.8, 0.7))
		"helmet":
			_sphere(head, "steel", Vector3(0, 0.19, -0.02), 0.20, Vector3(1, 0.82, 1))
			_cyl(head, "steel", Vector3(0, 0.15, 0), 0.23, 0.24, 0.05)
			_box(head, "red", Vector3(0, 0.38, -0.02), Vector3(0.05, 0.16, 0.30))
			_box(head, "steel", Vector3(0, 0.32, -0.02), Vector3(0.035, 0.10, 0.34))
		"cap":
			_cyl(head, "dark", Vector3(0, 0.27, -0.02), 0.13, 0.16, 0.16)
			_torus(head, "gold" if identity == "merchant" else "cloth", Vector3(0, 0.20, -0.02), 0.14, 0.17)
		"bandana":
			_torus(head, "red", Vector3(0, 0.22, -0.02), 0.135, 0.165, Vector3(6, 0, 0))
			_box(head, "red", Vector3(0.14, 0.10, -0.10), Vector3(0.06, 0.24, 0.02), Vector3(0, 0, -12))
		"strawhat":
			_cyl(head, "straw", Vector3(0, 0.26, -0.01), 0.10, 0.30, 0.10)
			_torus(head, "leather", Vector3(0, 0.22, -0.01), 0.27, 0.30)
	match prop:
		"gourd":
			_sphere(torso, "jade", Vector3(0, 0.28, 0.185), 0.038, Vector3(0.8, 1.25, 0.45))
			_sphere(hips, "silver", Vector3(0.10, 0.0, 0.19), 0.043, Vector3(1.2, 0.8, 0.6))
			_box(hips, "hero_cloak", Vector3(0.14, -0.24, 0.20), Vector3(0.055, 0.42, 0.02), Vector3(7, 0, -7))
			_sphere(hips, "jade", Vector3(0.14, -0.46, 0.22), 0.031)
			for i in range(11):
				var ang := deg_to_rad(-75.0 + float(i) * 15.0)
				_sphere(hips, "silver", Vector3(sin(ang) * 0.315, -0.86, cos(ang) * 0.255 + 0.05), 0.015)
			var gourd := _node(hips, Vector3(-0.30, -0.02, 0.10))
			_sphere(gourd, "jade", Vector3(0, -0.05, 0), 0.068)
			_sphere(gourd, "hero_robe", Vector3(0, -0.175, 0), 0.092)
			_cyl(gourd, "gold", Vector3(0, 0.05, 0), 0.03, 0.04, 0.07)
		"staff":
			var staff := _node(root, Vector3(0.50, 0, 0.12))
			_cyl(staff, "leather", Vector3(0, 0.85, 0), 0.027, 0.033, 1.7)
			_sphere(staff, "jade", Vector3(0, 1.76, 0), 0.082)
			_torus(staff, "gold", Vector3(0, 1.64, 0), 0.053, 0.072)
		"spear":
			for side in [-1.0, 1.0]:
				_sphere(torso, "steel", Vector3(side * 0.33, 0.47, 0), 0.165, Vector3(1.15, 0.75, 1.15))
				_torus(torso, "red", Vector3(side * 0.33, 0.40, 0), 0.125, 0.155)
			for row in range(3):
				for col in range(5):
					_sphere(torso, "steel", Vector3(-0.16 + float(col) * 0.08, 0.40 - float(row) * 0.11, 0.18),
						0.04, Vector3(1, 0.85, 0.38))
			_sphere(torso, "red", Vector3(0, 0.24, 0.225), 0.053, Vector3(0.8, 1.2, 0.45))
			var spear := _node(root, Vector3(0.53, 0, 0.10))
			_cyl(spear, "leather", Vector3(0, 0.95, 0), 0.025, 0.029, 1.9)
			_cyl(spear, "steel", Vector3(0, 1.90, 0), 0.0, 0.068, 0.30, Vector3.ZERO, Vector3(1, 1, 0.35))
			_box(spear, "red", Vector3(0.07, 1.62, 0), Vector3(0.16, 0.30, 0.02), Vector3(0, 0, 8))
		"pack":
			_box(torso, "leather", Vector3(0, 0.30, -0.30), Vector3(0.44, 0.58, 0.24))
			_box(torso, "merchant_cloak", Vector3(0, 0.52, -0.30), Vector3(0.48, 0.16, 0.28))
			_sphere(torso, "gold", Vector3(0, 0.24, 0.20), 0.05, Vector3(1, 1, 0.5))
			_box(hips, "leather", Vector3(-0.30, -0.16, 0.10), Vector3(0.16, 0.24, 0.12))
		"tray":
			_box(torso, "cloth", Vector3(-0.20, 0.42, 0.16), Vector3(0.10, 0.34, 0.03), Vector3(0, 0, 10))
			var tray := _node(root, Vector3(0.44, 1.06, 0.16))
			_cyl(tray, "leather", Vector3.ZERO, 0.24, 0.24, 0.03)
			_cyl(tray, "cloth", Vector3(-0.08, 0.07, 0), 0.055, 0.04, 0.11)
			_sphere(tray, "jade", Vector3(0.10, 0.06, 0.05), 0.05)
		"backsword":
			var sword := _node(torso, Vector3(0.06, 0.34, -0.30), Vector3(0, 0, 24))
			_box(sword, "blade", Vector3(0, 0.30, 0), Vector3(0.075, 0.85, 0.025))
			_box(sword, "gold", Vector3(0, -0.16, 0), Vector3(0.20, 0.045, 0.05))
			_cyl(sword, "dark", Vector3(0, -0.30, 0), 0.032, 0.032, 0.24)
			_sphere(torso, "jade", Vector3(0, 0.28, 0.185), 0.036, Vector3(0.8, 1.25, 0.45))
		"hammer":
			_box(torso, "leather", Vector3(0, 0.22, 0.17), Vector3(0.38, 0.52, 0.04))
			var hammer := _node(root, Vector3(0.46, 0.52, 0.14), Vector3(0, 0, -18))
			_cyl(hammer, "leather", Vector3(0, 0.22, 0), 0.03, 0.034, 0.62)
			_box(hammer, "steel", Vector3(0, 0.56, 0), Vector3(0.30, 0.15, 0.15))
		"basket":
			var basket := _node(hips, Vector3(-0.38, -0.34, 0.10))
			_cyl(basket, "straw", Vector3.ZERO, 0.20, 0.14, 0.30)
			_torus(basket, "leather", Vector3(0, 0.15, 0), 0.18, 0.205)
			_sphere(basket, "jade", Vector3(-0.06, 0.18, 0.03), 0.07)
			_sphere(basket, "red", Vector3(0.07, 0.17, -0.03), 0.06)
		"pouch":
			_sphere(torso, "jade", Vector3(0, 0.28, 0.185), 0.036, Vector3(0.8, 1.25, 0.45))
			_box(hips, "female_cloak", Vector3(0.26, -0.20, 0.14), Vector3(0.15, 0.20, 0.10))
			_sphere(hips, "gold", Vector3(0.26, -0.08, 0.16), 0.035)

func _pose(rig: Dictionary, state: String, frame: int) -> void:
	var t := float(frame) / 6.0 * TAU
	var base: float = rig["hips_base"]
	var hips: Node3D = rig["hips"]
	var torso: Node3D = rig["torso"]
	var head: Node3D = rig["head"]
	var arms: Array = rig["arms"]
	var legs: Array = rig["legs"]
	var root: Node3D = rig["root"]
	match state:
		"idle":
			hips.position.y = base + sin(t) * 0.012
			arms[0].rotation_degrees.x = sin(t) * 4.0
			arms[1].rotation_degrees.x = -sin(t) * 4.0
		"walk":
			hips.position.y = base + absf(sin(t)) * 0.035
			legs[0].rotation_degrees.x = sin(t) * 34.0
			legs[1].rotation_degrees.x = -sin(t) * 34.0
			arms[0].rotation_degrees.x = -sin(t) * 26.0
			arms[1].rotation_degrees.x = sin(t) * 26.0
			torso.rotation_degrees.y = sin(t) * 5.0
		"run":
			hips.position.y = base + 0.02 + absf(sin(t)) * 0.06
			torso.rotation_degrees.x = 13.0
			legs[0].rotation_degrees.x = sin(t) * 52.0
			legs[1].rotation_degrees.x = -sin(t) * 52.0
			arms[0].rotation_degrees.x = -sin(t) * 44.0
			arms[1].rotation_degrees.x = sin(t) * 44.0
		"punch":
			var thrust := 0.5 + 0.5 * sin(t - PI * 0.5)
			hips.position.y = base - 0.03 + thrust * 0.02
			torso.rotation_degrees = Vector3(8.0 * thrust, -22.0 * thrust, 0)
			arms[1].rotation_degrees = Vector3(-88.0 * thrust, 0, 6.0)
			arms[0].rotation_degrees = Vector3(18.0 * thrust, 0, -14.0)
			legs[0].rotation_degrees.x = -14.0 * thrust
			legs[1].rotation_degrees.x = 18.0 * thrust
		"kick":
			var swing := 0.5 + 0.5 * sin(t - PI * 0.5)
			hips.position.y = base - 0.02 + swing * 0.05
			torso.rotation_degrees = Vector3(-10.0 * swing, 14.0 * swing, -6.0 * swing)
			legs[1].rotation_degrees.x = -96.0 * swing
			arms[0].rotation_degrees = Vector3(-40.0 * swing, 0, -30.0 * swing)
			arms[1].rotation_degrees = Vector3(30.0 * swing, 0, 30.0 * swing)
		"attack":
			var chop := 0.5 + 0.5 * sin(t - PI * 0.5)
			hips.position.y = base - 0.04 + chop * 0.03
			torso.rotation_degrees.x = -14.0 + chop * 34.0
			arms[1].rotation_degrees.x = -150.0 + chop * 105.0
			arms[0].rotation_degrees.x = 24.0 * chop
			legs[0].rotation_degrees.x = -18.0 * chop
			legs[1].rotation_degrees.x = 22.0 * chop
		"cast":
			var raise := 0.5 + 0.5 * sin(t - PI * 0.5)
			hips.position.y = base - 0.02 + raise * 0.05
			arms[0].rotation_degrees = Vector3(-118.0 * raise, 0, -24.0 * raise)
			arms[1].rotation_degrees = Vector3(-118.0 * raise, 0, 24.0 * raise)
			torso.rotation_degrees.x = -7.0 * raise
			head.rotation_degrees.x = -8.0 * raise
			_torus(root, "jade", Vector3(0, 0.06, 0), 0.52, 0.58, Vector3.ZERO, Vector3(1, 1, 0.72))
			for i in range(6):
				var a := t + float(i) * TAU / 6.0
				_sphere(root, "jade", Vector3(cos(a) * 0.55, 0.35 + 0.3 * raise + sin(a * 2.0) * 0.08, sin(a) * 0.40), 0.045)
		"hit":
			var recoil := 0.5 + 0.5 * sin(t - PI * 0.5)
			hips.position.y = base - 0.05 * recoil
			hips.position.z = -0.07 * recoil
			torso.rotation_degrees = Vector3(-20.0 * recoil, 10.0 * recoil, 6.0 * recoil)
			head.rotation_degrees.x = -16.0 * recoil
			arms[0].rotation_degrees = Vector3(38.0 * recoil, 0, -42.0 * recoil)
			arms[1].rotation_degrees = Vector3(30.0 * recoil, 0, 42.0 * recoil)
			legs[0].rotation_degrees.x = 16.0 * recoil
		"death":
			var fall := clampf(float(frame) / 5.0, 0.0, 1.0)
			var eased := fall * fall * (3.0 - 2.0 * fall)
			root.rotation_degrees.x = -78.0 * eased
			root.position.y = 0.16 * eased
			hips.position.y = base - 0.30 * eased
			torso.rotation_degrees.x = -10.0 * eased
			arms[0].rotation_degrees = Vector3(24.0 * eased, 0, -58.0 * eased)
			arms[1].rotation_degrees = Vector3(18.0 * eased, 0, 58.0 * eased)
			legs[0].rotation_degrees.x = 10.0 * eased
			legs[1].rotation_degrees.x = -8.0 * eased
		"ride_idle", "ride_move":
			var gallop := sin(t) * (0.05 if state == "ride_move" else 0.012)
			hips.position.y = base - 0.34 + absf(gallop)
			torso.rotation_degrees.x = 10.0 + gallop * 60.0
			legs[0].rotation_degrees = Vector3(-52.0, 0, -26.0)
			legs[1].rotation_degrees = Vector3(-52.0, 0, 26.0)
			arms[0].rotation_degrees = Vector3(-46.0, 0, -10.0)
			arms[1].rotation_degrees = Vector3(-46.0, 0, 10.0)
		"fly_idle", "fly_move":
			var drift := sin(t) * (0.035 if state == "fly_move" else 0.02)
			hips.position.y = base + 0.06 + drift
			torso.rotation_degrees.x = 16.0 if state == "fly_move" else 5.0
			legs[0].rotation_degrees.x = 12.0 + sin(t) * 6.0
			legs[1].rotation_degrees.x = 18.0 - sin(t) * 6.0
			arms[0].rotation_degrees = Vector3(14.0, 0, -26.0)
			arms[1].rotation_degrees = Vector3(14.0, 0, 26.0)

# Flying sword platform: blade points +Z (facing). Feet anchor is the top
# face of the blade at local y=0.58; compose aligns it to the cell anchor.
func _sword(state: String, frame: int) -> Node3D:
	var root := Node3D.new()
	var t := float(frame) / 6.0 * TAU
	var bob := sin(t) * (0.045 if state == "move" else 0.025)
	var appear := 1.0
	if state == "activate":
		appear = 0.35 + 0.65 * clampf(float(frame) / 5.0, 0.0, 1.0)
	elif state == "end":
		appear = 1.0 - 0.65 * clampf(float(frame) / 5.0, 0.0, 1.0)
	var blade := _node(root, Vector3(0, 0.55 + bob, 0))
	blade.scale = Vector3(appear, 1.0, appear)
	_box(blade, "blade", Vector3(0, 0, 0.35), Vector3(0.30, 0.045, 1.35))
	_cyl(blade, "blade", Vector3(0, 0, 1.22), 0.0, 0.15, 0.42, Vector3(90, 0, 0), Vector3(1, 1, 0.16))
	_box(blade, "jade", Vector3(0, 0.035, 0.35), Vector3(0.055, 0.02, 1.25))
	_box(blade, "gold", Vector3(0, 0, -0.38), Vector3(0.52, 0.09, 0.10))
	_cyl(blade, "dark", Vector3(0, 0, -0.62), 0.055, 0.055, 0.42, Vector3(90, 0, 0))
	_sphere(blade, "jade", Vector3(0, 0.02, -0.38), 0.075, Vector3(1, 0.7, 1))
	_sphere(blade, "gold", Vector3(0, 0, -0.88), 0.07)
	for side in [-1.0, 1.0]:
		_box(blade, "silver", Vector3(side * 0.20, -0.01, 0.30), Vector3(0.05, 0.03, 1.1))
		_box(blade, "jade", Vector3(side * 0.34, -0.05, -0.10), Vector3(0.035, 0.02, 0.85))
	return root

# Bone wings. Roots sit at the shoulder blades: x=+-0.08, y=1.42, z=-0.16
# (behind the torso, forward is +Z). Back layer = full wings. Front layer =
# ONLY the inner lower membrane feathers, rendered from the IDENTICAL root
# transform (v1 scaled/shifted the front layer, so it never aligned).
func _wings(layer: String, state: String, frame: int) -> Node3D:
	var root := Node3D.new()
	var t := float(frame) / 6.0 * TAU
	var flap_amp := 17.0 if state == "move" else 8.0
	var spread := 18.0
	if state == "activate":
		var k := clampf(float(frame) / 5.0, 0.0, 1.0)
		spread = -32.0 + 50.0 * k
		flap_amp = 6.0
	elif state == "end":
		var k := clampf(float(frame) / 5.0, 0.0, 1.0)
		spread = 18.0 - 50.0 * k
		flap_amp = 6.0
	var flap := (sin(t) + 0.35 * sin(2.0 * t)) * flap_amp
	for side in [-1.0, 1.0]:
		var wing := _node(root, Vector3(side * 0.08, 1.42, -0.16),
			Vector3(0, side * -14.0, side * (spread + flap)))
		if layer == "back":
			_cyl(wing, "bone", Vector3(side * 0.34, 0.10, 0), 0.035, 0.05, 0.72, Vector3(0, 0, 90 - side * 16))
			_cyl(wing, "bone", Vector3(side * 0.78, 0.26, 0), 0.02, 0.035, 0.62, Vector3(0, 0, 90 - side * 38))
			_sphere(wing, "bone", Vector3(side * 0.66, 0.20, 0), 0.07)
			_sphere(wing, "jade", Vector3(side * 0.66, 0.20, 0.05), 0.04)
			for i in range(5):
				var fx: float = side * (0.28 + float(i) * 0.17)
				var fy: float = -0.08 - float(i) * 0.055
				var length: float = 0.62 - float(i) * 0.055
				_sphere(wing, "membrane" if i % 2 == 0 else "bone", Vector3(fx, fy, -0.02), 0.16,
					Vector3(0.55, length / 0.32, 0.16), Vector3(0, 0, side * (12.0 + float(i) * 7.0)))
		else:
			# Foreground wrap: two inner feathers per side, same transform.
			for i in range(2):
				var fx: float = side * (0.24 + float(i) * 0.16)
				var fy: float = -0.16 - float(i) * 0.06
				_sphere(wing, "membrane", Vector3(fx, fy, 0.10), 0.15,
					Vector3(0.5, 1.55, 0.14), Vector3(0, 0, side * (16.0 + float(i) * 8.0)))
	return root

func _setup_stage() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(320, 480)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_2X
	root.add_child(viewport)
	world = Node3D.new()
	viewport.add_child(world)
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.72, 0.82, 0.88)
	environment.ambient_light_energy = 0.62
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = environment
	world.add_child(env)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.60
	world.add_child(camera)
	# South camera, 30-degree elevation (matches the 42x24 isometric tile).
	camera.look_at_from_position(Vector3(0, 3.85, 5.9), Vector3(0, 0.95, 0), Vector3.UP)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_energy = 1.55
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.shadow_enabled = true
	world.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-35, 145, 0)
	# Neutral warm fill only: NO green/teal rim-light or outline around
	# the silhouette (explicit user requirement after playtest).
	rim.light_energy = 0.35
	rim.light_color = Color(1.0, 0.96, 0.90)
	world.add_child(rim)

func _render_one(model: Node3D, yaw: float, path: String) -> void:
	var holder := Node3D.new()
	holder.rotation_degrees.y = yaw
	holder.add_child(model)
	world.add_child(holder)
	await RenderingServer.frame_post_draw
	var img := viewport.get_texture().get_image()
	img.save_png(path)
	holder.queue_free()

func _run() -> void:
	_palette()
	_setup_stage()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var filter := OS.get_cmdline_user_args()
	for identity in IDENTITIES:
		if filter.size() > 0 and filter[0] != "all" and identity not in filter[0].split(","):
			continue
		var states: Array = HERO_STATES if identity == "hero" else NPC_STATES
		for state in states:
			if filter.size() > 1 and filter[1] != state:
				continue
			for dir_index in range(8):
				for frame in range(6):
					var rig := _humanoid(identity)
					_pose(rig, state, frame)
					await _render_one(rig["root"], YAWS[dir_index],
						"%s/%s_%s_%s_%d.png" % [OUT_DIR, identity, state, DIRS[dir_index], frame])
			print("done ", identity, " ", state)
	for state in ["idle", "move", "activate", "end"]:
		if filter.size() > 0 and filter[0] not in ["all", "sword"] and "sword" not in filter[0].split(","):
			break
		for dir_index in range(8):
			for frame in range(6):
				await _render_one(_sword(state, frame), YAWS[dir_index],
					"%s/sword_%s_%s_%d.png" % [OUT_DIR, state, DIRS[dir_index], frame])
		print("done sword ", state)
	for layer in ["back", "front"]:
		if filter.size() > 0 and filter[0] not in ["all", "wings"] and "wings" not in filter[0].split(","):
			break
		for state in ["idle", "move", "activate", "end"]:
			for dir_index in range(8):
				for frame in range(6):
					await _render_one(_wings(layer, state, frame), YAWS[dir_index],
						"%s/wings_%s_%s_%s_%d.png" % [OUT_DIR, layer, state, DIRS[dir_index], frame])
			print("done wings ", layer, " ", state)
	print("PRERENDER V2 COMPLETE")
	quit()
