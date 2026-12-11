extends RefCounted
class_name ScoutTracker0221

# Runtime-only weak target references. Scouting never enters the save file.
# Unique identity = area instance + target type + spawn ID. A respawned actor
# has a fresh WeakRef, never inherits the old marker.
var area_id: String = ""
var remaining: float = 0.0
var markers: Dictionary = {}
var scan_interval: float = 0.0
var last_danger_direction: Vector2 = Vector2.ZERO

func clear() -> void:
	markers.clear()
	area_id = ""
	remaining = 0.0
	scan_interval = 0.0
	last_danger_direction = Vector2.ZERO

func begin(game, duration: float) -> void:
	clear()
	if game == null or game.area == null:
		return
	area_id = game.area.map_id
	remaining = duration
	refresh(game)

func active() -> bool:
	return remaining > 0.0

func tick(delta: float, game) -> void:
	if remaining <= 0.0:
		return
	if game == null or game.area == null or game.area.map_id != area_id:
		clear()
		return
	remaining = maxf(0.0, remaining - delta)
	if remaining <= 0.0:
		clear()
		return
	scan_interval -= delta
	if scan_interval <= 0.0:
		scan_interval = 0.15
		refresh(game)

func _line_open(game, origin: Vector2, destination: Vector2) -> bool:
	# An ordinary level-I acoustic scout does NOT detect through solid walls.
	# Vegetation that is walkable does not block hearing or disturbed foliage.
	var length: float = origin.distance_to(destination)
	if length <= 1.0:
		return true
	var steps: int = maxi(1, ceili(length / 20.0))
	for index in range(1, steps):
		var sample: Vector2 = origin.lerp(destination, float(index) / float(steps))
		if not game.area.is_walkable_world(sample):
			return false
	return true

func _valid_actor(actor: Node2D, marker_kind: String) -> bool:
	if actor == null or not is_instance_valid(actor) or actor.is_queued_for_deletion():
		return false
	if marker_kind == "enemy" and str(actor.get("state")) == "dead":
		return false
	return true

func _put(id: String, actor: Object, kind: String, danger: bool) -> void:
	markers[id] = {"actor": weakref(actor), "kind": kind, "danger": danger, "area": area_id}

func refresh(game) -> void:
	if not active() or game == null or game.area == null or game.area.map_id != area_id or game.player == null:
		clear()
		return
	var origin: Vector2 = game.player.position
	var entries: Dictionary = game.gu_system.database.get("trinh_sat", {})
	var enemy_radius: float = float(entries.get("detect_radius", 410.0))
	var resource_radius: float = float(entries.get("resource_radius", 260.0))
	var trace_radius: float = float(entries.get("trace_radius", 310.0))
	var seen: Dictionary = {}
	last_danger_direction = Vector2.ZERO
	var nearest_danger: float = INF
	for enemy in game.active_enemies:
		if not _valid_actor(enemy, "enemy"):
			continue
		var range_to: float = origin.distance_to(enemy.position)
		var concealed: bool = bool(enemy.spec.get("concealed", false)) and not bool(enemy.revealed)
		if concealed and range_to <= trace_radius and _line_open(game, origin, enemy.anchor):
			var trail_id: String = "%s/trace/%s" % [area_id, str(enemy.spec.get("id", enemy.get_instance_id()))]
			_put(trail_id, enemy, "trace", true)
			seen[trail_id] = true
		var limit: float = 195.0 if concealed else enemy_radius
		if range_to > limit or not _line_open(game, origin, enemy.position):
			continue
		var identity: String = "%s/enemy/%s" % [area_id, str(enemy.spec.get("id", enemy.get_instance_id()))]
		_put(identity, enemy, "enemy", enemy.is_boss() or str(enemy.spec.get("kind", "")) == "boar")
		seen[identity] = true
		if concealed:
			enemy.reveal_from_scout(remaining)
		if bool(markers[identity]["danger"]) and range_to < nearest_danger:
			nearest_danger = range_to
			last_danger_direction = (enemy.position - origin).normalized()
	for pickup in game.active_pickups:
		if not _valid_actor(pickup, "pickup"):
			continue
		var distance: float = origin.distance_to(pickup.position)
		if distance > resource_radius or not _line_open(game, origin, pickup.position):
			continue
		var key: String = "%s/pickup/%s" % [area_id, pickup.pickup_id]
		_put(key, pickup, "pickup", false)
		seen[key] = true
	# Do not persist dead/collected/out-of-range/previous incarnation markers.
	for id in markers.keys():
		if not seen.has(id):
			markers.erase(id)

func visible_markers(game) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if not active() or game == null or game.area == null or game.area.map_id != area_id:
		return found
	for entry in markers.values():
		if str(entry.get("area", "")) != area_id:
			continue
		var ref: WeakRef = entry.get("actor")
		if ref == null:
			continue
		var actor: Node2D = ref.get_ref() as Node2D
		if not _valid_actor(actor, str(entry.get("kind", ""))):
			continue
		var spot: Vector2 = actor.get("anchor") if str(entry["kind"]) == "trace" else actor.position
		found.append({"position": spot, "kind": entry["kind"], "danger": bool(entry["danger"])})
	return found
