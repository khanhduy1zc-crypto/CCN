extends SceneTree

# godot --script res://tools/preview_flight.gd -- <output folder>
# Pose the actual skin at fixed phases, independent of input, camera or saves.
const Player := preload("res://actors3d/player_3d.gd")
const Fx := preload("res://world3d/gu_vfx_3d.gd")
const SIZE := Vector2i(400, 420)
const POSES := [
	"idle", "back", "strafe", "run",
	"punch", "punch_2", "kick", "cast",
	"wing_launch", "wing_trail", "wing_kick", "flight_land",
	"sword_launch", "flight_trail", "sword_cast", "sword_punch"
]

func _initialize() -> void:
	_record.call_deferred()

func _record() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DirAccess.make_dir_recursive_absolute(args[0]) != OK:
		quit(1)
		return
	root.size = SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.msaa_3d = Viewport.MSAA_2X
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("55677c")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("d6ddff")
	camera.environment.ambient_light_energy = 0.63
	for side in [1, -1]:
		var light := DirectionalLight3D.new()
		root.add_child(light)
		light.look_at(Vector3(2, -3, -4 * side))
		light.light_color = Color("ffe9da") if side > 0 else Color("91c4ff")
		light.light_energy = 1.12 if side > 0 else 2.3
	var sheet := Image.create_empty(SIZE.x * 4, SIZE.y * 4, false, Image.FORMAT_RGB8)
	for i in POSES.size():
		var stage := Node3D.new()
		stage.process_mode = Node.PROCESS_MODE_DISABLED
		root.add_child(stage)
		var actor := Player.new()
		stage.add_child(actor)
		actor.get_node("AimMarker").hide()
		var pose: String = POSES[i]
		var wings := pose.begins_with("wing")
		var sword := pose.begins_with("sword") or pose == "flight_trail"
		var mode := "wings" if wings else ("sword" if sword else "ground")
		actor.rig.wing_mount.visible = wings
		actor.rig.sword_mount.visible = sword
		var state := pose
		if pose in ["back", "strafe", "run"]:
			state = "run" if pose == "run" else "walk"
			actor._local_travel = {"back": Vector3.FORWARD, "strafe": Vector3.RIGHT, "run": Vector3.BACK}[pose]
		elif Fx.DURATIONS.has(pose) and pose not in ["punch", "punch_2", "kick"]:
			state = "idle" if pose == "flight_land" else "cruise"
			var origin := Vector3.UP * 0.8
			if pose == "flight_trail":
				origin = Vector3.UP * 0.3
			elif pose == "flight_land":
				origin = Vector3.UP * 0.05
			var fx := Fx.spawn(stage, origin, pose, Vector3(0, 0.4 if wings else -0.5, 1), sword)
			fx._update_visuals(0.35)
			print(pose, " pieces=", fx._pieces.size(), " lights=", fx._lights.size())
		var action := state.trim_prefix("sword_").trim_prefix("wing_")
		if action in ["punch", "punch_2", "kick", "cast"]:
			actor.action(action, true)
		var progress := 0.52 if action == "cast" or mode != "ground" else Player.MeleePose.contact_phase(action)
		for step in 24:
			actor._last_step_half = -1 # Exclude dust in a frozen pose.
			actor.action_timer = actor.action_duration * (1.0 - progress)
			actor._animate_procedural(1.0 / 60.0, state, 1.0, mode, true)
		camera.size = 3.8 if wings else (3.0 if sword else 2.2)
		var focus := Vector3.UP * 0.86
		camera.position = focus + Vector3(3.5, 1.5, -4.0 if pose == "wing_trail" else 4.0)
		camera.look_at(focus)
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		frame.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(frame, Rect2i(Vector2i.ZERO, SIZE), Vector2i(i % 4, i / 4) * SIZE)
		stage.free()
	quit(sheet.save_png(args[0].path_join("ccn-flight.png")))
