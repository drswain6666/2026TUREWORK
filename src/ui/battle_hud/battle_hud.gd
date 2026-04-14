## 战斗界面 (Battle HUD)
##
## 战斗场景的 UI 容器，包含所有战斗相关 UI。
## [br]在场景编辑器中调整各 UI 的位置和大小。
class_name BattleHUD
extends CanvasLayer

const AbilityControllerScript = preload("res://src/framework/abilities/base/ability_controller.gd")
const ProgressionRejectReasonScript = preload("res://src/core/progression/progression_reject_reason.gd")

signal next_wave_confirmed()

## FPS 标签
@export var fps_label: Label

## 是否显示 FPS
@export var show_fps: bool = true

## 调试：在左上角显示养成拒绝统计（ProgressionReject）；默认关闭，避免挡任务提示
@export var show_progression_reject_debug_overlay: bool = false

## 技能栏（用于绑定玩家技能）
@export var spell_bar: Control

## 背包面板（BottomMainHud 内：快捷栏 0–5 + 打开背包按钮）
@export var inventory_panel: InventoryPanel

## 扩展背包窗口（槽 6–11，与 BottomMainHud 同级，不撑底栏布局）
@export var inventory_bag_window: InventoryBagWindow

## 物品悬停提示框（浮动于 Control 层，由此注入给 InventoryPanel）
@export var item_tooltip_panel: ItemTooltipPanel

## 屏幕转场遮罩
@export var screen_transition: ColorRect

## 关卡倒计时 / 曾用于结果文案的标签（当前玩法不用倒计时，默认隐藏）
@export var timer_label: Label
## 为 true 时才显示 TimerLabel 并刷新倒计时；否则保留节点供以后打开
@export var timer_label_ui_enabled: bool = false
## 经验条
@export var exp_bar: TextureProgressBar
## 等级文本（白色）
@export var level_inline_label: Label
## 经验文本（黄色，当前值 / 升级所需）
@export var exp_text_label: Label
## 左侧属性面板
@export var stats_panel: Control
## 右侧主血能条
@export var player_vitals_panel: Control
## 升级提示
@export var upgrade_hint_label: Label
## 下一波确认面板
@export var next_wave_panel: Control
## 下一波确认文案
@export var next_wave_label: Label
## 下一波确认按钮
@export var next_wave_button: Button
## 下一波取消按钮
@export var next_wave_cancel_button: Button
## 通常为 [TaskHintPanel] 子场景实例（[method set_task_hint] / [method clear_task_hint]）。
@export var task_hint_panel: Control
@export var task_guide_layer: Control
@export var task_guide_top_label: Label
@export var task_guide_bottom_label: Label
@export var task_guide_left_label: Label
@export var task_guide_right_label: Label

const UE_FAST: float = 0.08
const UE_NORMAL: float = 0.12
const UE_SLOW: float = 0.18
const NEXT_WAVE_HOVER_SCALE: Vector2 = Vector2(1.04, 1.04)
const NEXT_WAVE_PRESSED_SCALE: Vector2 = Vector2(0.97, 0.97)
## 经验飘字相对实体 [member Node2D.global_position] 的垂直偏移（锚在角色身上，与重构前一致）
const EXP_FLOAT_OFFSET_Y: float = 0.0
## 升级飘字相对实体 [member Node2D.global_position] 的垂直偏移（锚在角色身上，与重构前一致）
const LEVEL_UP_FLOAT_OFFSET_Y: float = -50.0
const UI_CLICK_CONFIG: AudioConfig = preload("res://resources/audio/configs/ui_click.tres")
const UI_HOVER_CONFIG: AudioConfig = preload("res://resources/audio/configs/ui_hover.tres")
const RESULT_VICTORY_CONFIG: AudioConfig = preload("res://resources/audio/configs/result_victory.tres")
const RESULT_DEFEAT_CONFIG: AudioConfig = preload("res://resources/audio/configs/result_defeat.tres")
const TASK_GUIDE_MIN_PADDING: float = 8.0
const TASK_GUIDE_ALERT_TEXTURE: Texture2D = preload(
	"res://assets/effect/Symbols/symbol_alert_001/symbol_alert_001_large_red/spritesheet.png"
)
const TASK_GUIDE_FRAME_W: int = 80
const TASK_GUIDE_FRAME_H: int = 80
const TASK_GUIDE_FRAME_COUNT: int = 14
const TASK_GUIDE_ANIM_FPS: float = 12.0
const TASK_GUIDE_ANIM_NAME: StringName = &"default"

var _last_timer_text: String = ""
var _current_level: int = 1
var _current_exp: int = 0
var _required_exp: int = 0
var _tracked_character: Entity = null
var _tracked_ability_controller: AbilityController = null
var _available_skill_points: int = 0
var _last_upgrade_hint_visible: bool = false
var _upgrade_hint_pulse_time: float = 0.0
var _upgrade_hint_base_scale: Vector2 = Vector2.ONE
var _upgrade_hint_base_modulate: Color = Color.WHITE
var _next_wave_panel_tween: Tween = null
var _next_wave_button_tween: Tween = null
var _next_wave_button_hovered: bool = false
var _task_hint_visible: bool = false
var _task_guide_markers: Array = []
var _task_guide_edge_padding: float = 28.0
var _task_guide_marker_sprites: Array[AnimatedSprite2D] = []
var _task_guide_alert_sprite_frames: SpriteFrames
var _progression_debug_label: Label = null
var _progression_reject_total: int = 0
var _progression_reject_by_reason: Dictionary = {}
var _progression_reject_by_kind: Dictionary = {}


