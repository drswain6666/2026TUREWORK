shader_type canvas_item;
render_mode unshaded;

uniform vec2 viewport_size = vec2(1920.0, 1080.0);
uniform float intensity : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float inner_radius : hint_range(0.0, 1.2, 0.01) = 0.32;
uniform float outer_radius : hint_range(0.0, 2.0, 0.01) = 0.88;
uniform float side_stretch : hint_range(0.4, 1.5, 0.01) = 0.72;
uniform vec3 edge_color : source_color = vec3(0.62, 0.02, 0.04);

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float aspect = viewport_size.x / max(viewport_size.y, 1.0);
	uv.x *= aspect;
	uv.x *= side_stretch;
	float dist = length(uv);
	float t = smoothstep(inner_radius, outer_radius, dist);
	t = clamp(t, 0.0, 1.0);
	t = pow(t, 1.12);
	float a = t * intensity;
	vec3 rgb = edge_color * mix(0.42, 1.0, t);
	COLOR = vec4(rgb, a);
}
