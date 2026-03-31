## 调试控制台 UI：由 [member DebugConsoleHost] 在 Debug 构建下实例化；本场景不作为 autoload 根节点。
## [br]反引号键（[code]debug_toggle[/code]）开关。快捷含「升1级」「获取物品」「性能测试场」；后者在右侧打开物品子面板。
extends CanvasLayer

const PERF_PLAY_SCENE: PackedScene = preload("res://src/content/scenes/play_scene/perf_play_scene.tscn")

@export var command_input: LineEdit
@export var execute_button: Button
@export var output_log: RichTextLabel
@export var quick_grid: GridContainer
@export var item_pick_panel: Control
@export var item_pick_grid: GridContainer
@export var item_pick_close_button: Button

var _item_pick_built: bool = false

## 右侧「获取物品」面板条目（展示为 配置名*数量，名称来自 [ItemData.item_name]）
const ITEM_PICK_ENTRIES: Array[Dictionary] = [
	{"id": &"2001", "count": 3},
	{"id": &"2002", "count": 3},
	{"id": &"2003", "count": 3},
	{"id": &"2101", "count": 1},
	{"id": &"2102", "count": 1},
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
	if item_pick_close_button and not item_pick_close_button.pressed.is_connected(_on_item_pick_close_pressed):
		item_pick_close_button.pressed.connect(_on_item_pick_close_pressed)
	_build_quick_buttons()


func _input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	if not _is_toggle_requested(event):
		return
	visible = not visible
	if not visible:
		_set_item_pick_open(false)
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
	var b_level := Button.new()
	b_level.text = "升1级"
	b_level.pressed.connect(_debug_level_up_one)
	quick_grid.add_child(b_level)
	var b_items := Button.new()
	b_items.text = "获取物品"
	b_items.pressed.connect(_on_open_item_pick_pressed)
	quick_grid.add_child(b_items)
	var b_perf := Button.new()
	b_perf.text = "性能测试场"
	b_perf.pressed.connect(_go_perf_play_scene)
	quick_grid.add_child(b_perf)


func _on_open_item_pick_pressed() -> void:
	_ensure_item_pick_grid()
	_set_item_pick_open(true)


func _on_item_pick_close_pressed() -> void:
	_set_item_pick_open(false)


func _set_item_pick_open(open: bool) -> void:
	if item_pick_panel:
		item_pick_panel.visible = open


func _ensure_item_pick_grid() -> void:
	if _item_pick_built or item_pick_grid == null:
		return
	for e: Dictionary in ITEM_PICK_ENTRIES:
		var iid: StringName = e.get("id", &"") as StringName
		if iid.is_empty():
			continue
		var count: int = maxi(1, int(e.get("count", 1)))
		var label: String = "%s*%d" % [_get_item_display_name(iid), count]
		var btn := Button.new()
		btn.text = label
		btn.custom_minimum_size = Vector2(140, 36)
		btn.pressed.connect(_on_item_pick_add.bind(iid, count))
		item_pick_grid.add_child(btn)
	var b_clear := Button.new()
	b_clear.text = "清空背包"
	b_clear.pressed.connect(_run_command_string.bind("clear_inventory"))
	item_pick_grid.add_child(b_clear)
	_item_pick_built = true


func _get_item_display_name(item_id: StringName) -> String:
	var data: ItemData = ItemRepository.get_item_data(item_id) as ItemData
	if data != null:
		var n: String = str(data.item_name).strip_edges()
		if not n.is_empty():
			return n
	return String(item_id)


func _on_item_pick_add(item_id: StringName, count: int) -> void:
	var left: int = PlayerInventory.add_item(item_id, count)
	if left > 0:
		_log("未能全部入包 %s 剩余 %d" % [String(item_id), left])
	else:
		_log("已添加 %s x%d" % [String(item_id), count])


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
		"level_up":
			_debug_level_up_one()
		"perf_scene":
			_go_perf_play_scene()
		_:
			_log("未知指令: %s" % parts[0])


func _find_player_entity() -> Entity:
	var n: Node = get_tree().get_first_node_in_group("character")
	if n is Entity:
		return n as Entity
	return null


func _go_perf_play_scene() -> void:
	if PERF_PLAY_SCENE == null:
		_log("未加载 perf_play_scene")
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	tree.paused = false
	visible = false
	_set_item_pick_open(false)
	tree.change_scene_to_packed(PERF_PLAY_SCENE)


func _debug_level_up_one() -> void:
	var ent: Entity = _find_player_entity()
	if ent == null:
		_log("找不到 character 组玩家实体")
		return
	if ent.current_level >= ent.max_level:
		_log("已满级 (%d)" % ent.max_level)
		return
	var req: int = ent.required_exp
	if req <= 0:
		_log("当前无法升级（required_exp=0）")
		return
	var gap: int = req - ent.current_exp
	var grant: int = maxi(1, gap)
	ent.add_experience(grant)
	_log("升级后 Lv %d / %d" % [ent.current_level, ent.max_level])
