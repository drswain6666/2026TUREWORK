@tool
## 体力弧条纯视图：由 [OverheadStaminaArcComponent] 负责 BarsRoot、屏幕坐标与视口剔除；绘制数据由组件写入 [StaminaArcDrawStyle] 后传入。
## 勾选「编辑器预览」可在场景编辑器中查看样式（使用资源默认几何）。
class_name StaminaArcHud
extends Control

@export_group("编辑器预览")
@export var editor_preview: bool = true:
	set(v):
		editor_preview = v
		if Engine.is_editor_hint():
			visible = v
			queue_redraw()
@export_range(0.0, 1.0, 0.01) var editor_preview_fill: float = 0.65:
	set(v):
		editor_preview_fill = clampf(v, 0.0, 1.0)
		queue_redraw()

var _cur: float = 0.0
var _maxv: float = 1.0
var _viewport_in_view: bool = true
var _draw_style: StaminaArcDrawStyle = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if Engine.is_editor_hint():
		visible = editor_preview
		set_process(false)
		queue_redraw()
		return
	set_process(false)
	visible = false


## 由组件注入绘制参数；[code]null[/code] 时使用 [StaminaArcDrawStyle] 脚本默认值。
func apply_draw_style(style: StaminaArcDrawStyle) -> void:
	_draw_style = style
	var s: StaminaArcDrawStyle = _effective_style()
	custom_minimum_size = s.hud_min_size
	size = s.hud_min_size
	queue_redraw()


func _effective_style() -> StaminaArcDrawStyle:
	if _draw_style != null:
		return _draw_style
	return StaminaArcDrawStyle.new()


## 由组件在加入 BarsRoot 后调用一次，关闭编辑器分支逻辑。
func prepare_runtime_world_ui() -> void:
	if Engine.is_editor_hint():
		return
	visible = false


func bind_stamina_display(current: float, maximum: float) -> void:
	_cur = current
	_maxv = maximum
	_apply_combined_visibility()
	queue_redraw()


func set_viewport_in_view(in_view: bool) -> void:
	_viewport_in_view = in_view
	_apply_combined_visibility()


func _stamina_is_effectively_full() -> bool:
	if _maxv <= 0.0:
		return true
	return _cur >= _maxv - 0.001


func _apply_combined_visibility() -> void:
	if Engine.is_editor_hint():
		return
	visible = _viewport_in_view and not _stamina_is_effectively_full()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	if Engine.is_editor_hint():
		if not editor_preview:
			return
		_draw_stamina_arc(clampf(editor_preview_fill, 0.0, 1.0))
		return
	var ratio: float = 1.0 if _maxv <= 0.0 else clampf(_cur / _maxv, 0.0, 1.0)
	_draw_stamina_arc(ratio)


func _draw_stamina_arc(ratio: float) -> void:
	StaminaArcPaint.paint(self, size, ratio, _effective_style())
