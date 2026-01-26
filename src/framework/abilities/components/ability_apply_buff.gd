## 技能应用 Buff 组件 (Ability Apply Buff Component)
## 在技能激活时给目标应用指定的 Buff。
## 支持对自身、目标或范围内敌人应用。
class_name AbilityApplyBuff
extends AbilityComponent

## 应用目标类型
enum TargetType {
	SELF,    ## 对自身应用
	TARGET,  ## 对技能目标应用
}

## 要应用的 Buff 数据
@export var buff_data: BuffData

## 应用目标
@export var target_type: TargetType = TargetType.TARGET


func _activate(context: AbilityContext) -> void:
	if not buff_data:
		push_warning("[AbilityApplyBuff] 未配置 buff_data")
		return
	
	var target: Node = null
	var source: Node = context.caster
	
	match target_type:
		TargetType.SELF:
			target = context.caster
		TargetType.TARGET:
			# 从 targets 数组获取第一个目标
			if context.targets.size() > 0:
				var first_target = context.targets[0]
				if first_target is Node:
					target = first_target
	
	if not target:
		# 对于 SELF 类型，如果没有目标也使用 caster
		if target_type == TargetType.SELF:
			target = context.caster
		else:
			push_warning("[AbilityApplyBuff] 无法获取目标")
			return
	
	# 获取目标的 BuffComponent
	if not target.has_method("get_component"):
		push_warning("[AbilityApplyBuff] 目标没有 get_component 方法")
		return
	
	var buff_comp = target.get_component(BuffComponent)
	if not buff_comp:
		push_warning("[AbilityApplyBuff] 目标没有 BuffComponent")
		return
	
	# 应用 Buff
	var instance = buff_comp.apply_buff(buff_data, source)
	if instance:
		# print("[AbilityApplyBuff] 成功应用 Buff: %s" % buff_data.buff_id)
		pass
