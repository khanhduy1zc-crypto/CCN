extends SceneTree

# Stage 4 text-only checkout: binary props/chunks may be absent (for example
# a GitHub branch that only received UTF-8 files). The five pond props must
# rasterise procedurally at the same sizes as their PNGs, terrain must fall
# back to per-tile drawing, and every area must still open.
# Run: godot --headless --path . --script res://tests/stage4_text_only_runtime.gd
const EXPECTED_SIZES: Dictionary = {
	"den_da": Vector2i(64, 104),
	"lau_say": Vector2i(92, 112),
	"nguyet_thach": Vector2i(104, 96),
	"bien_chi": Vector2i(76, 104),
	"nguyet_dinh": Vector2i(224, 208)
}

func _initialize() -> void:
	call_deferred("_run_checks")

func _run_checks() -> void:
	var errors: Array[String] = []
	var main_scene: PackedScene = load("res://scenes/Main.tscn")
	if main_scene == null:
		push_error("Main scene missing")
		quit(1)
		return
	var game: Node = main_scene.instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame
	# Force the missing-binary path even in a full checkout.
	game.area.force_procedural_prop_fallback = true
	for prop in EXPECTED_SIZES.keys():
		if not game.area.uses_procedural_prop_fallback(prop):
			errors.append("procedural fallback not engaged for " + prop)
			continue
		var tex: Texture2D = game.area.texture_for_name(prop)
		if tex == null:
			errors.append("procedural texture missing: " + prop)
			continue
		if Vector2i(tex.get_width(), tex.get_height()) != EXPECTED_SIZES[prop]:
			errors.append("procedural texture size mismatch: " + prop)
		var image: Image = tex.get_image()
		var opaque: int = 0
		var colors: Dictionary = {}
		for y in range(0, image.get_height(), 2):
			for x in range(0, image.get_width(), 2):
				var pixel: Color = image.get_pixel(x, y)
				if pixel.a > 0.5:
					opaque += 1
					colors[pixel.to_html()] = true
		if opaque < 200:
			errors.append("procedural texture nearly empty: " + prop)
		if colors.size() < 6:
			errors.append("procedural texture lacks detail: " + prop)
	# Every area opens; the pond renders terrain + props without baked chunks.
	for area_id in ["co_nguyet_trai", "ngoai_trai", "duoi_chan_nui", "nui_thanh_mao", "dam_nguyet_quang"]:
		game._open_area(area_id, "start", true)
		await process_frame
		if game.area.map_id != area_id:
			errors.append("area failed to open text-only: " + area_id)
			continue
		if game.area.chunks.is_empty():
			errors.append("area has no terrain chunks: " + area_id)
		for chunk in game.area.chunks:
			# Either the baked chunk exists or per-tile fallback textures do.
			if chunk.terrain_bake == null and game.area.tile_texture(chunk.from_cell) == null:
				errors.append("no terrain fallback in " + area_id)
				break
	game._open_area("dam_nguyet_quang", "from_west", true)
	await process_frame
	await physics_frame
	if game.active_npcs.size() < 3:
		errors.append("dam NPCs missing text-only")
	if game.active_enemies.size() < 5:
		errors.append("dam enemies missing text-only")
	var prop_sprites: int = 0
	for child in game.actors_root.get_children():
		if child is Sprite2D and child.texture != null:
			prop_sprites += 1
	if prop_sprites < 100:
		errors.append("dam prop sprites missing text-only: %d" % prop_sprites)
	if errors.is_empty():
		print("PASS stage4 text-only: procedural pond props, terrain fallback, all 5 areas open")
	else:
		for problem in errors:
			push_error(problem)
	quit(0 if errors.is_empty() else 1)
