extends RefCounted
class_name WuxiaStyle3D

# GL Compatibility (OpenGL 3.3) safe stylized wuxia shader & material library
# inspired by Hero's Adventure (Dai Hiep Lap Chi Truyen).

# Screen-space cutout shared by procedural geometry and imported ruins.
# Project both onto a plane at the actor's depth so the opening tracks zoom.
const FOREGROUND_CUTOUT := '''
	if (!IN_SHADOW_PASS && u_view_target.w > 0.0) {
		vec3 target = (VIEW_MATRIX * u_view_target).xyz;
		if (VERTEX.z > target.z + 0.45) {
			vec2 offset = VERTEX.xy * (target.z / VERTEX.z) - target.xy;
			float cutout = 1.0 - smoothstep(1.25, 2.10, length(offset));
			float pattern = fract(52.982 * fract(dot(FRAGCOORD.xy, vec2(0.06711, 0.00584))));
			if (cutout > pattern) discard;
		}
	}
'''

static var _shader_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}

static func _load_wuxia_tex(filename: String) -> Texture2D:
	if _tex_cache.has(filename):
		return _tex_cache[filename] as Texture2D
	var res_path: String = "res://assets/wuxia_textures/" + filename
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		tex = ResourceLoader.load(res_path) as Texture2D
	if tex == null:
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)
	_tex_cache[filename] = tex
	return tex

static func _get_cached_shader(key: String, code_lines: PackedStringArray) -> Shader:
	if _shader_cache.has(key):
		return _shader_cache[key] as Shader
	var shader := Shader.new()
	shader.code = "\n".join(code_lines)
	_shader_cache[key] = shader
	return shader

static func _append_cel_light_lines(lines: PackedStringArray, key_gain: float, point_scale: float, rim_boost: float) -> void:
	lines.append("void light() {")
	lines.append("\tfloat ndl = dot(NORMAL, LIGHT);")
	lines.append("\tfloat band_mid = smoothstep(-0.12, 0.10, ndl);")
	lines.append("\tfloat band_hi = smoothstep(0.30, 0.55, ndl);")
	lines.append("\tfloat cel = band_mid * 0.62 + band_hi * 0.38;")
	lines.append("\tvec3 cel_tint = mix(vec3(0.68, 0.78, 0.88), vec3(1.06, 0.98, 0.86), cel);")
	lines.append("\tfloat gain = LIGHT_IS_DIRECTIONAL ? %.3f : %.3f;" % [key_gain, key_gain * point_scale])
	lines.append("\tvec3 contrib = LIGHT_COLOR * ATTENUATION * cel * cel_tint * gain;")
	lines.append("\tvec3 sum_l = DIFFUSE_LIGHT + contrib;")
	lines.append("\tDIFFUSE_LIGHT = sum_l / (vec3(1.0) + max(sum_l - vec3(0.46), vec3(0.0)) * 1.45);")
	if rim_boost > 0.001:
		lines.append("\tvec3 half_v = normalize(LIGHT + VIEW);")
		lines.append("\tfloat spec_ndh = max(dot(NORMAL, half_v), 0.0);")
		lines.append("\tfloat spec_step = smoothstep(0.72, 0.84, spec_ndh) * step(0.15, cel);")
		lines.append("\tSPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * spec_step * %.3f;" % rim_boost)
	lines.append("}")

