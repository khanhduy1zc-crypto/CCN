extends RefCounted
class_name AttackTargeting0232

# Future combat moves can opt into "ground", "air", or "both" explicitly.
# Aerial traversal is not global immunity: ranged/magic/roar can hit in flight.
static func can_hit(target_airborne: bool, attack_reach: String = "ground") -> bool:
	if attack_reach == "both":
		return true
	if target_airborne:
		return attack_reach == "air"
	return attack_reach == "ground"
