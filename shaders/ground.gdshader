shader_type spatial;
render_mode cull_disabled;
// Yol kenarı zemini: çim / toprak / çamur karışımı, kar örtüsü.
uniform vec3 grass : source_color = vec3(0.16, 0.24, 0.08);
uniform vec3 dirt : source_color = vec3(0.25, 0.19, 0.12);
uniform float snow : hint_range(0.0, 1.0) = 0.0;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wpos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = vnoise(wpos.xz * 0.08) * 0.6 + vnoise(wpos.xz * 0.9) * 0.3 + hash(floor(wpos.xz * 12.0)) * 0.1;
	vec3 t = texture(grass_tex, wpos.xz * 0.12).rgb;
	vec3 tint_c = mix(grass, dirt, smoothstep(0.45, 0.75, n)) / vec3(0.2, 0.28, 0.1);
	vec3 col = t * clamp(tint_c, vec3(0.3), vec3(2.2)) * 0.85;
	col *= 0.85 + 0.3 * vnoise(wpos.xz * 0.6);
	col = mix(col, col * 0.55, wetness);
	col = mix(col, vec3(0.88, 0.9, 0.94) * (0.9 + 0.1 * n), snow);
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.5, wetness);
}
