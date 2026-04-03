## 全游戏统一的品质枚举与展示（不写表）
class_name AttributeQuality
extends RefCounted

enum Type { COMMON, RARE, EPIC, LEGENDARY }


static func from_string(s: String) -> Type:
	var u: String = s.strip_edges().to_upper()
	match u:
		"COMMON":
			return Type.COMMON
		"RARE":
			return Type.RARE
		"EPIC":
			return Type.EPIC
		"LEGENDARY":
			return Type.LEGENDARY
		_:
			return Type.COMMON


static func get_display_name(quality: Type) -> String:
	match quality:
		Type.COMMON:
			return "普通"
		Type.RARE:
			return "稀有"
		Type.EPIC:
			return "史诗"
		Type.LEGENDARY:
			return "传说"
		_:
			return "普通"


static func get_accent_color(quality: Type) -> Color:
	match quality:
		Type.COMMON:
			return Color(0.85, 0.85, 0.88, 1.0)
		Type.RARE:
			return Color(0.31, 0.64, 0.88, 1.0)
		Type.EPIC:
			return Color(0.65, 0.30, 0.88, 1.0)
		Type.LEGENDARY:
			return Color(1.0, 0.84, 0.0, 1.0)
		_:
			return Color.WHITE


static func get_display_name_int(quality: int) -> String:
	return get_display_name(quality as Type)


static func get_accent_color_int(quality: int) -> Color:
	return get_accent_color(quality as Type)