static func make_open_world_terrain_material() -> ShaderMaterial:
	var key := "open_world_terrain_tex_v2"
	var lines := PackedStringArray([
		"shader_type spatial;",
		"render_mode blend_mix, depth_draw_opaque, cull_back;",
		"",
		"uniform sampler2D u_grass_tex : source_color, filter_linear_mipmap, repeat_enable;",
		"uniform sampler2D u_road_tex : source_color, filter_linear_mipmap, repeat_enable;",
		"uniform sampler2D u_cliff_tex : source_color, filter_linear_mipmap, repeat_enable;",
		"uniform float u_use_tex = 0.0;",
		"",
		"varying vec3 v_world_pos;",
		"varying vec3 v_world_normal;",
		"",
		"float hash21(vec2 p) {",
		"\tp = fract(p * vec2(123.34, 456.21));",
		"\tp += dot(p, p + 45.32);",
		"\treturn fract(p.x * p.y);",
		"}",
		"",
		"float noise2(vec2 p) {",
		"\tvec2 i = floor(p);",
		"\tvec2 f = fract(p);",
		"\tvec2 u = f * f * (3.0 - 2.0 * f);",
		"\tfloat a = hash21(i);",
		"\tfloat b = hash21(i + vec2(1.0, 0.0));",
		"\tfloat c = hash21(i + vec2(0.0, 1.0));",
		"\tfloat d = hash21(i + vec2(1.0, 1.0));",
		"\treturn mix(mix(a, b, u.x), mix(c, d, u.x), u.y);",
		"}",
		"",
		"void vertex() {",
		"\tv_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;",
		"\tv_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);",
		"}",
		"",
		"void fragment() {",
		"\tvec3 base_srgb = COLOR.rgb;",
		"\tvec3 base = mix(base_srgb * base_srgb, base_srgb, 0.085);",
		"\tvec2 wp = v_world_pos.xz;",
		"\tfloat n_macro = noise2(wp * 0.14);",
		"\tfloat n_brush = noise2(wp * 0.85 + vec2(n_macro * 1.4, -n_macro * 1.1));",
		"\tfloat n_fine = noise2(wp * 2.6);",
		"\tfloat slope_up = clamp(v_world_normal.y, 0.0, 1.0);",
		"\tfloat rock_mask = 1.0 - smoothstep(0.60, 0.84, slope_up);",
		"\tfloat green_dom = clamp((base_srgb.g - max(base_srgb.r, base_srgb.b) * 0.90) * 6.5, 0.0, 1.0);",
		"\tfloat road_mask = smoothstep(0.12, 0.88, UV.x) * (1.0 - rock_mask);",
		"\t// Painterly grass brush strokes & sunlit meadow highlights + AI grass texture",
		"\tvec3 meadow_tint = mix(base * vec3(0.86, 0.94, 0.88), base * vec3(1.16, 1.14, 0.88), smoothstep(0.35, 0.72, n_brush));",
		"\tmeadow_tint = mix(meadow_tint, meadow_tint * 1.10, smoothstep(0.55, 0.85, n_macro) * 0.45);",
		"\tvec3 grass_sample = texture(u_grass_tex, wp * 0.12).rgb;",
		"\tmeadow_tint = mix(meadow_tint, meadow_tint * mix(vec3(0.75), grass_sample * 1.35, 0.85), u_use_tex * 0.68);",
		"\tvec3 col = mix(base, meadow_tint, green_dom * 0.85);",
		"\t// Painterly earth, pebble & dry-brush variation on clearings and banks",
		"\tfloat dirt_mask = clamp((1.0 - green_dom) * (1.0 - road_mask) * (1.0 - rock_mask), 0.0, 1.0);",
		"\tfloat pebble_n = hash21(floor(wp * 2.1 + vec2(n_macro * 2.0, -n_macro * 1.5)));",
		"\tfloat pebble_dot = smoothstep(0.76, 0.94, pebble_n);",
		"\tvec3 earth_tint = mix(base * vec3(0.80, 0.78, 0.74), base * vec3(1.18, 1.12, 0.96), smoothstep(0.28, 0.76, n_brush));",
		"\tearth_tint *= mix(0.92, 1.08, n_fine);",
		"\tearth_tint = mix(earth_tint, earth_tint * vec3(0.72, 0.70, 0.68), pebble_dot * 0.42);",
		"\tvec3 road_sample = texture(u_road_tex, wp * 0.14).rgb;",
		"\tearth_tint = mix(earth_tint, road_sample * 0.82, u_use_tex * 0.42);",
		"\tcol = mix(col, earth_tint, dirt_mask * 0.88);",
		"\t// Stylized flagstone / cobblestone joints on roads and village plaza + AI road texture",
		"\tvec2 stone_uv = wp * 0.78;",
		"\tvec2 cell_id = floor(stone_uv);",
		"\tvec2 cell_f = fract(stone_uv);",
		"\tfloat jitter = (hash21(cell_id) - 0.5) * 0.24;",
		"\tvec2 st = abs(cell_f - 0.5 + vec2(jitter, -jitter * 0.6));",
		"\tfloat seam = smoothstep(0.42, 0.49, max(st.x, st.y));",
		"\tfloat stone_var = mix(0.92, 1.08, hash21(cell_id + 13.7));",
		"\tvec3 flagstone = col * stone_var * mix(1.0, 0.72, seam * 0.85);",
		"\tflagstone = mix(flagstone, road_sample * 0.81, u_use_tex * 0.58);",
		"\tcol = mix(col, flagstone, road_mask * 0.85);",
		"\t// Chiseled granite cliff strata on steep slopes + AI cliff moss texture",
		"\tfloat strata = sin(v_world_pos.y * 2.4 + n_macro * 3.5) * 0.5 + 0.5;",
		"\tfloat strata_band = smoothstep(0.35, 0.65, strata);",
		"\tvec3 cliff_sample = texture(u_cliff_tex, vec2(wp.x + wp.y, v_world_pos.y * 1.4) * 0.16).rgb;",
		"\tvec3 cliff_col = mix(col * 0.76, col * 1.14, strata_band) * mix(0.90, 1.08, n_fine);",
		"\tcliff_col = mix(cliff_col, cliff_col * (cliff_sample * 1.45), u_use_tex * 0.55);",
		"\tcol = mix(col, cliff_col, rock_mask);",
		"\t// Wet riverbank darkening near WATER_LEVEL (0.15)",
		"\tfloat bank_ao = 1.0 - smoothstep(-0.20, 0.52, v_world_pos.y);",
		"\tcol = mix(col, col * vec3(0.68, 0.78, 0.74), bank_ao * 0.55);",
		"\t// Subtle ink contour darkening at grazing angles",
		"\tfloat fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);",
		"\tfloat ink_edge = smoothstep(0.72, 0.96, fres) * (0.18 + rock_mask * 0.22);",
		"\tcol *= (1.0 - ink_edge);",
		"\tALBEDO = col;",
		"\tROUGHNESS = mix(0.88, 0.76, road_mask);",
		"\tMETALLIC = 0.0;",
		"\tSPECULAR = 0.0;",
		"}"
	])
	_append_cel_light_lines(lines, 0.48, 0.40, 0.0)
	var mat := ShaderMaterial.new()
	mat.shader = _get_cached_shader(key, lines)
	var g_tex := _load_wuxia_tex("grass_meadow.png")
	var r_tex := _load_wuxia_tex("dirt_cobble_road.png")
	var c_tex := _load_wuxia_tex("cliff_stone_moss.png")
	if g_tex != null and r_tex != null and c_tex != null:
		mat.set_shader_parameter("u_grass_tex", g_tex)
		mat.set_shader_parameter("u_road_tex", r_tex)
		mat.set_shader_parameter("u_cliff_tex", c_tex)
		mat.set_shader_parameter("u_use_tex", 1.0)
	return mat

