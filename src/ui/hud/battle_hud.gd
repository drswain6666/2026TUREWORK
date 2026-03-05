## 战斗界面 (Battle HUD)
##
## 战斗场景的 UI 容器，包含所有战斗相关 UI。
## [br]在场景编辑器中调整各 UI 的位置和大小。
class_name BattleHUD
extends CanvasLayer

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


func _ready() -> void:
	if fps_label:
		fps_label.visible = show_fps
	if timer_label:
		timer_label.visible = false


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
	timer_label.text = "Time: %d" % clamped_seconds


func show_result_text(text: String) -> void:
	if not timer_label:
		return
	timer_label.visible = true
	timer_label.text = text
