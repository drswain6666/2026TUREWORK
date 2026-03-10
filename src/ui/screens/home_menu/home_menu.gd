extends Control


@onready var settings_dialog: AcceptDialog = get_node_or_null("SettingsDialog")
@onready var main_card: Control = get_node_or_null("CenterContainer/MainCard")
@onready var play_btn: Button = get_node_or_null("CenterContainer/MainCard/MarginContainer/VBoxContainer/PlayBtn")
@onready var settings_btn: Button = get_node_or_null("CenterContainer/MainCard/MarginContainer/VBoxContainer/SettingsBtn")
@onready var exit_btn: Button = get_node_or_null("CenterContainer/MainCard/MarginContainer/VBoxContainer/ExitBtn")

const HOVER_SCALE: Vector2 = Vector2(1.03, 1.03)
const PRESS_SCALE: Vector2 = Vector2(0.96, 0.96)
const DEFAULT_SCALE: Vector2 = Vector2.ONE

var _button_tweens: Dictionary = {}
var _is_transitioning: bool = false


func _ready() -> void:
	modulate.a = 0.0
	if main_card:
		main_card.scale = Vector2(0.96, 0.96)
		main_card.modulate.a = 0.0
	for btn in [play_btn, settings_btn, exit_btn]:
		_wire_button_feedback(btn)
	_play_enter_animation()


func _on_play_btn_pressed() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	_play_click_pulse(play_btn)
	await _play_exit_animation()
	if get_node_or_null("/root/GameFlow"):
		GameFlow.start_game_flow()
	else:
		ResourceLocator.go_to_play_scene()


func _on_settings_btn_pressed() -> void:
	_play_click_pulse(settings_btn)
	if settings_dialog:
		settings_dialog.popup_centered()
	else:
		push_warning("[HomeScene] 设置功能制作中")


func _on_exit_btn_pressed() -> void:
	if _is_transitioning:
		return
	_play_click_pulse(exit_btn)
	get_tree().quit()


func _wire_button_feedback(btn: Button) -> void:
	if btn == null:
		return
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


func _play_click_pulse(btn: Button) -> void:
	if btn == null:
		return
	var tween := create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_BACK)
	tween.tween_property(btn, "scale", Vector2(1.08, 1.08), 0.07)
	tween.tween_property(btn, "scale", Vector2.ONE, 0.12)


func _play_enter_animation() -> void:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "modulate:a", 1.0, 0.22)
	if main_card:
		tween.tween_property(main_card, "modulate:a", 1.0, 0.2)
		tween.tween_property(main_card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _play_exit_animation() -> Signal:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "modulate:a", 0.0, 0.2)
	if main_card:
		tween.tween_property(main_card, "scale", Vector2(0.96, 0.96), 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	return tween.finished
