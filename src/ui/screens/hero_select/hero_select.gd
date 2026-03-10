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

const HOVER_SCALE: Vector2 = Vector2(1.03, 1.03)
const PRESS_SCALE: Vector2 = Vector2(0.96, 0.96)
const DEFAULT_SCALE: Vector2 = Vector2.ONE

var _button_tweens: Dictionary = {}
var _is_transitioning: bool = false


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


func _on_garen_button_pressed() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	_play_click_pulse(garen_button)
	await _play_exit_animation()
	hero_selected.emit("garen")


func _on_vayne_button_pressed() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	_play_click_pulse(vayne_button)
	await _play_exit_animation()
	hero_selected.emit("vayne")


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


func _on_button_mouse_entered(btn: Button) -> void:
	if _is_transitioning:
		return
	_animate_button_scale(btn, HOVER_SCALE, 0.09)


func _on_button_mouse_exited(btn: Button) -> void:
	if _is_transitioning:
		return
	_animate_button_scale(btn, DEFAULT_SCALE, 0.11)


func _on_button_down(btn: Button) -> void:
	if _is_transitioning:
		return
	_animate_button_scale(btn, PRESS_SCALE, 0.05)


func _on_button_up(btn: Button) -> void:
	if _is_transitioning:
		return
	if btn.get_global_rect().has_point(get_viewport().get_mouse_position()):
		_animate_button_scale(btn, HOVER_SCALE, 0.08)
	else:
		_animate_button_scale(btn, DEFAULT_SCALE, 0.1)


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


func _play_click_pulse(btn: Button) -> void:
	var tween := create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_BACK)
	tween.tween_property(btn, "scale", Vector2(1.08, 1.08), 0.07)
	tween.tween_property(btn, "scale", Vector2.ONE, 0.12)


func _play_enter_animation() -> void:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "modulate:a", 1.0, 0.22)
	tween.tween_property(main_card, "modulate:a", 1.0, 0.2)
	tween.tween_property(main_card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _play_exit_animation() -> Signal:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "modulate:a", 0.0, 0.2)
	tween.tween_property(main_card, "scale", Vector2(0.96, 0.96), 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	return tween.finished
