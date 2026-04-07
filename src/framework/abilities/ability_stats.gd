@tool
## 技能基础配置资源 (Ability Configuration Resource)
## 定义技能的基础数值（施法距离、冷却、消耗等），作为数据驱动架构的核心资源。
class_name AbilityStats
extends Resource

const _ABILITY_PARAM_REGISTRY = preload("res://src/framework/abilities/ability_stats_parameter_registry.gd")

const SKILL_TYPE_BASIC_ATTACK: StringName = &"basic_attack"
const SKILL_TYPE_PASSIVE_ABILITY: StringName = &"passive_ability"
## 英雄初始被动（绑定槽 passive_ability）；与 [member SKILL_TYPE_PASSIVE_ABILITY] 在成长规则上等价，表驱动推荐用此类型表达语义。
const SKILL_TYPE_HERO_PASSIVE_SKILL: StringName = &"hero_passive_skill"
const SKILL_TYPE_ACTIVE_SKILL: StringName = &"active_skill"
const SKILL_TYPE_PASSIVE_SKILL: StringName = &"passive_skill"
const SKILL_TYPE_SUSTAINED_SKILL: StringName = &"sustained_skill"

## 施法/索敌距离以表定 [member ability_range]（及普攻射程点等）为准：指向性、走位施法、炸弹落点等。
const RANGE_AUTHORITY_CAST: StringName = &"cast"
## 施法/索敌距离以技能场景内 [HitboxSpawner] 几何推导为准（近战触发盒为主）；[member ability_range] 仍可填作 UI/参考，不参与距离判定。
const RANGE_AUTHORITY_HITBOX: StringName = &"hitbox"

var _inspector_growth_mode: bool = false

@export_storage var inspector_growth_mode: bool:
	get:
		return _inspector_growth_mode
	set(value):
		_inspector_growth_mode = value

@export_group("基础信息")
## 技能主ID：配置系统中的唯一标识（推荐数值ID字符串，如 20001）。
@export var skill_id: StringName = &""
## 技能名称：在UI界面（技能栏、详情页）显示的名称。
@export var ability_name: String = "New Ability"
## 技能图标：在UI界面显示的图标资源。
@export var icon: Texture2D
## 技能描述：对技能效果的文字说明，支持多行文本。
@export_multiline var description: String = ""
## @deprecated 兼容字段；是否被动请以 [member skill_type] 为准（[code]passive_*[/code] / [code]hero_passive_skill[/code]）。同步脚本会从类型推导写入。
@export var is_passive: bool = false
## 技能类型：用于区分普攻、初始被动、技能栏主动、技能栏被动。
@export var skill_type: StringName = SKILL_TYPE_ACTIVE_SKILL

@export_group("通用参数")
## 冷却时间：技能释放后的基础冷却时间（秒）。
@export var cooldown: float = 1.0
## 前摇时长（秒）：动作开始到触发伤害前的时长。
@export var windup_duration: float = 0.0
## 触发伤害时长（秒）：触发盒开启并可造成伤害的时长。
@export var active_duration: float = 0.0
## 后摇时长（秒）：伤害结束后的收尾时长。
@export var recovery_duration: float = 0.0
## 后摇期间是否允许移动：true=可移动取消后摇，false=保持锁定到后摇结束。
@export var can_move_during_recovery: bool = true
## 能量消耗：释放技能所需消耗的能量值。
@export var energy_cost: float = 0.0
## 持续技能：开启时每秒消耗的能量（0 表示不按时间扣）。表驱动时写入 [member parameters] 同名键，由同步脚本映射到此字段。
@export var sustained_energy_drain_per_second: float = 0.0
## 持续技能：每次普攻生效阶段额外消耗的能量（0 表示不按普攻扣）。表驱动见 [member parameters]。
@export var sustained_energy_drain_per_basic_attack: float = 0.0
## 持续技能：开启时每秒消耗的体力（与能量独立；0 表示不按时间扣体力）。
@export var sustained_stamina_drain_per_second: float = 0.0
## 追踪范围：传感器发现敌人的距离，决定了角色开始追踪/产生反应的半径。
## [br][b]注意：[/b]此属性仅用于普攻技能，其他技能配置此值无效。
@export var tracking_range: float = 300.0
## 攻击范围：统一定义技能的有效释放距离，决定了角色何时停下并开始施放技能。
@export var ability_range: float = 100.0
## 射程语义：[member RANGE_AUTHORITY_CAST] 时距离判定用本资源 [member ability_range]（及 [AbilityRange] 组件内的普攻加成逻辑）；[member RANGE_AUTHORITY_HITBOX] 时距离判定由场景中 [HitboxSpawner] 的 [method HitboxSpawner.get_authoritative_reach_pixels] 推导，避免表与触发盒漂移。
@export var range_authority: StringName = RANGE_AUTHORITY_CAST

