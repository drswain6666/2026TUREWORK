@tool
extends EditorInspectorPlugin

## 曾为 [AbilityStats] 的「通用参数」列提供中文标题（[code]_parse_property[/code] + [code]add_property_editor[/code]）。
## Godot 4.6：在嵌套子资源（如 [code]level_stats[/code] 内联 [AbilityStats]）时，[method _can_handle] 无论用 [code]get_script() == preload[/code]、[code]is AbilityStats[/code] 或 [code]get_script().resource_path[/code] 均可能触发检视器重入，导致 **Stack overflow** 与 **Stack underflow**。
## 因此本插件**不再拦截** AbilityStats 检视；技能根/等级 .tres 走引擎默认检视器（字段名为英文）。若未来小版本修复，可再恢复下方逻辑。


func _can_handle(_object: Object) -> bool:
	return false


# --- 以下保留作日后恢复参考（当前不可启用）---
# const _ABILITY_STATS_SCRIPT_PATH := "res://src/framework/abilities/ability_stats.gd"
# const _CN_LABELS: Dictionary = { ... }
# func _parse_property(...) -> bool: ...