static func make_cavern_terrain_material() -> ShaderMaterial:
	var key := "cavern_terrain_tex_v2"
	var lines := PackedStringArray([
		"shader_type spatial;",
		"render_mode blend_mix, depth_draw_opaque, cull_back;",
		"",
		"uniform sampler2D u_cliff_tex : source_color, filter_linear_mipmap, repeat_enable;",
		"uniform sampler2D u_road_tex : source_color, filter_linear_mipmap, repeat_enable;",
		"",
		"varying vec3 v_world_pos;",
		"varying vec3 v_world_normal;",
		"",
		"float hash21(vec2 p) {",
		"\tp = fract(p * vec2(127.1, 311.7));",
		"\tp += dot(p, p + 34.5);",
		"\treturn fract(p.x * p.y);",
		"}",
		"",
		"float noise2(vec2 p) {",
		"\tvec2 i = floor(p);",
		"\tvec2 f = fract(p);",
		"\tvec2 u = f * f * (3.0 - 2.0 * f);",
		"\treturn mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);",
		"}",
		"",
		"void vertex() {",
		"\tv_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;",
		"\tv_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);",
		"}",
		"",
		"void fragment() {",
		"\tvec3 base = COLOR.rgb * vec3(0.88, 1.02, 1.09);",
		"\tvec2 wp = v_world_pos.xz;",
		"\tvec3 cliff_s = texture(u_cliff_tex, wp * 0.14).rgb;",
		"\tvec3 road_s = texture(u_road_tex, wp * 0.18).rgb;",
		"\tfloat n1 = noise2(wp * 0.35);",
		"\tfloat n2 = noise2(wp * 1.45);",
		"\tfloat rock_mask = 1.0 - smoothstep(0.56, 0.84, clamp(v_world_normal.y, 0.0, 1.0));",
		"\t// Flagstone causeway seams",
		"\tvec2 tile_f = fract(wp * 0.65);",
		"\tvec2 tile_d = abs(tile_f - 0.5);",
		"\tfloat tile_seam = smoothstep(0.43, 0.49, max(tile_d.x, tile_d.y));",
		"\tfloat on_causeway = smoothstep(0.1, 0.9, UV.x);",
		"\tvec3 col = base * mix(0.93, 1.16, n1) * mix(vec3(0.95), cliff_s * 1.7, 0.52);",
		"\tfloat cobble = dot(road_s, vec3(0.3, 0.6, 0.1));",
		"\tcol = mix(col, base * mix(0.58, 1.28, cobble) * mix(1.06, 0.74, tile_seam), on_causeway * 0.88);",
		"\t// Basalt horizontal striations on cavern walls",
		"\tfloat strata = smoothstep(0.32, 0.68, sin(v_world_pos.y * 2.8 + n1 * 4.0) * 0.5 + 0.5);",
		"\tcol = mix(col, mix(col * 0.74, col * 1.22, strata) * mix(0.88, 1.12, n2), rock_mask);",
		"\t// Sanctum jade mandala & concentric rune rings centered around (0, -20) and altar (0, -32)",
		"\tfloat sanctum_w = smoothstep(13.5, 18.5, -v_world_pos.z);",
		"\tfloat d_arena = length(wp - vec2(0.0, -20.0));",
		"\tfloat d_altar = length(wp - vec2(0.0, -32.0));",
		"\tfloat ring1 = 1.0 - smoothstep(0.08, 0.35, abs(d_arena - 14.0));",
		"\tfloat ring2 = 1.0 - smoothstep(0.08, 0.30, abs(d_arena - 6.5));",
		"\tfloat ring3 = 1.0 - smoothstep(0.08, 0.28, abs(d_altar - 4.4));",
		"\tfloat ang = atan(wp.y + 20.0, wp.x);",
		"\tfloat spokes = (1.0 - smoothstep(0.04, 0.14, abs(sin(ang * 4.0)))) * smoothstep(5.5, 7.0, d_arena) * (1.0 - smoothstep(13.8, 14.5, d_arena));",
		"\tfloat rune_mask = clamp(ring1 + ring2 + ring3 + spokes * 0.7, 0.0, 1.0) * sanctum_w;",
		"\tfloat pulse = 0.78 + 0.22 * sin(TIME * 2.1 - d_arena * 0.45);",
		"\tvec3 jade_rune = vec3(0.24, 0.92, 0.72) * pulse;",
		"\tcol = mix(col, jade_rune * 0.68, rune_mask * 0.65);",
		"\t// Warm amber edge sheen near wine-spirit channels",
		"\tfloat ch_dist = min(abs(wp.x + 15.0), abs(wp.x - 15.0));",
		"\tfloat near_ch = (1.0 - smoothstep(2.6, 5.2, ch_dist)) * step(-14.0, wp.y) * (1.0 - step(30.5, wp.y));",
		"\tcol = mix(col, max(col * vec3(1.18, 1.02, 0.82), vec3(0.24, 0.17, 0.10)), near_ch * 0.45);",
		"\tfloat rim_fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);",
		"\tcol *= (1.0 - smoothstep(0.70, 0.95, rim_fres) * 0.24);",
		"\tALBEDO = col;",
		"\tEMISSION = jade_rune * rune_mask * 0.55 + vec3(0.94, 0.56, 0.14) * near_ch * 0.22;",
		"\tROUGHNESS = mix(0.86, 0.52, rune_mask);",
		"\tMETALLIC = 0.0;",
		"\tSPECULAR = 0.0;",
		"}"
	])
	_append_cel_light_lines(lines, 0.46, 0.42, 0.0)
	var mat := ShaderMaterial.new()
	mat.shader = _get_cached_shader(key, lines)
	var cliff_tex: Texture2D = _load_wuxia_tex("cliff_stone_moss.png")
	if cliff_tex != null:
		mat.set_shader_parameter("u_cliff_tex", cliff_tex)
	var road_tex: Texture2D = _load_wuxia_tex("dirt_cobble_road.png")
	if road_tex != null:
		mat.set_shader_parameter("u_road_tex", road_tex)
	return mat

