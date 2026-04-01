## 仅编辑器：在 2D 视口绘制头顶血条占位矩形，便于调整 [OverheadVitalsBarComponent] 的 bar_offset / bar_size。
## [br]由组件在编辑器下动态挂接，默认不写入 .tscn。
@tool
extends Node2D

const _EDITOR_PREVIEW_META: StringName = &"_overhead_vitals_bar_component"


func _vitals_component() -> OverheadVitalsBarComponent:
	if has_meta(_EDITOR_PREVIEW_META):
		var ref: Variant = get_meta(_EDITOR_PREVIEW_META)
		if ref is OverheadVitalsBarComponent and is_instance_valid(ref):
			return ref as OverheadVitalsBarComponent
	var p: Node = get_parent()
	if p is OverheadVitalsBarComponent:
		return p as OverheadVitalsBarComponent
	return null


func _enter_tree() -> void:
	if Engine.is_editor_hint():
		set_process(true)
		visible = true
	else:
		set_process(false)
		visible = false


func _exit_tree() -> void:
	set_process(false)


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		return
	var comp: OverheadVitalsBarComponent = _vitals_component()
	if comp == null:
		return
	if not comp.show_editor_bar_preview:
		visible = false
		return
	visible = true
	var off: Vector2 = comp.bar_offset
	var sz: Vector2 = comp.bar_size
	# 与运行时 _update_bar_transform 一致：bar_offset 对应条底边中心在实体局部空间中的位置。
	position = off + Vector2(-sz.x * 0.5, -sz.y)
	queue_redraw()


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var comp: OverheadVitalsBarComponent = _vitals_component()
	if comp == null:
		return
	if not comp.show_editor_bar_preview:
		return
	var sz: Vector2 = comp.bar_size
	var r := Rect2(Vector2.ZERO, sz)
	draw_rect(r, Color(0.2, 0.85, 0.35, 0.16), true)
	draw_rect(r, Color(0.12, 0.65, 0.22, 0.9), false, 2.0)
