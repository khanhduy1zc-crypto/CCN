extends RefCounted
class_name ScoutTracker3D

# Runtime-only weak target references for 3D scouting. Never persisted to save files.
var area_id: String = ""
var remaining: float = 0.0
var markers: Dictionary = {}
var scan_interval: float = 0.0
var last_danger_direction: Vector3 = Vector3.ZERO

## Resets all active scout state and markers.
func clear() -> void:
	markers.clear()
	area_id = ""
	remaining = 0.0
	scan_interval = 0.0
	last_danger_direction = Vector3.ZERO

func _resolve_area_id(game) -> String:
	if game == null or not is_instance_valid(game):
		return ""
	var area_node: Variant = game.get("area")
	if is_instance_valid(area_node) and area_node.get("map_id") != null:
		return str(area_node.get("map_id"))
	var world_node: Variant = game.get("world")
	if is_instance_valid(world_node) and world_node.get("map_id") != null:
		return str(world_node.get("map_id"))
	var explicit_id: Variant = game.get("area_id")
	if explicit_id != null and str(explicit_id) != "":
		return str(explicit_id)
	if is_instance_valid(game.get("player")):
		return "world3d"
	return ""

func _node_pos(node: Node3D) -> Vector3:
	return node.global_position if node.is_inside_tree() else node.position

## Starts a 3D scout scan in the current area for `duration` seconds.
func begin(game, duration: float) -> void:
	clear()
	var resolved_area: String = _resolve_area_id(game)
	if resolved_area == "":
		return
	area_id = resolved_area
	remaining = duration
	refresh(game)

## Returns true while scout duration remains active.
func active() -> bool:
	return remaining > 0.0

## Advances the scout timer and periodically refreshes detected targets.
func tick(delta: float, game) -> void:
	if remaining <= 0.0:
		return
	if game == null or not is_instance_valid(game) or _resolve_area_id(game) != area_id:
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

func _space_state(game) -> PhysicsDirectSpaceState3D:
	if game == null or not is_instance_valid(game):
		return null
	var player_node: Variant = game.get("player")
	if is_instance_valid(player_node) and player_node is Node3D and (player_node as Node3D).is_inside_tree():
		var w3d: World3D = (player_node as Node3D).get_world_3d()
		if w3d != null:
			return w3d.direct_space_state
	if is_instance_valid(game) and game is Node3D and (game as Node3D).is_inside_tree():
		var g_w3d: World3D = (game as Node3D).get_world_3d()
		if g_w3d != null:
			return g_w3d.direct_space_state
	return null

func _line_open(game, origin: Vector3, destination: Vector3, target_actor: Node = null) -> bool:
	var space_state: PhysicsDirectSpaceState3D = _space_state(game)
	if space_state == null:
		return true
	var from_pos: Vector3 = origin + Vector3(0.0, 1.15, 0.0)
	var to_pos: Vector3 = destination + Vector3(0.0, 1.15, 0.0)
	if from_pos.distance_squared_to(to_pos) <= 0.01:
		return true
	var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos, 1)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var excludes: Array[RID] = []
	var player_node: Variant = game.get("player")
	if is_instance_valid(player_node) and player_node is CollisionObject3D:
		excludes.append((player_node as CollisionObject3D).get_rid())
	if is_instance_valid(target_actor) and target_actor is CollisionObject3D:
		excludes.append((target_actor as CollisionObject3D).get_rid())
	query.exclude = excludes
	var hit: Dictionary = space_state.intersect_ray(query)
	return hit.is_empty()

func _valid_actor(actor: Variant, marker_kind: String) -> bool:
	if not is_instance_valid(actor) or not (actor is Node3D):
		return false
	var node: Node3D = actor as Node3D
	if node.is_queued_for_deletion():
		return false
	if marker_kind == "enemy" and str(node.get("state")) == "dead":
		return false
	return true

func _put(id: String, actor: Object, kind: String, danger: bool) -> void:
	markers[id] = {"actor": weakref(actor), "kind": kind, "danger": danger, "area": area_id}

func _radius_meters(entries: Dictionary, key: String, fallback_m: float) -> float:
	var key_3d: String = "%s_3d" % key
	if entries.has(key_3d):
		return float(entries[key_3d])
	if entries.has(key):
		var raw: float = float(entries[key])
		return raw / 20.0 if raw > 80.0 else raw
	return fallback_m

func _is_boss_enemy(enemy: Node3D) -> bool:
	if enemy.has_method("is_boss"):
		return bool(enemy.call("is_boss"))
	return false