func _ready() -> void:
	if fps_label:
		fps_label.visible = show_fps
	if timer_label:
		timer_label.visible = timer_label_ui_enabled
	if next_wave_panel:
		next_wave_panel.visible = false
	if task_hint_panel and task_hint_panel.has_method("clear_task_hint"):
		task_hint_panel.call("clear_task_hint")
	_set_task_guide_markers_visible(false, false, false, false)
	_hide_all_dynamic_task_guide_labels()
	if next_wave_button and not next_wave_button.pressed.is_connected(_on_next_wave_button_pressed):
		next_wave_button.pressed.connect(_on_next_wave_button_pressed)
	if next_wave_cancel_button and not next_wave_cancel_button.pressed.is_connected(_on_next_wave_cancel_button_pressed):
		next_wave_cancel_button.pressed.connect(_on_next_wave_cancel_button_pressed)
	_bind_next_wave_interactions()
	_bind_event_bus()
	_setup_progression_debug_overlay()
	if exp_bar:
		exp_bar.max_value = 1.0
		exp_bar.value = 0.0
		exp_bar.visible = false
	if level_inline_label:
		level_inline_label.text = "Lv.1"
	if exp_text_label:
		exp_text_label.text = "0 / 0"
	if upgrade_hint_label:
		upgrade_hint_label.text = "升级！+0"
		upgrade_hint_label.visible = false
		_upgrade_hint_base_scale = upgrade_hint_label.scale
		_upgrade_hint_base_modulate = upgrade_hint_label.modulate

	if inventory_panel and item_tooltip_panel:
		inventory_panel.item_tooltip = item_tooltip_panel
		if inventory_panel.inventory:
			inventory_panel.inventory.item_tooltip = item_tooltip_panel
	if inventory_bag_window and item_tooltip_panel:
		inventory_bag_window.item_tooltip = item_tooltip_panel
		if inventory_bag_window.inventory:
			inventory_bag_window.inventory.item_tooltip = item_tooltip_panel
	if inventory_panel and inventory_bag_window:
		inventory_bag_window.align_above_target = inventory_panel
		var hot_inv: InventoryUI = inventory_panel.inventory
		var bag_inv: InventoryUI = inventory_bag_window.inventory
		if hot_inv and bag_inv:
			hot_inv.peer = bag_inv
			bag_inv.peer = hot_inv
			hot_inv.bind_bag_window(inventory_bag_window)

	var character := get_tree().get_first_node_in_group("character") as Entity
	if character:
		_on_character_ready(character)
	_refresh_hud_process_state()


func _exit_tree() -> void:
	_unbind_event_bus()
	_disconnect_tracked_cast_failed_signal()


func _bind_event_bus() -> void:
	if not ProgressionEventBus.progression_initialized.is_connected(_on_progression_initialized):
		ProgressionEventBus.progression_initialized.connect(_on_progression_initialized)
	if not ProgressionEventBus.experience_changed.is_connected(_on_experience_changed):
		ProgressionEventBus.experience_changed.connect(_on_experience_changed)
	if not ProgressionEventBus.level_up.is_connected(_on_level_up):
		ProgressionEventBus.level_up.connect(_on_level_up)
	if not CombatEventBus.character_ready.is_connected(_on_character_ready):
		CombatEventBus.character_ready.connect(_on_character_ready)
	if not CombatEventBus.combat_ui_float_text.is_connected(_on_combat_ui_float_text):
		CombatEventBus.combat_ui_float_text.connect(_on_combat_ui_float_text)
	if not ProgressionEventBus.skill_points_changed.is_connected(_on_skill_points_changed):
		ProgressionEventBus.skill_points_changed.connect(_on_skill_points_changed)
	if not ProgressionEventBus.global_skill_upgrade_state_changed.is_connected(_on_global_skill_upgrade_state_changed):
		ProgressionEventBus.global_skill_upgrade_state_changed.connect(_on_global_skill_upgrade_state_changed)
	if not ProgressionEventBus.progression_request_rejected.is_connected(_on_progression_request_rejected):
		ProgressionEventBus.progression_request_rejected.connect(_on_progression_request_rejected)


func _unbind_event_bus() -> void:
	if ProgressionEventBus.progression_initialized.is_connected(_on_progression_initialized):
		ProgressionEventBus.progression_initialized.disconnect(_on_progression_initialized)
	if ProgressionEventBus.experience_changed.is_connected(_on_experience_changed):
		ProgressionEventBus.experience_changed.disconnect(_on_experience_changed)
	if ProgressionEventBus.level_up.is_connected(_on_level_up):
		ProgressionEventBus.level_up.disconnect(_on_level_up)
	if CombatEventBus.character_ready.is_connected(_on_character_ready):
		CombatEventBus.character_ready.disconnect(_on_character_ready)
	if CombatEventBus.combat_ui_float_text.is_connected(_on_combat_ui_float_text):
		CombatEventBus.combat_ui_float_text.disconnect(_on_combat_ui_float_text)
	if ProgressionEventBus.skill_points_changed.is_connected(_on_skill_points_changed):
		ProgressionEventBus.skill_points_changed.disconnect(_on_skill_points_changed)
	if ProgressionEventBus.global_skill_upgrade_state_changed.is_connected(_on_global_skill_upgrade_state_changed):
		ProgressionEventBus.global_skill_upgrade_state_changed.disconnect(_on_global_skill_upgrade_state_changed)
	if ProgressionEventBus.progression_request_rejected.is_connected(_on_progression_request_rejected):
		ProgressionEventBus.progression_request_rejected.disconnect(_on_progression_request_rejected)


