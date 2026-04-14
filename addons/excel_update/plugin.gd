@tool
extends EditorPlugin

const MENU_EXPORT: String = "Luban/导表生成"
const MENU_SYNC: String = "Luban/.tres回写"
const DIALOG_MIN_SIZE: Vector2 = Vector2(960, 620)

var _dialog: AcceptDialog
var _output_view: TextEdit
## 主工具栏「导表」按钮（[constant EditorPlugin.CONTAINER_TOOLBAR] 在运行按钮左侧区域）。
var _toolbar_export_btn: Button


func _enter_tree() -> void:
	# 先注册菜单，避免弹窗初始化异常时菜单整体消失。
	add_tool_menu_item(MENU_EXPORT, Callable(self, "_run_export"))
	add_tool_menu_item(MENU_SYNC, Callable(self, "_run_sync"))
	_add_toolbar_export_button()
	_ensure_dialog()


func _exit_tree() -> void:
	_remove_toolbar_export_button()
	remove_tool_menu_item(MENU_EXPORT)
	remove_tool_menu_item(MENU_SYNC)
	if _dialog and is_instance_valid(_dialog):
		_dialog.queue_free()


func _add_toolbar_export_button() -> void:
	if _toolbar_export_btn != null and is_instance_valid(_toolbar_export_btn):
		return
	var btn := Button.new()
	btn.text = "导表"
	btn.tooltip_text = "运行 Luban 全量导表（tools/luban/run_all_export.bat），与菜单「工具 → Luban/导表生成」相同。"
	btn.focus_mode = Control.FOCUS_NONE
	btn.flat = true
	btn.pressed.connect(_run_export)
	add_control_to_container(EditorPlugin.CONTAINER_TOOLBAR, btn)
	_toolbar_export_btn = btn


func _remove_toolbar_export_button() -> void:
	if _toolbar_export_btn == null or not is_instance_valid(_toolbar_export_btn):
		_toolbar_export_btn = null
		return
	remove_control_from_container(EditorPlugin.CONTAINER_TOOLBAR, _toolbar_export_btn)
	_toolbar_export_btn.queue_free()
	_toolbar_export_btn = null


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
	if exit_code == 0:
		_rescan_filesystem()
		_refresh_generated_resource_cache()
	print("[excel_update] finish: %s, exit=%d" % [title, exit_code])
	_show_dialog(_build_dialog_message(title, exit_code, text))


func _build_dialog_message(title: String, exit_code: int, raw_output: String) -> String:
	var banner := ""
	if exit_code != 0:
		banner = "【失败】请先根据下方「原始日志」修复错误；勿在未修复前提交或依赖导表结果。\n\n"
	var summary := ""
	var detected_systems := _extract_changed_systems(raw_output)
	if exit_code == 0:
		match title:
			"导表完成":
				summary = "导表成功；stats 类会据合并结果同步 resources/stats 下 .tres（luban_json 为中间产物）。"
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
	var cache_hint := ""
	if title == "导表完成" and exit_code == 0:
		cache_hint = "\n提示: 若 Inspector 仍显示旧值，请先保存当前资源并重新打开该 .tres（编辑器可能持有未保存的内存改动）。"
	var skip_hint := ""
	if exit_code == 0 and (raw_output.find("skip export") >= 0 or raw_output.find("skip .tres sync") >= 0):
		skip_hint = "\n注意: 日志显示本次未执行导出或未执行回写（常见原因：git 工作区无对应变更）。若你刚改过表或 .tres，请先保存文件并确认变更出现在 git status 中，或直接运行 tools/luban 下对应 gen_*.bat / sync 脚本。"
	return "%s%s\n%s\n%s\n%s%s%s\n\n原始日志（可能有编码差异）:\n%s" % [
		banner, title, status_line, summary, detected_line, cache_hint, skip_hint, raw_text]


func _show_dialog(message: String) -> void:
	if not _ensure_dialog():
		OS.alert(message, "Luban工具结果")
		return

	var has_valid_dialog: bool = _dialog and is_instance_valid(_dialog)
	if not has_valid_dialog:
		OS.alert(message, "Luban工具结果")
		return

	var has_valid_output_view: bool = _output_view and is_instance_valid(_output_view)
	if has_valid_output_view:
		# 先重置光标，避免文本变短时触发内部越界警告。
		_output_view.text = ""
		_output_view.set_caret_line(0)
		_output_view.set_caret_column(0)
		_output_view.text = message
		_output_view.set_caret_line(0)
		_output_view.set_caret_column(0)
		_output_view.scroll_vertical = 0
		_output_view.scroll_horizontal = 0
		# 避免与 TextEdit 内容重叠导致“重影”。
		_dialog.dialog_text = ""
	else:
		# 兜底：若 TextEdit 不可用，仍保证弹窗中有最新消息，避免空白/陈旧内容。
		_dialog.dialog_text = message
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


func _rescan_filesystem() -> void:
	var editor := get_editor_interface()
	if editor == null:
		return
	var fs := editor.get_resource_filesystem()
	if fs:
		fs.scan()


func _refresh_generated_resource_cache() -> void:
	# 外部脚本改磁盘后，统一替换 stats 下 .tres 缓存，减少 Inspector 显示旧值。
	_refresh_tres_cache_in_dir("res://resources/stats")


func _refresh_tres_cache_in_dir(root_dir: String) -> void:
	var dir := DirAccess.open(root_dir)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry_name := dir.get_next()
	while entry_name != "":
		if entry_name.begins_with("."):
			entry_name = dir.get_next()
			continue
		var full_path := "%s/%s" % [root_dir, entry_name]
		if dir.current_is_dir():
			_refresh_tres_cache_in_dir(full_path)
		elif full_path.ends_with(".tres") and ResourceLoader.exists(full_path):
			ResourceLoader.load(full_path, "", ResourceLoader.CACHE_MODE_REPLACE)
		entry_name = dir.get_next()
	dir.list_dir_end()
