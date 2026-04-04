## 调试控制台宿主：仅在 Debug 构建下实例化 [code]debug_console.tscn[/code]，避免 autoload 直接绑定场景资源（导出模板可不携带该场景时的策略更清晰）。
## 负责主游戏窗口焦点下的反引号热键（独立 [Window] 子窗口收不到该输入）。
extends Node

const _CONSOLE_SCENE_PATH: String = "res://src/ui/debug/debug_console.tscn"

var _console_scene: PackedScene = null
var _console_instance: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not _should_spawn_console():
		return
	_bind_debug_toggle_to_grave()
	var scene: PackedScene = _get_console_scene()
	if scene == null:
		return
	_console_instance = scene.instantiate()
	add_child(_console_instance)


func _input(event: InputEvent) -> void:
	if _console_instance == null or not _should_spawn_console():
		return
	if not event.is_action_pressed(&"debug_toggle"):
		return
	if _console_instance.visible:
		_console_instance.visible = false
		if _console_instance.has_method(&"_close_all_side_panels"):
			_console_instance.call(&"_close_all_side_panels")
	else:
		if _console_instance.has_method(&"place_beside_main_window"):
			_console_instance.call(&"place_beside_main_window")
		_console_instance.visible = true
	get_viewport().set_input_as_handled()


func _bind_debug_toggle_to_grave() -> void:
	if not InputMap.has_action(&"debug_toggle"):
		InputMap.add_action(&"debug_toggle")
	for ev: InputEvent in InputMap.action_get_events(&"debug_toggle"):
		InputMap.action_erase_event(&"debug_toggle", ev)
	var key_ev := InputEventKey.new()
	key_ev.physical_keycode = KEY_QUOTELEFT
	InputMap.action_add_event(&"debug_toggle", key_ev)


func _should_spawn_console() -> bool:
	return OS.is_debug_build() and DisplayServer.get_name() != "headless"


func _get_console_scene() -> PackedScene:
	if _console_scene == null:
		_console_scene = load(_CONSOLE_SCENE_PATH) as PackedScene
	return _console_scene
