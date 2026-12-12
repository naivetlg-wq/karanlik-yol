shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never;
// Ön cam: yağmur damlaları birikir ve aşağı akar (hızlanınca yukarı savrulur), silecek temizler.
uniform float wet : hint_range(0.0, 1.0) = 0.0;
uniform float raining : hint_range(0.0, 1.0) = 0.0;
uniform float frost : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.55, 0.65, 0.7, 0.08);
uniform float speed = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 uv = UV;
	float drops = 0.0;
	// sabit damlacıklar
	for (int k = 0; k < 2; k++) {
		vec2 g = uv * vec2(22.0, 11.0) * (1.0 + float(k) * 0.8);
		vec2 id = floor(g);
		vec2 f = fract(g) - 0.5;
		float h = hash(id + float(k) * 13.0);
		if (h < wet) {
			vec2 c = vec2(hash(id + 3.1) - 0.5, hash(id + 7.7) - 0.5) * 0.6;
			float r = 0.07 + 0.1 * hash(id + 1.9);
			drops = max(drops, smoothstep(r, r * 0.3, length(f - c)));
		}
	}
	// akan damlalar ve izleri
	float dir = speed > 40.0 ? 1.0 : -1.0;
	vec2 g2 = uv * vec2(30.0, 1.0);
	float col = floor(g2.x);
	float hc = hash(vec2(col, 4.2));
	if (hc < wet * 0.8) {
		float sp = 0.15 + hc * 0.35 + speed * 0.004;
		float y = fract(hc * 7.0 + dir * TIME * sp);
		float dx = fract(g2.x) - 0.5 + sin(uv.y * 20.0 + hc * 6.0) * 0.08;
		float head = smoothstep(0.05, 0.0, abs(uv.y - y)) * smoothstep(0.18, 0.05, abs(dx));
		float trail = (dir < 0.0 ? step(y, uv.y) : step(uv.y, y)) * smoothstep(0.35, 0.0, abs(uv.y - y)) * smoothstep(0.08, 0.02, abs(dx)) * 0.5;
		drops = max(drops, max(head, trail));
	}
	float film = wet * raining * 0.2;
	ALBEDO = mix(tint.rgb, vec3(0.8, 0.85, 0.9), drops * 0.7 + frost * 0.5);
	ALPHA = clamp(tint.a + drops * 0.5 + film + frost * 0.35, 0.0, 0.9);
	ROUGHNESS = 0.02;
	SPECULAR = 0.9;
}
