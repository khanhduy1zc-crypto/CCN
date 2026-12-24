extends CanvasLayer
class_name AtmosphereOverlay

# Screen-space atmosphere: soft vignette, moonlight wash from the upper
# left and slow drifting ground-fog bands. Visual only; sits under the HUD
# canvas (layer 1) and never intercepts input.

var fog_color: Color = Color(0.82, 0.90, 0.92, 0.05)
var vignette_strength: float = 0.32
var moon_wash: Color = Color(0.75, 0.85, 1.0, 0.05)
var _elapsed: float = 0.0
var _rect: ColorRect

var shader_code: String = "\n".join([
	"shader_type canvas_item;",
	"uniform vec4 fog_color : source_color = vec4(0.82, 0.90, 0.92, 0.05);",
	"uniform vec4 moon_wash : source_color = vec4(0.75, 0.85, 1.0, 0.05);",
	"uniform float vignette_strength = 0.32;",
	"uniform float time_s = 0.0;",
	"void fragment() {",
	"	vec2 uv = UV;",
	"	vec2 centred = uv - vec2(0.5, 0.46);",
	"	float dist = length(centred * vec2(1.15, 1.45));",
	"	float vig = smoothstep(0.52, 1.05, dist) * vignette_strength;",
	"	vec3 col = vec3(0.02, 0.05, 0.06);",
	"	float alpha = vig;",
	"	// Moonlight wash pooling from the upper-left.",
	"	float moon = clamp(1.0 - length(uv - vec2(0.18, 0.05)) * 1.5, 0.0, 1.0);",
	"	col = mix(col, moon_wash.rgb, moon * 0.8);",
	"	alpha += moon * moon_wash.a;",
	"	// Two slow fog bands drifting across the lower half.",
	"	for (int i = 0; i < 2; i++) {",
	"		float fi = float(i);",
	"		float band_y = 0.62 + fi * 0.18 + sin(time_s * 0.05 + fi * 2.1) * 0.02;",
	"		float band = exp(-pow((uv.y - band_y) * 6.0, 2.0));",
	"		float drift = 0.6 + 0.4 * sin(uv.x * 5.0 + time_s * (0.07 + fi * 0.03) + fi * 1.7);",
	"		col = mix(col, fog_color.rgb, band * drift * 0.85);",
	"		alpha += band * drift * fog_color.a;",
	"	}",
	"	COLOR = vec4(col, clamp(alpha, 0.0, 0.85));",
	"}",
])

func _ready() -> void:
	layer = 1
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = shader_code
	var material := ShaderMaterial.new()
	material.shader = shader
	_rect.material = material
	add_child(_rect)
	_apply_uniforms()

func configure(fog: Color, vignette: float, wash: Color) -> void:
	fog_color = fog
	vignette_strength = vignette
	moon_wash = wash
	if _rect != null:
		_apply_uniforms()

func _apply_uniforms() -> void:
	var material: ShaderMaterial = _rect.material
	material.set_shader_parameter("fog_color", fog_color)
	material.set_shader_parameter("moon_wash", moon_wash)
	material.set_shader_parameter("vignette_strength", vignette_strength)

func _process(delta: float) -> void:
	_elapsed += delta
	if _rect != null:
		var material: ShaderMaterial = _rect.material
		material.set_shader_parameter("time_s", _elapsed)
