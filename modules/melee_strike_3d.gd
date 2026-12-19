extends RefCounted

const FX := preload("res://world3d/gu_vfx_3d.gd")

# Snapshot attack intent, never a list of targets. Resolve on the pose's physics tick.
var action: String
var power: float
var reach: float
var direction: Vector3
var mode: String
var aerial: bool
var empowered: bool

func _init(move: String, damage: float, distance: float, aim: Vector3, travel: String, airborne: bool, strength: bool) -> void:
	action = move
	power = damage * (1.75 if strength else 1.0)
	reach = distance
	direction = aim.normalized()
	mode = travel
	aerial = airborne
	empowered = strength

func _in_arc(offset: Vector3) -> bool:
	var flat := Vector3(offset.x, 0.0, offset.z)
	if aerial:
		# An aimed descending strike follows a narrow corridor, not the entire ground below.
		var along := offset.dot(direction)
		var radius := 1.65 if action == "kick" else 1.25
		return along > 0.0 and flat.length() < reach + 2.8 and offset.y <= 1.5 and offset.y >= -9.7 and (offset - direction * along).length_squared() <= radius * radius
	if absf(offset.y) > 1.35 or flat.length_squared() >= reach * reach:
		return false
	return flat.is_zero_approx() or flat.normalized().dot(direction) >= (0.42 if action == "kick" else 0.56)

func resolve(player, enemies: Array, parent: Node3D, on_first_hit: Callable) -> bool:
	var origin: Vector3 = player.global_position + Vector3.UP * 0.85
	var stop := 0.058 if action == "kick" else 0.032
	var hits := 0
	FX.spawn(parent, origin + direction * 0.75, action, direction, empowered)
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	for enemy in enemies.duplicate():
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.state == "dead":
			continue
		var target: Vector3 = enemy.global_position + Vector3.UP * 0.85
		var offset := target - origin
		if not _in_arc(offset):
			continue
		var ray := PhysicsRayQueryParameters3D.create(origin, target, 1)
		ray.hit_from_inside = true
		if not space.intersect_ray(ray).is_empty():
			continue
		# A lethal take_hit synchronously saves the game via defeated.
		if hits == 0:
			on_first_hit.call()
		enemy.take_hit(power)
		if is_instance_valid(enemy) and enemy.has_method("react_to_melee"):
			enemy.react_to_melee(player.facing, action, stop)
		if hits < 3:
			FX.spawn(parent, target - direction * 0.25, "melee_contact", direction, empowered)
		hits += 1
	if hits > 0:
		player.hitstop_timer = stop
	return hits > 0

# Synthesize once on scene load. A short crack over a falling resonant thump.
static func impact_sample(move: String) -> AudioStreamWAV:
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = 22050
	var pitch := 73.0 if move == "kick" else (98.0 if move == "punch_2" else 124.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pitch)
	var data := PackedByteArray()
	data.resize(2 * int(sample.mix_rate * 0.18))
	var phase := 0.0
	for i in range(data.size() >> 1):
		var t := float(i) / sample.mix_rate
		phase += TAU * pitch * (1.0 + 2.0 * exp(-95.0 * t)) / sample.mix_rate
		var wave := 0.60 * sin(phase) * exp(-0.39 * pitch * t)
		wave += 0.38 * rng.randf_range(-1.0, 1.0) * exp(-89.0 * t)
		data.encode_s16(i * 2, int(32767 * wave * smoothstep(0.0, 0.001, t)))
	sample.data = data
	return sample
