extends AnimatedSprite2D
class_name DirectionSprite021

# v0.22: each row is an explicitly verified compass direction in SCREEN SPACE.
# 0 S, 1 SE, 2 E, 3 NE, 4 N, 5 NW, 6 W, 7 SW.
# Do not derive the row from a mirrored texture or mix world-isometric tile directions.
const DIRECTIONS: Array[String] = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
const FRAMES_PER_DIRECTION: int = 6
const FRAME_W: int = 64
const FRAME_H: int = 96
var currently: String = "idle_S"
var current_action: String = "idle"

func _build_atlas(skin: String, states: Array) -> void:
	var frameset: SpriteFrames = SpriteFrames.new()
	if frameset.has_animation("default"):
		frameset.remove_animation("default")
	for state in states:
		# Player uses original purpose-drawn world pixel art; other actors retain
		# their v0.22.3 assets until they receive production-ready animation.
		# v0.22.4: production WORLD sprite authored pixel-by-pixel in its native
		# 32x48 logical resolution, exported at integer x2 (64x96 frames).
		# Never feed concept/model sheets into hero animations.
		var image_path: String = ""
		if skin == "hero":
			image_path = "res://assets/rc2/hero_%s_8dir.png" % state if state in ["idle", "walk", "run", "fly_idle", "fly_move"] else "res://assets/v024/hero_%s_8dir.png" % state
		elif skin.begins_with("npc_"):
			image_path = "res://assets/rc2/%s_%s_8dir.png" % [skin, state] if state in ["idle", "walk"] else "res://assets/v024/%s_%s_8dir.png" % [skin, state]
		else:
			image_path = "res://assets/v024/%s_%s_8dir.png" % [skin, state]
		if not ResourceLoader.exists(image_path):
			if skin == "hero":
				push_error("Missing production hero atlas for: " + state)
				continue
			image_path = "res://assets/v022_%s_%s_8dir.png" % [skin, state]
		if not ResourceLoader.exists(image_path):
			continue
		var atlas: Texture2D = load(image_path)
		for row in range(DIRECTIONS.size()):
			var anim: String = "%s_%s" % [state, DIRECTIONS[row]]
			frameset.add_animation(anim)
			var anim_fps: float = 8.0
			match state:
				"idle": anim_fps = 5.0
				"walk": anim_fps = 11.0
				"run": anim_fps = 15.0
				"fly_idle": anim_fps = 5.0
				"fly_move": anim_fps = 8.0
				"ride_idle": anim_fps = 5.0
				"ride_move": anim_fps = 9.0
				"punch", "kick": anim_fps = 16.0
				"cast": anim_fps = 10.0
				"hit": anim_fps = 9.0
				"death": anim_fps = 7.0
			frameset.set_animation_speed(anim, anim_fps)
			frameset.set_animation_loop(anim, state in ["idle", "walk", "run", "fly_idle", "fly_move", "ride_idle", "ride_move"])
			for frame in range(FRAMES_PER_DIRECTION):
				var region: AtlasTexture = AtlasTexture.new()
				region.atlas = atlas
				region.region = Rect2(frame * FRAME_W, row * FRAME_H, FRAME_W, FRAME_H)
				frameset.add_frame(anim, region)
	sprite_frames = frameset
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR # smooth 3D-rendered sprites, not pixel art
	offset = Vector2(0, -46) # Same 64x96 frame, feet around y=90–92; hitbox unchanged
	play_state("idle", "S")

func setup_character(skin: String = "hero") -> void:
	_build_atlas(skin, ["idle", "walk", "run", "punch", "kick", "cast", "hit", "death", "ride_idle", "ride_move", "fly_idle", "fly_move"])

func setup_npc(texture_path: String) -> void:
	var role: String = texture_path.get_file().get_basename()
	if role not in ["elder", "guard", "merchant", "waiter", "cultivator", "smith", "villager", "female"]:
		role = "villager"
	_build_atlas("npc_" + role, ["idle", "walk", "run", "attack", "cast", "hit", "death"])

func _setup_beast(skin: String, available_states: Array[String]) -> void:
	var frameset: SpriteFrames = SpriteFrames.new()
	if frameset.has_animation("default"):
		frameset.remove_animation("default")
	for state in available_states:
		var path: String = "res://assets/v024/%s_%s_8dir.png" % [skin, state]
		if not ResourceLoader.exists(path):
			push_warning("Beast atlas missing: " + path)
			continue
		var atlas: Texture2D = load(path)
		for row in range(DIRECTIONS.size()):
			var name: String = "%s_%s" % [state, DIRECTIONS[row]]
			frameset.add_animation(name)
			frameset.set_animation_speed(name, 14.0 if state in ["run", "charge"] else 8.0)
			frameset.set_animation_loop(name, state in ["idle", "walk", "run", "fly_idle", "fly_move", "ride_idle", "ride_move"])
			for index in range(6):
				var frame: AtlasTexture = AtlasTexture.new()
				frame.atlas = atlas
				frame.region = Rect2(index * 128, row * 96, 128, 96)
				frameset.add_frame(name, frame)
	sprite_frames = frameset
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR # smooth 3D-rendered beast sprites
	offset = Vector2(0, -42) # 128x96 production beast frames: paws meet ground at origin
	play_state("idle", "S")

func setup_wolf_variant(variant: String = "wolf") -> void:
	var target: String = variant if variant in ["wolf", "wolf_crazy", "wolf_king"] else "wolf"
	_setup_beast(target, ["idle", "walk", "run", "attack", "hit", "death"])

func setup_wolf() -> void:
	setup_wolf_variant("wolf")

func setup_boar() -> void:
	_setup_beast("boar", ["idle", "walk", "run", "charge", "attack", "hit", "death"])

func facing(direction: Vector2) -> String:
	return DirectionResolver0212.resolve(direction, "S")

func play_state(action: String, face: String) -> void:
	var resolved_action: String = action
	var anim: String = "%s_%s" % [resolved_action, face]
	if not sprite_frames.has_animation(anim):
		resolved_action = "idle"
		anim = "idle_%s" % face
	if not sprite_frames.has_animation(anim):
		return
	if animation != anim:
		var preserve_phase: bool = resolved_action == current_action and is_playing() and sprite_frames.get_frame_count(anim) > 0
		var prev_frame: int = frame
		var prev_progress: float = frame_progress
		play(anim)
		if preserve_phase:
			frame = prev_frame % sprite_frames.get_frame_count(anim)
			frame_progress = prev_progress
		current_action = resolved_action
		currently = anim
	elif not is_playing():
		play(anim)
	currently = anim
