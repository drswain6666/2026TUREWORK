shader_type canvas_item;

// 仅受击闪白；hurt_* 与 entity.gdshader 一致。base_outline_width 占位，避免 Visual 层 set 缺参。
uniform vec4 hurt_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform bool is_hurt = false;
uniform float base_outline_width : hint_range(0.0, 5.0) = 0.0;

// 选中高亮（与 entity.gdshader 一致），无黑色常驻描边
uniform vec4 outline_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float outline_width : hint_range(0.0, 10.0) = 1.0;
uniform bool is_highlighted = false;

void fragment() {
	vec4 col = texture(TEXTURE, UV);

	if (is_highlighted) {
		if (col.a == 0.0) {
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
