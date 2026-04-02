## 调试控制台宿主：仅在 Debug 构建下实例化 [code]debug_console.tscn[/code]，避免 autoload 直接绑定场景资源（导出模板可不携带该场景时的策略更清晰）。
extends Node

const _CONSOLE_SCENE_PATH: String = "res://src/ui/debug/debug_console.tscn"

var _console_scene: PackedScene = null
var _console_instance: Node = null


func _ready() -> void:
	if not _should_spawn_console():
		return
	var scene: PackedScene = _get_console_scene()
	if scene == null:
		return
	_console_instance = scene.instantiate()
	add_child(_console_instance)


func _should_spawn_console() -> bool:
	return OS.is_debug_build() and DisplayServer.get_name() != "headless"


func _get_console_scene() -> PackedScene:
	if _console_scene == null:
		_console_scene = load(_CONSOLE_SCENE_PATH) as PackedScene
	return _console_scene
