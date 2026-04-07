## 头顶体力弧条：挂载体、BarsRoot 解析与屏幕跟随与 [OverheadVitalsBarComponent] 一致；弧条绘制在 [StaminaArcHud]。
## [br][b]注意：[/b][StaminaComponent] 在 [method Entity._ready] 里由 [EntityComponentRuntime] 动态添加，本组件的 [method Node._ready] 早于实体初始化，须在下一帧再解析体力并创建 HUD。
@tool
class_name OverheadStaminaArcComponent
extends Node

const StaminaComponentScript = preload("res://src/framework/components/stamina_component.gd")
const StaminaArcHudScene: PackedScene = preload("res://src/ui/worldspace_ui/stamina_arc/stamina_arc_hud.tscn")
const _EditorPreviewScript: GDScript = preload("res://src/framework/components/overhead_stamina_arc_editor_preview.gd")
const _EDITOR_PREVIEW_META: StringName = &"_overhead_stamina_arc_component"
const _EDITOR_PREVIEW_Z: int = 64

@export_group("编辑器")
## 仅在编辑器 2D 视口绘制体力弧预览（动态挂到实体根，默认不写回依赖项）；调弧条参数时可关。
@export var show_editor_arc_preview: bool = true:
	set(v):
		show_editor_arc_preview = v
		if Engine.is_editor_hint():
			_refresh_editor_preview_visibility()
@export_range(0.0, 1.0, 0.01) var editor_preview_fill: float = 0.65:
	set(v):
		editor_preview_fill = clampf(v, 0.0, 1.0)
		if Engine.is_editor_hint():
			_queue_editor_preview_redraw()
## 战斗里体力弧在 [CanvasLayer] 上按**屏幕像素**画，角色受 [Camera2D.zoom] 放大；编辑器里 1 世界单位≈1 像素，比例会偏「弧巨大」。[br]填主玩法场景摄像机 zoom（如 [code]play_scene.tscn[/code] 为 3），预览会按 [code]1/zoom[/code] 缩小弧条，比例接近局内。[code]1[/code] 表示不做此项校正。
@export_range(0.25, 8.0, 0.05) var editor_preview_assume_camera_zoom: float = 3.0:
	set(v):
		editor_preview_assume_camera_zoom = maxf(0.25, v)
		if Engine.is_editor_hint():
			_queue_editor_preview_redraw()

@export_group("布局")
## 弧条锚点相对实体根（Node2D）局部坐标，语义同 [member OverheadVitalsBarComponent.bar_offset]。
@export var arc_offset: Vector2 = Vector2(28.0, -30.0)
@export var offscreen_position_update_interval: float = 0.20
@export var visibility_margin: float = 80.0

@export_group("弧条 · 控件与对齐")
## [StaminaArcHud] 的 [member Control.custom_minimum_size]。
@export var hud_min_size: Vector2 = Vector2(44.0, 100.0)
## 屏幕锚点：控件 [code]position.y = screen_pos.y - size.y * ratio[/code]（0.5 为竖直居中于锚点）。
@export_range(0.0, 1.0, 0.01) var hud_pivot_y_ratio: float = 0.5

