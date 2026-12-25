extends SceneTree

# Stage 4 QA runtime harness (headless). Discovers every data/maps/*.json,
# opens each area through the real Main scene, and checks the contracts a
# visual/map expansion must keep: area loads, chunks cover the map, player
# spawns on walkable ground, NPC/enemy sprites have animations, placed
# sprites have textures, minimap backing matches map size, exits point at
# real areas, per-area node count stays bounded, and Gu/companion VFX are
# single short-lived nodes that free themselves (no node leak).
# It does not judge how anything looks; see docs/QA_STAGE4.md.

const SAVE_PATH: String = "user://co_trung_v021.json"
const MAX_ACTOR_NODES_PER_AREA: int = 1200
const MAX_VFX_MOTES: int = 12
const MAX_VFX_DURATION: float = 1.0

var failures: Array[String] = []
var original_save_existed: bool = false
var original_save_contents: String = ""

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, reason: String) -> void:
	if not condition:
		failures.append(reason)
		push_error("stage4_runtime FAIL: " + reason)

func _backup_save() -> void:
	original_save_existed = FileAccess.file_exists(SAVE_PATH)
	if original_save_existed:
		var old: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
		if old != null:
			original_save_contents = old.get_as_text()
			old.close()

func _restore_save() -> void:
	if original_save_existed:
		var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if file != null:
			file.store_string(original_save_contents)
			file.close()
	elif FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

func _map_ids() -> Array[String]:
	var ids: Array[String] = []
	var dir: DirAccess = DirAccess.open("res://data/maps")
	if dir == null:
		return ids
	for file_name in dir.get_files():
		if file_name.ends_with(".json"):
			ids.append(file_name.trim_suffix(".json"))
	ids.sort()
	return ids

func _count_recursive(node: Node) -> int:
	var total: int = 1
	for child in node.get_children():
		total += _count_recursive(child)
	return total

func _actor_has_idle_animation(actor: Node) -> bool:
	var sprite: Variant = actor.get("sprite")
	if sprite == null:
		return false
	var frames: Variant = sprite.get("sprite_frames")
	if frames == null:
		return false
	return frames.has_animation("idle_S") and frames.get_frame_count("idle_S") >= 1