func _process(_delta: float) -> void:
	if fps_label and show_fps:
		fps_label.text = "FPS: %d" % Engine.get_frames_per_second()
	if upgrade_hint_label and upgrade_hint_label.visible:
		_update_upgrade_hint_attention(_delta)
	if not _task_guide_markers.is_empty():
		_update_task_guide_markers()
	else:
		_set_task_guide_markers_visible(false, false, false, false)
		_hide_all_dynamic_task_guide_labels()
		if task_guide_layer:
			task_guide_layer.visible = false


func _refresh_hud_process_state() -> void:
	var need: bool = show_fps and fps_label != null
	if upgrade_hint_label and upgrade_hint_label.visible:
		need = true
	if not _task_guide_markers.is_empty():
		need = true
	set_process(need)


func set_level_time_remaining(remaining_seconds: float) -> void:
	if not timer_label_ui_enabled or not timer_label:
		return
	var clamped_seconds: int = int(maxi(0, ceili(remaining_seconds)))
	timer_label.visible = true
	var next_text: String = "Time: %d" % clamped_seconds
	if _last_timer_text != next_text:
		_last_timer_text = next_text
		timer_label.text = next_text


func show_result_text(text: String) -> void:
	_play_result_audio(text)
	if not timer_label:
		return
	if not timer_label_ui_enabled:
		return
	timer_label.visible = true
	if _last_timer_text != text:
		_last_timer_text = text
		timer_label.text = text


func set_current_task_hint(title: String, detail: String) -> void:
	_task_hint_visible = true
	if task_hint_panel and task_hint_panel.has_method("set_task_hint"):
		task_hint_panel.call("set_task_hint", title, detail)


func clear_current_task_hint() -> void:
	_task_hint_visible = false
	if task_hint_panel and task_hint_panel.has_method("clear_task_hint"):
		task_hint_panel.call("clear_task_hint")


## 任务指引：[code]markers[/code] 每项为 [Dictionary]，键 [code]follow[/code]（可选 [Node2D]）、[code]fixed[/code]（[Vector2]）、[code]offset[/code]（[Vector2]）。
func set_task_guide_markers(markers: Array, edge_padding: float = 28.0) -> void:
	_task_guide_markers.clear()
	for item in markers:
		if item is Dictionary:
			_task_guide_markers.append((item as Dictionary).duplicate(false))
	_task_guide_edge_padding = maxf(TASK_GUIDE_MIN_PADDING, edge_padding)
	_refresh_hud_process_state()
	if _task_guide_markers.is_empty():
		_set_task_guide_markers_visible(false, false, false, false)
		_hide_all_dynamic_task_guide_labels()


func _update_task_guide_markers() -> void:
	if task_guide_layer == null:
		return
	var camera: Camera2D = get_viewport().get_camera_2d()
	if camera == null:
		_set_task_guide_markers_visible(false, false, false, false)
		_hide_all_dynamic_task_guide_labels()
		if task_guide_layer:
			task_guide_layer.visible = false
		return

	var viewport: Viewport = camera.get_viewport()
	if viewport == null:
		_set_task_guide_markers_visible(false, false, false, false)
		_hide_all_dynamic_task_guide_labels()
		if task_guide_layer:
			task_guide_layer.visible = false
		return

	var viewport_rect: Rect2 = viewport.get_visible_rect()
	if viewport_rect.size.x <= 0.0 or viewport_rect.size.y <= 0.0:
		_set_task_guide_markers_visible(false, false, false, false)
		_hide_all_dynamic_task_guide_labels()
		if task_guide_layer:
			task_guide_layer.visible = false
		return

	var canvas_xform: Transform2D = viewport.get_canvas_transform()

	_set_task_guide_markers_visible(false, false, false, false)

	var pad: float = maxf(TASK_GUIDE_MIN_PADDING, _task_guide_edge_padding)
	var center: Vector2 = viewport_rect.get_center()
	var rect_min: Vector2 = viewport_rect.position + Vector2(pad, pad)
	var rect_max: Vector2 = viewport_rect.position + viewport_rect.size - Vector2(pad, pad)
	rect_max.x = maxf(rect_min.x, rect_max.x)
	rect_max.y = maxf(rect_min.y, rect_max.y)

	var used: int = 0
	for marker_variant in _task_guide_markers:
		if not (marker_variant is Dictionary):
			continue
		var marker: Dictionary = marker_variant as Dictionary
		var world_pos: Vector2 = _resolve_task_guide_world(marker)
		var screen_pos: Vector2 = canvas_xform * world_pos
		var spr: AnimatedSprite2D = _get_task_guide_marker_sprite(used)
		used += 1
		spr.visible = true
		if not spr.is_playing():
			spr.play()
		if _is_task_guide_on_screen(screen_pos, viewport_rect):
			_place_task_guide_marker_in_rect(spr, screen_pos, viewport_rect)
		else:
			var edge_pt: Vector2 = _task_guide_screen_edge_point(center, screen_pos, rect_min, rect_max)
			_place_task_guide_marker_in_rect(spr, edge_pt, viewport_rect)

	_hide_task_guide_marker_sprites_from(used)

	if task_guide_layer:
		task_guide_layer.visible = used > 0


