## 英雄选择界面 (Hero Select)
##
## 让玩家选择英雄。
class_name HeroSelect
extends Control

const UI_CLICK_CONFIG: AudioConfig = preload("res://resources/audio/configs/ui_click.tres")
const UI_HOVER_CONFIG: AudioConfig = preload("res://resources/audio/configs/ui_hover.tres")

## 英雄选择完成信号（传递 hero_id）
signal hero_selected(hero_id: String)

@onready var garen_button: Button = %GarenButton
@onready var vayne_button: Button = %VayneButton
@onready var xiaopao_button: Button = %XiaopaoButton
@onready var main_card: Control = %MainCard
@onready var _buttons: Array[Button] = [garen_button, vayne_button, xiaopao_button]

## 按钮缩放反馈配置
const HOVER_SCALE: Vector2 = Vector2(1.03, 1.03)
const PRESS_SCALE: Vector2 = Vector2(0.96, 0.96)
const DEFAULT_SCALE: Vector2 = Vector2.ONE

## key=按钮实例ID，value=当前缩放 tween（防止同按钮动画叠加）
var _button_tweens: Dictionary = {}
## 过场期间禁止重复选择，避免重复发信号
var _is_transitioning: bool = false


## 初始化界面动画、按钮反馈与选择事件。
func _ready() -> void:
	# 直接显示，不做界面过渡动画。
	modulate.a = 1.0
	if main_card:
		main_card.scale = Vector2.ONE
		main_card.modulate.a = 1.0
	# 确保按钮连接
	for btn in _buttons:
		_wire_button_feedback(btn)
	if garen_button and not garen_button.pressed.is_connected(_on_garen_button_pressed):
		garen_button.pressed.connect(_on_garen_button_pressed)
	if vayne_button and not vayne_button.pressed.is_connected(_on_vayne_button_pressed):
		vayne_button.pressed.connect(_on_vayne_button_pressed)
	if xiaopao_button and not xiaopao_button.pressed.is_connected(_on_xiaopao_button_pressed):
		xiaopao_button.pressed.connect(_on_xiaopao_button_pressed)


## 选择盖伦并退出当前界面。
func _on_garen_button_pressed() -> void:
	if _is_transitioning:
		return
	_play_ui_click()
	_is_transitioning = true
	hero_selected.emit("garen")


## 选择薇恩并退出当前界面。
func _on_vayne_button_pressed() -> void:
	if _is_transitioning:
		return
	_play_ui_click()
	_is_transitioning = true
	hero_selected.emit("vayne")


func _on_xiaopao_button_pressed() -> void:
	if _is_transitioning:
		return
	_play_ui_click()
	_is_transitioning = true
	hero_selected.emit("xiaopao")


## 注册单个按钮的悬停/按压反馈。
func _wire_button_feedback(btn: Button) -> void:
	if btn == null:
		return
	_update_button_pivot(btn)
	if not btn.mouse_entered.is_connected(_on_button_mouse_entered.bind(btn)):
		btn.mouse_entered.connect(_on_button_mouse_entered.bind(btn))
	if not btn.mouse_exited.is_connected(_on_button_mouse_exited.bind(btn)):
		btn.mouse_exited.connect(_on_button_mouse_exited.bind(btn))
	if not btn.button_down.is_connected(_on_button_down.bind(btn)):
		btn.button_down.connect(_on_button_down.bind(btn))
	if not btn.button_up.is_connected(_on_button_up.bind(btn)):
		btn.button_up.connect(_on_button_up.bind(btn))
	if not btn.resized.is_connected(_on_button_resized.bind(btn)):
		btn.resized.connect(_on_button_resized.bind(btn))


## 鼠标进入按钮时放大。
func _on_button_mouse_entered(btn: Button) -> void:
	if _is_transitioning:
		return
	_play_ui_hover()
	_animate_button_scale(btn, HOVER_SCALE, 0.09)


## 鼠标离开按钮时恢复。
func _on_button_mouse_exited(btn: Button) -> void:
	if _is_transitioning:
		return
	_animate_button_scale(btn, DEFAULT_SCALE, 0.11)


## 按压按钮时缩小形成手感。
func _on_button_down(btn: Button) -> void:
	if _is_transitioning:
		return
	_animate_button_scale(btn, PRESS_SCALE, 0.05)


## 抬起按钮后根据鼠标位置恢复到悬停或默认。
func _on_button_up(btn: Button) -> void:
	if _is_transitioning:
		return
	if btn.get_global_rect().has_point(get_viewport().get_mouse_position()):
		_animate_button_scale(btn, HOVER_SCALE, 0.08)
	else:
		_animate_button_scale(btn, DEFAULT_SCALE, 0.1)


## 执行按钮缩放动画（先终止旧动画再启动新动画）。
func _animate_button_scale(btn: Button, target: Vector2, duration: float) -> void:
	if btn == null:
		return
	var key: int = btn.get_instance_id()
	var old_tween: Tween = _button_tweens.get(key, null)
	if old_tween and old_tween.is_valid():
		old_tween.kill()
	var tween := create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_BACK)
	tween.tween_property(btn, "scale", target, duration)
	_button_tweens[key] = tween


## 点击脉冲动画（纯视觉反馈）。
func _play_click_pulse(btn: Button) -> void:
	if btn == null:
		return
	var tween := create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_BACK)
	tween.tween_property(btn, "scale", Vector2(1.08, 1.08), 0.07)
	tween.tween_property(btn, "scale", Vector2.ONE, 0.12)


func _play_ui_click() -> void:
	AudioController.play_ui(UI_CLICK_CONFIG)


func _play_ui_hover() -> void:
	AudioController.play_ui(UI_HOVER_CONFIG)


## UI 尺寸变化后更新 pivot，确保缩放反馈围绕中心。
func _on_button_resized(btn: Button) -> void:
	_update_button_pivot(btn)


func _update_button_pivot(btn: Button) -> void:
	if btn == null:
		return
	btn.pivot_offset = btn.size * 0.5


## 保留接口：当前不执行过渡动画。
func _play_enter_animation() -> void:
	modulate.a = 1.0
	if main_card:
		main_card.modulate.a = 1.0
		main_card.scale = Vector2.ONE


## 保留接口：当前不执行过渡动画。
func _play_exit_animation() -> Signal:
	var tween := create_tween()
	tween.tween_interval(0.0)
	return tween.finished
