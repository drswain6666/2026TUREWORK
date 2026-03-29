## 调试控制台 UI：由 [member DebugConsoleHost] 在 Debug 构建下实例化；本场景不作为 autoload 根节点。
## [br]_ready 内非 Debug 构建会 [method Node.queue_free]（若被误挂到树中）。
## [br]反引号键（[code]debug_toggle[/code]）开关；add_item、clear_inventory 等。
extends CanvasLayer

@export var command_input: LineEdit
@export var execute_button: Button
@export var output_log: RichTextLabel
@export var quick_grid: GridContainer

const QUICK_PRESETS: Array[Dictionary] = [
	{"label": "净化x3", "cmd": "add_item 2001 3"},
	{"label": "红药x3", "cmd": "add_item 2002 3"},
	{"label": "蓝药x3", "cmd": "add_item 2003 3"},
	{"label": "长剑x1", "cmd": "add_item 2101 1"},
	{"label": "板甲x1", "cmd": "add_item 2102 1"},
	{"label": "清空", "cmd": "clear_inventory"},
]


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	_bind_debug_toggle_to_grave()
	## 暂停/英雄选择等 get_tree().paused 时仍能开关；否则 _input 不会触发
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 200
	visible = false
	if command_input:
		command_input.placeholder_text = "add_item <ID> <数量>"
		if not command_input.text_submitted.is_connected(_on_command_submitted):
			command_input.text_submitted.connect(_on_command_submitted)
	if execute_button and not execute_button.pressed.is_connected(_on_execute_pressed):
		execute_button.pressed.connect(_on_execute_pressed)
	_build_quick_buttons()


func _input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	if not _is_toggle_requested(event):
		return
	visible = not visible
	get_viewport().set_input_as_handled()


func _is_toggle_requested(event: InputEvent) -> bool:
	return event.is_action_pressed(&"debug_toggle")


func _bind_debug_toggle_to_grave() -> void:
	if not InputMap.has_action(&"debug_toggle"):
		InputMap.add_action(&"debug_toggle")
	for ev: InputEvent in InputMap.action_get_events(&"debug_toggle"):
		InputMap.action_erase_event(&"debug_toggle", ev)
	var key_ev := InputEventKey.new()
	key_ev.physical_keycode = KEY_QUOTELEFT
	InputMap.action_add_event(&"debug_toggle", key_ev)


func _build_quick_buttons() -> void:
	if quick_grid == null:
		return
	for c: Node in quick_grid.get_children():
		c.queue_free()
	for preset: Dictionary in QUICK_PRESETS:
		var b := Button.new()
		b.text = str(preset.get("label", "?"))
		var cmd: String = str(preset.get("cmd", ""))
		b.pressed.connect(_run_command_string.bind(cmd))
		quick_grid.add_child(b)


func _on_execute_pressed() -> void:
	if command_input:
		_execute_command(command_input.text)


func _on_command_submitted(text: String) -> void:
	_execute_command(text)


func _run_command_string(cmd: String) -> void:
	_execute_command(cmd)


func _log(line: String) -> void:
	if output_log:
		output_log.append_text(line + "\n")


func _execute_command(raw: String) -> void:
	var trimmed: String = raw.strip_edges()
	if trimmed.is_empty():
		return
	var parts: PackedStringArray = trimmed.split(" ", false)
	var verb: String = parts[0].to_lower()
	match verb:
		"add_item":
			if parts.size() < 3:
				_log("用法: add_item <item_id> <count>")
				return
			var item_id := StringName(parts[1])
			var count: int = int(parts[2])
			if count <= 0:
				_log("数量须 > 0")
				return
			var left: int = PlayerInventory.add_item(item_id, count)
			if left > 0:
				_log("已添加部分，剩余未能入包: %d" % left)
			else:
				_log("已添加 %s x%d" % [parts[1], count])
		"clear_inventory":
			PlayerInventory.clear()
			_log("背包已清空")
		"fill_inventory":
			for test_id: String in ["2001", "2002", "2003", "2101", "2102"]:
				PlayerInventory.add_item(StringName(test_id), 2)
			_log("已填充测试物品")
		"list_items":
			_log(PlayerInventory.get_debug_dump())
		_:
			_log("未知指令: %s" % parts[0])