@export_group("弧条 · 几何")
## 弧心相对控件左上角的 X（像素）。
@export var arc_center_x: float = 10.0
## 弧心 Y = [code]size.y * center_y_ratio + center_y_offset[/code]。
@export_range(0.0, 1.0, 0.01) var arc_center_y_ratio: float = 0.5
@export var arc_center_y_offset: float = 0.0
## 弧半径（像素）；[code]<= 0[/code] 时用高度比例与上限自动算。
@export var arc_radius_pixels: float = 0.0
## 自动半径：[code]min(size.y * mul, cap)[/code]（仅当 [member arc_radius_pixels] ≤ 0）。
@export var arc_radius_from_height_mul: float = 0.42
@export var arc_radius_cap: float = 50.0
## 底轨半径相对主半径的外扩（像素）。
@export var bg_radius_extra: float = 2.0
## 整体旋转偏移（度），加在起止角上。
@export var arc_rotation_offset_deg: float = 0.0
## 弧起点角（度，数学角：0 为 +X，逆时针）。
@export var arc_start_angle_deg: float = 111.6
## 弧终点角（度）；应大于起点。
@export var arc_end_angle_deg: float = 248.4
## 有效半径倍率（在 [member arc_radius_pixels] 或自动半径之后乘上）。[code]> 1[/code] 曲率更小，弧线更「平」、更接近直线。
@export_range(0.5, 4.0, 0.05) var arc_radius_scale: float = 1.0
## 张角比例：保持弧段朝向不变，只缩放起止角夹角。[code]< 1[/code] 弧更短；配合较大的 [member arc_radius_scale] 更易做出「拉直」感。
@export_range(0.15, 1.0, 0.01) var arc_angle_span_scale: float = 1.0

@export_group("弧条 · 线宽与细分")
@export var bg_line_width: float = 4.0
@export var fill_line_width: float = 5.0
@export_range(8, 128, 1) var bg_arc_point_count: int = 28
@export_range(4, 128, 1) var fill_point_count_min: int = 10
@export var fill_point_count_scale: float = 24.0

@export_group("弧条 · 颜色与阈值")
@export var color_background: Color = Color(0.35, 0.32, 0.3, 0.45)
@export var color_fill: Color = Color(1.0, 0.92, 0.2, 0.95)
@export var color_fill_warn: Color = Color(1.0, 0.55, 0.12, 0.95)
@export var color_fill_crit: Color = Color(1.0, 0.25, 0.2, 0.95)
@export_range(0.0, 1.0, 0.01) var warn_ratio: float = 0.35
@export_range(0.0, 1.0, 0.01) var crit_ratio: float = 0.15

@export_group("弧条 · 刻度线")
## 在起止角之间画的径向刻线数量。
@export_range(0, 16, 1) var tick_line_count: int = 2
@export var tick_inner_from_radius: float = 4.0
@export var tick_outer_from_radius: float = 6.0
@export var tick_color: Color = Color(0, 0, 0, 0.4)
@export var tick_width: float = 1.0

var _entity: Node2D = null
var _stamina_comp: Node = null
var _hud: StaminaArcHud = null
var _position_update_timer: float = 0.0
var _arc_is_visible: bool = true
var _setup_try: int = 0
const _MAX_SETUP_TRIES: int = 90
var _runtime_draw_style: StaminaArcDrawStyle = null


func _enter_tree() -> void:
	if Engine.is_editor_hint():
		# 旧 .tscn 在新增导出后可能存成 null，编辑器里会刷报错；补成合法浮点。
		if get("arc_radius_scale") == null:
			set(&"arc_radius_scale", 1.0)
		if get("arc_angle_span_scale") == null:
			set(&"arc_angle_span_scale", 1.0)
		call_deferred("_ensure_editor_preview_node")


func _ensure_editor_preview_node() -> void:
	if not Engine.is_editor_hint():
		return
	if get_node_or_null("_StaminaArcEditorPreview") != null:
		return
	var entity_root: Node2D = _find_entity()
	if entity_root and entity_root.get_node_or_null("_StaminaArcEditorPreview") != null:
		return
	var preview := Node2D.new()
	preview.name = "_StaminaArcEditorPreview"
	preview.set_script(_EditorPreviewScript)
	preview.set_meta(_EDITOR_PREVIEW_META, self)
	var host: Node = self
	if entity_root:
		host = entity_root
	if host is Node2D:
		(preview as Node2D).z_index = _EDITOR_PREVIEW_Z
	host.add_child(preview)


func _refresh_editor_preview_visibility() -> void:
	var p: Node = _find_editor_preview_node()
	if p is CanvasItem:
		(p as CanvasItem).visible = show_editor_arc_preview
		(p as CanvasItem).queue_redraw()


