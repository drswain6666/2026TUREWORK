## 英雄选择界面 (Hero Select)
##
## 让玩家选择英雄。
class_name HeroSelect
extends Control

## 英雄选择完成信号（传递 hero_id）
signal hero_selected(hero_id: String)

@onready var garen_button: Button = $CenterContainer/MainCard/MarginContainer/VBoxContainer/GarenButton
@onready var vayne_button: Button = $CenterContainer/MainCard/MarginContainer/VBoxContainer/VayneButton
@onready var main_card: Control = $CenterContainer/MainCard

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
	modulate.a = 0.0
	main_card.scale = Vector2(0.96, 0.96)
	main_card.modulate.a = 0.0
	# 确保按钮连接
	if garen_button:
		_wire_button_feedback(garen_button)
		garen_button.pressed.connect(_on_garen_button_pressed)
	if vayne_button:
		_wire_button_feedback(vayne_button)
		vayne_button.pressed.connect(_on_vayne_button_pressed)
	_play_enter_animation()


## 选择盖伦并退出当前界面。
func _on_garen_button_pressed() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	_play_click_pulse(garen_button)
	await _play_exit_animation()
	hero_selected.emit("garen")


## 选择薇恩并退出当前界面。
func _on_vayne_button_pressed() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	_play_click_pulse(vayne_button)
	await _play_exit_animation()
	hero_selected.emit("vayne")


## 注册单个按钮的悬停/按压反馈。
func _wire_button_feedback(btn: Button) -> void:
	btn.pivot_offset = btn.size * 0.5
	if not btn.mouse_entered.is_connected(_on_button_mouse_entered.bind(btn)):
		btn.mouse_entered.connect(_on_button_mouse_entered.bind(btn))
	if not btn.mouse_exited.is_connected(_on_button_mouse_exited.bind(btn)):
		btn.mouse_exited.connect(_on_button_mouse_exited.bind(btn))
	if not btn.button_down.is_connected(_on_button_down.bind(btn)):
		btn.button_down.connect(_on_button_down.bind(btn))
	if not btn.button_up.is_connected(_on_button_up.bind(btn)):
		btn.button_up.connect(_on_button_up.bind(btn))


## 鼠标进入按钮时放大。
func _on_button_mouse_entered(btn: Button) -> void:
	if _is_transitioning:
		return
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
	var tween := create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_BACK)
	tween.tween_property(btn, "scale", Vector2(1.08, 1.08), 0.07)
	tween.tween_property(btn, "scale", Vector2.ONE, 0.12)


## 界面进入动画：整体淡入 + 卡片弹入。
func _play_enter_animation() -> void:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "modulate:a", 1.0, 0.22)
	tween.tween_property(main_card, "modulate:a", 1.0, 0.2)
	tween.tween_property(main_card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 界面退出动画；返回 finished 信号供外部 await。
func _play_exit_animation() -> Signal:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "modulate:a", 0.0, 0.2)
	tween.tween_property(main_card, "scale", Vector2(0.96, 0.96), 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	return tween.finished
