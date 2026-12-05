shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint_color : source_color = vec4(0.06, 0.20, 0.42, 0.62);

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv * vec2(1.0, 1.25));
	float vig = smoothstep(0.32, 0.78, dist);
	COLOR = vec4(tint_color.rgb, vig * tint_color.a * intensity);
}
