extends RefCounted
class_name MobilityController023

# Flight is a sustained Gu state, not a free dash. Both modes have upkeep and
# explicit safe landing. Ground melee targeting is handled separately by
# AttackTargeting0232 so traversal cannot accidentally grant invincibility.
const SWORD_SPEED: float = 322.0
const WING_SPEED: float = 215.0
const METRES_PER_ALTITUDE_UNIT := 0.088
var mode: String = "ground" # ground | sword | wings
var remaining: float = -1.0 # v0.24: sustained until manual stop / essence exhaustion
var safe_ground: Vector2 = Vector2.ZERO
var flight_upkeep: float = 0.0
var last_end_reason: String = ""
var altitude: float = 0.0 # visual/targeting height in world pixels

func active() -> bool:
	return mode in ["sword", "wings"]

func is_airborne() -> bool:
	return active() and altitude >= 20.0

func sync_flight_height(clearance: float) -> void:
	# 3D targeting follows the body's measured clearance, including low ceilings.
	altitude = maxf(clearance, 0.0) / METRES_PER_ALTITUDE_UNIT if active() else 0.0

func gu_id() -> String:
	return "kiem_don" if mode == "sword" else "canh_duc" if mode == "wings" else ""

func launch(effect_key: String, spec: Dictionary, area, at: Vector2) -> bool:
	if active() or area == null or not area.allows_aerial():
		return false
	var next_mode: String = "sword" if effect_key == "sword_flight" else ("wings" if effect_key == "wing_flight" else "ground")
	if next_mode == "ground":
		return false
	mode = next_mode
	remaining = -1.0
	flight_upkeep = maxf(0.01, float(spec.get("flight_upkeep", 1.0)))
	safe_ground = at
	last_end_reason = ""
	altitude = 0.0
	return true

func speed() -> float:
	return SWORD_SPEED if mode == "sword" else WING_SPEED if mode == "wings" else 0.0

func update(delta: float, cultivation, world_area, at: Vector2) -> Dictionary:
	if not active():
		return {"ended": false}
	if not world_area is Node3D:
		altitude = move_toward(altitude, 48.0 if mode == "sword" else 58.0, 125.0 * delta)
	if world_area != null and world_area.is_walkable_world(at, "ground"):
		safe_ground = at
	# Upkeep is billed to the SAME essence ocean used by Gu and cultivation.
	var expense: float = flight_upkeep * maxf(0.0, delta)
	if cultivation.essence + 0.000001 < expense:
		cultivation.essence = 0.0
		return end("essence_exhausted", world_area, at)
	cultivation.essence = maxf(0.0, cultivation.essence - expense)
	return {"ended": false}

func end(reason: String, world_area, at: Vector2) -> Dictionary:
	if mode == "ground":
		return {"ended": false}
	var previous_mode: String = mode
	mode = "ground"
	remaining = -1.0
	flight_upkeep = 0.0
	last_end_reason = reason
	altitude = 0.0
	var landing: Vector2 = at
	# Never land inside shallow water or low obstacles. Also reject sealed walls.
	if world_area != null and not world_area.is_walkable_world(at, "ground"):
		if world_area.is_walkable_world(safe_ground, "ground"):
			landing = safe_ground
		else:
			var sp: Variant = world_area.spawn_point()
			landing = Vector2(float(sp.x), float(sp.z)) if sp is Vector3 else (sp as Vector2 if sp is Vector2 else Vector2.ZERO)
	return {"ended": true, "reason": reason, "previous_mode": previous_mode, "landing": landing}

func serialize() -> Dictionary:
	return {"mode": mode, "remaining": remaining, "upkeep": flight_upkeep, "safe_x": safe_ground.x, "safe_y": safe_ground.y, "altitude": altitude}

func restore(snapshot: Dictionary, world_area, at: Vector2) -> void:
	mode = str(snapshot.get("mode", "ground"))
	remaining = -1.0
	flight_upkeep = maxf(0.0, float(snapshot.get("upkeep", 0.0)))
	safe_ground = Vector2(float(snapshot.get("safe_x", at.x)), float(snapshot.get("safe_y", at.y)))
	altitude = clampf(float(snapshot.get("altitude", 0.0)), 0.0, 64.0)
	if mode not in ["sword", "wings"] or world_area == null or not world_area.allows_aerial():
		mode = "ground"
		remaining = -1.0
		flight_upkeep = 0.0
		altitude = 0.0
	elif flight_upkeep <= 0.0:
		# Migrate v0.23 saves in which Kiếm Độn incorrectly had zero upkeep.
		flight_upkeep = 2.6 if mode == "sword" else 1.35
