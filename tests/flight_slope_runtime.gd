extends SceneTree

const Player := preload("res://actors3d/player_3d.gd")
const DT := 1.0 / 60.0
var actor: Player3D
var errors: Array[String] = []
var landings := 0

class FlightGame extends RefCounted:
	var mobility := preload("res://modules/mobility_controller.gd").new()

const Ramp := preload("res://tests/fixtures/flight_ramp.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var ramp := Ramp.new()
	root.add_child(ramp)
	var body := StaticBody3D.new()
	ramp.add_child(body)
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	collider.shape = box
	body.add_child(collider)
	collider.position.y = -0.5
	body.rotation.z = atan(ramp.grade)
	actor = Player.new()
	actor.world = ramp
	root.add_child(actor)
	actor.set_physics_process(false)
	await physics_frame
	_steps(30)
	var origin := actor.position
	_steps(180)
	var drift := actor.position.distance_to(origin)
	if drift > 0.01:
		errors.append("Idle drift on 36 degree ramp: %.4fm" % drift)
	actor.move_input = Vector2.RIGHT
	_steps(45)
	if actor.position.x < origin.x + 2.0:
		errors.append("Failed to climb walkable ramp")
	actor.move_input = Vector2.ZERO
	_steps(20)
	origin = actor.position
	_steps(60)
	if origin.distance_to(actor.position) > 0.01:
		errors.append("Sliding after stopping")
	ramp.grade = 1.21
	body.rotation.z = atan(ramp.grade)
	actor.reset_motion()
	actor.position = Vector3.ZERO
	await physics_frame
	_steps(20)
	origin = actor.position
	actor.move_input = Vector2.RIGHT
	_steps(60)
	if not actor.obstacle_blocked or actor.position.distance_to(origin) > 0.05:
		errors.append("Steep wall failed to hold player: %s to %s" % [origin, actor.position])
	ramp.grade = 0.0
	body.rotation.z = 0.0
	actor.reset_motion()
	actor.position = Vector3.ZERO
	await physics_frame
	actor.game = FlightGame.new()
	actor.touched_down.connect(func() -> void: landings += 1)
	for mode in ["sword", "wings"]:
		_check_flight(mode)
	if landings != 2:
		errors.append("Expected one landing signal per flight, received %d" % landings)
	# Save format already carries the 3D Y position. Recreate the controller and
	# restore that clearance the same way the main scene does on loading a game.
	actor.game.mobility.mode = "sword"
	actor.flight_input = 1.0
	_steps(80)
	var saved_height := actor.get_air_height()
	var saved: Dictionary = actor.game.mobility.serialize()
	actor.reset_motion()
	actor.game = FlightGame.new()
	actor.game.mobility.restore(saved, ramp, Vector2.ZERO)
	actor._hover_altitude = saved_height
	_steps(60)
	if absf(actor.get_air_height() - saved_height) > 0.01 or not actor.game.mobility.is_airborne():
		errors.append("Lost custom flight height after restoring saved position")
	for kind in ["wing_launch", "sword_launch", "wing_trail", "flight_trail", "flight_land"]:
		var fx := GuVfx3D.spawn(ramp, actor.position, kind, Vector3.UP, true)
		var limit := 10 if kind.ends_with("_trail") else 16
		if fx._pieces.is_empty() or fx._pieces.size() > limit or not fx._lights.is_empty():
			errors.append("Unexpected flight effect budget for " + kind)
		fx._process(fx.duration + DT)
		if not fx.is_queued_for_deletion():
			errors.append("Lingering effect " + kind)
	for message in errors:
		push_error(message)
	if errors.is_empty():
		print("PASS flight and slope stability")
	quit(0 if errors.is_empty() else 1)

func _steps(count: int) -> void:
	for i in count:
		actor._physics_process(DT)

func _check_flight(mode: String) -> void:
	actor.game.mobility.mode = mode
	_steps(60)
	var start := actor.get_air_height()
	if absf(start - (4.224 if mode == "sword" else 5.104)) > 0.03:
		errors.append("Wrong launch height for " + mode)
	actor.flight_input = 1.0
	_steps(20)
	actor.flight_input = 0.0
	_steps(40)
	var held := actor.get_air_height()
	_steps(30)
	if held < start + 1.0 or absf(actor.get_air_height() - held) > 0.01:
		errors.append("Failed to hold altitude after ascent for " + mode)
	actor.flight_input = 1.0
	_steps(100)
	if absf(actor.get_air_height() - Player.MAX_FLIGHT_HEIGHT) > 0.01:
		errors.append("Exceeded or failed to reach ceiling for " + mode)
	actor.flight_input = -1.0
	_steps(140)
	if absf(actor.get_air_height() - Player.MIN_FLIGHT_HEIGHT) > 0.01:
		errors.append("Exceeded or failed to reach minimum for " + mode)
	if not actor.game.mobility.is_airborne() or absf(actor.game.mobility.altitude * 0.088 - actor.get_air_height()) > 0.01:
		errors.append("Targeting and body clearance diverged for " + mode)
	actor.game.mobility.mode = "ground"
	actor.on_mobility_landed(Vector2.ZERO, false)
	_steps(45)
	if actor.get_air_height() > 0.02 or actor.flight_input != 0.0:
		errors.append("Landing did not reset height and controls for " + mode)