func _queue_editor_preview_redraw() -> void:
	var p: Node = _find_editor_preview_node()
	if p is CanvasItem:
		(p as CanvasItem).queue_redraw()


func _export_float_or_default(property: StringName, default_value: float) -> float:
	var v: Variant = get(property)
	if v == null:
		return default_value
	return float(v)


func _find_editor_preview_node() -> Node:
	var er: Node2D = _find_entity()
	if er:
		return er.get_node_or_null("_StaminaArcEditorPreview")
	return get_node_or_null("_StaminaArcEditorPreview")


## 将当前导出字段写入 [param s]（供运行时 HUD 与编辑器预览共用）。
func fill_draw_style_snapshot(s: StaminaArcDrawStyle) -> void:
	_fill_runtime_draw_style(s)


func _fill_runtime_draw_style(s: StaminaArcDrawStyle) -> void:
	if s == null:
		return
	s.hud_min_size = hud_min_size
	s.hud_pivot_y_ratio = hud_pivot_y_ratio
	s.arc_center_x = arc_center_x
	s.arc_center_y_ratio = arc_center_y_ratio
	s.arc_center_y_offset = arc_center_y_offset
	s.arc_radius_pixels = arc_radius_pixels
	s.arc_radius_from_height_mul = arc_radius_from_height_mul
	s.arc_radius_cap = arc_radius_cap
	s.bg_radius_extra = bg_radius_extra
	s.arc_rotation_offset_deg = arc_rotation_offset_deg
	s.arc_start_angle_deg = arc_start_angle_deg
	s.arc_end_angle_deg = arc_end_angle_deg
	# 新增导出在旧场景里可能为 null，避免写入 StaminaArcDrawStyle 时报 Nil。
	s.arc_radius_scale = _export_float_or_default(&"arc_radius_scale", 1.0)
	s.arc_angle_span_scale = _export_float_or_default(&"arc_angle_span_scale", 1.0)
	s.bg_line_width = bg_line_width
	s.fill_line_width = fill_line_width
	s.bg_arc_point_count = bg_arc_point_count
	s.fill_point_count_min = fill_point_count_min
	s.fill_point_count_scale = fill_point_count_scale
	s.color_background = color_background
	s.color_fill = color_fill
	s.color_fill_warn = color_fill_warn
	s.color_fill_crit = color_fill_crit
	s.warn_ratio = warn_ratio
	s.crit_ratio = crit_ratio
	s.tick_line_count = tick_line_count
	s.tick_inner_from_radius = tick_inner_from_radius
	s.tick_outer_from_radius = tick_outer_from_radius
	s.tick_color = tick_color
	s.tick_width = tick_width


func _sync_style_to_hud() -> void:
	if not is_instance_valid(_hud):
		return
	if _runtime_draw_style == null:
		_runtime_draw_style = StaminaArcDrawStyle.new()
	_fill_runtime_draw_style(_runtime_draw_style)
	_hud.apply_draw_style(_runtime_draw_style)


## 运行时若在检查器改了弧条参数，可调用以刷新已创建的 HUD。
func refresh_draw_style_on_hud() -> void:
	_sync_style_to_hud()


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_entity = _find_entity()
	if _entity == null:
		push_warning("[OverheadStaminaArcComponent] 未找到所属实体")
		return
	if not _entity.has_method("get_component"):
		return
	call_deferred("_try_setup_stamina_hud")


