## 战斗界面 (Battle HUD)
##
## 战斗场景的 UI 容器，包含所有战斗相关 UI。
## [br]在场景编辑器中调整各 UI 的位置和大小。
class_name BattleHUD
extends CanvasLayer

const InventoryRuntimeScript = preload("res://src/core/runtime/inventory_runtime.gd")

signal next_wave_confirmed()

## FPS 标签
@export var fps_label: Label

## 是否显示 FPS
@export var show_fps: bool = true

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

const UE_FAST: float = 0.08
const UE_NORMAL: float = 0.12
const UE_SLOW: float = 0.18
const NEXT_WAVE_HOVER_SCALE: Vector2 = Vector2(1.04, 1.04)
const NEXT_WAVE_PRESSED_SCALE: Vector2 = Vector2(0.97, 0.97)
const EXP_FLOAT_OFFSET_Y: float = 0.0
const LEVEL_UP_FLOAT_OFFSET_Y: float = -50.0
const UI_CLICK_CONFIG: AudioConfig = preload("res://resources/audio/configs/ui_click.tres")
const UI_HOVER_CONFIG: AudioConfig = preload("res://resources/audio/configs/ui_hover.tres")
const RESULT_VICTORY_CONFIG: AudioConfig = preload("res://resources/audio/configs/result_victory.tres")
const RESULT_DEFEAT_CONFIG: AudioConfig = preload("res://resources/audio/configs/result_defeat.tres")

var _last_timer_text: String = ""
var _current_level: int = 1
var _current_exp: int = 0
var _required_exp: int = 0
var _tracked_character: Entity = null
var _tracked_ability_controller: AbilityController = null
var _available_skill_points: int = 0
var _can_upgrade_any: bool = false
var _last_upgrade_hint_visible: bool = false
var _upgrade_hint_pulse_time: float = 0.0
var _upgrade_hint_base_scale: Vector2 = Vector2.ONE
var _upgrade_hint_base_modulate: Color = Color.WHITE
var _next_wave_panel_tween: Tween = null
var _next_wave_button_tween: Tween = null
var _next_wave_button_hovered: bool = false


func _ready() -> void:
	if fps_label:
		fps_label.visible = show_fps
	if timer_label:
		timer_label.visible = timer_label_ui_enabled
	if next_wave_panel:
		next_wave_panel.visible = false
	if next_wave_button and not next_wave_button.pressed.is_connected(_on_next_wave_button_pressed):
		next_wave_button.pressed.connect(_on_next_wave_button_pressed)
	if next_wave_cancel_button and not next_wave_cancel_button.pressed.is_connected(_on_next_wave_cancel_button_pressed):
		next_wave_cancel_button.pressed.connect(_on_next_wave_cancel_button_pressed)
	_bind_next_wave_interactions()
	_bind_event_bus()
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
	if not ProgressionEventBus.skill_points_changed.is_connected(_on_skill_points_changed):
		ProgressionEventBus.skill_points_changed.connect(_on_skill_points_changed)
	if not ProgressionEventBus.global_skill_upgrade_state_changed.is_connected(_on_global_skill_upgrade_state_changed):
		ProgressionEventBus.global_skill_upgrade_state_changed.connect(_on_global_skill_upgrade_state_changed)


func _unbind_event_bus() -> void:
	if ProgressionEventBus.progression_initialized.is_connected(_on_progression_initialized):
		ProgressionEventBus.progression_initialized.disconnect(_on_progression_initialized)
	if ProgressionEventBus.experience_changed.is_connected(_on_experience_changed):
		ProgressionEventBus.experience_changed.disconnect(_on_experience_changed)
	if ProgressionEventBus.level_up.is_connected(_on_level_up):
		ProgressionEventBus.level_up.disconnect(_on_level_up)
	if CombatEventBus.character_ready.is_connected(_on_character_ready):
		CombatEventBus.character_ready.disconnect(_on_character_ready)
	if ProgressionEventBus.skill_points_changed.is_connected(_on_skill_points_changed):
		ProgressionEventBus.skill_points_changed.disconnect(_on_skill_points_changed)
	if ProgressionEventBus.global_skill_upgrade_state_changed.is_connected(_on_global_skill_upgrade_state_changed):
		ProgressionEventBus.global_skill_upgrade_state_changed.disconnect(_on_global_skill_upgrade_state_changed)


func _process(_delta: float) -> void:
	if fps_label and show_fps:
		fps_label.text = "FPS: %d" % Engine.get_frames_per_second()
	if upgrade_hint_label and upgrade_hint_label.visible:
		_update_upgrade_hint_attention(_delta)


