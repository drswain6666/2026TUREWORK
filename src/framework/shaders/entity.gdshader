shader_type canvas_item;

uniform vec4 hurt_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform bool is_hurt = false;

uniform vec4 outline_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float outline_width : hint_range(0.0, 10.0) = 1.0;
uniform bool is_highlighted = false;

uniform vec4 base_outline_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float base_outline_width : hint_range(0.0, 5.0) = 0.0;

void fragment() {
	vec4 col = texture(TEXTURE, UV);
	
	// 1. 基础描边（常驻描边）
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

	// 2. 高亮描边（选中状态优先级更高，且支持叠加或覆盖）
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
		} 
		else {
			col.rgb = mix(col.rgb, outline_color.rgb, 0.3);
		}
	}

	if (is_hurt) {
		col.rgb = mix(col.rgb, hurt_color.rgb, 0.7);
	}

	COLOR = col;
}
