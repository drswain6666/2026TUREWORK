shader_type canvas_item;

uniform vec4 hurt_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform bool is_hurt = false;

uniform vec4 outline_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float outline_width : hint_range(0.0, 10.0) = 1.0;
uniform bool is_highlighted = false;

void fragment() {
	vec4 col = texture(TEXTURE, UV);
	
	if (is_highlighted) {
		// 1. 描边逻辑 (在透明边缘处增加描边)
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
		} 
		// 2. 增强视觉反差：非透明部分稍微提亮
		else {
			col.rgb = mix(col.rgb, outline_color.rgb, 0.2);
		}
	}

	if (is_hurt) {
		col.rgb = mix(col.rgb, hurt_color.rgb, 1.0);
	}

	COLOR = col;
}
