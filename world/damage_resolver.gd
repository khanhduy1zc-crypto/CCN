extends RefCounted
class_name DamageResolver022

# Earliest continuous collision of a projectile segment with a circular target.
# Returns -1 if no contact; t is in [0,1] on the travel segment.
static func segment_circle_t(start: Vector2, finish: Vector2, center: Vector2, radius: float) -> float:
	var offset: Vector2 = finish - start
	var a: float = offset.length_squared()
	var c: float = start.distance_squared_to(center) - radius * radius
	if c <= 0.0:
		return 0.0
	if a < 0.00001:
		return -1.0
	var relative: Vector2 = start - center
	var b: float = 2.0 * relative.dot(offset)
	var discriminant: float = b * b - 4.0 * a * c
	if discriminant < 0.0:
		return -1.0
	var root: float = (-b - sqrt(discriminant)) / (2.0 * a)
	return root if root >= 0.0 and root <= 1.0 else -1.0