func _resolve_task_guide_world(marker: Dictionary) -> Vector2:
	var off_var: Variant = marker.get("offset", Vector2.ZERO)
	var guide_offset: Vector2 = (off_var as Vector2) if off_var is Vector2 else Vector2.ZERO
	var follow_var: Variant = marker.get("follow", null)
	if follow_var is Node2D and is_instance_valid(follow_var):
		return (follow_var as Node2D).global_position + guide_offset
	var fixed_var: Variant = marker.get("fixed", Vector2.ZERO)
	var fixed_xy: Vector2 = (fixed_var as Vector2) if fixed_var is Vector2 else Vector2.ZERO
	return fixed_xy + guide_offset


func _is_task_guide_on_screen(screen_pos: Vector2, viewport_rect: Rect2) -> bool:
	return viewport_rect.has_point(screen_pos)


## 从摄像机可见矩形中心指向目标屏幕点的射线，与内边距矩形边界的第一个交点（目标在屏外时贴在镜头画面边缘）。
func _task_guide_screen_edge_point(center: Vector2, target_screen: Vector2, rect_min: Vector2, rect_max: Vector2) -> Vector2:
	var dir: Vector2 = target_screen - center
	if dir.length_squared() < 0.0001:
		return Vector2(
			clampf(center.x, rect_min.x, rect_max.x),
			clampf(center.y, rect_min.y, rect_max.y)
		)
	dir = dir.normalized()
	var tx: float = INF
	if dir.x > 0.00001:
		tx = (rect_max.x - center.x) / dir.x
	elif dir.x < -0.00001:
		tx = (rect_min.x - center.x) / dir.x
	var ty: float = INF
	if dir.y > 0.00001:
		ty = (rect_max.y - center.y) / dir.y
	elif dir.y < -0.00001:
		ty = (rect_min.y - center.y) / dir.y
	var t: float = minf(tx, ty)
	if t == INF or t < 0.0:
		return Vector2(
			clampf(center.x, rect_min.x, rect_max.x),
			clampf(center.y, rect_min.y, rect_max.y)
		)
	return center + dir * t


func _place_task_guide_marker_in_rect(marker: AnimatedSprite2D, center_screen: Vector2, viewport_rect: Rect2) -> void:
	var sz := Vector2(float(TASK_GUIDE_FRAME_W), float(TASK_GUIDE_FRAME_H))
	var half: Vector2 = sz * 0.5
	var pos: Vector2 = center_screen - half
	var x0: float = viewport_rect.position.x
	var y0: float = viewport_rect.position.y
	var x1: float = viewport_rect.position.x + viewport_rect.size.x - sz.x
	var y1: float = viewport_rect.position.y + viewport_rect.size.y - sz.y
	pos.x = clampf(pos.x, x0, maxf(x0, x1))
	pos.y = clampf(pos.y, y0, maxf(y0, y1))
	marker.position = pos


func _get_task_guide_alert_sprite_frames() -> SpriteFrames:
	if _task_guide_alert_sprite_frames != null:
		return _task_guide_alert_sprite_frames
	var sf := SpriteFrames.new()
	if not sf.has_animation(TASK_GUIDE_ANIM_NAME):
		sf.add_animation(TASK_GUIDE_ANIM_NAME)
	sf.set_animation_loop(TASK_GUIDE_ANIM_NAME, true)
	sf.set_animation_speed(TASK_GUIDE_ANIM_NAME, TASK_GUIDE_ANIM_FPS)
	for i in range(TASK_GUIDE_FRAME_COUNT):
		var at := AtlasTexture.new()
		at.atlas = TASK_GUIDE_ALERT_TEXTURE
		at.region = Rect2(float(i * TASK_GUIDE_FRAME_W), 0.0, float(TASK_GUIDE_FRAME_W), float(TASK_GUIDE_FRAME_H))
		sf.add_frame(TASK_GUIDE_ANIM_NAME, at, 1.0)
	_task_guide_alert_sprite_frames = sf
	return sf


func _get_task_guide_marker_sprite(index: int) -> AnimatedSprite2D:
	while _task_guide_marker_sprites.size() <= index:
		var spr := AnimatedSprite2D.new()
		spr.name = "TaskGuideMarker%d" % _task_guide_marker_sprites.size()
		spr.centered = false
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.sprite_frames = _get_task_guide_alert_sprite_frames()
		spr.animation = TASK_GUIDE_ANIM_NAME
		if task_guide_layer:
			task_guide_layer.add_child(spr)
		_task_guide_marker_sprites.append(spr)
	return _task_guide_marker_sprites[index]


func _hide_task_guide_marker_sprites_from(from_index: int) -> void:
	for i in range(from_index, _task_guide_marker_sprites.size()):
		var spr: AnimatedSprite2D = _task_guide_marker_sprites[i]
		spr.visible = false
		spr.stop()


