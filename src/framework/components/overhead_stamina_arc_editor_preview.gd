## 仅编辑器：在 2D 视口绘制体力弧，便于调整 [OverheadStaminaArcComponent] 的 [member OverheadStaminaArcComponent.arc_offset] 与弧条参数。
## [br]由组件在编辑器下动态挂到实体根，运行时自动隐藏。
@tool
extends Node2D

const _EDITOR_PREVIEW_META: StringName = &"_overhead_stamina_arc_component"


func _stamina_component() -> OverheadStaminaArcComponent:
	if has_meta(_EDITOR_PREVIEW_META):
		var ref: Variant = get_meta(_EDITOR_PREVIEW_META)
		if ref is OverheadStaminaArcComponent and is_instance_valid(ref):
			return ref as OverheadStaminaArcComponent
	var p: Node = get_parent()
	if p is OverheadStaminaArcComponent:
		return p as OverheadStaminaArcComponent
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
	var comp: OverheadStaminaArcComponent = _stamina_component()
	if comp == null:
		return
	if not comp.show_editor_arc_preview:
		visible = false
		return
	visible = true
	var par: Node2D = get_parent() as Node2D
	var h: float = comp.hud_min_size.y
	var pv: float = comp.hud_pivot_y_ratio
	# 与局内一致：弧条在屏幕上高 h 像素、锚点距顶 h*pv；本节点再用 scale≈1/zoom 缩小绘制，竖直偏移须按「缩小后」的屏上高度算，否则仍用 h*pv 会把左上角移得过高（看起来像跑到角色上方）。
	var z_sim: float = maxf(0.001, comp.editor_preview_assume_camera_zoom)
	var inv_z: float = 1.0 / z_sim
	var pivot_screen_dy: float = h * pv * inv_z
	# 与运行时 [OverheadStaminaArcComponent._update_arc_transform] 一致：世界锚点 → 画布像素，再减控件左上角相对锚点的屏幕偏移。
	if par != null:
		var vp: Viewport = get_viewport()
		if vp != null:
			var canvas: Transform2D = vp.get_canvas_transform()
			var det: float = canvas.x.x * canvas.y.y - canvas.x.y * canvas.y.x
			if absf(det) > 0.000001:
				var inv_canvas: Transform2D = canvas.affine_inverse()
				var world_anchor: Vector2 = par.to_global(comp.arc_offset)
				var screen_anchor: Vector2 = canvas * world_anchor
				var screen_tl: Vector2 = screen_anchor - Vector2(0.0, pivot_screen_dy)
				var world_tl: Vector2 = inv_canvas * screen_tl
				global_position = world_tl
			else:
				global_position = par.to_global(comp.arc_offset - Vector2(0.0, pivot_screen_dy))
		else:
			global_position = par.to_global(comp.arc_offset - Vector2(0.0, pivot_screen_dy))
	else:
		position = comp.arc_offset - Vector2(0.0, pivot_screen_dy)
	# 运行时弧条在屏幕空间绘制（不随角色旋转）。
	global_rotation = 0.0
	if par != null:
		var gs: Vector2 = par.get_global_transform().get_scale()
		var sx: float = maxf(0.0001, absf(gs.x))
		var sy: float = maxf(0.0001, absf(gs.y))
		scale = Vector2(inv_z / sx, inv_z / sy)
	else:
		scale = Vector2(inv_z, inv_z)
	queue_redraw()


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var comp: OverheadStaminaArcComponent = _stamina_component()
	if comp == null or not comp.show_editor_arc_preview:
		return
	var s := StaminaArcDrawStyle.new()
	comp.fill_draw_style_snapshot(s)
	var ratio: float = clampf(comp.editor_preview_fill, 0.0, 1.0)
	StaminaArcPaint.paint(self, comp.hud_min_size, ratio, s)
