## 主菜单页面控制器
##
## 负责：
## - 首页进出场动画
## - 三个主按钮（开始/设置/退出）的交互反馈
## - 点击开始后的场景切换入口
extends Control


@onready var settings_dialog: AcceptDialog = get_node_or_null("SettingsDialog")
@onready var main_card: Control = get_node_or_null("CenterContainer/MainCard")
@onready var play_btn: Button = get_node_or_null("CenterContainer/MainCard/MarginContainer/VBoxContainer/PlayBtn")
@onready var settings_btn: Button = get_node_or_null("CenterContainer/MainCard/MarginContainer/VBoxContainer/SettingsBtn")
@onready var exit_btn: Button = get_node_or_null("CenterContainer/MainCard/MarginContainer/VBoxContainer/ExitBtn")

## 按钮缩放反馈参数
const HOVER_SCALE: Vector2 = Vector2(1.03, 1.03)
const PRESS_SCALE: Vector2 = Vector2(0.96, 0.96)
const DEFAULT_SCALE: Vector2 = Vector2.ONE

## key=button_instance_id, value=该按钮当前缩放 tween（用于防止叠加）
var _button_tweens: Dictionary = {}
## 过场期间禁止重复触发交互，避免重复切场/动画重入
var _is_transitioning: bool = false


func _ready() -> void:
	# 初始隐藏，配合 _play_enter_animation 做淡入+卡片弹入
	modulate.a = 0.0
	if main_card:
		main_card.scale = Vector2(0.96, 0.96)
		main_card.modulate.a = 0.0
	for btn in [play_btn, settings_btn, exit_btn]:
		_wire_button_feedback(btn)
	_play_enter_animation()


## 开始游戏：播放退出动画后交给 GameFlow（若存在）或直接切 Play 场景。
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


## 打开设置弹窗；未接入时给出开发期提示。
func _on_settings_btn_pressed() -> void:
	_play_click_pulse(settings_btn)
	if settings_dialog:
		settings_dialog.popup_centered()
	else:
		push_warning("[HomeScene] 设置功能制作中")


## 退出游戏（桌面端）。
func _on_exit_btn_pressed() -> void:
	if _is_transitioning:
		return
	_play_click_pulse(exit_btn)
	get_tree().quit()


## 统一注册按钮悬停/按压反馈信号。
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


## 鼠标进入：轻微放大。
func _on_button_mouse_entered(btn: Button) -> void:
	if _is_transitioning:
		return
	_animate_button_scale(btn, HOVER_SCALE, 0.09)


## 鼠标离开：恢复默认尺寸。
func _on_button_mouse_exited(btn: Button) -> void:
	if _is_transitioning:
		return
	_animate_button_scale(btn, DEFAULT_SCALE, 0.11)


## 按下：立即压缩形成“按压感”。
func _on_button_down(btn: Button) -> void:
	if _is_transitioning:
		return
	_animate_button_scale(btn, PRESS_SCALE, 0.05)


## 抬起：若仍在按钮内回到悬停态，否则回到默认态。
func _on_button_up(btn: Button) -> void:
	if _is_transitioning:
		return
	if btn.get_global_rect().has_point(get_viewport().get_mouse_position()):
		_animate_button_scale(btn, HOVER_SCALE, 0.08)
	else:
		_animate_button_scale(btn, DEFAULT_SCALE, 0.1)


## 对单个按钮执行缩放动画；会先停止该按钮旧 tween。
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


## 点击脉冲反馈（仅视觉，不承载业务逻辑）。
func _play_click_pulse(btn: Button) -> void:
	if btn == null:
		return
	var tween := create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_BACK)
	tween.tween_property(btn, "scale", Vector2(1.08, 1.08), 0.07)
	tween.tween_property(btn, "scale", Vector2.ONE, 0.12)


## 页面进入动画：整体淡入 + 主卡片透明度和缩放恢复。
func _play_enter_animation() -> void:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "modulate:a", 1.0, 0.22)
	if main_card:
		tween.tween_property(main_card, "modulate:a", 1.0, 0.2)
		tween.tween_property(main_card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 页面退出动画；返回 tween.finished 供上层 await。
func _play_exit_animation() -> Signal:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "modulate:a", 0.0, 0.2)
	if main_card:
		tween.tween_property(main_card, "scale", Vector2(0.96, 0.96), 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	return tween.finished
