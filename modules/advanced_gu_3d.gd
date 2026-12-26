extends RefCounted

const Moon := preload("res://world3d/projectile_3d.gd")
const Fx := preload("res://world3d/gu_vfx_3d.gd")
const HealText := preload("res://world3d/damage_popup_3d.gd")
const MILESTONES := {
	"song_nguyet": "boss_duoi_chan_nui",
	"doc_cham": "boss_nui_thanh_mao",
	"huyet_khi": "hoa_tuu_claimed"
}

# Reconcile both orders of progression, including characters from older saves.
static func unlock(save: SaveData021, database: Dictionary) -> String:
	var bag := save.inventory
	var rewards := PackedStringArray()
	for id in MILESTONES:
		if bag.owned_gu.has(id) or not save.quest_progress.get(MILESTONES[id], false):
			continue
		var spec: Dictionary = database[id]
		if save.cultivation.rank < int(spec.required_rank):
			continue
		bag.obtain_gu(id)
		var slot := bag.loadout.find("", 1)
		if slot < 0 and bag.loadout[0] == "":
			slot = 0
		var where := "Túi Cổ"
		if slot >= 0 and bag.equip(id, slot, database):
			where = "ô %d" % slot
		rewards.append("%s (%s)" % [spec.name, where])
	return "" if rewards.is_empty() else "Nhận " + ", ".join(rewards)

static func twin_moons(game, origin: Vector3, aim: Vector3) -> void:
	# A close enemy can intercept both blades. At range they cover two lanes.
	# Empowered visuals (gold edge, twin cast flare) mark Song Nguyet apart
	# from a plain Nguyet Quang blade; damage is unchanged.
	Fx.spawn(game.actors_root, origin, "song_nguyet_cast", aim, true)
	for side in [-1.0, 1.0]:
		var direction := aim.rotated(Vector3.UP, side * deg_to_rad(9.0))
		var moon := Moon.new()
		game.actors_root.add_child(moon)
		moon.configure(game, origin + direction * 0.7, direction, "moon", 17.0, true)

static func needle(game, origin: Vector3, aim: Vector3) -> void:
	var end := origin + aim * 18.0
	var space: PhysicsDirectSpaceState3D = game.player.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(origin, end, 1 | 4)
	ray.hit_from_inside = true
	var ignored: Array[RID] = []
	var powers := [35.0, 23.0, 12.0]
	var count := 0
	while count < powers.size():
		ray.exclude = ignored
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			break
		var body = hit.collider
		if body.collision_layer & 1:
			end = hit.position
			break
		ignored.append(hit.rid)
		if not body in game.active_enemies or body.state == "dead":
			continue
		body.take_hit(powers[count])
		count += 1
		_spark(game.actors_root, hit.position, Color("c1ff75"))
		if count == powers.size():
			end = hit.position
	var length := origin.distance_to(end)
	if length > 0.001:
		var shaft := _glow(game.actors_root, origin.lerp(end, 0.5), Color("dd92ff"))
		shaft.quaternion = Quaternion(Vector3.UP, aim)
		shaft.scale = Vector3(0.11, length, 0.11)
		_fade(shaft, Vector3(0.004, length, 0.004), 0.21)

static func _glow(parent: Node3D, point: Vector3, tint: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = Fx.facet_mesh()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	node.material_override = mat
	parent.add_child(node)
	node.position = point
	return node

static func _fade(node: Node3D, finish: Vector3, seconds: float) -> void:
	var tween := node.create_tween()
	tween.tween_property(node, "scale", finish, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(node.queue_free)

static func _spark(parent: Node3D, point: Vector3, tint: Color) -> void:
	for i in 3:
		var petal := _glow(parent, point, tint)
		petal.rotation = Vector3(i * 0.62, 0.0, i * PI / 3)
		petal.scale = Vector3(0.12, 1.25, 0.12)
		_fade(petal, Vector3.ONE * 0.01, 0.25)

static func siphon(game) -> void:
	var gu: GuSystem021 = game.gu_system
	var save: SaveData021 = game.save_data
	if not gu.has_buff("blood") or gu.has_buff("blood_gap") or save.hp >= save.max_hp:
		return
	var gain := mini(3, save.max_hp - save.hp)
	save.hp += gain
	gu.buffs["blood_gap"] = 0.5
	var point: Vector3 = game.player.position + Vector3.UP
	_spark(game.actors_root, point, Color("ff5379"))
	HealText.spawn(game.actors_root, point + Vector3.UP, "+%d HP" % gain, Color("ff91ac"))