## Re-scans nearby enemies, concealed traces, and pickups using 3D physics line-of-sight.
func refresh(game) -> void:
	if not active() or game == null or not is_instance_valid(game) or _resolve_area_id(game) != area_id:
		clear()
		return
	var player_node: Variant = game.get("player")
	if not is_instance_valid(player_node) or not (player_node is Node3D):
		clear()
		return
	var origin: Vector3 = _node_pos(player_node as Node3D)
	var entries: Dictionary = {}
	var gu_sys: Variant = game.get("gu_system")
	if gu_sys != null and gu_sys.get("database") is Dictionary:
		entries = (gu_sys.get("database") as Dictionary).get("trinh_sat", {})
	var enemy_radius: float = _radius_meters(entries, "detect_radius", 22.0)
	var trace_radius: float = _radius_meters(entries, "trace_radius", 16.0)
	var resource_radius: float = _radius_meters(entries, "resource_radius", 14.0)
	var concealed_limit: float = _radius_meters(entries, "concealed_radius", 10.5)

	var seen: Dictionary = {}
	last_danger_direction = Vector3.ZERO
	var nearest_danger: float = INF

	var enemies_val: Variant = game.get("active_enemies")
	if enemies_val is Array:
		for enemy in enemies_val:
			if not is_instance_valid(enemy) or not (enemy is Node3D) or not _valid_actor(enemy, "enemy"):
				continue
			var enemy_node: Node3D = enemy
			var enemy_pos: Vector3 = _node_pos(enemy_node)
			var range_to: float = origin.distance_to(enemy_pos)
			var spec_val: Variant = enemy_node.get("spec")
			var spec: Dictionary = spec_val if spec_val is Dictionary else {}
			var concealed_prop: Variant = enemy_node.get("concealed")
			var is_concealed_flag: bool = (concealed_prop is bool and concealed_prop) or (spec.get("concealed", false) is bool and spec.get("concealed", false))
			var revealed_val: Variant = enemy_node.get("revealed")
			var is_revealed: bool = true if not (revealed_val is bool) else revealed_val
			var concealed: bool = is_concealed_flag and not is_revealed

			var anchor_val: Variant = enemy_node.get("anchor")
			var enemy_anchor: Vector3 = anchor_val if anchor_val is Vector3 else enemy_pos
			var eid: String = str(spec.get("id", enemy_node.get_instance_id()))

			if concealed and range_to <= trace_radius and _line_open(game, origin, enemy_anchor, enemy_node):
				var trail_id: String = "%s/trace/%s" % [area_id, eid]
				_put(trail_id, enemy_node, "trace", true)
				seen[trail_id] = true

			var limit: float = concealed_limit if concealed else enemy_radius
			if range_to > limit or not _line_open(game, origin, enemy_pos, enemy_node):
				continue

			var identity: String = "%s/enemy/%s" % [area_id, eid]
			var enemy_kind: String = str(spec.get("kind", enemy_node.get("kind") if enemy_node.get("kind") != null else ""))
			var is_danger: bool = _is_boss_enemy(enemy_node) or enemy_kind in ["boar", "boar_boss"]
			_put(identity, enemy_node, "enemy", is_danger)
			seen[identity] = true

			if concealed and enemy_node.has_method("reveal_from_scout"):
				enemy_node.call("reveal_from_scout", remaining)

			if is_danger and range_to < nearest_danger:
				nearest_danger = range_to
				var delta_v: Vector3 = enemy_pos - origin
				last_danger_direction = delta_v.normalized() if delta_v.length_squared() > 0.0001 else Vector3.ZERO

	var pickups_val: Variant = game.get("active_pickups")
	if pickups_val is Array:
		for pickup in pickups_val:
			if not is_instance_valid(pickup) or not (pickup is Node3D) or not _valid_actor(pickup, "pickup"):
				continue
			var pickup_node: Node3D = pickup
			var pickup_pos: Vector3 = _node_pos(pickup_node)
			var distance: float = origin.distance_to(pickup_pos)
			if distance > resource_radius or not _line_open(game, origin, pickup_pos, pickup_node):
				continue
			var pid_val: Variant = pickup_node.get("pickup_id")
			var pid: String = str(pid_val) if pid_val != null and str(pid_val) != "" else str(pickup_node.get_instance_id())
			var key: String = "%s/pickup/%s" % [area_id, pid]
			_put(key, pickup_node, "pickup", false)
			seen[key] = true

	for id in markers.keys():
		if not seen.has(id):
			markers.erase(id)

## Returns active valid 3D scout markers with world position, kind, and danger flag.
func visible_markers(game) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if not active() or game == null or _resolve_area_id(game) != area_id:
		return found
	for entry in markers.values():
		if str(entry.get("area", "")) != area_id:
			continue
		var ref: WeakRef = entry.get("actor")
		if ref == null:
			continue
		var actor_ref: Variant = ref.get_ref()
		if not _valid_actor(actor_ref, str(entry.get("kind", ""))):
			continue
		var actor: Node3D = actor_ref as Node3D
		var spot: Vector3 = _node_pos(actor)
		if str(entry.get("kind", "")) == "trace":
			var anchor_val: Variant = actor.get("anchor")
			if anchor_val is Vector3:
				spot = anchor_val
		found.append({"position": spot, "kind": entry["kind"], "danger": bool(entry["danger"])})
	return found
