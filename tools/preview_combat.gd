extends SceneTree

# godot --script res://tools/preview_combat.gd -- <output directory>
# Compare attacks and projectiles at fixed fractions of each effect's lifetime.
const PopupScript := preload("res://world3d/damage_popup_3d.gd")
const Fx := preload("res://world3d/gu_vfx_3d.gd")
const Projectile := preload("res://world3d/projectile_3d.gd")

func _initialize() -> void:
	_render.call_deferred()

func _render() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if not args.is_empty() else OS.get_user_data_dir()
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		quit(1)
		return
	seed(42)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 7.8
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("26333f")
	root.add_child(camera)
	camera.position = Vector3(0, 8, 9)
	camera.look_at(Vector3.ZERO)
	var stage := Node3D.new()
	stage.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(stage)
	var popups: Array[DamagePopup3D] = []
	var effects: Array[GuVfx3D] = []
	for row in range(2):
		var center := Vector3(0, 0, -2.5 if row == 0 else 2.5)
		var element := "moon" if row == 0 else "fire"
		effects.append(Fx.spawn(stage, center + Vector3(-3.9, 0, 0.9), "punch" if row == 0 else "kick", Vector3.FORWARD, row == 1))
		effects.append(Fx.spawn(stage, center + Vector3.RIGHT * 3.8, element + "_impact", Vector3.RIGHT))
		var popup := PopupScript.new()
		stage.add_child(popup)
		var tint := Color("ffe673") if row == 0 else Color("ff6b52")
		popup.configure(center + Vector3(3.8, 1.0, 0.0), "-18" if row == 0 else "-32", tint)
		popups.append(popup)
		if row == 1:
			# Test two successive numbers at the fastest melee cadence.
			var previous := PopupScript.new()
			stage.add_child(previous)
			previous.configure(center + Vector3(3.8, 1.0, 0.0), "-21", tint)
			previous._process(0.24)
			popups.append(previous)
		for i in range(3):
			effects.append(Fx.spawn(stage, center - Vector3.RIGHT * (0.45 + i * 0.5), element + "_trail", Vector3.RIGHT))
		var bolt := Projectile.new()
		stage.add_child(bolt)
		bolt.position = center
		bolt.kind = element
		bolt.rotation.y = -PI * 0.5
		bolt._build_visuals()
	var last_frame := 0
	for frame in [10, 40, 75]:
		for effect in effects:
			effect._update_visuals(frame * 0.01)
		for popup in popups:
			popup._process((frame - last_frame) * 0.01 * PopupScript.DURATION)
		last_frame = frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(folder.path_join("combat_%d.png" % frame)) != OK:
			quit(1)
			return
	quit()