func _hide_all_dynamic_task_guide_labels() -> void:
	_hide_task_guide_marker_sprites_from(0)


func _set_task_guide_markers_visible(top_visible: bool, bottom_visible: bool, left_visible: bool, right_visible: bool) -> void:
	if task_guide_top_label:
		task_guide_top_label.visible = top_visible
	if task_guide_bottom_label:
		task_guide_bottom_label.visible = bottom_visible
	if task_guide_left_label:
		task_guide_left_label.visible = left_visible
	if task_guide_right_label:
		task_guide_right_label.visible = right_visible


func show_next_wave_confirm(next_wave_index: int) -> void:
	if not next_wave_panel:
		return
	next_wave_panel.visible = true
	next_wave_panel.scale = Vector2(0.94, 0.94)
	next_wave_panel.modulate = Color(1, 1, 1, 0)
	if _next_wave_panel_tween:
		_next_wave_panel_tween.kill()
	_next_wave_panel_tween = create_tween()
	_next_wave_panel_tween.set_parallel(true)
	_next_wave_panel_tween.tween_property(next_wave_panel, "scale", Vector2.ONE, UE_SLOW).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_next_wave_panel_tween.tween_property(next_wave_panel, "modulate", Color(1, 1, 1, 1), UE_NORMAL).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if next_wave_button:
		next_wave_button.scale = Vector2.ONE
		_next_wave_button_hovered = false
	if next_wave_cancel_button:
		next_wave_cancel_button.scale = Vector2.ONE
	if next_wave_label:
		next_wave_label.text = "第 %d 波已结束\n确认开始第 %d 波" % [maxi(1, next_wave_index - 1), next_wave_index]


func hide_next_wave_confirm() -> void:
	if next_wave_panel:
		if _next_wave_panel_tween:
			_next_wave_panel_tween.kill()
		next_wave_panel.visible = false
		next_wave_panel.scale = Vector2.ONE
		next_wave_panel.modulate = Color.WHITE


func _on_next_wave_button_pressed() -> void:
	_play_next_wave_button_scale(NEXT_WAVE_PRESSED_SCALE, UE_FAST, Tween.TRANS_CUBIC, Tween.EASE_OUT)
	AudioEventBus.emit_request_play_ui_sound(UI_CLICK_CONFIG)
	hide_next_wave_confirm()
	next_wave_confirmed.emit()


func _on_next_wave_cancel_button_pressed() -> void:
	AudioEventBus.emit_request_play_ui_sound(UI_CLICK_CONFIG)
	hide_next_wave_confirm()


func _bind_next_wave_interactions() -> void:
	if not next_wave_button:
		return
	if not next_wave_button.mouse_entered.is_connected(_on_next_wave_button_mouse_entered):
		next_wave_button.mouse_entered.connect(_on_next_wave_button_mouse_entered)
	if not next_wave_button.mouse_exited.is_connected(_on_next_wave_button_mouse_exited):
		next_wave_button.mouse_exited.connect(_on_next_wave_button_mouse_exited)
	if not next_wave_button.button_down.is_connected(_on_next_wave_button_down):
		next_wave_button.button_down.connect(_on_next_wave_button_down)
	if not next_wave_button.button_up.is_connected(_on_next_wave_button_up):
		next_wave_button.button_up.connect(_on_next_wave_button_up)


func _on_next_wave_button_mouse_entered() -> void:
	_next_wave_button_hovered = true
	AudioEventBus.emit_request_play_ui_sound(UI_HOVER_CONFIG)
	_play_next_wave_button_scale(NEXT_WAVE_HOVER_SCALE, UE_FAST, Tween.TRANS_CUBIC, Tween.EASE_OUT)


func _on_next_wave_button_mouse_exited() -> void:
	_next_wave_button_hovered = false
	_play_next_wave_button_scale(Vector2.ONE, UE_FAST, Tween.TRANS_CUBIC, Tween.EASE_OUT)


func _on_next_wave_button_down() -> void:
	_play_next_wave_button_scale(NEXT_WAVE_PRESSED_SCALE, UE_FAST, Tween.TRANS_CUBIC, Tween.EASE_OUT)


func _on_next_wave_button_up() -> void:
	var target_scale: Vector2 = Vector2.ONE
	if _next_wave_button_hovered:
		target_scale = NEXT_WAVE_HOVER_SCALE
	_play_next_wave_button_scale(target_scale, UE_NORMAL, Tween.TRANS_BACK, Tween.EASE_OUT)


func _play_next_wave_button_scale(target_scale: Vector2, duration: float, trans: Tween.TransitionType, ease_type: Tween.EaseType) -> void:
	if not next_wave_button:
		return
	if _next_wave_button_tween:
		_next_wave_button_tween.kill()
	_next_wave_button_tween = create_tween()
	_next_wave_button_tween.tween_property(next_wave_button, "scale", target_scale, duration).set_trans(trans).set_ease(ease_type)


func _play_result_audio(text: String) -> void:
	var normalized: String = text.strip_edges().to_lower()
	if normalized == "victory":
		AudioEventBus.emit_request_play_ui_sound(RESULT_VICTORY_CONFIG)
		return
	if normalized == "defeat":
		AudioEventBus.emit_request_play_ui_sound(RESULT_DEFEAT_CONFIG)


