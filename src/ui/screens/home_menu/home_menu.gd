## 主菜单页面控制器
##
## 负责：
## - 首页进出场动画
## - 三个主按钮（开始/设置/退出）的交互反馈
## - 点击开始后的场景切换入口
extends Control

const HOME_BGM_STREAM: AudioStream = preload("res://assets/audio/Minifantasy_Dungeon_Music/Music/Goblins_Den_(Regular).wav")
const UI_CLICK_CONFIG: AudioConfig = preload("res://resources/audio/configs/ui_click.tres")
const UI_HOVER_CONFIG: AudioConfig = preload("res://resources/audio/configs/ui_hover.tres")
const SETTINGS_MIN_DB: float = -40.0
const SETTINGS_MAX_DB: float = 6.0
const SETTINGS_STEP_DB: float = 1.0

@onready var settings_dialog: AcceptDialog = %SettingsDialog
@onready var _audio_settings: Node = get_node("/root/AudioSettings")
@onready var main_card: Control = %MainCard
@onready var play_btn: Button = %PlayBtn
@onready var settings_btn: Button = %SettingsBtn
@onready var exit_btn: Button = %ExitBtn
@onready var _buttons: Array[Button] = [play_btn, settings_btn, exit_btn]

## 按钮缩放反馈参数
const HOVER_SCALE: Vector2 = Vector2(1.03, 1.03)
const PRESS_SCALE: Vector2 = Vector2(0.96, 0.96)
const DEFAULT_SCALE: Vector2 = Vector2.ONE

## key=button_instance_id, value=该按钮当前缩放 tween（用于防止叠加）
var _button_tweens: Dictionary = {}
## 过场期间禁止重复触发交互，避免重复切场/动画重入
var _is_transitioning: bool = false
var _volume_sliders: Dictionary = {}
var _volume_value_labels: Dictionary = {}


func _ready() -> void:
	# 直接显示，不做界面过渡动画。
	modulate.a = 1.0
	AudioController.play_bgm(HOME_BGM_STREAM, 0.4, true)
	if main_card:
		main_card.scale = Vector2.ONE
		main_card.modulate.a = 1.0
	for btn in _buttons:
		_wire_button_feedback(btn)
	_setup_settings_dialog()


## 开始游戏：播放退出动画后交给 GameFlow（若存在）或直接切 Play 场景。
func _on_play_btn_pressed() -> void:
	if _is_transitioning:
		return
	_play_ui_click()
	_is_transitioning = true
	if is_instance_valid(GameFlow):
		GameFlow.start_game_flow()
	else:
		ResourceLocator.go_to_play_scene()


## 打开设置弹窗；未接入时给出开发期提示。
func _on_settings_btn_pressed() -> void:
	_play_ui_click()
	_play_click_pulse(settings_btn)
	if settings_dialog:
		_refresh_settings_values()
		settings_dialog.popup_centered()
	else:
		push_warning("[HomeScene] 设置功能制作中")


## 退出游戏（桌面端）。
func _on_exit_btn_pressed() -> void:
	if _is_transitioning:
		return
	_play_ui_click()
	_play_click_pulse(exit_btn)
	get_tree().quit()


## 统一注册按钮悬停/按压反馈信号。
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


## 鼠标进入：轻微放大。
func _on_button_mouse_entered(btn: Button) -> void:
	if _is_transitioning:
		return
	_play_ui_hover()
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


func _play_ui_click() -> void:
	AudioController.play_ui(UI_CLICK_CONFIG)


func _play_ui_hover() -> void:
	AudioController.play_ui(UI_HOVER_CONFIG)


func _setup_settings_dialog() -> void:
	if settings_dialog == null:
		return
	settings_dialog.title = "音频设置"
	settings_dialog.dialog_text = ""
	settings_dialog.min_size = Vector2(620.0, 420.0)
	var content := settings_dialog.get_node_or_null("AudioSettingsVBox") as VBoxContainer
	if content == null:
		content = VBoxContainer.new()
		content.name = "AudioSettingsVBox"
		content.set_anchors_preset(Control.PRESET_FULL_RECT)
		content.offset_left = 16.0
		content.offset_top = 16.0
		content.offset_right = -16.0
		content.offset_bottom = -56.0
		content.add_theme_constant_override("separation", 10)
		settings_dialog.add_child(content)
		_add_volume_row(content, "主音量", "master")
		_add_volume_row(content, "音乐", "music")
		_add_volume_row(content, "音效", "sfx")
		_add_volume_row(content, "界面", "ui")
	_refresh_settings_values()


func _add_volume_row(parent: VBoxContainer, label_text: String, bus_key: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)

	var title_label := Label.new()
	title_label.custom_minimum_size = Vector2(110.0, 0.0)
	title_label.text = label_text
	row.add_child(title_label)

	var slider := HSlider.new()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.min_value = SETTINGS_MIN_DB
	slider.max_value = SETTINGS_MAX_DB
	slider.step = SETTINGS_STEP_DB
	slider.value_changed.connect(_on_volume_slider_changed.bind(bus_key))
	row.add_child(slider)

	var value_label := Label.new()
	value_label.custom_minimum_size = Vector2(74.0, 0.0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)

	slider.name = "Slider_%s" % bus_key
	value_label.name = "Value_%s" % bus_key
	_volume_sliders[bus_key] = slider
	_volume_value_labels[bus_key] = value_label


func _refresh_settings_values() -> void:
	if settings_dialog == null or _audio_settings == null:
		return
	_set_slider_value("master", float(_audio_settings.call("get_master_volume_db")))
	_set_slider_value("music", float(_audio_settings.call("get_music_volume_db")))
	_set_slider_value("sfx", float(_audio_settings.call("get_sfx_volume_db")))
	_set_slider_value("ui", float(_audio_settings.call("get_ui_volume_db")))


func _set_slider_value(bus_key: String, value_db: float) -> void:
	var slider := _volume_sliders.get(bus_key, null) as HSlider
	if slider:
		slider.set_value_no_signal(value_db)
	_update_volume_value_label(bus_key, value_db)


func _on_volume_slider_changed(value_db: float, bus_key: String) -> void:
	if _audio_settings == null:
		return
	match bus_key:
		"master":
			_audio_settings.call("set_master_volume_db", value_db)
		"music":
			_audio_settings.call("set_music_volume_db", value_db)
		"sfx":
			_audio_settings.call("set_sfx_volume_db", value_db)
		"ui":
			_audio_settings.call("set_ui_volume_db", value_db)
		_:
			push_warning("[HomeScene] 未知音量通道: %s" % bus_key)
			return
	_update_volume_value_label(bus_key, value_db)


func _update_volume_value_label(bus_key: String, value_db: float) -> void:
	var label := _volume_value_labels.get(bus_key, null) as Label
	if label == null:
		return
	label.text = "%+d dB" % int(round(value_db))


## UI 尺寸变化时更新 pivot，确保缩放动画始终围绕中心。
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
