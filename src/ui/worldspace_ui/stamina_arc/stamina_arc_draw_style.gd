## 体力弧绘制数据载体（仅运行时由 [OverheadStaminaArcComponent] 填充）；勿在检查器中挂 .tres。
class_name StaminaArcDrawStyle
extends Resource

var hud_min_size: Vector2 = Vector2(44.0, 100.0)
var hud_pivot_y_ratio: float = 0.5
var arc_center_x: float = 10.0
var arc_center_y_ratio: float = 0.5
var arc_center_y_offset: float = 0.0
var arc_radius_pixels: float = 0.0
var arc_radius_from_height_mul: float = 0.42
var arc_radius_cap: float = 50.0
var bg_radius_extra: float = 2.0
var arc_rotation_offset_deg: float = 0.0
var arc_start_angle_deg: float = 111.6
var arc_end_angle_deg: float = 248.4
## 有效半径倍率（最终半径 = 计算半径 × 此值）。
var arc_radius_scale: float = 1.0
## 张角比例（在起止角中点处缩放夹角）。
var arc_angle_span_scale: float = 1.0
var bg_line_width: float = 4.0
var fill_line_width: float = 5.0
var bg_arc_point_count: int = 28
var fill_point_count_min: int = 10
var fill_point_count_scale: float = 24.0
var color_background: Color = Color(0.35, 0.32, 0.3, 0.45)
var color_fill: Color = Color(1.0, 0.92, 0.2, 0.95)
var color_fill_warn: Color = Color(1.0, 0.55, 0.12, 0.95)
var color_fill_crit: Color = Color(1.0, 0.25, 0.2, 0.95)
var warn_ratio: float = 0.35
var crit_ratio: float = 0.15
var tick_line_count: int = 2
var tick_inner_from_radius: float = 4.0
var tick_outer_from_radius: float = 6.0
var tick_color: Color = Color(0, 0, 0, 0.4)
var tick_width: float = 1.0
