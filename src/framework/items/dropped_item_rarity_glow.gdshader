shader_type canvas_item;

uniform vec4 rarity_tint : source_color = vec4(0.85, 0.88, 0.92, 1.0);
uniform float outline_px : hint_range(0.5, 5.0) = 1.35;
uniform float rim_boost : hint_range(0.0, 4.0) = 1.1;
uniform float pulse_amt : hint_range(0.0, 0.25) = 0.08;
uniform float pulse_hz : hint_range(0.0, 6.0) = 1.05;
uniform bool glow_enabled = true;
// use_time_pulse：关闭时描边不读 TIME，避免每个带材质图标每帧重绘。
uniform bool use_time_pulse = false;
// 像素图不透明描边会盖住边缘着色，仅靠外扩采样时整颗仍像「白边」；对非普通品质给本体一点乘色，便于区分稀有度。
uniform float body_rarity_mix : hint_range(0.0, 0.65) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (!glow_enabled) {
		COLOR = tex;
	} else {
		vec3 base_rgb = tex.rgb;
		if (body_rarity_mix > 0.001) {
			float m = body_rarity_mix * tex.a;
			// 乘色 + 少量直接向品质色插值，浓度更高、低饱和原图也更易辨认
			base_rgb = mix(base_rgb, base_rgb * rarity_tint.rgb, m);
			base_rgb = mix(base_rgb, rarity_tint.rgb, m * 0.22);
		}
		vec2 px = TEXTURE_PIXEL_SIZE * outline_px;
		float nb = 0.0;
		nb = max(nb, texture(TEXTURE, UV + vec2(px.x, 0.0)).a);
		nb = max(nb, texture(TEXTURE, UV + vec2(-px.x, 0.0)).a);
		nb = max(nb, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
		nb = max(nb, texture(TEXTURE, UV + vec2(0.0, -px.y)).a);

		float rim = clamp(nb - tex.a, 0.0, 1.0);
		float pulse = 1.0;
		if (use_time_pulse) {
			pulse = 1.0 + pulse_amt * sin(TIME * 6.28318530718 * pulse_hz);
		}
		vec3 add = rarity_tint.rgb * rim * rim_boost * pulse;
		COLOR = vec4(base_rgb + add, clamp(tex.a + rim * rarity_tint.a * 0.72, 0.0, 1.0));
	}
}
