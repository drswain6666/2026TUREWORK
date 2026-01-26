class_name PlayScene
extends Node

@export var screen_transition:ColorRect

## 英雄选择界面场景
@export var hero_select_scene: PackedScene

@export_group("英雄场景配置")
## 盖伦场景
@export var garen_scene: PackedScene
## 薇恩场景
@export var vayne_scene: PackedScene

## 玩家生成位置
@export var player_spawn_position: Vector2 = Vector2(0, 0)

var fps_label: Label
var _current_player: Node = null
var _hero_select_ui: Control = null


func _ready() -> void:
	# 限制游戏最大帧率为 60，保证流畅度并节省性能
	Engine.max_fps = 60
	
	# 重要修复：确保屏闪/转场覆盖层不遮挡鼠标交互
	if screen_transition:
		screen_transition.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# 动态创建一个 Label 来显示帧率
	fps_label = Label.new()
	fps_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	fps_label.offset_left = 10
	fps_label.offset_top = 10
	fps_label.add_theme_color_override("font_color", Color.YELLOW)
	fps_label.add_theme_font_size_override("font_size", 24)
	
	# 获取或创建一个 CanvasLayer (确保 UI 始终在最上层)
	var canvas_layer = get_node_or_null("CanvasLayer")
	if canvas_layer == null:
		canvas_layer = CanvasLayer.new()
		add_child(canvas_layer)
		
	canvas_layer.add_child(fps_label)
	
	# 检查是否需要显示英雄选择界面
	var existing_player = get_node_or_null("player")
	if not existing_player:
		existing_player = get_node_or_null("Garen")
	if not existing_player:
		existing_player = get_node_or_null("Vayne")
	
	if existing_player:
		# 场景中已有玩家，直接使用
		_current_player = existing_player
		_current_player.died.connect(handle_game_over)
	elif hero_select_scene:
		# 显示英雄选择界面
		_show_hero_select()
	else:
		# 没有配置英雄选择，使用默认盖伦
		_spawn_hero("garen")


## 显示英雄选择界面
func _show_hero_select() -> void:
	_hero_select_ui = hero_select_scene.instantiate()
	
	# 获取 CanvasLayer 用于 UI
	var canvas_layer = get_node_or_null("CanvasLayer")
	if canvas_layer:
		canvas_layer.add_child(_hero_select_ui)
	else:
		add_child(_hero_select_ui)
	
	# 连接选择信号
	if _hero_select_ui.has_signal("hero_selected"):
		_hero_select_ui.hero_selected.connect(_on_hero_selected)
	
	# 暂停游戏直到选择完成
	get_tree().paused = true


## 英雄选择回调
func _on_hero_selected(hero_id: String) -> void:
	# 移除选择界面
	if _hero_select_ui:
		_hero_select_ui.queue_free()
		_hero_select_ui = null
	
	# 恢复游戏
	get_tree().paused = false
	
	# 生成选中的英雄
	_spawn_hero(hero_id)


## 生成英雄
func _spawn_hero(hero_id: String) -> void:
	var hero_scene_to_use: PackedScene = null
	
	match hero_id:
		"garen":
			hero_scene_to_use = garen_scene
		"vayne":
			hero_scene_to_use = vayne_scene
		_:
			hero_scene_to_use = garen_scene
	
	if not hero_scene_to_use:
		push_warning("[PlayScene] 未配置英雄场景: %s" % hero_id)
		return
	
	_current_player = hero_scene_to_use.instantiate()
	_current_player.name = "player"
	
	# 设置生成位置
	if _current_player is Node2D:
		_current_player.global_position = player_spawn_position
	
	add_child(_current_player)
	
	# 设置相机跟随
	var camera = get_node_or_null("Camera2D")
	if camera and "follow_target" in camera and _current_player is Node2D:
		camera.follow_target = _current_player
	
	# 连接死亡信号
	if _current_player.has_signal("died"):
		_current_player.died.connect(handle_game_over)


func _process(_delta: float) -> void:
	if fps_label != null:
		fps_label.text = "FPS: %d" % Engine.get_frames_per_second()


func handle_game_over(player: Entity) -> void:
	var tween = fade_in_overlay()
	await tween.finished
	player.position = player.spawn_location if "spawn_location" in player else Vector2.ZERO

	tween = fade_out_overlay()
	await tween.finished

	player.revive()


func fade_out_overlay():
	var tween = create_tween()

	tween.tween_property(
		screen_transition,
		 "color:a",
		  0.0,
		  1.0
	).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)
	return tween


func fade_in_overlay():
	var tween = create_tween()

	tween.tween_property(
		screen_transition,
		 "color:a",
		  1.0,
		  1.0
	).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN)
	return tween


func _on_pause_btn_pressed() -> void:
	get_tree().paused = true