func _refresh_hud_process_state() -> void:
	var need: bool = show_fps and fps_label != null
	if upgrade_hint_label and upgrade_hint_label.visible:
		need = true
	set_process(need)


func set_level_time_remaining(remaining_seconds: float) -> void:
	if not timer_label_ui_enabled or not timer_label:
		return
	var clamped_seconds: int = maxi(0, ceili(remaining_seconds))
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
	AudioController.play_ui(UI_CLICK_CONFIG)
	hide_next_wave_confirm()
	next_wave_confirmed.emit()


func _on_next_wave_cancel_button_pressed() -> void:
	AudioController.play_ui(UI_CLICK_CONFIG)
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
	AudioController.play_ui(UI_HOVER_CONFIG)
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
		AudioController.play_ui(RESULT_VICTORY_CONFIG)
		return
	if normalized == "defeat":
		AudioController.play_ui(RESULT_DEFEAT_CONFIG)


func _on_progression_initialized(entity: Node, current_level: int, _max_level: int, current_exp: int, required_exp: int) -> void:
	if not _is_character_entity(entity):
		return
	_current_level = maxi(1, current_level)
	_current_exp = maxi(0, current_exp)
	_required_exp = maxi(0, required_exp)
	_refresh_exp_text()
	_set_exp_ratio(_calc_ratio(current_exp, required_exp))


func _on_experience_changed(entity: Node, current_exp: int, required_exp: int, fill_ratio: float) -> void:
	if not _is_character_entity(entity):
		return
	var gained_exp: int = maxi(0, current_exp - _current_exp)
	if gained_exp > 0:
		FloatText.show_experience_gain_text(gained_exp, _get_exp_float_text_spawn_pos())
	_current_exp = maxi(0, current_exp)
	_required_exp = maxi(0, required_exp)
	_refresh_exp_text()
	_set_exp_ratio(fill_ratio)


func _on_level_up(entity: Node, _old_level: int, new_level: int) -> void:
	if not _is_character_entity(entity):
		return
	_current_level = maxi(1, new_level)
	_refresh_exp_text()
	FloatText.show_level_up_text(_current_level, _get_level_up_float_text_spawn_pos())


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


func _get_exp_float_text_spawn_pos() -> Vector2:
	if not _tracked_character or not (_tracked_character is Node2D):
		return Vector2.ZERO
	return (_tracked_character as Node2D).global_position + Vector2(0, EXP_FLOAT_OFFSET_Y)


func _get_level_up_float_text_spawn_pos() -> Vector2:
	if not _tracked_character or not (_tracked_character is Node2D):
		return Vector2.ZERO
	return (_tracked_character as Node2D).global_position + Vector2(0, LEVEL_UP_FLOAT_OFFSET_Y)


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
	_can_upgrade_any = false
	var all_states: Dictionary = _tracked_character.get_all_skill_states()
	for skill_id in all_states.keys():
		var state: Dictionary = all_states[skill_id]
		if bool(state.get("can_upgrade", false)):
			_can_upgrade_any = true
			break
	_refresh_upgrade_hint()

	InventoryRuntimeScript.set_owner_entity(_tracked_character)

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
			FloatText.show(msg, pos, Color.YELLOW)
		AbilityController.CastFailReason.TARGET_OUT_OF_RANGE:
			FloatText.show("目标超出范围", pos, Color.ORANGE)
		AbilityController.CastFailReason.ENERGY_NOT_ENOUGH:
			FloatText.show("能量不足", pos, Color.CORAL)
		AbilityController.CastFailReason.COOLDOWN:
			FloatText.show("技能冷却中", pos, Color.CORAL)
		AbilityController.CastFailReason.SKILL_NOT_ACTIVATED:
			FloatText.show("技能未激活", pos, Color.LIGHT_YELLOW)


func _on_skill_points_changed(entity: Node, available_points: int) -> void:
	if not _is_character_entity(entity):
		return
	if _tracked_character and entity != _tracked_character:
		return
	_available_skill_points = maxi(0, available_points)
	_refresh_upgrade_hint()


func _on_global_skill_upgrade_state_changed(entity: Node, can_upgrade_any: bool) -> void:
	if not _is_character_entity(entity):
		return
	if _tracked_character and entity != _tracked_character:
		return
	_can_upgrade_any = can_upgrade_any
	_refresh_upgrade_hint()


func _refresh_upgrade_hint() -> void:
	if not upgrade_hint_label:
		return
	var should_show: bool = _available_skill_points > 0 and _can_upgrade_any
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
