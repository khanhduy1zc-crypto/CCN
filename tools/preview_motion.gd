extends SceneTree

# Run with --fixed-fps 30 --script res://tools/preview_motion.gd -- <frames directory>.
# Exercise the real CharacterBody on a one-metre grid without loading a save.
const Player := preload("res://actors3d/player_3d.gd")

func _initialize() -> void:
	_record.call_deferred()

func _record() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DirAccess.make_dir_recursive_absolute(args[0]) != OK:
		push_error("Specify a writable output directory after --")
		quit(1)
		return
	root.size = Vector2i(540, 540)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.msaa_3d = Viewport.MSAA_2X
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.25
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("c4d6df")
	camera.environment.ambient_light_energy = 0.77
	var light := DirectionalLight3D.new()
	root.add_child(light)
	light.rotation_degrees = Vector3(-48, -28, 0)
	light.light_color = Color("ffeacd")
	light.light_energy = 1.3
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(48, 48)
	ground.mesh = plane
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = "shader_type spatial; void fragment() { vec2 tile = abs(fract(UV * 48.0) - 0.5); ALBEDO = mix(vec3(0.26,0.37,0.39),vec3(0.19,0.28,0.30), smoothstep(0.485,0.5,max(tile.x,tile.y))); }"
	ground.material_override = material
	root.add_child(ground)
	var actor := Player.new()
	root.add_child(actor)
	for frame in 210:
		actor.move_input = Vector2.ZERO
		if frame < 42:
			actor.move_input = Vector2.RIGHT
		elif frame < 84:
			actor.move_input = Vector2.UP
		elif frame < 120:
			actor.move_input = Vector2(-1, 1).normalized()
			actor.running = true
		elif frame in [132, 145, 158]:
			actor.action({132: "punch", 145: "punch_2", 158: "kick"}[frame], true)
		elif frame >= 180:
			actor.aim_facing = Vector3.BACK.rotated(Vector3.UP, TAU * (frame - 180) / 30.0)
		await process_frame
		var focus := actor.position + Vector3.UP * 0.91
		camera.position = focus + Vector3(3.7, 2.6, 4.0)
		camera.look_at(focus)
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(args[0].path_join("%03d.png" % frame)) != OK:
			quit(1)
			return
	quit()
