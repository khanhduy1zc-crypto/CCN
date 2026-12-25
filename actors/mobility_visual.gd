extends Node2D
class_name MobilityVisual023

# v0.25 RC2: explicit render rig. The accessory layer created before the
# DirectionSprite draws BEHIND the body; the front wing layer is created AFTER
# the body by Player021. Both use the same canvas, altitude and facing.
const DIRECTIONS: Array[String] = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
const SWORD_FOOT_OFFSETS: Dictionary = {
	"S": Vector2(0, -25), "SE": Vector2(0, -25),
	"E": Vector2(0, -33), "NE": Vector2(0, -24),
	"N": Vector2(0, -28), "NW": Vector2(0, -23),
	"W": Vector2(0, -24), "SW": Vector2(0, -25)
}
# Atlas RC2 is cut into two wing halves. Their ROOTS meet at x=64, y~51;
# offsets align that seam with the character's shoulder blades (not the feet).
const WING_BACK_OFFSETS: Dictionary = {
	"S": Vector2(0, -48), "SE": Vector2(-4, -48),
	"E": Vector2(-6, -48), "NE": Vector2(-4, -49),
	"N": Vector2(0, -50), "NW": Vector2(4, -49),
	"W": Vector2(6, -48), "SW": Vector2(4, -48)
}
var visual: AnimatedSprite2D
var front_visual: AnimatedSprite2D
var showing_mode: String = "ground"
var finishing: float = 0.0
var last_mode: String = "ground"
var _cache: Dictionary = {}
var _glow_clock: float = 0.0

func _ready() -> void:
	visual = AnimatedSprite2D.new()
	visual.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR # smooth 3D-rendered mobility sprites
	visual.show_behind_parent = true
	add_child(visual)
	visual.visible = false

func bind_front_layer(front: AnimatedSprite2D) -> void:
	front_visual = front
	front_visual.visible = false
	front_visual.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR # smooth 3D-rendered mobility sprites

func _atlas(mode: String, layer: String = "back") -> SpriteFrames:
	var key: String = mode + ":" + layer
	if _cache.has(key):
		return _cache[key]
	var bank: SpriteFrames = SpriteFrames.new()
	if bank.has_animation("default"):
		bank.remove_animation("default")
	var prefix: String = "sword" if mode == "sword" else "wings"
	for state in ["idle", "move", "activate", "end"]:
		var path: String = "res://assets/v024/mobility_%s_%s_8dir.png" % [prefix, state]
		if mode == "wings":
			path = "res://assets/rc2/mobility_wings_%s_%s_8dir.png" % [state, layer]
		if not ResourceLoader.exists(path):
			push_warning("Missing RC2 mobility atlas: " + path)
			continue
		var atlas: Texture2D = load(path)
		for row in range(DIRECTIONS.size()):
			var name: String = "%s_%s" % [state, DIRECTIONS[row]]
			bank.add_animation(name)
			bank.set_animation_speed(name, 11.0 if state == "move" else 10.0)
			bank.set_animation_loop(name, state in ["idle", "move"])
			for f in range(6):
				var texture: AtlasTexture = AtlasTexture.new()
				texture.atlas = atlas
				texture.region = Rect2(f * 128, row * 128, 128, 128)
				bank.add_frame(name, texture)
	_cache[key] = bank
	return bank

func _play_if_available(node: AnimatedSprite2D, anim: String) -> void:
	if node == null or node.sprite_frames == null:
		return
	if node.sprite_frames.has_animation(anim):
		if node.animation != anim or not node.is_playing():
			node.play(anim)

func animate(mode: String, face: String, moving: bool, delta: float, facing_vec: Vector2 = Vector2.ZERO) -> void:
	if visual == null:
		return
	if face not in DIRECTIONS:
		face = "S"
	if mode != showing_mode:
		if mode == "ground":
			finishing = 0.48
			showing_mode = "ground"
		else:
			visual.sprite_frames = _atlas(mode, "back")
			if front_visual != null:
				front_visual.sprite_frames = _atlas(mode, "front") if mode == "wings" else null
			showing_mode = mode
			last_mode = mode
			finishing = -0.48
	if mode == "ground" and finishing <= 0.0:
		visual.visible = false
		if front_visual != null:
			front_visual.visible = false
		return
	visual.visible = true
	var rig_mode: String = last_mode if mode == "ground" else mode
	var offsets: Dictionary = SWORD_FOOT_OFFSETS if rig_mode == "sword" else WING_BACK_OFFSETS
	var pos: Vector2 = offsets.get(face, Vector2.ZERO)
	if rig_mode == "wings" and facing_vec.length_squared() > 0.01:
		var dir: Vector2 = facing_vec.normalized()
		pos = Vector2(-dir.x * 6.0, -48.5 + dir.y * 1.0)
	visual.offset = pos
	if front_visual != null:
		front_visual.visible = rig_mode == "wings"
		front_visual.offset = pos
	var state: String = "move" if moving else "idle"
	if finishing < 0.0:
		state = "activate"
		finishing = minf(0.0, finishing + delta)
	elif finishing > 0.0:
		state = "end"
		finishing = maxf(0.0, finishing - delta)
	# Stage 4: soft energy pulse on sword/wings and a fade through the
	# activate/end transitions, so the rig reads as a Gu effect rather than a
	# static attachment. Alpha/brightness only; offsets and frames unchanged.
	_glow_clock += delta
	var glow: float = 0.97 + 0.05 * sin(_glow_clock * 3.2)
	var fade: float = 1.0 - clampf(absf(finishing) / 0.48, 0.0, 1.0) * 0.30
	visual.modulate = Color(glow, glow, glow, fade)
	if front_visual != null:
		front_visual.modulate = visual.modulate
	var anim: String = "%s_%s" % [state, face]
	_play_if_available(visual, anim)
	if front_visual != null and front_visual.visible:
		_play_if_available(front_visual, anim)
		# Keep the foreground feather layer on the SAME animation frame as back.
		if front_visual.sprite_frames != null and front_visual.sprite_frames.has_animation(anim):
			front_visual.set_frame_and_progress(visual.frame, visual.frame_progress)
