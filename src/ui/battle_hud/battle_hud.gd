## 战斗界面 (Battle HUD)
##
## 战斗场景的 UI 容器，包含所有战斗相关 UI。
## [br]在场景编辑器中调整各 UI 的位置和大小。
class_name BattleHUD
extends CanvasLayer

signal next_wave_confirmed()

## FPS 标签
@export var fps_label: Label

## 是否显示 FPS
@export var show_fps: bool = true

## 技能栏（用于绑定玩家技能）
@export var spell_bar: Control

## 屏幕转场遮罩
@export var screen_transition: ColorRect

## 关卡倒计时标签
@export var timer_label: Label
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

var _last_timer_text: String = ""
var _current_level: int = 1
var _current_exp: int = 0
var _required_exp: int = 0
var _tracked_character: Entity = null
var _available_skill_points: int = 0
var _can_upgrade_any: bool = false
var _last_upgrade_hint_visible: bool = false
var _upgrade_hint_pulse_time: float = 0.0
var _upgrade_hint_base_scale: Vector2 = Vector2.ONE
var _upgrade_hint_base_modulate: Color = Color.WHITE


func _ready() -> void:
	if fps_label:
		fps_label.visible = show_fps
	if timer_label:
		timer_label.visible = false
	if next_wave_panel:
		next_wave_panel.visible = false
	if next_wave_button and not next_wave_button.pressed.is_connected(_on_next_wave_button_pressed):
		next_wave_button.pressed.connect(_on_next_wave_button_pressed)
	if not EventBus.progression_initialized.is_connected(_on_progression_initialized):
		EventBus.progression_initialized.connect(_on_progression_initialized)
	if not EventBus.experience_changed.is_connected(_on_experience_changed):
		EventBus.experience_changed.connect(_on_experience_changed)
	if not EventBus.level_up.is_connected(_on_level_up):
		EventBus.level_up.connect(_on_level_up)
	if not EventBus.character_ready.is_connected(_on_character_ready):
		EventBus.character_ready.connect(_on_character_ready)
	if not EventBus.skill_points_changed.is_connected(_on_skill_points_changed):
		EventBus.skill_points_changed.connect(_on_skill_points_changed)
	if not EventBus.global_skill_upgrade_state_changed.is_connected(_on_global_skill_upgrade_state_changed):
		EventBus.global_skill_upgrade_state_changed.connect(_on_global_skill_upgrade_state_changed)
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

	var character := get_tree().get_first_node_in_group("character") as Entity
	if character:
		_on_character_ready(character)


func _process(_delta: float) -> void:
	if fps_label and show_fps:
		fps_label.text = "FPS: %d" % Engine.get_frames_per_second()
	_update_upgrade_hint_attention(_delta)


## 暂停按钮回调
func _on_pause_btn_pressed() -> void:
	get_tree().paused = true


func set_level_time_remaining(remaining_seconds: float) -> void:
	if not timer_label:
		return
	var clamped_seconds: int = maxi(0, ceili(remaining_seconds))
	timer_label.visible = true
	var next_text: String = "Time: %d" % clamped_seconds
	if _last_timer_text != next_text:
		_last_timer_text = next_text
		timer_label.text = next_text


func show_result_text(text: String) -> void:
	if not timer_label:
		return
	timer_label.visible = true
	if _last_timer_text != text:
		_last_timer_text = text
		timer_label.text = text


func show_next_wave_confirm(next_wave_index: int) -> void:
	if not next_wave_panel:
		return
	next_wave_panel.visible = true
	if next_wave_label:
		next_wave_label.text = "第 %d 波已结束\n确认开始第 %d 波" % [maxi(1, next_wave_index - 1), next_wave_index]


func hide_next_wave_confirm() -> void:
	if next_wave_panel:
		next_wave_panel.visible = false


func _on_next_wave_button_pressed() -> void:
	hide_next_wave_confirm()
	next_wave_confirmed.emit()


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
	_current_exp = maxi(0, current_exp)
	_required_exp = maxi(0, required_exp)
	_refresh_exp_text()
	_set_exp_ratio(fill_ratio)


func _on_level_up(entity: Node, _old_level: int, new_level: int) -> void:
	if not _is_character_entity(entity):
		return
	_current_level = maxi(1, new_level)
	_refresh_exp_text()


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


func _on_character_ready(character: Node) -> void:
	if not (character is Entity):
		return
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

	# 连接技能施放失败信号，由此层负责飘字提示
	var ac: AbilityController = _tracked_character.get_component(AbilityController) as AbilityController
	if ac and not ac.cast_failed.is_connected(_on_cast_failed):
		ac.cast_failed.connect(_on_cast_failed)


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
		3: # AbilityController.CastFailReason.COOLDOWN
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