func _run() -> void:
	_backup_save()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	var map_ids: Array[String] = _map_ids()
	_check(map_ids.size() >= 4, "expected at least 4 maps, found %d" % map_ids.size())
	var packed: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	_check(packed != null, "Main.tscn failed to load")
	if packed == null:
		_restore_save()
		quit(1)
		return
	var game: Node = packed.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game.qa_mobility_session = true
	_check(game.player != null, "player missing after Main ready")
	_check(game.hud != null, "HUD missing after Main ready")
	_check(game.actors_root != null and game.actors_root.y_sort_enabled, "ActorsAndObjects y-sort disabled")

	var node_counts: Dictionary = {}
	for map_id in map_ids:
		game._open_area(map_id, "start", true)
		await process_frame
		await process_frame
		var area: Node = game.area
		_check(area != null and str(area.map_id) == map_id, "area %s did not open" % map_id)
		if area == null or str(area.map_id) != map_id:
			continue
		_check(area.map_width > 0 and area.map_height > 0, "%s: empty map dimensions" % map_id)
		var constants: Dictionary = area.get_script().get_script_constant_map()
		var chunk_size: int = maxi(1, int(constants.get("CHUNK_SIZE", 12)))
		var expected_chunks: int = ceili(float(area.map_width) / float(chunk_size)) * ceili(float(area.map_height) / float(chunk_size))
		_check(area.chunks.size() == expected_chunks, "%s: %d terrain chunks, expected %d" % [map_id, area.chunks.size(), expected_chunks])
		_check(game.player != null and area.is_walkable_world(game.player.position), "%s: player spawn is not walkable" % map_id)
		var objects: Dictionary = area.map_data.get("objects", {})
		var npc_specs: Array = objects.get("npcs", [])
		_check(game.active_npcs.size() == npc_specs.size(), "%s: %d NPC actors for %d specs" % [map_id, game.active_npcs.size(), npc_specs.size()])
		var enemy_specs: Array = area.map_data.get("enemySpawns", [])
		_check(game.active_enemies.size() >= enemy_specs.size() and game.active_enemies.size() <= enemy_specs.size() + 2, "%s: %d enemy actors for %d spawns (map boss allowance +2)" % [map_id, game.active_enemies.size(), enemy_specs.size()])
		var bad_npc_sprites: int = 0
		for npc in game.active_npcs:
			if not _actor_has_idle_animation(npc):
				bad_npc_sprites += 1
		_check(bad_npc_sprites == 0, "%s: %d NPCs without idle_S animation" % [map_id, bad_npc_sprites])
		var bad_enemy_sprites: int = 0
		for enemy in game.active_enemies:
			if not _actor_has_idle_animation(enemy):
				bad_enemy_sprites += 1
		_check(bad_enemy_sprites == 0, "%s: %d enemies without idle_S animation" % [map_id, bad_enemy_sprites])
		var textureless_sprites: int = 0
		for child in game.actors_root.get_children():
			if child is Sprite2D and (child as Sprite2D).texture == null:
				textureless_sprites += 1
		_check(textureless_sprites == 0, "%s: %d placed sprites without texture" % [map_id, textureless_sprites])
		var minimap: Variant = game.hud.get("minimap")
		_check(minimap != null, "%s: minimap missing" % map_id)
		if minimap != null:
			var backing: Variant = minimap.get("backing")
			_check(backing != null and backing.get_width() == area.map_width and backing.get_height() == area.map_height, "%s: minimap backing does not match map size" % map_id)
		var exits: Dictionary = area.map_data.get("exits", {})
		for edge in exits.keys():
			var door: Dictionary = area.exit_for(str(edge))
			_check(not door.is_empty() and str(door.get("to", "")) in map_ids, "%s: exit %s points at unknown area" % [map_id, str(edge)])
		var sample_cells: Array[Vector2i] = [Vector2i(0, 0), Vector2i(area.map_width / 2, area.map_height / 2), Vector2i(area.map_width - 1, area.map_height - 1)]
		for cell in sample_cells:
			_check(area.tile_texture(cell) != null, "%s: no terrain texture at %s" % [map_id, str(cell)])
		var placed_kinds: Dictionary = {}
		for category in ["buildings", "decorations", "traversal_obstacles"]:
			for item in objects.get(category, []):
				placed_kinds[str(item.get("kind", ""))] = true
		for kind in placed_kinds.keys():
			_check(area.texture_for_name(str(kind)) != null, "%s: no texture for placed kind %s" % [map_id, str(kind)])
		var actor_nodes: int = _count_recursive(game.actors_root)
		node_counts[map_id] = actor_nodes
		_check(actor_nodes <= MAX_ACTOR_NODES_PER_AREA, "%s: %d actor/object nodes exceeds budget %d" % [map_id, actor_nodes, MAX_ACTOR_NODES_PER_AREA])
		print("stage4 area %s: %dx%d chunks=%d npcs=%d enemies=%d actor_nodes=%d" % [map_id, area.map_width, area.map_height, area.chunks.size(), game.active_npcs.size(), game.active_enemies.size(), actor_nodes])

	_check_save_snapshot(map_ids)
	await _check_actor_sprite_setups()
	await _check_vfx_budget()

	_restore_save()
	game.queue_free()
	await process_frame
	if failures.is_empty():
		print("PASS stage4_runtime: %d areas, node counts %s, VFX budget ok" % [map_ids.size(), str(node_counts)])
	else:
		print("FAIL stage4_runtime: %d failure(s)" % failures.size())
	quit(0 if failures.is_empty() else 1)

func _check_save_snapshot(map_ids: Array[String]) -> void:
	var save_script: GDScript = load("res://modules/save_data.gd") as GDScript
	_check(save_script != null, "save_data.gd failed to load")
	if save_script == null:
		return
	var save_data: RefCounted = save_script.new()
	if not save_data.has_method("snapshot"):
		_check(false, "save_data.snapshot() missing")
		return
	var snapshot: Dictionary = save_data.call("snapshot")
	_check(str(snapshot.get("area_id", "")) in map_ids, "save snapshot area_id is not a known map")
	_check(snapshot.get("area_positions") is Dictionary, "save snapshot area_positions is not a Dictionary")

