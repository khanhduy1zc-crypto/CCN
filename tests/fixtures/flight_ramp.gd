extends Node3D

var grade := 0.73

func allows_aerial() -> bool:
	return true

func get_walkable_height(x: float, _z: float) -> float:
	return x * grade

func is_walkable_world(at: Variant, _mode: String) -> bool:
	return absf(at.x) < 12.0