# A single screen-space opening through foreground scenery leaves the
# silhouette and shadows intact. Unset until the camera has a player to track.
static func set_view_target(materials: Dictionary, feet: Vector3) -> void:
	var target := Vector4(feet.x, feet.y + 0.95, feet.z, 1.0)
	for mat: Material in materials.values():
		if mat is ShaderMaterial:
			mat.set_shader_parameter("u_view_target", target)

# The ruins pack uses double-sided stone and cutout moss. Preserve their
# textures, vertex paint and normal maps when applying the cutout.
static func style_model(node: Node, materials: Dictionary, tint: Color) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var inst := node as MeshInstance3D
		for i in range(inst.mesh.get_surface_count()):
			var src := inst.get_active_material(i) as StandardMaterial3D
			if src == null:
				continue
			if src.resource_name.begins_with("MR_") and src.albedo_texture != null:
				var key := "%s_%s" % [src.get_instance_id(), tint.to_html()]
				if not materials.has(key):
					materials[key] = _ruin_material(src, tint)
				inst.set_surface_override_material(i, materials[key])
			else:
				var tinted := src.duplicate() as StandardMaterial3D
				tinted.albedo_color *= tint
				tinted.roughness = maxf(src.roughness, 0.84)
				inst.set_surface_override_material(i, tinted)
	for child in node.get_children():
		style_model(child, materials, tint)