func _check_actor_sprite_setups() -> void:
	var sprite_script: GDScript = load("res://actors/directional_sprite.gd") as GDScript
	_check(sprite_script != null, "directional_sprite.gd failed to load")
	if sprite_script == null:
		return
	var probe: Node = sprite_script.new()
	root.add_child(probe)
	var setups: Array = [
		["setup_character", ["hero"]],
		["setup_npc", ["res://assets/elder.png"]],
		["setup_wolf_variant", ["wolf"]],
		["setup_boar", []],
	]
	for setup in setups:
		var method_name: String = str(setup[0])
		if not probe.has_method(method_name):
			_check(false, "DirectionalSprite.%s missing" % method_name)
			continue
		probe.callv(method_name, setup[1])
		var frames: Variant = probe.get("sprite_frames")
		_check(frames != null and frames.has_animation("idle_S") and frames.get_frame_count("idle_S") >= 1, "%s produced no idle_S frames" % method_name)
		_check(frames != null and frames.has_animation("walk_S") and frames.get_frame_count("walk_S") >= 1, "%s produced no walk_S frames" % method_name)
	probe.queue_free()
	await process_frame

func _check_vfx_budget() -> void:
	var holder: Node2D = Node2D.new()
	root.add_child(holder)
	var fx_script: GDScript = load("res://world/gu_skill_fx.gd") as GDScript
	_check(fx_script != null, "gu_skill_fx.gd failed to load")
	if fx_script == null:
		holder.queue_free()
		return
	var constants: Dictionary = fx_script.get_script_constant_map()
	var durations: Dictionary = constants.get("DURATIONS", {})
	_check(durations.size() >= 9, "only %d Gu VFX kinds defined" % durations.size())
	for kind in durations.keys():
		var fx: Variant = fx_script.call("spawn", holder, Vector2.ZERO, str(kind), Vector2.RIGHT)
		_check(fx != null, "Gu VFX %s did not spawn" % str(kind))
		if fx == null:
			continue
		_check(fx.get_child_count() == 0, "Gu VFX %s has child nodes (budget: single node)" % str(kind))
		var motes: Variant = fx.get("motes")
		if motes is Array:
			_check(motes.size() <= MAX_VFX_MOTES, "Gu VFX %s seeds %d motes (budget %d)" % [str(kind), motes.size(), MAX_VFX_MOTES])
		_check(float(fx.get("duration")) <= MAX_VFX_DURATION, "Gu VFX %s duration exceeds budget" % str(kind))
	_check(holder.get_child_count() == durations.size(), "expected one node per Gu VFX kind")
	# Trail-style burst: many short-lived spawns must still all expire.
	var burst: int = 48
	if durations.has("flight_trail"):
		for i in range(burst):
			fx_script.call("spawn", holder, Vector2(float(i), 0.0), "flight_trail", Vector2.RIGHT)
		_check(holder.get_child_count() == durations.size() + burst, "flight_trail burst node count mismatch")
	# Companion one-node effects share the self-free contract.
	var attack_script: GDScript = load("res://world/attack_fx.gd") as GDScript
	if attack_script != null:
		var attack: Node = attack_script.new()
		holder.add_child(attack)
		if attack.has_method("configure"):
			attack.call("configure", Vector2.ZERO, Vector2.RIGHT, "punch", false)
	else:
		_check(false, "attack_fx.gd failed to load")
	var dust_script: GDScript = load("res://world/footstep_dust.gd") as GDScript
	if dust_script != null and dust_script.has_method("spawn"):
		dust_script.call("spawn", holder, Vector2.ZERO, Vector2.RIGHT)
	else:
		_check(false, "footstep_dust.gd spawn missing")
	var damage_script: GDScript = load("res://world/damage_feedback.gd") as GDScript
	if damage_script != null:
		var damage: Node = damage_script.new()
		holder.add_child(damage)
		if damage.has_method("configure"):
			damage.call("configure", Vector2.ZERO, 12.0, false)
		_check(damage.get_child_count() <= 1, "damage feedback has more than its label child")
	else:
		_check(false, "damage_feedback.gd failed to load")
	var spawned_total: int = holder.get_child_count()
	await create_timer(MAX_VFX_DURATION + 0.25).timeout
	_check(holder.get_child_count() == 0, "%d/%d VFX nodes still alive after %.2fs (leak)" % [holder.get_child_count(), spawned_total, MAX_VFX_DURATION + 0.25])
	holder.queue_free()
	await process_frame