func _on_progression_initialized(entity: Node, current_level: int, _max_level: int, current_exp: int, required_exp: int) -> void:
	if not _is_character_entity(entity):
		return
	_current_level = maxi(1, current_level)
	_current_exp = maxi(0, current_exp)
	_required_exp = maxi(0, required_exp)
	_refresh_exp_text()
	_set_exp_ratio(_calc_ratio(current_exp, required_exp))


func _on_experience_changed(entity: Node, current_exp: int, required_exp: int, fill_ratio: float) -> void:
	# 与 [_on_level_up] 一致：主控实体可能尚未加入「character」组，仅用组判断会静默丢弃整条经验更新（含飘字）。
	var in_char_group: bool = _is_character_entity(entity)
	var tracked_match: bool = _tracked_character != null and entity == _tracked_character
	var accept_exp: bool = in_char_group or tracked_match
	if not accept_exp:
		return
	var gained_exp: int = maxi(0, current_exp - _current_exp)
	if gained_exp > 0:
		var exp_spawn: Vector2 = _float_text_spawn_over_entity(entity, EXP_FLOAT_OFFSET_Y)
		var has_anchor: bool = _has_float_text_world_anchor(entity)
		# 勿用 [code]spawn != Vector2.ZERO[/code]：角色在世界原点且偏移为 0 时合法，会被误跳过。
		if has_anchor:
			FloatText.show_experience_gain_text(gained_exp, exp_spawn, false)
	_current_exp = maxi(0, current_exp)
	_required_exp = maxi(0, required_exp)
	_refresh_exp_text()
	_set_exp_ratio(fill_ratio)


func _on_level_up(entity: Node, _old_level: int, new_level: int) -> void:
	if entity == null:
		return
	# 与分组双重校验：避免仅依赖「character」组时，主控实体未入组或引用不一致导致静默 return、飘字永远不播。
	var accept: bool = _is_character_entity(entity)
	if _tracked_character != null:
		accept = accept or (entity == _tracked_character)
	if not accept:
		return
	_current_level = maxi(1, new_level)
	_refresh_exp_text()
	var spawn_pos: Vector2 = _float_text_spawn_over_entity(entity, LEVEL_UP_FLOAT_OFFSET_Y)
	if _has_float_text_world_anchor(entity):
		FloatText.show_level_up_text(_current_level, spawn_pos, false)


func _refresh_exp_text() -> void:
	if level_inline_label:
		level_inline_label.text = "Lv.%d" % _current_level
	if exp_text_label:
		exp_text_label.text = "%d / %d" % [_current_exp, _required_exp]


func _set_exp_ratio(fill_ratio: float) -> void:
	if exp_bar:
		exp_bar.value = clampf(fill_ratio, 0.0, 1.0)


func _calc_ratio(current_exp: int, required_exp: int) -> float:
	if required_exp <= 0:
		return 0.0
	return clampf(float(current_exp) / float(required_exp), 0.0, 1.0)


func _is_character_entity(entity: Node) -> bool:
	return entity != null and entity.is_in_group("character")


## 是否存在可用于世界坐标飘字的 [Node2D]（事件实体或已跟踪主控）；与 [method _float_text_spawn_over_entity] 的回落一致。
func _has_float_text_world_anchor(entity: Node) -> bool:
	return entity is Node2D or (_tracked_character is Node2D)


## 经验/升级飘字：锚在**实体世界坐标**（与重构前使用角色头顶回退路径一致），经 [FloatText._world_to_screen] 转到屏幕；[param offset_y] 沿用 [constant EXP_FLOAT_OFFSET_Y] / [constant LEVEL_UP_FLOAT_OFFSET_Y]。
func _float_text_spawn_over_entity(target: Node, offset_y: float) -> Vector2:
	if target is Node2D:
		return (target as Node2D).global_position + Vector2(0.0, offset_y)
	if _tracked_character is Node2D:
		return (_tracked_character as Node2D).global_position + Vector2(0.0, offset_y)
	return Vector2.ZERO


func _on_character_ready(character: Node) -> void:
	if not (character is Entity):
		return
	if _tracked_character != null and _tracked_character != character:
		_disconnect_tracked_cast_failed_signal()
	_tracked_character = character as Entity
	_current_level = maxi(1, int(_tracked_character.current_level))
	_current_exp = maxi(0, int(_tracked_character.current_exp))
	_required_exp = maxi(0, int(_tracked_character.required_exp))
	_refresh_exp_text()
	_set_exp_ratio(_tracked_character.get_exp_fill_ratio())
	_available_skill_points = int(_tracked_character.get_available_skill_points())
	_refresh_upgrade_hint()

	# 连接技能施放失败信号，由此层负责飘字提示
	var ac: AbilityController = _tracked_character.get_component(AbilityController) as AbilityController
	if ac:
		_tracked_ability_controller = ac
		if not ac.cast_failed.is_connected(_on_cast_failed):
			ac.cast_failed.connect(_on_cast_failed)


func _disconnect_tracked_cast_failed_signal() -> void:
	if _tracked_ability_controller and _tracked_ability_controller.cast_failed.is_connected(_on_cast_failed):
		_tracked_ability_controller.cast_failed.disconnect(_on_cast_failed)
	_tracked_ability_controller = null


