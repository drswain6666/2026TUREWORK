## 全局像素 UI 主题入口，集中管理主题资源引用。
class_name PixelTheme
extends RefCounted


const PIXEL_THEME_PATH: String = "res://src/ui/theme/pixel_ui_theme.tres"


static func get_theme() -> Theme:
	var theme_res: Theme = load(PIXEL_THEME_PATH) as Theme
	if theme_res == null:
		push_warning("[PixelTheme] 无法加载主题资源: %s" % PIXEL_THEME_PATH)
	return theme_res


static func apply_to(root: Control) -> void:
	if root == null:
		return
	var theme_res: Theme = get_theme()
	if theme_res:
		root.theme = theme_res
