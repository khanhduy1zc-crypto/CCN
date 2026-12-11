extends RefCounted
class_name DirectionResolver0212

# Both input, mouse aim and frame selection are expressed in Godot SCREEN/WORLD
# coordinates (X right, Y down). This avoids mixing tile-space and draw-space.
const ANGLE_ORDER: Array[String] = ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]
const ATLAS_ORDER: Array[String] = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]

static func normalize_or(value: Vector2, fallback: Vector2 = Vector2.DOWN) -> Vector2:
	if value.length_squared() > 0.0004:
		return value.normalized()
	if fallback.length_squared() > 0.0004:
		return fallback.normalized()
	return Vector2.DOWN

static func resolve(value: Vector2, fallback: String = "S") -> String:
	if value.length_squared() < 0.0004:
		return fallback
	var degrees: float = rad_to_deg(value.angle())
	var sector: int = wrapi(int(floor((degrees + 22.5) / 45.0)), 0, 8)
	return ANGLE_ORDER[sector]

# Keep an existing facing until the new direction passes a small hysteresis band.
# This avoids flipping left/right diagonals around a 22.5-degree boundary.
static func resolve_stable(value: Vector2, previous: String = "S", hysteresis_degrees: float = 7.0) -> String:
	if value.length_squared() < 0.0004:
		return previous
	var next: String = resolve(value, previous)
	if next == previous or previous not in ANGLE_ORDER:
		return next
	var prev_index: int = ANGLE_ORDER.find(previous)
	var prev_deg: float = float(prev_index) * 45.0
	var actual_deg: float = fposmod(rad_to_deg(value.angle()), 360.0)
	var difference: float = absf(wrapf(actual_deg - prev_deg + 180.0, 0.0, 360.0) - 180.0)
	return previous if difference < (22.5 + hysteresis_degrees) else next

static func movement_vector_from_screen(value: Vector2) -> Vector2:
	return value.limit_length(1.0)
