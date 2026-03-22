## 技能施加护盾组件 (Ability Apply Shield)
##
## 在技能激活时给目标添加临时护盾。
## 主要用于位移/强化类技能触发即时护盾。
class_name AbilityApplyShield
extends AbilityComponent

const ShieldComponentScript = preload("res://src/framework/components/shield_component.gd")

enum TargetType {
	SELF,
	TARGET,
}

## 护盾目标类型（默认自身）。
@export var target_type: TargetType = TargetType.SELF
## 临时护盾唯一ID前缀（同一技能多次释放会自动附加时间戳避免冲突）。
@export var shield_id_prefix: StringName = &"ability_shield"
## 护盾来源类型（仅用于调试/区分来源）。
@export var source_type: StringName = &"ability"
## 护盾值（<=0 时尝试从 AbilityStats.parameters.shield_value 读取）。
@export var shield_value: float = 0.0
## 持续时间（<=0 表示永久，<=0 且参数存在时读配置）。
@export var duration: float = 0.0
## 扣除优先级（越大越先扣）。
@export var priority: int = 100

## 可选恢复参数（默认不恢复）
@export var regen_per_second: float = 0.0
@export var unbroken_recovery_delay: float = 0.0
@export var broken_recovery_delay: float = 0.0


func _activate(context: AbilityContext) -> void:
	var target: Node = _resolve_target(context)
	if target == null:
		push_warning("[AbilityApplyShield] 无法获取目标")
		return
	if not target.has_method("get_component"):
		push_warning("[AbilityApplyShield] 目标没有 get_component 方法")
		return

	var shield_comp = target.get_component(ShieldComponentScript)
	if shield_comp == null:
		# 兜底：按约定节点名查找，避免类型查找在边界场景失效。
		shield_comp = target.get_node_or_null("ShieldComponent")
	if shield_comp == null:
		push_warning("[AbilityApplyShield] 目标没有 ShieldComponent")
		return

	var value := _resolve_shield_value(context)
	if value <= 0.0:
		return
	var final_duration := _resolve_duration(context)
	var unique_id := StringName("%s_%d" % [shield_id_prefix, Time.get_ticks_msec()])

	shield_comp.add_temporary_shield({
		"shield_id": unique_id,
		"source_type": source_type,
		"max_value": value,
		"current_value": value,
		"regen_per_second": regen_per_second,
		"unbroken_recovery_delay": unbroken_recovery_delay,
		"broken_recovery_delay": broken_recovery_delay,
		"priority": priority,
		"duration": final_duration,
		"remaining_duration": final_duration,
	})


func _resolve_target(context: AbilityContext) -> Node:
	match target_type:
		TargetType.SELF:
			return context.caster
		TargetType.TARGET:
			if context.targets.size() > 0 and context.targets[0] is Node:
				return context.targets[0]
	return null


func _resolve_shield_value(context: AbilityContext) -> float:
	if shield_value > 0.0:
		return shield_value
	if context.ability and context.ability.stats:
		return float(context.ability.stats.parameters.get("shield_value", 0.0))
	return 0.0


func _resolve_duration(context: AbilityContext) -> float:
	if duration > 0.0:
		return duration
	if context.ability and context.ability.stats:
		return float(context.ability.stats.parameters.get("shield_duration", -1.0))
	return -1.0
