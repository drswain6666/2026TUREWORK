shader_type canvas_item;

// —— 与 entity.gdshader 相同的受击 / 描边 ——
uniform vec4 hurt_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform bool is_hurt = false;

uniform vec4 outline_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float outline_width : hint_range(0.0, 10.0) = 1.0;
uniform bool is_highlighted = false;

uniform vec4 base_outline_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float base_outline_width : hint_range(0.0, 5.0) = 0.0;

// —— 换色：同一套贴图通过色相 / 饱和度 / 叠乘色区分变种 ——
uniform bool recolor_enabled = false;
// 色相偏移 0～1 = 色环一周；饱和度/明度倍率；tint 为 RGB 叠乘。
uniform float recolor_hue_shift : hint_range(0.0, 1.0) = 0.0;
uniform float recolor_saturation_mul : hint_range(0.0, 2.0) = 1.0;
uniform float recolor_value_mul : hint_range(0.0, 2.0) = 1.0;
uniform vec4 recolor_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv2rgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

void fragment() {
	vec4 col = texture(TEXTURE, UV);

	if (recolor_enabled && col.a > 0.001) {
		vec3 hsv = rgb2hsv(col.rgb);
		hsv.x = fract(hsv.x + recolor_hue_shift);
		hsv.y = clamp(hsv.y * recolor_saturation_mul, 0.0, 1.0);
		hsv.z = clamp(hsv.z * recolor_value_mul, 0.0, 1.0);
		col.rgb = hsv2rgb(hsv) * recolor_tint.rgb;
	}

	if (col.a == 0.0 && base_outline_width > 0.0) {
		vec2 size = TEXTURE_PIXEL_SIZE * base_outline_width;
		float a = 0.0;
		a += texture(TEXTURE, UV + vec2(0, -size.y)).a;
		a += texture(TEXTURE, UV + vec2(0, size.y)).a;
		a += texture(TEXTURE, UV + vec2(-size.x, 0)).a;
		a += texture(TEXTURE, UV + vec2(size.x, 0)).a;

		if (a > 0.0) {
			col = base_outline_color;
		}
	}

	if (is_highlighted) {
		if (col.a == 0.0 || col == base_outline_color) {
			vec2 size = TEXTURE_PIXEL_SIZE * outline_width;
			float a = 0.0;
			a += texture(TEXTURE, UV + vec2(0, -size.y)).a;
			a += texture(TEXTURE, UV + vec2(0, size.y)).a;
			a += texture(TEXTURE, UV + vec2(-size.x, 0)).a;
			a += texture(TEXTURE, UV + vec2(size.x, 0)).a;

			if (a > 0.0) {
				col = outline_color;
			}
		} else {
			col.rgb = mix(col.rgb, outline_color.rgb, 0.3);
		}
	}

	if (is_hurt) {
		col.rgb = mix(col.rgb, hurt_color.rgb, 0.7);
	}

	COLOR = col;
}