static func _ruin_material(src: StandardMaterial3D, tint: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _get_cached_shader("ruin_stone", PackedStringArray([
		"shader_type spatial;",
		"render_mode cull_disabled;",
		"uniform vec4 u_view_target = vec4(0.0);",
		"uniform vec4 u_tint : source_color;",
		"uniform bool u_painted;",
		"uniform bool u_moss;",
		"uniform sampler2D u_albedo : source_color, filter_linear_mipmap, repeat_enable;",
		"uniform sampler2D u_normal : hint_normal, filter_linear_mipmap, repeat_enable;",
		"void fragment() {",
		FOREGROUND_CUTOUT,
		"	vec4 albedo = texture(u_albedo, UV) * u_tint;",
		"	if (u_painted) albedo *= COLOR;",
		"	if (u_moss && albedo.a < 0.45) discard;",
		"	ALBEDO = albedo.rgb;",
		"	NORMAL_MAP = texture(u_normal, UV).rgb;",
		"	NORMAL_MAP_DEPTH = 0.60;",
		"	ROUGHNESS = 0.90;",
		"	SPECULAR = 0.10;",
		"}"
	]))
	mat.set_shader_parameter("u_tint", src.albedo_color * tint)
	mat.set_shader_parameter("u_painted", src.vertex_color_use_as_albedo)
	mat.set_shader_parameter("u_moss", src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED)
	mat.set_shader_parameter("u_albedo", src.albedo_texture)
	if src.normal_enabled:
		mat.set_shader_parameter("u_normal", src.normal_texture)
	return mat

static func make_wuxia_prop_material(albedo: Color, style_kind: String = "stone", rough: float = 0.78, emit: Color = Color.BLACK, emit_energy: float = 0.0) -> ShaderMaterial:
	var key := "wuxia_prop_tex_v3_harmony"
	var lines := PackedStringArray([
		"shader_type spatial;",
		"render_mode blend_mix, depth_draw_opaque, cull_back;",
		"",
		"uniform vec4 u_albedo : source_color = vec4(0.8, 0.8, 0.8, 1.0);",
		"uniform vec4 u_emit : source_color = vec4(0.0, 0.0, 0.0, 1.0);",
		"uniform float u_emit_energy = 0.0;",
		"uniform float u_roughness = 0.78;",
		"uniform int u_style = 0;",
		"uniform vec4 u_view_target = vec4(0.0);",
		"uniform sampler2D u_wood_tex : source_color, filter_linear_mipmap, repeat_enable;",
		"uniform sampler2D u_stone_tex : source_color, filter_linear_mipmap, repeat_enable;",
		"uniform float u_use_tex = 0.0;",
		"",
		"varying vec3 v_world_pos;",
		"varying vec3 v_world_normal;",
		"",
		"float hash21(vec2 p) {",
		"\tp = fract(p * vec2(123.34, 456.21));",
		"\tp += dot(p, p + 45.32);",
		"\treturn fract(p.x * p.y);",
		"}",
		"",
		"void vertex() {",
		"\tv_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;",
		"\tv_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);",
		"}",
		"",
		"void fragment() {",
		FOREGROUND_CUTOUT,
		"\tvec3 col = u_albedo.rgb;",
		"\tvec3 emit_out = u_emit.rgb * u_emit_energy;",
		"\tfloat fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);",
		"\tif (u_style == 1) {",
		"\t\t// Ink-wash white plaster with subtle vertical dampness & brush mottling",
		"\t\tfloat brush = sin(v_world_pos.x * 3.1 + v_world_pos.z * 2.7) * cos(v_world_pos.y * 4.2);",
		"\t\tfloat base_damp = 1.0 - smoothstep(0.0, 1.2, UV.y);",
		"\t\tcol *= mix(0.94, 1.05, brush * 0.5 + 0.5);",
		"\t\tcol = mix(col, col * vec3(0.82, 0.84, 0.78), base_damp * 0.25);",
		"\t} else if (u_style == 2) {",
		"\t\t// Lacquered wood grain streaks + AI wood planks texture",
		"\t\tfloat grain = sin(UV.x * 38.0 + sin(UV.y * 9.0) * 1.4) * 0.5 + 0.5;",
		"\t\tvec3 w_tex = texture(u_wood_tex, UV * 1.6).rgb;",
		"\t\tcol *= mix(0.86, 1.12, grain);",
		"\t\tcol = mix(col, col * (w_tex * 1.45), u_use_tex * 0.52);",
		"\t} else if (u_style == 3) {",
		"\t\t// Glazed Chinese roof tiles (crisp curved ribs + stepped horizontal courses)",
		"\t\tfloat rib_wave = sin(UV.x * 75.398) * 0.5 + 0.5;",
		"\t\tfloat rib_crest = smoothstep(0.22, 0.78, rib_wave);",
		"\t\tfloat course_pos = fract(UV.y * 11.0);",
		"\t\tfloat course_lip = smoothstep(0.76, 0.94, course_pos);",
		"\t\tfloat eave_grad = mix(0.86, 1.06, clamp(UV.y, 0.0, 1.0));",
		"\t\tcol *= mix(0.75, 1.09, rib_crest) * mix(1.0, 0.64, course_lip) * eave_grad;",
		"\t} else if (u_style == 4) {",
		"\t\t// Woven golden thatch",
		"\t\tfloat straw = sin(UV.x * 45.0 + UV.y * 14.0) * 0.5 + 0.5;",
		"\t\tfloat layer = smoothstep(0.82, 0.95, fract(UV.y * 7.0));",
		"\t\tcol *= mix(0.82, 1.16, straw) * mix(1.0, 0.74, layer);",
		"\t} else if (u_style == 5) {",
		"\t\t// Chiseled stone block joints + normal-weighted moss on upward faces",
		"\t\tvec2 b_uv = v_world_pos.xz * 0.9 + vec2(v_world_pos.y * 1.3, v_world_pos.y * 0.7);",
		"\t\tvec2 bf = abs(fract(b_uv) - 0.5);",
		"\t\tfloat seam = smoothstep(0.43, 0.49, max(bf.x, bf.y));",
		"\t\tfloat speck = hash21(floor(b_uv * 2.0));",
		"\t\tfloat moss_top = smoothstep(0.55, 0.82, v_world_normal.y);",
		"\t\tvec3 s_tex = texture(u_stone_tex, b_uv * 0.85).rgb;",
		"\t\tfloat lum = dot(s_tex, vec3(0.299, 0.587, 0.114));",
		"\t\tvec3 granite_col = col * mix(0.86, 1.16, lum);",
		"\t\tvec3 moss_col = mix(col * (s_tex * 1.38), vec3(0.22, 0.34, 0.19), 0.32);",
		"\t\tcol *= mix(0.90, 1.08, speck) * mix(1.0, 0.74, seam * 0.8);",
		"\t\tcol = mix(col, mix(granite_col, moss_col, moss_top), u_use_tex * 0.52);",
		"\t} else if (u_style == 6) {",
		"\t\t// Stylized wuxia foliage mottling + sunlit crown lift (matte, no plastic sheen)",
		"\t\tfloat leaf_pat = sin(v_world_pos.x * 4.5 + v_world_pos.z * 3.8) * cos(v_world_pos.y * 5.2);",
		"\t\tfloat top_sun = smoothstep(-0.25, 0.75, v_world_normal.y);",
		"\t\tcol *= mix(0.78, 1.12, leaf_pat * 0.5 + 0.5);",
		"\t\tcol = mix(col * vec3(0.72, 0.84, 0.88), col * vec3(1.06, 1.06, 0.86), top_sun);",
		"\t} else if (u_style == 7) {",
		"\t\t// Faceted luminous crystal with internal shimmer (richly saturated, non-clipping)",
		"\t\tfloat facet = smoothstep(0.25, 0.85, fres);",
		"\t\tfloat pulse = 0.88 + 0.12 * sin(TIME * 2.6 + v_world_pos.x + v_world_pos.z);",
		"\t\tcol = mix(col * 0.88, col * 1.18, facet * 0.55);",
		"\t\temit_out = min(emit_out * pulse * (0.70 + facet * 0.26), vec3(0.92));",
		"\t} else if (u_style == 8) {",
		"\t\t// Warm glowing lantern / brazier core",
		"\t\tfloat pulse = 0.90 + 0.10 * sin(TIME * 3.8 + v_world_pos.x * 2.0);",
		"\t\tfloat rib = sin(UV.x * 75.398) * 0.5 + 0.5;",
		"\t\tfloat band = sin(UV.y * 25.13) * 0.5 + 0.5;",
		"\t\tcol *= mix(0.78, 1.05, rib) * mix(0.90, 1.02, band);",
		"\t\temit_out *= pulse * mix(0.72, 1.0, rib);",
		"\t} else if (u_style == 9) {",
		"\t\t// The cave exit echoes the concentric jade seals on the sanctum floor.",
		"\t\tvec2 p = (UV - 0.5) * 2.0;",
		"\t\tfloat radius = length(p * vec2(0.94, 1.0));",
		"\t\tif (length(vec2(p.x, min(p.y + 0.08, 0.0))) > 1.0) discard;",
		"\t\tfloat angle = atan(p.y, p.x + 0.0001);",
		"\t\tfloat wave = sin(radius * 11.0 - TIME * 1.4 + sin(angle * 3.0) * 0.6);",
		"\t\tfloat rings = min(abs(radius - 0.67), abs(radius - 0.55));",
		"\t\tfloat petal = abs(radius - 0.31 - 0.135 * cos(angle * 8.0));",
		"\t\tfloat rune = 1.0 - smoothstep(0.012, 0.035, min(petal, rings));",
		"\t\tcol *= 0.48 + wave * 0.12;",
		"\t\temit_out *= 0.13 + 0.11 * wave + rune + 0.38 * (1.0 - smoothstep(0.0, 0.34, radius));",
		"\t} else if (u_style == 10) {",
		"\t\t// Woven dyed cloth: fine warp/weft, sun-fade patches, stitched seams,",
		"\t\t// dusty hem -- so banners/awnings/mats sit with the aged village,",
		"\t\t// not as flat saturated plastic sheets.",
		"\t\tvec2 weave_uv = vec2(v_world_pos.x + v_world_pos.z, v_world_pos.y) * 14.0;",
		"\t\tfloat warp = sin(weave_uv.x * 6.2831) * 0.5 + 0.5;",
		"\t\tfloat weft = sin(weave_uv.y * 6.2831) * 0.5 + 0.5;",
		"\t\tfloat fade = sin(v_world_pos.x * 1.7 + v_world_pos.z * 2.3) * cos(v_world_pos.y * 1.9);",
		"\t\tcol *= mix(0.88, 1.04, warp * 0.55 + weft * 0.45);",
		"\t\tcol = mix(col, col * vec3(1.10, 1.04, 0.88), smoothstep(0.1, 0.9, fade * 0.5 + 0.5) * 0.30);",
		"\t\tfloat seam = smoothstep(0.46, 0.5, abs(fract(UV.x * 3.0) - 0.5));",
		"\t\tcol *= mix(1.0, 0.82, seam * 0.6);",
		"\t\tfloat hem = 1.0 - smoothstep(0.0, 0.22, UV.y);",
		"\t\tcol = mix(col, col * vec3(0.78, 0.74, 0.66), hem * 0.35);",
		"\t}",
		"\t// Shared warm grade: pull every procedural prop toward the sun-bleached",
		"\t// stone/wood/roof palette of the original models3d village.",
		"\tif (u_style != 7 && u_style != 8 && u_style != 9) {",
		"\t\tfloat lum_g = dot(col, vec3(0.299, 0.587, 0.114));",
		"\t\tcol = mix(col, vec3(lum_g) * vec3(1.04, 0.99, 0.88), 0.14);",
		"\t}",
		"\t// Crisp ink-contour darkening on silhouettes (except emissives)",
		"\tif (u_style != 7 && u_style != 8) {",
		"\t\tfloat ink = smoothstep(0.68, 0.94, fres) * 0.28;",
		"\t\tcol *= (1.0 - ink);",
		"\t}",
		"\tALBEDO = col;",
		"\tEMISSION = emit_out;",
		"\tROUGHNESS = (u_style == 7) ? u_roughness : max(u_roughness, 0.72);",
		"\tMETALLIC = 0.0;",
		"\tSPECULAR = (u_style == 7) ? 0.28 : 0.0;",
		"}"
	])
	_append_cel_light_lines(lines, 0.30, 0.36, 0.0)
	var style_int := 5
	match style_kind:
		"plaster":
			style_int = 1
		"wood":
			style_int = 2
		"roof_tile":
			style_int = 3
		"thatch":
			style_int = 4
		"stone":
			style_int = 5
		"foliage":
			style_int = 6
		"crystal":
			style_int = 7
		"emissive":
			style_int = 8
		"portal":
			style_int = 9
		"cloth":
			style_int = 10
	var mat := ShaderMaterial.new()
	mat.shader = _get_cached_shader(key, lines)
	mat.set_shader_parameter("u_albedo", albedo)
	mat.set_shader_parameter("u_emit", emit)
	mat.set_shader_parameter("u_emit_energy", emit_energy)
	mat.set_shader_parameter("u_roughness", rough)
	mat.set_shader_parameter("u_style", style_int)
	var wood_tex := _load_wuxia_tex("wood_planks_roof.png")
	var stone_tex := _load_wuxia_tex("cliff_stone_moss.png")
	if wood_tex != null and stone_tex != null:
		mat.set_shader_parameter("u_wood_tex", wood_tex)
		mat.set_shader_parameter("u_stone_tex", stone_tex)
		mat.set_shader_parameter("u_use_tex", 1.0)
	return mat

# Moon-pond water harmonised with the river: deep jade centre, pale
# shallow rim, slow ripple rings and a broken moon-glitter path instead
# of a flat cyan disc with a solid white oval.
static func make_pond_water_material(center: Vector2, radius: float) -> ShaderMaterial:
	var key := "wuxia_pond_water_harmony"
	var lines := PackedStringArray([
		"shader_type spatial;",
		"render_mode blend_mix, depth_draw_opaque, cull_back, specular_disabled;",
		"uniform vec2 u_center = vec2(0.0);",
		"uniform float u_radius = 4.3;",
		"uniform sampler2D u_water_tex : source_color, filter_linear_mipmap, repeat_enable;",
		"uniform float u_use_tex = 0.0;",
		"varying vec3 v_world_pos;",
		"void vertex() { v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }",
		"void fragment() {",
		"\tvec2 wp = v_world_pos.xz;",
		"\tvec2 rel = (wp - u_center) / u_radius;",
		"\tfloat r = clamp(length(rel), 0.0, 1.0);",
		"\tfloat ripple = sin(r * 22.0 - TIME * 1.1 + sin(atan(rel.y, rel.x + 0.0001) * 3.0) * 1.6) * 0.5 + 0.5;",
		"\tfloat drift = sin(wp.x * 1.9 + TIME * 0.35) * cos(wp.y * 2.3 - TIME * 0.28);",
		"\tvec3 deep = vec3(0.02, 0.15, 0.17);",
		"\tvec3 mid = vec3(0.04, 0.22, 0.23);",
		"\tvec3 shallow = vec3(0.10, 0.32, 0.29);",
		"\tvec3 col = mix(deep, mid, smoothstep(0.0, 0.62, r));",
		"\tcol = mix(col, shallow, smoothstep(0.68, 0.98, r));",
		"\tcol *= mix(0.97, 1.04, drift * 0.5 + 0.5);",
		"\tfloat gx = (rel.x + 0.22) * 3.4; float glitter_path = exp(-gx * gx) * (1.0 - smoothstep(0.55, 1.0, abs(rel.y + 0.15)));",
		"\tfloat glitter = glitter_path * smoothstep(0.75, 0.98, sin(wp.y * 5.0 - TIME * 1.2 + sin(wp.x * 4.0) * 1.5) * 0.5 + 0.5);",
		"\tcol = mix(col, vec3(0.82, 0.90, 0.82), glitter * 0.18);",
		"\tfloat foam = smoothstep(0.90, 0.97, r) * (1.0 - smoothstep(0.97, 1.0, r));",
		"\tcol = mix(col, vec3(0.78, 0.86, 0.80), foam * 0.5);",
		"\tALBEDO = col;",
		"\tEMISSION = vec3(0.01, 0.05, 0.05) + vec3(0.35, 0.42, 0.36) * glitter * 0.35;",
		"\tROUGHNESS = 0.92;",
		"\tSPECULAR = 0.0;",
		"}"
	])
	_append_cel_light_lines(lines, 0.36, 0.36, 0.0)
	var mat := ShaderMaterial.new()
	mat.shader = _get_cached_shader(key, lines)
	mat.set_shader_parameter("u_center", center)
	mat.set_shader_parameter("u_radius", radius)
	var w_tex := _load_wuxia_tex("water_lily_teal.png")
	if w_tex != null:
		mat.set_shader_parameter("u_water_tex", w_tex)
		mat.set_shader_parameter("u_use_tex", 0.0)
	return mat

static func make_river_water_material() -> ShaderMaterial:
	var key := "wuxia_river_water_tex_v2"
	var lines := PackedStringArray([
		"shader_type spatial;",
		"render_mode blend_mix, depth_draw_opaque, cull_back, specular_disabled;",
		"",
		"uniform sampler2D u_water_tex : source_color, filter_linear_mipmap, repeat_enable;",
		"uniform float u_use_tex = 0.0;",
		"",
		"varying vec3 v_world_pos;",
		"",
		"void vertex() {",
		"\tv_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;",
		"}",
		"",
		"void fragment() {",
		"\tvec2 wp = v_world_pos.xz;",
		"\t// Analytical distance to river center & ribbon UV edge (no depth texture)",
		"\tfloat cx = 56.0 + sin(wp.y * 0.055) * 14.0;",
		"\tfloat rx = wp.x - cx;",
		"\tfloat edge_u = abs(UV.x - 1.0);",
		"\tfloat bank_dist = abs(rx) / 5.5;",
		"\t// Crisp stepped stylized wuxia depth bands (no blurry fade)",
		"\tfloat shallow = smoothstep(0.58, 0.72, max(bank_dist, edge_u));",
		"\t// Elongated downstream current ribbons warped gently along river flow",
		"\tfloat warp = sin(wp.y * 0.22 - TIME * 0.85) * 1.35 + sin(rx * 0.55 + wp.y * 0.16) * 0.85;",
		"\tfloat ribbon_mask_a = smoothstep(-0.15, 0.55, sin(wp.y * 0.34 - TIME * 1.45 + rx * 0.65));",
		"\tfloat ribbon_mask_b = smoothstep(-0.10, 0.60, cos(wp.y * 0.46 - TIME * 1.85 - rx * 0.52));",
		"\tfloat streak_a = smoothstep(0.72, 0.88, sin(rx * 2.15 + warp - sin(wp.y * 0.48 - TIME * 1.7) * 0.55)) * ribbon_mask_a;",
		"\tfloat streak_b = smoothstep(0.76, 0.91, cos(rx * 3.45 - warp * 0.65 + wp.y * 0.14 - TIME * 2.1)) * ribbon_mask_b;",
		"\tfloat ink_streaks = clamp(streak_a * 0.85 + streak_b * 0.65, 0.0, 1.0) * (1.0 - smoothstep(0.78, 0.95, bank_dist));",
		"\t// Crisp stepped stylized shoreline foam contour + inner ripple line",
		"\tfloat foam_wave = sin(wp.y * 1.65 - TIME * 2.4) * 0.045 + cos(wp.y * 3.1 + TIME * 1.6) * 0.02;",
		"\tfloat bd_w = bank_dist + foam_wave;",
		"\tfloat foam_outer = smoothstep(0.86, 0.91, bd_w) * (1.0 - smoothstep(0.95, 0.99, bd_w));",
		"\tfloat foam_inner = smoothstep(0.74, 0.78, bd_w) * (1.0 - smoothstep(0.80, 0.84, bd_w)) * 0.55;",
		"\tfloat foam = clamp(foam_outer + foam_inner, 0.0, 1.0);",
		"\tvec3 deep_jade = vec3(0.02, 0.14, 0.17);",
		"\tvec3 mid_teal = vec3(0.04, 0.26, 0.27);",
		"\tvec3 shallow_col = vec3(0.10, 0.39, 0.34);",
		"\tvec3 col = mix(deep_jade, mid_teal, smoothstep(-0.4, 0.4, sin(wp.y * 0.12 + warp * 0.25)));",
		"\tvec3 tex_water = texture(u_water_tex, vec2(wp.x * 0.09, wp.y * 0.09 - TIME * 0.06)).rgb;",
		"\tcol = mix(col, tex_water * 0.72, u_use_tex * 0.52);",
		"\tcol = mix(col, shallow_col, shallow * 0.76);",
		"\tcol = mix(col, vec3(0.56, 0.82, 0.76), ink_streaks * 0.42);",
		"\tcol = mix(col, vec3(0.84, 0.93, 0.88), foam * 0.82);",
		"\tfloat fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);",
		"\tcol = mix(col, vec3(0.48, 0.70, 0.66), fres * 0.24);",
		"\tALBEDO = col;",
		"\tEMISSION = vec3(0.01, 0.03, 0.03);",
		"\tROUGHNESS = 0.95;",
		"\tMETALLIC = 0.0;",
		"\tSPECULAR = 0.0;",
		"\tALPHA = mix(0.82, 0.94, max(shallow, foam));",
		"}"
	])
	_append_cel_light_lines(lines, 0.36, 0.36, 0.0)
	var mat := ShaderMaterial.new()
	mat.shader = _get_cached_shader(key, lines)
	var w_tex := _load_wuxia_tex("water_lily_teal.png")
	if w_tex != null:
		mat.set_shader_parameter("u_water_tex", w_tex)
		mat.set_shader_parameter("u_use_tex", 1.0)
	return mat

static func make_wine_spirit_material() -> ShaderMaterial:
	var key := "wuxia_wine_spirit"
	var lines := PackedStringArray([
		"shader_type spatial;",
		"render_mode blend_mix, depth_draw_opaque, cull_back, specular_disabled;",
		"",
		"varying vec3 v_world_pos;",
		"",
		"void vertex() {",
		"\tv_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;",
		"}",
		"",
		"void fragment() {",
		"\tvec2 wp = v_world_pos.xz;",
		"\tfloat edge_x = abs(UV.x - 0.5) * 2.0;",
		"\tfloat ch_off = (wp.x < 0.0) ? (wp.x + 15.0) : (wp.x - 15.0);",
		"\tfloat ch_dist = abs(ch_off) / 3.0;",
		"\tfloat bank = clamp(max(smoothstep(0.62, 0.98, ch_dist), smoothstep(0.66, 0.96, edge_x)), 0.0, 1.0);",
		"\t// Swirling caramelized wine-spirit ribbons flowing along channel",
		"\tfloat warp = sin(wp.y * 0.42 - TIME * 1.4) * 1.2 + cos(ch_off * 1.15 + wp.y * 0.25) * 0.75;",
		"\tfloat ribbon_w = smoothstep(-0.20, 0.65, sin(wp.y * 0.55 - TIME * 1.9 + ch_off * 0.85));",
		"\tfloat swirl_a = smoothstep(0.55, 0.86, sin(ch_off * 2.4 + warp - sin(wp.y * 0.7 - TIME * 2.1) * 0.6)) * ribbon_w;",
		"\tfloat swirl_b = smoothstep(0.62, 0.90, cos(ch_off * 3.6 - warp * 0.7 + wp.y * 0.35 - TIME * 2.4));",
		"\tfloat spirit_band = clamp(swirl_a * 0.85 + swirl_b * 0.55, 0.0, 1.0);",
		"\tfloat shore_glow = smoothstep(0.80, 0.91, ch_dist + sin(wp.y * 2.2 - TIME * 2.6) * 0.04) * (1.0 - smoothstep(0.95, 1.02, ch_dist));",
		"\tvec3 wine_trough = vec3(0.20, 0.07, 0.015);",
		"\tvec3 deep_amber = vec3(0.48, 0.20, 0.03);",
		"\tvec3 bright_gold = vec3(0.76, 0.43, 0.09);",
		"\tvec3 col = mix(wine_trough, deep_amber, 0.55 + 0.35 * sin(wp.y * 0.32 + warp * 0.4));",
		"\tcol = mix(col, bright_gold, spirit_band * 0.78 + bank * 0.24);",
		"\tcol = mix(col, vec3(0.88, 0.60, 0.16), shore_glow * 0.72);",
		"\tfloat fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);",
		"\tALBEDO = col;",
		"\tEMISSION = col * (0.24 + spirit_band * 0.16 + shore_glow * 0.10 + fres * 0.06);",
		"\tROUGHNESS = 0.85;",
		"\tMETALLIC = 0.0;",
		"\tSPECULAR = 0.0;",
		"\tALPHA = mix(0.86, 0.96, max(bank, shore_glow));",
		"}"
	])
	_append_cel_light_lines(lines, 0.20, 0.22, 0.0)
	var mat := ShaderMaterial.new()
	mat.shader = _get_cached_shader(key, lines)
	return mat

static func make_mist_ribbon_material() -> ShaderMaterial:
	var key := "wuxia_mist_ribbon"
	var lines := PackedStringArray([
		"shader_type spatial;",
		"render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;",
		"",
		"uniform vec4 u_tint : source_color = vec4(0.92, 0.94, 0.88, 0.22);",
		"",
		"void fragment() {",
		"\tvec2 c = UV - vec2(0.5);",
		"\tfloat r = length(c * vec2(1.0, 1.35)) * 2.0;",
		"\tfloat radial = 1.0 - smoothstep(0.18, 0.96, r);",
		"\tfloat wisp = 0.70 + 0.30 * sin(UV.x * 11.0 + TIME * 0.45) * cos(UV.y * 8.0 - TIME * 0.32);",
		"\tALBEDO = u_tint.rgb;",
		"\tALPHA = u_tint.a * radial * wisp;",
		"}"
	])
	var mat := ShaderMaterial.new()
	mat.shader = _get_cached_shader(key, lines)
	return mat