## 技能施放失败时显示飘字提示（接管自 AbilityController）
func _on_cast_failed(reason: int, _ability: Ability, hint: int) -> void:
	if not _tracked_character or not (_tracked_character is Node2D):
		return
	var pos: Vector2 = (_tracked_character as Node2D).global_position
	match reason:
		AbilityController.CastFailReason.NO_TARGET:
			var msg: String
			match hint:
				AbilityTargetSearcher.TargetType.UNIT_TARGET:
					msg = "需要选中敌人"
				AbilityTargetSearcher.TargetType.AUTO_NEAREST:
					msg = "周围没有目标"
				AbilityTargetSearcher.TargetType.GROUND_TARGET:
					msg = "请选择目标位置"
				AbilityTargetSearcher.TargetType.DIRECTION:
					msg = "请选择方向"
				_:
					msg = "无法施放"
			FloatText.show_with_style(FloatTextStyleTypes.Id.CAST_FAIL_NO_TARGET, msg, pos)
		AbilityController.CastFailReason.TARGET_OUT_OF_RANGE:
			FloatText.show_with_style(FloatTextStyleTypes.Id.CAST_FAIL_OUT_OF_RANGE, "目标超出范围", pos)
		AbilityController.CastFailReason.ENERGY_NOT_ENOUGH:
			FloatText.show_with_style(FloatTextStyleTypes.Id.CAST_FAIL_ENERGY, "能量不足", pos)
		AbilityController.CastFailReason.STAMINA_NOT_ENOUGH:
			FloatText.show_with_style(FloatTextStyleTypes.Id.CAST_FAIL_STAMINA, "体力不足", pos)
		AbilityController.CastFailReason.COOLDOWN:
			FloatText.show_with_style(FloatTextStyleTypes.Id.CAST_FAIL_COOLDOWN, "技能冷却中", pos)
		AbilityController.CastFailReason.SKILL_NOT_ACTIVATED:
			FloatText.show_with_style(FloatTextStyleTypes.Id.CAST_FAIL_SKILL_NOT_ACTIVATED, "技能未激活", pos)
		AbilityController.CastFailReason.NO_AMMO:
			FloatText.show_with_style(FloatTextStyleTypes.Id.CAST_FAIL_NO_AMMO, "子弹不足", pos)
		AbilityController.CastFailReason.JAMMED:
			FloatText.show_with_style(FloatTextStyleTypes.Id.JAM_MALFUNCTION, "子弹卡壳", pos)
		AbilityController.CastFailReason.NO_RESERVE_AMMO:
			FloatText.show_with_style(FloatTextStyleTypes.Id.CAST_FAIL_NO_RESERVE_AMMO, "备弹不足", pos)
		AbilityController.CastFailReason.RELOADING:
			FloatText.show_with_style(FloatTextStyleTypes.Id.CAST_FAIL_RELOADING, "换子弹中", pos)


func _on_combat_ui_float_text(world_position: Vector2, message: String, style_id: FloatTextStyleTypes.Id) -> void:
	FloatText.show_with_style(style_id, message, world_position)


func _on_skill_points_changed(entity: Node, available_points: int) -> void:
	if not _is_character_entity(entity):
		return
	if _tracked_character and entity != _tracked_character:
		return
	_available_skill_points = maxi(0, available_points)
	_refresh_upgrade_hint()


func _on_global_skill_upgrade_state_changed(entity: Node, _can_upgrade_any: bool) -> void:
	if not _is_character_entity(entity):
		return
	if _tracked_character and entity != _tracked_character:
		return
	_refresh_upgrade_hint()


func _on_progression_request_rejected(entity_instance_id: int, reason: int, request_kind: int, _payload_key: StringName) -> void:
	if _tracked_character == null:
		return
	if _tracked_character.get_instance_id() != entity_instance_id:
		return
	_progression_reject_total += 1
	_progression_reject_by_reason[reason] = int(_progression_reject_by_reason.get(reason, 0)) + 1
	_progression_reject_by_kind[request_kind] = int(_progression_reject_by_kind.get(request_kind, 0)) + 1
	_refresh_progression_debug_overlay()
	var pos: Vector2 = (_tracked_character as Node2D).global_position
	var msg: String = ""
	match request_kind:
		ProgressionRejectReasonScript.RequestKind.SKILL_UPGRADE:
			match reason:
				ProgressionRejectReasonScript.Type.SKILL_POINTS_NOT_ENOUGH:
					msg = "技能点不足"
				ProgressionRejectReasonScript.Type.SKILL_MAX_LEVEL:
					msg = "技能已满级"
				ProgressionRejectReasonScript.Type.SKILL_FIXED_LEVEL:
					msg = "该技能不可升级"
				ProgressionRejectReasonScript.Type.SKILL_NOT_FOUND:
					msg = "技能不存在"
				_:
					msg = "升级失败"
		ProgressionRejectReasonScript.RequestKind.ATTRIBUTE_SELECT_OPEN:
			match reason:
				ProgressionRejectReasonScript.Type.SKILL_POINTS_NOT_ENOUGH:
					msg = "技能点不足"
				ProgressionRejectReasonScript.Type.ATTRIBUTE_NOT_UNLOCKED:
					msg = "等级不足，暂未解锁"
				ProgressionRejectReasonScript.Type.ATTRIBUTE_POOL_EMPTY, ProgressionRejectReasonScript.Type.ATTRIBUTE_OPTIONS_EMPTY:
					msg = "暂无可选属性"
				_:
					msg = "属性选择不可用"
		ProgressionRejectReasonScript.RequestKind.ATTRIBUTE_SELECT_APPLY:
			match reason:
				ProgressionRejectReasonScript.Type.SKILL_POINTS_NOT_ENOUGH:
					msg = "技能点不足"
				ProgressionRejectReasonScript.Type.MISSING_STAT_CONTAINER:
					msg = "属性应用失败"
				ProgressionRejectReasonScript.Type.INVALID_OPTION:
					msg = "无效的属性选项"
				_:
					msg = "属性应用失败"
		ProgressionRejectReasonScript.RequestKind.GRANT_EXPERIENCE:
			match reason:
				ProgressionRejectReasonScript.Type.INVALID_EXP_AMOUNT:
					msg = "经验数值无效"
				ProgressionRejectReasonScript.Type.ALREADY_MAX_LEVEL:
					msg = "已满级"
				_:
					msg = "经验发放失败"
		_:
			msg = "养成请求失败"
	if msg.is_empty():
		return
	FloatText.show_with_style(FloatTextStyleTypes.Id.COMBAT_UI_NEUTRAL, msg, pos)


