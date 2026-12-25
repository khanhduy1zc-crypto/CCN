extends RefCounted
class_name ProceduralPropFallback

# Text-only fallback for the five stage 4 pond props. The baked PNGs remain
# the preferred art; when they are absent (for example a GitHub branch that
# only received UTF-8 files) these textures are rasterised at runtime with
# the same canvas sizes, anchors and silhouettes as the Pillow originals in
# tools/build_environment_stage4.py, so scale/y-sort/collision are unchanged.

const SIZES: Dictionary = {
	"den_da": Vector2i(64, 104),
	"lau_say": Vector2i(92, 112),
	"nguyet_thach": Vector2i(104, 96),
	"bien_chi": Vector2i(76, 104),
	"nguyet_dinh": Vector2i(224, 208)
}

const STONE: Color = Color8(128, 132, 130)
const STONE_D: Color = Color8(84, 90, 90)
const STONE_L: Color = Color8(168, 172, 166)
const WOOD: Color = Color8(96, 66, 42)
const WOOD_D: Color = Color8(64, 42, 28)
const ROOF: Color = Color8(52, 78, 84)
const ROOF_L: Color = Color8(84, 118, 122)
const ROOF_D: Color = Color8(28, 46, 50)
const GLOW: Color = Color8(255, 196, 96)
const GLOW_L: Color = Color8(255, 226, 150)
const MOON: Color = Color8(226, 238, 240)
const MOSS: Color = Color8(74, 112, 66, 220)

static func supports(prop_name: String) -> bool:
	return SIZES.has(prop_name)

static func texture_for(prop_name: String) -> Texture2D:
	if not supports(prop_name):
		return null
	var size: Vector2i = SIZES[prop_name]
	var image: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	match prop_name:
		"den_da":
			_draw_den_da(image)
		"lau_say":
			_draw_lau_say(image)
		"nguyet_thach":
			_draw_nguyet_thach(image)
		"bien_chi":
			_draw_bien_chi(image)
		"nguyet_dinh":
			_draw_nguyet_dinh(image)
	return ImageTexture.create_from_image(image)

static func _draw_den_da(image: Image) -> void:
	_ellipse(image, Rect2(8, 92, 48, 11), Color8(52, 66, 54))
	_poly(image, [Vector2(18, 94), Vector2(46, 94), Vector2(42, 84), Vector2(22, 84)], STONE_D)
	_rect(image, Rect2(27, 58, 10, 28), STONE)
	_rect(image, Rect2(30, 58, 4, 28), STONE_L)
	_poly(image, [Vector2(16, 60), Vector2(48, 60), Vector2(43, 52), Vector2(21, 52)], STONE)
	_rect(image, Rect2(21, 34, 22, 19), STONE)
	_outline_rect(image, Rect2(21, 34, 22, 19), STONE_D)
	_rect(image, Rect2(26, 38, 12, 11), GLOW)
	_rect(image, Rect2(30, 38, 4, 11), GLOW_L)
	_poly(image, [Vector2(12, 36), Vector2(52, 36), Vector2(44, 24), Vector2(20, 24)], ROOF)
	_poly(image, [Vector2(20, 24), Vector2(44, 24), Vector2(40, 19), Vector2(24, 19)], ROOF_L)
	_ellipse(image, Rect2(28, 10, 8, 9), STONE_L)
	for spot in [Vector2(20, 90), Vector2(44, 88), Vector2(24, 55), Vector2(40, 30)]:
		_ellipse(image, Rect2(spot, Vector2(6, 3)), MOSS)

static func _draw_lau_say(image: Image) -> void:
	_ellipse(image, Rect2(18, 100, 58, 11), Color8(40, 62, 52, 200))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 23
	var greens: Array[Color] = [Color8(46, 92, 54), Color8(62, 112, 60), Color8(38, 78, 50), Color8(78, 128, 68)]
	for i in range(26):
		var x: float = 14.0 + float(i) * 2.6 + rng.randf_range(-2.0, 2.0)
		var top: float = rng.randf_range(14.0, 52.0)
		var lean: float = rng.randf_range(-9.0, 9.0)
		var col: Color = greens[rng.randi_range(0, greens.size() - 1)]
		_line(image, Vector2(x, 106), Vector2(x + lean * 0.4, (106.0 + top) * 0.5), col, 2.0)
		_line(image, Vector2(x + lean * 0.4, (106.0 + top) * 0.5), Vector2(x + lean, top), col, 2.0)
	for cattail in [Vector2(30, 26), Vector2(48, 16), Vector2(63, 32), Vector2(40, 40)]:
		_line(image, Vector2(cattail.x, 106), Vector2(cattail.x + 2, cattail.y + 16), Color8(70, 124, 70), 2.0)
		_rect(image, Rect2(cattail.x - 2, cattail.y, 6, 17), Color8(110, 76, 44))
		_outline_rect(image, Rect2(cattail.x - 2, cattail.y, 6, 17), Color8(74, 50, 30))
		_line(image, Vector2(cattail.x + 1, cattail.y), Vector2(cattail.x + 1, cattail.y - 7), Color8(150, 124, 82), 1.0)
	for i in range(10):
		_ellipse(image, Rect2(rng.randf_range(16.0, 76.0), 98, 9, 6), Color8(58, 108, 62, 230))

