extends RefCounted

# Humanoid local forward is +Z, left is +X. Rotations are relative to parents.
class Pose:
	var hips_offset: float
	var hips_rot: Vector3
	var torso_rot: Vector3
	var head_rot: Vector3
	var hair_rot: Vector3
	var arm_l_rot: Vector3
	var forearm_l_rot: Vector3
	var arm_r_rot: Vector3
	var forearm_r_rot: Vector3
	var leg_l_rot: Vector3
	var shin_l_rot: Vector3
	var leg_r_rot: Vector3
	var shin_r_rot: Vector3
	var response: float

static func contact_phase(action: String) -> float:
	match action:
		"kick": return 0.42
		"punch_2": return 0.33
		_: return 0.28

static func sample(action: String, phase: float) -> Pose:
	var pose := Pose.new()
	var contact := contact_phase(action)
	var t := clampf(phase, 0.0, 1.0)
	# Blend in from locomotion or the last strike, then follow the curves
	# directly so smoothing cannot delay the contact frame.
	pose.response = lerpf(17.0, 220.0, smoothstep(0.0, contact * 0.94, t))
	var guard := 1.0 - smoothstep(0.61, 1.0, t)
	var drive := smoothstep(contact * 0.18, contact, t) * (1.0 - smoothstep(contact + 0.03, 0.85, t))
	if action == "kick":
		_kick(pose, t, contact, guard, drive)
	else:
		_punch(pose, action == "punch_2", t, contact, guard, drive)
	# Keep the eyes on target while the shoulders turn.
	pose.head_rot = Vector3(0.05 * guard, 0.0, 0.0) - pose.torso_rot - pose.hips_rot
	pose.hair_rot = Vector3(0.06 + 0.32 * drive, -pose.torso_rot.y * 0.36, 0.0)
	return pose

static func _punch(pose: Pose, cross: bool, t: float, contact: float, guard: float, drive: float) -> void:
	var side := -1.0 if cross else 1.0
	var load := smoothstep(0.0, contact * 0.36, t) * (1.0 - drive) * (1.0 - smoothstep(contact, contact + 0.1, t))
	# Legs and waist lead. The elbow opens later, then folds back before
	# the shoulder unwinds so the hand returns to guard along a short arc.
	var reach := smoothstep(contact * 0.14, contact, t) * (1.0 - smoothstep(contact + 0.05, 0.68, t))
	var extension := smoothstep(contact * 0.36, contact, t) * (1.0 - smoothstep(contact + 0.04, 0.60, t))
	var follow := smoothstep(contact * 0.85, contact + 0.12, t) * (1.0 - smoothstep(contact + 0.12, 0.73, t))
	var turn := side * (0.18 * load - (0.76 if cross else 0.55) * drive - 0.11 * follow)
	pose.hips_offset = -0.04 * guard - 0.036 * load + 0.014 * drive - 0.009 * follow
	pose.hips_rot.y = turn * 0.38
	pose.torso_rot = Vector3(0.09 * guard + 0.14 * drive + 0.038 * follow, turn * 0.62, side * (0.061 * drive - 0.04 * load))

	# Lead foot stays forward even when the rear hip comes through on the cross.
	pose.leg_l_rot = Vector3(-0.48 * guard - 0.12 * load, -pose.hips_rot.y, 0.12 * guard)
	pose.shin_l_rot.x = 0.42 * guard + 0.20 * load + 0.08 * drive
	pose.leg_r_rot = Vector3(0.06 * guard - 0.08 * load, -pose.hips_rot.y, -0.12 * guard)
	pose.shin_r_rot.x = 0.30 * guard + 0.20 * load - 0.14 * drive

	# Counter-rotate the shoulder so the fist follows the target line.
	var arm := Vector3(-0.56 * guard + 0.23 * load - 1.17 * reach, -turn - side * 0.27 * guard, side * (0.09 + 0.15 * load + 0.08 * follow))
	var elbow := Vector3(-0.22 - 1.47 * guard + 1.54 * extension, 0.0, 0.0)
	var cover := Vector3(-0.54 * guard + 0.16 * drive, -turn * 0.36 + side * 0.12 * guard, -side * (0.09 + 0.21 * guard))
	var block := Vector3(-0.22 - 1.38 * guard - 0.18 * drive, 0.0, 0.0)
	pose.arm_l_rot = cover if cross else arm
	pose.forearm_l_rot = block if cross else elbow
	pose.arm_r_rot = arm if cross else cover
	pose.forearm_r_rot = elbow if cross else block

static func _kick(pose: Pose, t: float, contact: float, guard: float, drive: float) -> void:
	# Raise the knee first. Fold the lower leg again before lowering the thigh.
	var chamber := smoothstep(0.0, contact * 0.72, t) * (1.0 - smoothstep(0.64, 0.97, t))
	var snap := smoothstep(contact * 0.50, contact, t) * (1.0 - smoothstep(contact + 0.04, 0.72, t))
	pose.hips_offset = -0.026 * guard - 0.03 * (chamber - snap) + 0.019 * drive
	pose.hips_rot = Vector3(-0.07 * drive, 0.38 * drive, -0.11 * chamber)
	pose.torso_rot = Vector3(-0.16 * chamber - 0.15 * snap, -0.52 * drive, -0.09 * chamber)
	pose.leg_l_rot = Vector3(-0.24 * guard + 0.15 * drive, 0.21 * guard, 0.08 * guard)
	pose.shin_l_rot.x = 0.40 * guard - 0.18 * drive
	pose.leg_r_rot = Vector3(-1.57 * chamber - 0.27 * snap, -0.26 * drive, -0.10 * chamber)
	pose.shin_r_rot.x = 1.69 * chamber - 1.55 * snap
	pose.arm_l_rot = Vector3(-0.66 * guard, -0.32 * guard, 0.09 + 0.22 * chamber)
	pose.forearm_l_rot.x = -0.22 - 1.60 * guard
	pose.arm_r_rot = Vector3(-0.54 * guard + 0.86 * drive + 0.34 * snap, 0.25 * guard, -0.09 - 0.44 * chamber + 0.18 * snap)
	pose.forearm_r_rot.x = -0.22 - 1.52 * guard + 1.22 * drive