func _setup_progression_debug_overlay() -> void:
	if not show_progression_reject_debug_overlay:
		return
	if not OS.is_debug_build():
		return
	_progression_debug_label = Label.new()
	_progression_debug_label.name = "ProgressionRejectDebugOverlay"
	_progression_debug_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progression_debug_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_progression_debug_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_progression_debug_label.position = Vector2(18, 18)
	_progression_debug_label.z_index = 1000
	_progression_debug_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.35, 0.95))
	_progression_debug_label.add_theme_color_override("font_outline_color", Color(0.06, 0.06, 0.06, 0.95))
	_progression_debug_label.add_theme_constant_override("outline_size", 2)
	add_child(_progression_debug_label)
	_refresh_progression_debug_overlay()


func _refresh_progression_debug_overlay() -> void:
	if _progression_debug_label == null:
		return
	var reason_lines: Array[String] = []
	for reason_key in _progression_reject_by_reason.keys():
		reason_lines.append("%s=%d" % [str(reason_key), int(_progression_reject_by_reason[reason_key])])
	reason_lines.sort()
	var kind_lines: Array[String] = []
	for kind_key in _progression_reject_by_kind.keys():
		kind_lines.append("%s=%d" % [str(kind_key), int(_progression_reject_by_kind[kind_key])])
	kind_lines.sort()
	var reason_text: String = ", ".join(reason_lines)
	var kind_text: String = ", ".join(kind_lines)
	if reason_text.is_empty():
		reason_text = "-"
	if kind_text.is_empty():
		kind_text = "-"
	_progression_debug_label.text = (
		"[DEBUG] ProgressionReject total=%d\nreason: %s\nkind: %s"
		% [_progression_reject_total, reason_text, kind_text]
	)


## 「升级！」浮字仅在有**可消耗技能点升级**的槽位时显示；换弹等 [member AbilityStats.fixed_skill_level_no_points] 技能不参与判断，避免误盖在 X 槽上。
func _entity_has_point_spending_skill_upgrade(ent: Entity) -> bool:
	if ent == null:
		return false
	if ent.has_method("has_point_spending_skill_upgrade_available"):
		return bool(ent.call("has_point_spending_skill_upgrade_available"))
	return false


func _refresh_upgrade_hint() -> void:
	if not upgrade_hint_label:
		return
	var eligible: bool = (
		_tracked_character != null
		and _entity_has_point_spending_skill_upgrade(_tracked_character)
	)
	var should_show: bool = _available_skill_points > 0 and eligible
	upgrade_hint_label.text = "升级！+%d" % _available_skill_points
	if _last_upgrade_hint_visible != should_show:
		_last_upgrade_hint_visible = should_show
		if should_show:
			_play_upgrade_hint_appear()
		else:
			_upgrade_hint_pulse_time = 0.0
			upgrade_hint_label.scale = _upgrade_hint_base_scale
			upgrade_hint_label.modulate = _upgrade_hint_base_modulate
	upgrade_hint_label.visible = should_show
	_refresh_hud_process_state()


func _update_upgrade_hint_attention(delta: float) -> void:
	if not upgrade_hint_label or not upgrade_hint_label.visible:
		return
	_upgrade_hint_pulse_time += delta
	var pulse: float = 0.5 + 0.5 * sin(_upgrade_hint_pulse_time * 5.8)
	upgrade_hint_label.scale = _upgrade_hint_base_scale * (1.0 + pulse * 0.05)
	upgrade_hint_label.modulate = _upgrade_hint_base_modulate.lerp(Color(1.0, 0.97, 0.72, 1.0), pulse * 0.65)


func _play_upgrade_hint_appear() -> void:
	if not upgrade_hint_label:
		return
	upgrade_hint_label.scale = _upgrade_hint_base_scale * 0.88
	upgrade_hint_label.modulate = Color(1.0, 0.96, 0.7, 1.0)
	var tween := create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_BACK)
	tween.tween_property(upgrade_hint_label, "scale", _upgrade_hint_base_scale * 1.12, 0.1)
	tween.tween_property(upgrade_hint_label, "scale", _upgrade_hint_base_scale, 0.14)