@export_group("伤害配置")
## 伤害计算策略
## [br]定义技能造成伤害的计算方式（基础伤害、攻击力加成、目标已损失生命值等）。
## [br]当前约定：技能/子弹默认 [code]BASE_DAMAGE[/code]（固定值）+ [code]ATTACK_POWER × 1.0[/code]，见 [method DamageCalculationStrategy.create_physical_flat_plus_full_ad]。
## [br]如果为空，[HitboxSpawner] 使用其 [member HitboxSpawner.damage_fallback]；不在 [member parameters] 中读伤害。
@export var damage_strategy: DamageCalculationStrategy
## 组件用键值字典（英文字符串键）。检视器「高级属性」仅列出**当前项目技能数据里确有在用**的键（见注册表）；其余键仍可手写进字典或由导表写入。
## [br]注册表：[AbilityStatsParameterRegistry]（[code]ability_stats_parameter_registry.gd[/code]）。
@export var parameters: Dictionary = {}

@export_group("成长配置")
## 技能初始等级（由 skill_base 配置驱动）
@export var initial_level: int = 1
## 技能最大等级（由 skill_base 配置驱动）
@export var max_level: int = 1
## 为 true：开局即为 [member initial_level] 且不可用技能点升级（固定等级主动，如换弹）。
@export var fixed_skill_level_no_points: bool = false
## 技能等级数值映射：key=技能等级，value=该等级使用的 AbilityStats 资源
@export var level_stats: Dictionary = {}

@export_category("高级属性")
## 检视器分区锚点；勿删改。动态字段路径以「高级属性/」开头，嵌套子资源亦折叠于此；不继承上一段 [code]@export_group[/code]。
@warning_ignore("unused_private_class_variable")
@export var _adv_param_inspector_anchor: int = 0


func _get(property: StringName) -> Variant:
	var ps := String(property)
	if _ABILITY_PARAM_REGISTRY.is_managed_path(ps):
		var key_sn: StringName = _ABILITY_PARAM_REGISTRY.path_to_key(ps)
		var def: Variant = _ABILITY_PARAM_REGISTRY.default_for_key(key_sn)
		if def == null:
			return null
		var ks := String(key_sn)
		if parameters.has(ks):
			return parameters[ks]
		return def
	return null


func _set(property: StringName, value: Variant) -> bool:
	var ps := String(property)
	if not _ABILITY_PARAM_REGISTRY.is_managed_path(ps):
		return false
	var key := String(_ABILITY_PARAM_REGISTRY.path_to_key(ps))
	var t: int = _ABILITY_PARAM_REGISTRY.type_for_path(ps)
	var coerced: Variant = value
	if t == TYPE_INT:
		coerced = int(value)
	elif t == TYPE_FLOAT:
		coerced = float(value)
	parameters[key] = coerced
	emit_changed()
	return true


func _get_property_list() -> Array[Dictionary]:
	## 不在检视器注册虚拟「高级属性/…」行：在 [member level_stats] 内嵌展开等级子资源时，与 Godot 4.6 字典嵌套检视器叠用会触发 VM「Stack underflow」。
	## 等级 .tres 请直接编辑 [member parameters]（成长根仍为 STORAGE，走表/子资源维护）。
	return []


