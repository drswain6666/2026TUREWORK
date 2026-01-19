extends Node

## 鼠标光标管理器 (Cursor Manager)
## 负责根据游戏逻辑切换硬件鼠标样式

enum CursorType {
	DEFAULT,
	ATTACK,
	SELECT
}

## 可以在此处配置纹理路径，或通过 Inspector 在编辑器中设置
@export var default_cursor: Texture2D = preload("res://assets/ui/cursor/StoneCursorWenrexa/PNG/01.png")
@export var attack_cursor: Texture2D = preload("res://assets/ui/cursor/StoneCursorWenrexa/PNG/05.png")
@export var select_cursor: Texture2D = preload("res://assets/ui/cursor/StoneCursorWenrexa/PNG/15.png")

var current_type: int = -1
var system_type: int = CursorType.DEFAULT
var hover_type: int = -1

func _ready() -> void:
	# 设置默认光标
	reset_to_default()

## 设置系统层级的光标样式（如 A-move 模式）
func set_system_cursor(type: int) -> void:
	system_type = type
	_refresh_cursor()

## 设置悬停层级的光标样式
func set_hover_cursor(type: int) -> void:
	hover_type = type
	_refresh_cursor()

## 清除悬停样式并回到系统样式
func clear_hover_cursor() -> void:
	hover_type = -1
	_refresh_cursor()

## 快捷重置
func reset_to_default() -> void:
	system_type = CursorType.DEFAULT
	hover_type = -1
	_refresh_cursor()

func _refresh_cursor() -> void:
	var target_type = hover_type if hover_type != -1 else system_type
	
	if current_type == target_type:
		return
		
	current_type = target_type
	var tex = _get_texture_for_type(target_type)
	
	if tex:
		# MOBA 样式的准星 (ATTACK=1, SELECT=2) 通常推荐使用中心热点 Vector2(16, 16)
		# 普通箭头推荐使用左上角 Vector2(0, 0)
		var hotspot = Vector2(0, 0)
		if target_type == CursorType.ATTACK or target_type == CursorType.SELECT:
			hotspot = Vector2(16, 16) # 假设贴图是 32x32
			
		Input.set_custom_mouse_cursor(tex, Input.CURSOR_ARROW, hotspot)
	else:
		Input.set_custom_mouse_cursor(null)

func _get_texture_for_type(type: int) -> Texture2D:
	match type:
		CursorType.DEFAULT: return default_cursor
		CursorType.ATTACK: return attack_cursor
		CursorType.SELECT: return select_cursor
	return null
