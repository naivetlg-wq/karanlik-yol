shader_type spatial;
render_mode cull_disabled;
// Asfalt: şerit çizgileri, yama/bozuk asfalt, ıslaklık yansıması ve kar.
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform float snow : hint_range(0.0, 1.0) = 0.0;
uniform float broken : hint_range(0.0, 1.0) = 0.0;
uniform float solid_center = 0.0;
uniform float dirt : hint_range(0.0, 1.0) = 0.0;
uniform float width = 12.0;
uniform sampler2D asphalt_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_n : hint_normal, filter_linear_mipmap, repeat_enable;
varying vec3 wpos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float x = (UV.x - 0.5) * width;
	float v = UV.y;
	float n = vnoise(wpos.xz * 1.7) * 0.5 + vnoise(wpos.xz * 9.0) * 0.3 + hash(floor(wpos.xz * 40.0)) * 0.2;
	vec2 tuv = wpos.xz * 0.2;
	vec3 tex = texture(asphalt_tex, tuv).rgb;
	vec3 asphalt = tex * 0.62 * (0.85 + vnoise(wpos.xz * 0.05) * 0.3);
	float patch_m = smoothstep(0.6, 0.66, vnoise(wpos.xz * 0.15 + 3.0)) * broken;
	asphalt = mix(asphalt, vec3(0.08, 0.08, 0.085) * (0.8 + n * 0.4), patch_m);
	float crack = step(0.985, vnoise(wpos.xz * 4.0 + 7.0)) * broken;
	asphalt *= 1.0 - crack * 0.6;
	// kenar çizgileri, aynı yöndeki iki şerit arası kesikli, karşı şerit ayrımı kesikli/düz
	float line = step(abs(abs(x) - 5.1), 0.08);
	float dash = step(fract(v / 12.0), 0.45);
	line += step(abs(x + 1.7), 0.07) * dash;
	line += step(abs(x - 1.7), 0.07) * max(solid_center, dash);
	line += step(abs(x - 1.88), 0.06) * solid_center;
	float worn = 0.55 + 0.45 * vnoise(wpos.xz * 3.0);
	vec3 col = mix(asphalt, vec3(0.85, 0.83, 0.74) * worn, clamp(line, 0.0, 1.0));
	float sh = smoothstep(5.3, 5.55, abs(x));
	col = mix(col, vec3(0.24, 0.22, 0.19) * (0.7 + n * 0.6), sh);
	float puddle = smoothstep(0.55, 0.7, vnoise(wpos.xz * 0.6));
	vec3 mud = vec3(0.2, 0.15, 0.1) * (0.7 + n * 0.5);
	col = mix(col, mix(mud, mud * 0.5, puddle), dirt);
	float wet = wetness * (0.65 + 0.35 * vnoise(wpos.xz * 0.5));
	col = mix(col, col * 0.4, wet);
	float tracks = 1.0 - 0.6 * (step(abs(abs(x + 3.4) - 0.75), 0.25) + step(abs(abs(x) - 0.75), 0.25) + step(abs(abs(x - 3.4) - 0.75), 0.25));
	col = mix(col, vec3(0.86, 0.88, 0.92) * (0.85 + 0.15 * n), snow * clamp(tracks, 0.25, 1.0));
	ALBEDO = col;
	NORMAL_MAP = texture(asphalt_n, tuv).rgb;
	NORMAL_MAP_DEPTH = mix(1.0, 0.4, wet);
	ROUGHNESS = mix(0.9, 0.08, max(wet, dirt * puddle * 0.8) * (1.0 - snow));
	SPECULAR = mix(0.35, 1.0, wet);
}