static func _draw_nguyet_thach(image: Image) -> void:
	_ellipse(image, Rect2(10, 82, 86, 13), Color8(44, 58, 56, 220))
	_poly(image, [Vector2(16, 88), Vector2(88, 88), Vector2(76, 68), Vector2(30, 66)], Color8(70, 78, 80))
	var shards: Array = [
		[Vector2(30, 72), Vector2(40, 26), Vector2(50, 72)],
		[Vector2(46, 74), Vector2(58, 12), Vector2(68, 74)],
		[Vector2(62, 74), Vector2(76, 34), Vector2(84, 74)],
		[Vector2(22, 76), Vector2(28, 48), Vector2(38, 76)]
	]
	for shard in shards:
		var a: Vector2 = shard[0]
		var tip: Vector2 = shard[1]
		var b: Vector2 = shard[2]
		var mid: Vector2 = (a + b) * 0.5
		_poly(image, [a, tip, b], Color8(168, 206, 214))
		_poly(image, [tip, b, mid], Color8(206, 234, 238))
		_line(image, tip, mid, MOON, 1.0)
		_line(image, a, tip, Color8(96, 138, 150), 1.0)
		_line(image, tip, b, Color8(96, 138, 150), 1.0)
	for spot in [Vector2(24, 80), Vector2(78, 82), Vector2(52, 86)]:
		_ellipse(image, Rect2(spot, Vector2(8, 4)), MOSS)

static func _draw_bien_chi(image: Image) -> void:
	_ellipse(image, Rect2(20, 94, 38, 9), Color8(52, 66, 54, 220))
	_rect(image, Rect2(34, 30, 8, 68), WOOD)
	_rect(image, Rect2(37, 30, 3, 68), Color8(122, 88, 56))
	_poly(image, [Vector2(8, 22), Vector2(58, 16), Vector2(66, 24), Vector2(58, 34), Vector2(8, 38)], WOOD)
	_poly(image, [Vector2(14, 46), Vector2(62, 42), Vector2(70, 50), Vector2(62, 58), Vector2(14, 60)], Color8(110, 78, 50))
	_ellipse(image, Rect2(16, 21, 12, 12), MOON)
	_ellipse(image, Rect2(20, 20, 11, 12), WOOD)
	_line(image, Vector2(20, 52), Vector2(52, 49), Color8(66, 44, 28), 2.0)
	_line(image, Vector2(36, 24), Vector2(54, 22), Color8(66, 44, 28), 2.0)
	_ellipse(image, Rect2(30, 8, 16, 12), STONE_L)

static func _draw_nguyet_dinh(image: Image) -> void:
	_ellipse(image, Rect2(22, 182, 182, 22), Color8(46, 62, 54, 210))
	_poly(image, [Vector2(112, 206), Vector2(196, 182), Vector2(112, 158), Vector2(28, 182)], STONE)
	_poly(image, [Vector2(112, 196), Vector2(178, 178), Vector2(112, 162), Vector2(46, 178)], STONE_L)
	_poly(image, [Vector2(96, 196), Vector2(128, 196), Vector2(120, 186), Vector2(104, 186)], STONE_D)
	for x in [66, 104, 142]:
		_rect(image, Rect2(x, 92, 9, 66), WOOD_D)
	_rect(image, Rect2(58, 128, 108, 8), Color8(74, 52, 34))
	for x in range(62, 162, 12):
		_rect(image, Rect2(x, 136, 4, 18), WOOD)
	_ellipse(image, Rect2(96, 104, 32, 28), MOON)
	_ellipse(image, Rect2(104, 102, 26, 26), Color8(238, 246, 246))
	for x in [52, 162]:
		_rect(image, Rect2(x, 84, 11, 82), WOOD)
		_rect(image, Rect2(x + 3, 84, 3, 82), Color8(128, 92, 58))
	_rect(image, Rect2(46, 76, 132, 12), WOOD_D)
	_poly(image, [Vector2(14, 82), Vector2(210, 82), Vector2(188, 52), Vector2(36, 52)], ROOF)
	_poly(image, [Vector2(112, 82), Vector2(210, 82), Vector2(188, 52), Vector2(112, 52)], Color8(42, 66, 72))
	_poly(image, [Vector2(36, 52), Vector2(188, 52), Vector2(172, 38), Vector2(52, 38)], ROOF_L)
	_poly(image, [Vector2(58, 40), Vector2(166, 40), Vector2(150, 18), Vector2(74, 18)], ROOF)
	_rect(image, Rect2(88, 10, 48, 9), Color8(40, 64, 70))
	for x in range(30, 200, 14):
		_line(image, Vector2(x, 80), Vector2(x + 8, 54), Color8(38, 60, 66, 200), 2.0)
	for x in range(70, 160, 14):
		_line(image, Vector2(x, 38), Vector2(x + 6, 20), Color8(38, 60, 66, 200), 2.0)
	_poly(image, [Vector2(14, 82), Vector2(30, 66), Vector2(36, 52), Vector2(24, 70)], ROOF_L)
	_poly(image, [Vector2(210, 82), Vector2(194, 66), Vector2(188, 52), Vector2(200, 70)], ROOF_L)
	_ellipse(image, Rect2(104, 0, 16, 12), MOON)
	for x in [70, 146]:
		_line(image, Vector2(x + 5, 88), Vector2(x + 5, 98), WOOD_D, 2.0)
		_ellipse(image, Rect2(x - 4, 98, 18, 20), GLOW)
		_ellipse(image, Rect2(x, 101, 10, 14), GLOW_L)
	for spot in [Vector2(40, 184), Vector2(176, 180), Vector2(96, 190)]:
		_ellipse(image, Rect2(spot, Vector2(14, 6)), MOSS)

