extends SceneTree

# godot --script res://tools/preview_rigs.gd -- <output directory>
# Render the live rig builders without booting gameplay or touching a save.
const Rig := preload("res://actors3d/rig_builder_3d.gd")
const Npc := preload("res://actors3d/npc_3d.gd")

func _initialize() -> void:
	_render.call_deferred()

func _render() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if not args.is_empty() else OS.get_user_data_dir()
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		quit(1)
		return
	root.msaa_3d = Viewport.MSAA_4X
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.2
	root.add_child(camera)
	camera.position = Vector3(0, 2.25, 6)
	camera.look_at(Vector3(0, 0.91, 0))
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("394854")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("bccbdf")
	camera.environment.ambient_light_energy = 0.82
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees = Vector3(-42, -35, 0)
	sun.light_color = Color("ffe7c7")
	sun.light_energy = 1.35
	var plane := MeshInstance3D.new()
	plane.mesh = PlaneMesh.new()
	plane.scale = Vector3.ONE * 8
	plane.material_override = Rig._make_mat(Color("687c79"))
	root.add_child(plane)
	var models := Node3D.new()
	root.add_child(models)
	for sheet in ["robes", "beasts"]:
		var rigs: Array
		if sheet == "robes":
			rigs = [Rig.build_humanoid_rig(), Rig.build_humanoid_rig(), Rig.build_humanoid_rig(Npc.palette_for_role("elder")), Rig.build_humanoid_rig(Npc.palette_for_role("herbalist"))]
		else:
			camera.size = 2.78
			camera.position.y -= 0.26
			rigs = [Rig.build_wolf_rig("wolf_king", 1.35), Rig.build_wolf_rig(), Rig.build_boar_rig(true, 1.32)]
		for i in rigs.size():
			var model: Node3D = rigs[i].visual_root
			models.add_child(model)
			model.position.x = (i - (rigs.size() - 1) * 0.5) * (0.96 if sheet == "robes" else 1.65)
			if sheet == "beasts" and i == 1:
				model.position.x -= 0.19
			model.rotation.y = [0.21, 3.58, -0.37, -0.29][i] if sheet == "robes" else [0.51, -1.16, -0.61][i]
		await RenderingServer.frame_post_draw
		var result := root.get_texture().get_image().save_png(folder.path_join(sheet + ".png"))
		if result != OK:
			quit(1)
			return
		for model in models.get_children():
			model.queue_free()
		await process_frame
	# Exercise the same perspective sizing and animation paths as gameplay.
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 42.0
	camera.position = Vector3(0, 4, 8)
	camera.look_at(Vector3(0, 1, 0))
	for i in 3:
		var npc := Npc.new()
		npc.npc_info = {
			"name": ["Trưởng Lão", "Thương Nhân", "Dược Sư"][i],
			"role": ["elder", "merchant", "herbalist"][i],
		}
		models.add_child(npc)
		npc.set_physics_process(false)
		npc.position = Vector3((i - 1) * 2, 0, (1 - i) * 2)
		npc.visual_root.rotation.y = (i - 1) * 0.65
		npc.anim_time = i * PI + 1.3
		npc._animate_npc(0.08, true, 1.0)
	await RenderingServer.frame_post_draw
	quit(0 if root.get_texture().get_image().save_png(folder.path_join("labels.png")) == OK else 1)
