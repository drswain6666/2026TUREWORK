## [AbilityStats.parameters] 检视器元数据：路径为「高级属性/子分类/属性名」，嵌套子资源检视器也能折叠；[br]与 [Dictionary] 的英文字符串键分离。[br]同文件 [code]doc[/code] 键仅供维护者阅读，检视器悬停说明已移除。
class_name AbilityStatsParameterRegistry
extends RefCounted

const _INSPECTOR_ROOT := "高级属性"

## 每条：子分类中文名、行标题、字典键、类型与范围 hint（[code]doc[/code] 非检视器用）。
## 仅收录「当前仓库技能数据里确有在用」的键（以 [code]resources/stats/abilities/**/*.tres[/code] 为准）；其余回退键仍可由代码读取，但不进检视器以免误判。
const _PROPS: Array = [
	{
		"subcat": "战斗通用",
		"label": "击退力度",
		"key": &"knockback_force",
		"type": TYPE_FLOAT,
		"hint": PROPERTY_HINT_RANGE,
		"hint_string": "0,8000,1,or_greater",
		"default": 0.0,
		"doc": "例：自爆被动 [code]20016[/code] 等级资源写入击退。一般 Hitbox 仍优先读此键（>0）。",
	},
	{
		"subcat": "战斗通用",
		"label": "僵直时长",
		"key": &"stun_duration",
		"type": TYPE_FLOAT,
		"hint": PROPERTY_HINT_RANGE,
		"hint_string": "0,10,0.01,or_greater",
		"default": 0.0,
		"doc": "受击僵直时长（秒）。运行时写入 DamageData.stun_duration，由结算层统一消费。",
	},
	{
		"subcat": "召唤",
		"label": "怪物编号",
		"key": &"summon_monster_id",
		"type": TYPE_INT,
		"hint": PROPERTY_HINT_RANGE,
		"hint_string": "0,999999,1,or_greater",
		"default": 0,
		"doc": "例：召唤技 [code]20990[/code]；须与 [AbilitySummonEnemies] 同技能。",
	},
	{
		"subcat": "召唤",
		"label": "召唤数量",
		"key": &"summon_count",
		"type": TYPE_INT,
		"hint": PROPERTY_HINT_RANGE,
		"hint_string": "1,12,1",
		"default": 1,
		"doc": "同上。",
	},
	{
		"subcat": "召唤",
		"label": "召唤等级",
		"key": &"summon_monster_level",
		"type": TYPE_INT,
		"hint": PROPERTY_HINT_RANGE,
		"hint_string": "1,99,1",
		"default": 1,
		"doc": "同上。",
	},
	{
		"subcat": "召唤",
		"label": "距召唤者最小距离",
		"key": &"summon_distance_min",
		"type": TYPE_FLOAT,
		"hint": PROPERTY_HINT_RANGE,
		"hint_string": "0,2000,1,or_greater",
		"default": 0.0,
		"doc": "像素；0 表示内圈约 28（与旧版一致）。与最大距离组成环带随机半径。",
	},
	{
		"subcat": "召唤",
		"label": "距召唤者最大距离",
		"key": &"summon_distance_max",
		"type": TYPE_FLOAT,
		"hint": PROPERTY_HINT_RANGE,
		"hint_string": "0,2000,1,or_greater",
		"default": 0.0,
		"doc": "像素；0 表示外圈为技能射程。可与最小距离相等以固定半径。",
	},
]


static func _full_path(subcat: String, label: String) -> String:
	return "%s/%s/%s" % [_INSPECTOR_ROOT, subcat, label]


static func build_property_list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Variant in _PROPS:
		var ed: Dictionary = e as Dictionary
		var path_str := _full_path(String(ed["subcat"]), String(ed["label"]))
		out.append(
			{
				"name": path_str,
				"type": int(ed["type"]),
				"usage": PROPERTY_USAGE_DEFAULT,
				"hint": int(ed.get("hint", PROPERTY_HINT_NONE)),
				"hint_string": String(ed.get("hint_string", "")),
			}
		)
	return out


static func path_to_key(path: String) -> StringName:
	for e: Variant in _PROPS:
		var ed: Dictionary = e as Dictionary
		if _full_path(String(ed["subcat"]), String(ed["label"])) == path:
			return ed["key"] as StringName
	return StringName()


static func default_for_key(key: StringName) -> Variant:
	for e: Variant in _PROPS:
		var ed: Dictionary = e as Dictionary
		if ed["key"] == key:
			return ed["default"]
	return null


static func type_for_path(path: String) -> int:
	for e: Variant in _PROPS:
		var ed: Dictionary = e as Dictionary
		if _full_path(String(ed["subcat"]), String(ed["label"])) == path:
			return int(ed["type"])
	return TYPE_NIL


static func is_managed_path(path: String) -> bool:
	return not path_to_key(path).is_empty()


## 从 [AbilityStats.parameters] 读取浮点键；兼容键为 [String] 或 [StringName]（导表/.tres 加载后与字面量 [code]"knockback_force"[/code] 不一致时，[method Dictionary.has] 可能恒为 false）。
static func read_float_from_parameters_dict(params: Dictionary, key: StringName) -> float:
	if params.is_empty():
		return 0.0
	var want := String(key)
	for dk in params.keys():
		if String(dk) == want:
			return maxf(0.0, float(params[dk]))
	return 0.0


## 兼容旧版检视器插件调用；项目已移除悬停说明，固定返回空。
static func description_for_path(_path: String) -> String:
	return ""


static func hint_string_for_path(path: String) -> String:
	for e: Variant in _PROPS:
		var ed: Dictionary = e as Dictionary
		if _full_path(String(ed["subcat"]), String(ed["label"])) == path:
			return String(ed.get("hint_string", ""))
	return ""