func _try_setup_stamina_hud() -> void:
	if Engine.is_editor_hint():
		return
	if is_instance_valid(_hud):
		return
	if not is_instance_valid(_entity):
		_entity = _find_entity()
	if _entity == null:
		push_warning("[OverheadStaminaArcComponent] 未找到所属实体（延迟初始化）")
		return
	_stamina_comp = _entity.get_component(StaminaComponentScript)
	if _stamina_comp == null:
		_setup_try += 1
		if _setup_try < _MAX_SETUP_TRIES:
			call_deferred("_try_setup_stamina_hud")
		else:
			push_warning("[OverheadStaminaArcComponent] 超时仍未找到 StaminaComponent（实体是否未入组 character？）")
		return
	var bars_root: Control = OverheadVitalsBarComponent.ensure_shared_bars_root(self)
	if bars_root == null:
		_setup_try += 1
		if _setup_try < _MAX_SETUP_TRIES:
			call_deferred("_try_setup_stamina_hud")
		else:
			push_warning("[OverheadStaminaArcComponent] 未找到 BarsRoot，体力弧不会显示")
		return
	var inst := StaminaArcHudScene.instantiate()
	if inst == null or not (inst is StaminaArcHud):
		push_warning("[OverheadStaminaArcComponent] 体力弧场景无效")
		return
	_hud = inst as StaminaArcHud
	bars_root.add_child(_hud)
	_hud.prepare_runtime_world_ui()
	_sync_style_to_hud()
	_bind_signals()
	_push_stamina_to_hud()
	set_process(true)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not is_instance_valid(_entity) or not is_instance_valid(_hud):
		return
	_update_arc_transform(delta)


func _exit_tree() -> void:
	if Engine.is_editor_hint():
		return
	_unbind_signals()
	if is_instance_valid(_hud):
		_hud.queue_free()
	_hud = null


func _bind_signals() -> void:
	if _entity == null:
		return
	if _stamina_comp and not _stamina_comp.stamina_changed.is_connected(_on_stamina_changed):
		_stamina_comp.stamina_changed.connect(_on_stamina_changed)
	if _entity.has_signal("died") and not _entity.died.is_connected(_on_entity_died):
		_entity.died.connect(_on_entity_died)


func _unbind_signals() -> void:
	if not is_instance_valid(_entity):
		return
	if _stamina_comp != null and _stamina_comp.stamina_changed.is_connected(_on_stamina_changed):
		_stamina_comp.stamina_changed.disconnect(_on_stamina_changed)
	if _entity.has_signal("died") and _entity.died.is_connected(_on_entity_died):
		_entity.died.disconnect(_on_entity_died)


func _on_stamina_changed(_c: float, _m: float) -> void:
	_push_stamina_to_hud()


func _on_entity_died(_dead_entity: Node) -> void:
	if is_instance_valid(_hud):
		_hud.queue_free()
	_hud = null
	set_process(false)
	_unbind_signals()


func _push_stamina_to_hud() -> void:
	if not is_instance_valid(_hud) or _stamina_comp == null:
		return
	_hud.bind_stamina_display(_stamina_comp.get_current_stamina(), _stamina_comp.get_max_stamina())


func _find_entity() -> Node2D:
	var node: Node = get_parent()
	while node:
		if node is Node2D and node.has_method("get_component") and node.has_signal("health_changed"):
			return node as Node2D
		node = node.get_parent()
	return null


func _get_arc_world_pos() -> Vector2:
	if _entity:
		return _entity.to_global(arc_offset)
	return Vector2.ZERO


func _update_arc_transform(delta: float) -> void:
	if not _arc_is_visible:
		_position_update_timer -= delta
		if _position_update_timer > 0.0:
			return
	var screen_pos: Vector2 = OverheadVitalsBarComponent.world_to_screen_for_entity(_entity, _get_arc_world_pos())
	var viewport := get_viewport()
	var viewport_rect: Rect2 = Rect2(Vector2.ZERO, Vector2(1920.0, 1080.0))
	if viewport:
		viewport_rect = viewport.get_visible_rect()
	var in_view: bool = viewport_rect.grow(visibility_margin).has_point(screen_pos)
	if _arc_is_visible != in_view:
		_arc_is_visible = in_view
		_hud.set_viewport_in_view(in_view)
	if in_view:
		_hud.position = screen_pos - Vector2(0.0, _hud.size.y * hud_pivot_y_ratio)
		_position_update_timer = 0.0
	else:
		_position_update_timer = maxf(0.05, offscreen_position_update_interval)
