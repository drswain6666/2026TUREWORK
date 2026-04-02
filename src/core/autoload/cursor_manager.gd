## 鼠标光标管理器 (Cursor Manager)
##
## 负责根据游戏逻辑切换硬件鼠标样式。
## [br]支持系统级和悬停级两层光标样式。
extends Node

## 光标类型枚举
enum CursorType {
	DEFAULT,  ## 默认箭头
	ATTACK,   ## 攻击样式
	SELECT    ## 选择样式
}
const CURSOR_TYPE_NONE: int = -1

## 默认光标纹理（资源位于 `assets/ui/cursor/PNG/`，与 StoneCursorWenrexa 包编号一致）
@export_file("*.png") var default_cursor_path: String = "res://assets/ui/cursor/PNG/01.png"

## 攻击光标纹理
@export_file("*.png") var attack_cursor_path: String = "res://assets/ui/cursor/PNG/05.png"

## 选择光标纹理
@export_file("*.png") var select_cursor_path: String = "res://assets/ui/cursor/PNG/15.png"

## 当前显示的光标类型
var current_type: int = CURSOR_TYPE_NONE

## 系统级光标类型（如 A-move 模式）
var system_type: int = CursorType.DEFAULT

## 悬停级光标类型（临时覆盖）
var hover_type: int = CURSOR_TYPE_NONE
var _default_cursor: Texture2D = null
var _attack_cursor: Texture2D = null
var _select_cursor: Texture2D = null


func _static_analysis_anchor() -> void:
	var _cursor_cache_refs: Array[Texture2D] = [_default_cursor, _attack_cursor, _select_cursor]

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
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
	hover_type = CURSOR_TYPE_NONE
	_refresh_cursor()

## 快捷重置
func reset_to_default() -> void:
	system_type = CursorType.DEFAULT
	hover_type = CURSOR_TYPE_NONE
	_refresh_cursor()

func _refresh_cursor() -> void:
	var target_type: int = hover_type if hover_type != CURSOR_TYPE_NONE else system_type
	
	if current_type == target_type:
		return
		
	current_type = target_type
	var tex: Texture2D = _get_texture_for_type(target_type)
	
	if tex:
		# MOBA 样式的准星 (ATTACK=1, SELECT=2) 通常推荐使用中心热点 Vector2(16, 16)
		# 普通箭头推荐使用左上角 Vector2(0, 0)
		var hotspot: Vector2 = Vector2(0, 0)
		if target_type == CursorType.ATTACK or target_type == CursorType.SELECT:
			hotspot = Vector2(16, 16) # 假设贴图是 32x32
			
		Input.set_custom_mouse_cursor(tex, Input.CURSOR_ARROW, hotspot)
	else:
		Input.set_custom_mouse_cursor(null)

func _get_texture_for_type(type: int) -> Texture2D:
	match type:
		CursorType.DEFAULT: return _get_or_load_cursor_texture(default_cursor_path, "_default_cursor")
		CursorType.ATTACK: return _get_or_load_cursor_texture(attack_cursor_path, "_attack_cursor")
		CursorType.SELECT: return _get_or_load_cursor_texture(select_cursor_path, "_select_cursor")
	return null


func _get_or_load_cursor_texture(path: String, slot_name: String) -> Texture2D:
	var cached: Texture2D = get(slot_name) as Texture2D
	if cached != null or path.is_empty():
		return cached
	cached = load(path) as Texture2D
	set(slot_name, cached)
	return cached
