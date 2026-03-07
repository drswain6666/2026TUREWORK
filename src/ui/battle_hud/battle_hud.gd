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
## 下一波确认面板
@export var next_wave_panel: Control
## 下一波确认文案
@export var next_wave_label: Label
## 下一波确认按钮
@export var next_wave_button: Button

var _last_timer_text: String = ""


func _ready() -> void:
	if fps_label:
		fps_label.visible = show_fps
	if timer_label:
		timer_label.visible = false
	if next_wave_panel:
		next_wave_panel.visible = false
	if next_wave_button and not next_wave_button.pressed.is_connected(_on_next_wave_button_pressed):
		next_wave_button.pressed.connect(_on_next_wave_button_pressed)


func _process(_delta: float) -> void:
	if fps_label and show_fps:
		fps_label.text = "FPS: %d" % Engine.get_frames_per_second()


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
