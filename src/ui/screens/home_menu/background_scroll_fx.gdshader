shader_type canvas_item;

uniform vec2 scroll_speed = vec2(0.015, 0.0);
uniform vec2 tiling = vec2(2.0, 1.0);
uniform float layer_alpha = 0.28;
uniform bool enable_pulse = true;
uniform float pulse_speed = 0.25;
uniform float pulse_amplitude = 0.08;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	vec2 uv = fract(UV * tiling + scroll_speed * TIME);
	vec4 tex_col = texture(TEXTURE, uv) * tint;
	float pulse = 1.0;
	if (enable_pulse) {
		pulse = 1.0 + pulse_amplitude * sin(TIME * pulse_speed);
	}
	tex_col.a *= layer_alpha * pulse;
	COLOR = tex_col;
}