static func _rect(image: Image, rect: Rect2, color: Color) -> void:
	var clipped: Rect2i = Rect2i(rect).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if clipped.size.x > 0 and clipped.size.y > 0:
		image.fill_rect(clipped, color)

static func _outline_rect(image: Image, rect: Rect2, color: Color) -> void:
	_line(image, rect.position, Vector2(rect.end.x, rect.position.y), color, 1.0)
	_line(image, Vector2(rect.end.x, rect.position.y), rect.end, color, 1.0)
	_line(image, rect.end, Vector2(rect.position.x, rect.end.y), color, 1.0)
	_line(image, Vector2(rect.position.x, rect.end.y), rect.position, color, 1.0)

static func _ellipse(image: Image, rect: Rect2, color: Color) -> void:
	var center: Vector2 = rect.get_center()
	var radius: Vector2 = rect.size * 0.5
	if radius.x <= 0.0 or radius.y <= 0.0:
		return
	var bounds: Rect2i = Rect2i(rect.grow(1.0)).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var d: Vector2 = (Vector2(x, y) + Vector2(0.5, 0.5) - center) / radius
			if d.length_squared() <= 1.0:
				_blend_pixel(image, x, y, color)

static func _poly(image: Image, points: Array, color: Color) -> void:
	if points.size() < 3:
		return
	var min_pt: Vector2 = points[0]
	var max_pt: Vector2 = points[0]
	for point in points:
		min_pt = min_pt.min(point)
		max_pt = max_pt.max(point)
	var bounds: Rect2i = Rect2i(Rect2(min_pt, max_pt - min_pt).grow(1.0)).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			if _point_in_polygon(Vector2(x, y) + Vector2(0.5, 0.5), points):
				_blend_pixel(image, x, y, color)

static func _point_in_polygon(point: Vector2, points: Array) -> bool:
	var inside: bool = false
	var j: int = points.size() - 1
	for i in range(points.size()):
		var a: Vector2 = points[i]
		var b: Vector2 = points[j]
		if (a.y > point.y) != (b.y > point.y):
			var cross_x: float = a.x + (point.y - a.y) * (b.x - a.x) / (b.y - a.y)
			if point.x < cross_x:
				inside = not inside
		j = i
	return inside

static func _line(image: Image, from: Vector2, to: Vector2, color: Color, width: float) -> void:
	var bounds: Rect2i = Rect2i(Rect2(from.min(to), (to - from).abs()).grow(width + 1.0)).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var segment: Vector2 = to - from
	var length_sq: float = maxf(segment.length_squared(), 0.001)
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var point: Vector2 = Vector2(x, y) + Vector2(0.5, 0.5)
			var t: float = clampf((point - from).dot(segment) / length_sq, 0.0, 1.0)
			if point.distance_to(from + segment * t) <= width * 0.5:
				_blend_pixel(image, x, y, color)

static func _blend_pixel(image: Image, x: int, y: int, color: Color) -> void:
	if color.a >= 0.999:
		image.set_pixel(x, y, color)
		return
	var dst: Color = image.get_pixel(x, y)
	image.set_pixel(x, y, dst.blend(color))
