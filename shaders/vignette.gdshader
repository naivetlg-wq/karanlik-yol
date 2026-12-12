shader_type canvas_item;
// Korku seviyesine göre kararan/kızaran kenarlar, film greni ve ani beyaz/kırmızı flaş.
uniform float fear : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float fade : hint_range(0.0, 1.0) = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = UV - 0.5;
	float d = length(uv * vec2(1.5, 1.0));
	float v = smoothstep(0.3, 0.95, d) * (0.45 + fear * 0.55);
	float grain = (hash(UV * 900.0 + TIME) - 0.5) * 0.12 * fear;
	vec3 c = mix(vec3(0.0), vec3(0.3, 0.0, 0.0), fear * 0.8);
	vec4 col = vec4(c + grain, clamp(v + abs(grain), 0.0, 1.0));
	col = mix(col, flash_color, flash);
	col = mix(col, vec4(0.0, 0.0, 0.0, 1.0), fade);
	COLOR = col;
}
