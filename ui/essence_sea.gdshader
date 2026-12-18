shader_type canvas_item;
render_mode unshaded;

uniform float fill : hint_range(0.0, 1.0);
uniform vec4 water : source_color;
uniform vec4 crest : source_color;

// Local UVs are independent of the screen aspect and the size of the panel.
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float t = TIME * 0.8;
	float radius = length(p);
	float aa = max(fwidth(radius), 0.002);
	float surface = 1.0 - 2.0 * fill;
	// Settle both waves at empty and full so the gauge can reach either limit.
	float amplitude = 0.04 * smoothstep(0.0, 0.18, min(fill, 1.0 - fill));
	float front = p.y - surface + amplitude * (sin(p.x * 7.0 + t * 2.4) + 0.4 * cos(p.x * 4.0 - t));
	float back = p.y - surface + amplitude * (sin(p.x * 5.0 - t * 1.7) + 0.7);
	float depth = clamp(front * 0.65, 0.0, 1.0);
	vec3 liquid = water.rgb * mix(1.08, 0.44, depth);
	float ripple = sin(p.y * 26.0 + sin(p.x * 7.0 + t) + t * 2.0);
	liquid += crest.rgb * (0.03 + 0.03 * ripple + 0.18 * pow(radius, 4.0));
	liquid += crest.rgb * 0.25 * exp(-12.0 * length(p - vec2(-0.36, -0.45)));
	vec3 ink = mix(vec3(0.035, 0.10, 0.13), water.rgb * 0.62, smoothstep(-aa, aa, back));
	ink = mix(ink, liquid, smoothstep(-aa, aa, front));
	ink = mix(ink, crest.rgb, 1.0 - smoothstep(0.006, aa + 0.012, abs(front)));
	COLOR = vec4(ink, 1.0 - smoothstep(1.0 - aa, 1.0, radius));
}
