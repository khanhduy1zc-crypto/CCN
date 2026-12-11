extends RefCounted
class_name SkillAiming0212

# A single world-space aiming rule for mouse-directed abilities.
# Mobile can later pass a right-stick/target vector through the same method.
static func from_target(origin: Vector2, target: Vector2, last_direction: Vector2) -> Vector2:
	var delta: Vector2 = target - origin
	if delta.length_squared() < 100.0:
		return DirectionResolver0212.normalize_or(last_direction)
	return delta.normalized()