func _validate_property(property: Dictionary) -> void:
	var prop_name: String = String(property.get("name", ""))
	if prop_name == "_adv_param_inspector_anchor":
		property["usage"] = PROPERTY_USAGE_STORAGE
		return
	if prop_name == "parameters":
		if _inspector_growth_mode:
			property["usage"] = PROPERTY_USAGE_STORAGE
		return
	var base_fields: Array[String] = [
		"skill_id",
		"ability_name",
		"icon",
		"description",
		"is_passive",
		"skill_type",
		"cooldown",
		"windup_duration",
		"active_duration",
		"recovery_duration",
		"can_move_during_recovery",
		"energy_cost",
		"sustained_energy_drain_per_second",
		"sustained_energy_drain_per_basic_attack",
		"sustained_stamina_drain_per_second",
		"tracking_range",
		"ability_range",
		"range_authority",
		"damage_strategy",
		"parameters",
	]
	var growth_fields: Array[String] = [
		"initial_level",
		"max_level",
		"level_stats",
	]
	if _inspector_growth_mode:
		if prop_name in base_fields:
			property["usage"] = PROPERTY_USAGE_STORAGE
		return
	# 等级资源（lv*.tres）只承载本级静态数值，隐藏成长映射编辑入口。
	if prop_name in growth_fields:
		property["usage"] = PROPERTY_USAGE_STORAGE


func get_initial_level() -> int:
	return clampi(initial_level, 1, get_max_level())


func get_max_level() -> int:
	return maxi(1, max_level)


func get_stats_for_level(level: int) -> AbilityStats:
	var target_level: int = clampi(level, get_initial_level(), get_max_level())
	var exact = level_stats.get(target_level, null)
	var exact_stats := exact as AbilityStats
	if exact_stats:
		return exact_stats
	if target_level == get_initial_level():
		return self
	var fallback_level: int = -1
	for key in level_stats.keys():
		var lv: int = int(key)
		if lv <= target_level and lv > fallback_level:
			fallback_level = lv
	if fallback_level > 0:
		var fallback_variant = level_stats.get(fallback_level, null)
		var fallback_stats := fallback_variant as AbilityStats
		if fallback_stats:
			return fallback_stats
	# 严格类型安全：无法命中等级映射时返回自身作为最终兜底，避免返回 null。
	return self


func get_skill_type() -> StringName:
	if skill_type.is_empty():
		return SKILL_TYPE_ACTIVE_SKILL
	return skill_type


func is_basic_attack_skill() -> bool:
	return get_skill_type() == SKILL_TYPE_BASIC_ATTACK


func is_initial_passive_ability() -> bool:
	var t := get_skill_type()
	return t == SKILL_TYPE_PASSIVE_ABILITY or t == SKILL_TYPE_HERO_PASSIVE_SKILL


func is_passive_skill_type() -> bool:
	var t := get_skill_type()
	return (
		t == SKILL_TYPE_PASSIVE_ABILITY
		or t == SKILL_TYPE_HERO_PASSIVE_SKILL
		or t == SKILL_TYPE_PASSIVE_SKILL
	)


func is_sustained_skill_type() -> bool:
	return get_skill_type() == SKILL_TYPE_SUSTAINED_SKILL


## 是否以 Hitbox 几何作为 gameplay 施法/索敌距离（与 [member RANGE_AUTHORITY_CAST] 相对）。
func uses_hitbox_range_authority() -> bool:
	return range_authority == RANGE_AUTHORITY_HITBOX


func get_clamped_windup_duration() -> float:
	return maxf(0.0, windup_duration)


func get_clamped_active_duration() -> float:
	return maxf(0.0, active_duration)


func get_clamped_recovery_duration() -> float:
	return maxf(0.0, recovery_duration)


func get_total_timeline_duration() -> float:
	return get_clamped_windup_duration() + get_clamped_active_duration() + get_clamped_recovery_duration()


func resolve_timeline_durations() -> Vector3:
	var windup: float = get_clamped_windup_duration()
	var active: float = get_clamped_active_duration()
	var recovery: float = get_clamped_recovery_duration()
	# 严格按配置返回：显式配置为 0,0,0 时应直接使用，不再走保底节奏。
	return Vector3(windup, active, recovery)
