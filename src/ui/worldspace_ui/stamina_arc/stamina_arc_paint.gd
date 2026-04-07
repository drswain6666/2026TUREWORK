## 体力弧绘制：供 [StaminaArcHud] 与编辑器预览调用，须在 [method CanvasItem._draw] 内执行（[param ci] 传 [code]self[/code]）。
class_name StaminaArcPaint
extends RefCounted


static func paint(ci: CanvasItem, pixel_size: Vector2, ratio: float, s: StaminaArcDrawStyle) -> void:
	var c := Vector2(s.arc_center_x, pixel_size.y * s.arc_center_y_ratio + s.arc_center_y_offset)
	var r: float = s.arc_radius_pixels
	if r <= 0.0:
		r = minf(pixel_size.y * s.arc_radius_from_height_mul, s.arc_radius_cap)
	r *= maxf(0.01, s.arc_radius_scale)
	var rot := deg_to_rad(s.arc_rotation_offset_deg)
	var a0: float = deg_to_rad(s.arc_start_angle_deg) + rot
	var a1: float = deg_to_rad(s.arc_end_angle_deg) + rot
	var full_span: float = a1 - a0
	var mid_a: float = a0 + full_span * 0.5
	var span_scale: float = clampf(s.arc_angle_span_scale, 0.05, 2.0)
	var half_scaled: float = full_span * 0.5 * span_scale
	var start_a: float = mid_a - half_scaled
	var end_a: float = mid_a + half_scaled
	var fill_col: Color = s.color_fill
	if ratio <= s.crit_ratio:
		fill_col = s.color_fill_crit
	elif ratio <= s.warn_ratio:
		fill_col = s.color_fill_warn
	var r_bg: float = r + s.bg_radius_extra
	ci.draw_arc(c, r_bg, start_a, end_a, s.bg_arc_point_count, s.color_background, s.bg_line_width, true)
	var total_span: float = end_a - start_a
	var span: float = total_span * ratio
	if span > 0.001:
		var pc: int = maxi(s.fill_point_count_min, int(s.fill_point_count_scale * maxf(ratio, 0.08)))
		# 与背景、刻度同一中线半径；若用内圈 r 画填充，会与 r_bg 轨条横向错开。
		ci.draw_arc(c, r_bg, start_a, start_a + span, pc, fill_col, s.fill_line_width, true)
	var r_tick: float = r_bg
	var tick_n: int = s.tick_line_count
	if tick_n > 0:
		for i in range(1, tick_n + 1):
			var t: float = float(i) / float(tick_n + 1)
			var ang: float = lerpf(end_a, start_a, t)
			var inner: float = r_tick - s.tick_inner_from_radius
			var outer: float = r_tick + s.tick_outer_from_radius
			ci.draw_line(
				c + Vector2(cos(ang), sin(ang)) * inner,
				c + Vector2(cos(ang), sin(ang)) * outer,
				s.tick_color,
				s.tick_width
			)
