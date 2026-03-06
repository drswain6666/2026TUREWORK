@tool
extends EditorPlugin

const MENU_EXPORT: String = "Luban/导表生成"
const MENU_SYNC: String = "Luban/.tres回写"
const DIALOG_MIN_SIZE: Vector2 = Vector2(960, 620)

var _dialog: AcceptDialog
var _output_view: TextEdit


func _enter_tree() -> void:
	# 先注册菜单，避免弹窗初始化异常时菜单整体消失。
	add_tool_menu_item(MENU_EXPORT, Callable(self, "_run_export"))
	add_tool_menu_item(MENU_SYNC, Callable(self, "_run_sync"))
	_ensure_dialog()


func _exit_tree() -> void:
	remove_tool_menu_item(MENU_EXPORT)
	remove_tool_menu_item(MENU_SYNC)
	if _dialog and is_instance_valid(_dialog):
		_dialog.queue_free()


func _run_export() -> void:
	var script_path := ProjectSettings.globalize_path("res://tools/luban/run_all_export.bat")
	_run_bat_with_feedback(script_path, "导表完成")


func _run_sync() -> void:
	var script_path := ProjectSettings.globalize_path("res://tools/luban/run_all_tres_sync.bat")
	_run_bat_with_feedback(script_path, "回写完成")


func _run_bat_with_feedback(script_path: String, title: String) -> void:
	if not FileAccess.file_exists(script_path):
		_show_dialog("%s\n未找到脚本: %s" % [title, script_path])
		return
	print("[excel_update] start: %s" % title)
	call_deferred("_run_bat", script_path, title)


func _run_bat(script_path: String, title: String) -> void:
	if not FileAccess.file_exists(script_path):
		_show_dialog("%s\n未找到脚本: %s" % [title, script_path])
		return

	var output: Array = []
	var exit_code := OS.execute("cmd", ["/c", script_path], output, true, false)
	var text := "\n".join(output)
	print("[excel_update] finish: %s, exit=%d" % [title, exit_code])
	_show_dialog(_build_dialog_message(title, exit_code, text))


func _build_dialog_message(title: String, exit_code: int, raw_output: String) -> String:
	var summary := ""
	var detected_systems := _extract_changed_systems(raw_output)
	if exit_code == 0:
		match title:
			"导表完成":
				summary = "导表成功，已自动识别并处理变更的配置系统。"
			"回写完成":
				summary = ".tres 回写成功，已自动识别并处理变更的配置系统。"
			_:
				summary = "执行成功。"
	else:
		match title:
			"导表完成":
				summary = "导表失败，请按日志修复后重试。"
			"回写完成":
				summary = "回写失败，常见原因是 Excel 文件被占用或字段格式异常。"
			_:
				summary = "执行失败。"

	var status_line := "状态: 成功"
	if exit_code != 0:
		status_line = "状态: 失败（exit_code=%d）" % exit_code

	var raw_text := raw_output
	if raw_text.is_empty():
		raw_text = "(无输出)"

	var detected_line := "识别系统: %s" % detected_systems
	return "%s\n%s\n%s\n%s\n\n原始日志（可能有编码差异）:\n%s" % [title, status_line, summary, detected_line, raw_text]


func _show_dialog(message: String) -> void:
	if not _ensure_dialog():
		OS.alert(message, "Luban工具结果")
		return
	if _output_view and is_instance_valid(_output_view):
		_output_view.text = message
		_output_view.scroll_vertical = 0
		_output_view.scroll_horizontal = 0
	# 避免与 TextEdit 内容重叠导致“重影”。
	_dialog.dialog_text = ""
	_dialog.popup_centered(DIALOG_MIN_SIZE)


func _ensure_dialog() -> bool:
	if _dialog and is_instance_valid(_dialog) and _output_view and is_instance_valid(_output_view):
		return true

	_dialog = AcceptDialog.new()
	_dialog.title = "Luban工具结果"
	_dialog.dialog_text = ""
	_dialog.min_size = DIALOG_MIN_SIZE

	_output_view = TextEdit.new()
	_output_view.editable = false
	_output_view.selecting_enabled = true
	_output_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_output_view.offset_left = 12
	_output_view.offset_top = 12
	_output_view.offset_right = -12
	_output_view.offset_bottom = -60
	_dialog.add_child(_output_view)
	add_child(_dialog)
	return true


func _extract_changed_systems(raw_output: String) -> String:
	var marker := "[INFO] changed systems:"
	for line in raw_output.split("\n"):
		var t := line.strip_edges()
		if t.begins_with(marker):
			return t.substr(marker.length()).strip_edges()
	return "未识别到（可能没有保存 Excel 或 git 无变化）"
