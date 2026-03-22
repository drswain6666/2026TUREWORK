shader_type canvas_item;

uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform float grid_scale : hint_range(6.0, 64.0) = 22.0;
uniform float edge_width : hint_range(0.001, 0.2) = 0.045;
uniform float jitter_strength : hint_range(0.0, 0.6) = 0.22;
uniform float pulse_strength : hint_range(0.0, 1.0) = 0.2;
uniform vec4 tint_color : source_color = vec4(0.04, 0.09, 0.16, 0.92);
uniform vec4 edge_color : source_color = vec4(0.62, 0.86, 1.0, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 34.56);
	return fract(p.x * p.y);
}

vec2 hex_id(vec2 uv, float scale) {
	float s3 = 1.7320508;
	vec2 p = uv * scale;
	p.x *= s3;
	p.y += floor(p.x) * 0.5;
	return floor(p);
}

void fragment() {
	vec2 id = hex_id(UV, grid_scale);
	float rnd = hash21(id);
	float diagonal = (id.x + id.y) / (grid_scale * 1.25);
	float order = clamp(diagonal + (rnd - 0.5) * jitter_strength, 0.0, 1.0);
	order = mix(0.06, 0.94, order);
	float visible = smoothstep(order - edge_width, order + edge_width, amount);
	float cover = 1.0 - visible;
	float edge = 1.0 - abs(amount - order) / max(edge_width * 2.0, 0.0001);
	edge = clamp(edge, 0.0, 1.0);
	float pulse = 1.0 + sin(TIME * 9.0 + rnd * 9.0) * pulse_strength * edge;
	vec3 color = mix(tint_color.rgb, edge_color.rgb, edge * 0.85) * pulse;
	COLOR = vec4(color, cover * tint_color.a);
}
