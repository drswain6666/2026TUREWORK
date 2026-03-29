## 调试控制台宿主：仅在 Debug 构建下实例化 [code]debug_console.tscn[/code]，避免 autoload 直接绑定场景资源（导出模板可不携带该场景时的策略更清晰）。
extends Node

const _CONSOLE_SCENE: PackedScene = preload("res://src/ui/debug/debug_console.tscn")


func _ready() -> void:
	if not OS.is_debug_build():
		return
	var inst: Node = _CONSOLE_SCENE.instantiate()
	add_child(inst)
