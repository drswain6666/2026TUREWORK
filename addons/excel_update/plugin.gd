@tool
extends EditorPlugin

const MENU_EXPORT: String = "Luban/导表生成buff_db"
const MENU_SYNC: String = "Luban/.tres回写Excel"
const MENU_VALIDATE: String = "Luban/预检Excel配置"

var _dialog: AcceptDialog


func _enter_tree() -> void:
	_dialog = AcceptDialog.new()
	_dialog.title = "Luban工具结果"
	add_child(_dialog)
	add_tool_menu_item(MENU_EXPORT, _run_export)
	add_tool_menu_item(MENU_SYNC, _run_sync)
	add_tool_menu_item(MENU_VALIDATE, _run_validate)


func _exit_tree() -> void:
	remove_tool_menu_item(MENU_EXPORT)
	remove_tool_menu_item(MENU_SYNC)
	remove_tool_menu_item(MENU_VALIDATE)
	if _dialog and is_instance_valid(_dialog):
		_dialog.queue_free()


func _run_export() -> void:
	var script_path := ProjectSettings.globalize_path("res://tools/luban/gen.bat")
	_run_bat(script_path, "导表完成")


func _run_sync() -> void:
	var script_path := ProjectSettings.globalize_path("res://tools/luban/从tres回写Excel.bat")
	_run_bat(script_path, "回写完成")


func _run_validate() -> void:
	var script_path := ProjectSettings.globalize_path("res://tools/luban/预检Excel配置.bat")
	_run_bat(script_path, "预检完成")


func _run_bat(script_path: String, title: String) -> void:
	if not FileAccess.file_exists(script_path):
		_show_dialog("%s\n未找到脚本: %s" % [title, script_path])
		return

	var output: Array = []
	var exit_code := OS.execute("cmd", ["/c", script_path], output, true, false)
	var text := "\n".join(output)
	_show_dialog(_build_dialog_message(title, exit_code, text))


func _build_dialog_message(title: String, exit_code: int, raw_output: String) -> String:
	var summary := ""
	if exit_code == 0:
		match title:
			"预检完成":
				summary = "预检通过，可继续执行导表。"
			"导表完成":
				summary = "导表成功，buff_db 与 .tres 已同步。"
			"回写完成":
				summary = "回写完成，请检查 Excel 文件更新结果。"
			_:
				summary = "执行成功。"
	else:
		match title:
			"预检完成":
				summary = "预检失败，请按日志中的行号和字段修复后重试。"
			"导表完成":
				summary = "导表失败，请先修复预检或导表报错。"
			"回写完成":
				summary = "回写失败，常见原因是 Excel 文件被占用。"
			_:
				summary = "执行失败。"

	var status_line := "状态: 成功"
	if exit_code != 0:
		status_line = "状态: 失败（exit_code=%d）" % exit_code

	var raw_text := raw_output
	if raw_text.is_empty():
		raw_text = "(无输出)"

	return "%s\n%s\n%s\n\n原始日志（可能有编码差异）:\n%s" % [title, status_line, summary, raw_text]


func _show_dialog(message: String) -> void:
	if not _dialog or not is_instance_valid(_dialog):
		return
	_dialog.dialog_text = message
	_dialog.popup_centered_ratio(0.7)
