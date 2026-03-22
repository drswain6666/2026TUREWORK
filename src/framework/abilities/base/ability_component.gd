## 技能组件基类 (Ability Component Base)
##
## 技能逻辑的原子单元，每一个具体的技能效果（如伤害、Buff、位移）都应继承自此类。
## [br][br]
## [b]核心职责：[/b]
## [br]• 提供统一的激活接口 [method activate]
## [br]• 支持执行延迟 [member exec_delay]
## [br]• 接收技能上下文 [AbilityContext] 获取施法者、目标等信息
## [br][br]
## [b]生命周期：[/b]
## [codeblock]
## 1. Ability.execute() 被调用
## 2. 遍历所有子 AbilityComponent
## 3. 调用 component.activate(context)
## 4. 等待 exec_delay 后执行 _activate()
## [/codeblock]
## [br]
## [b]使用方法：[/b]
## [br]1. 创建继承此类的脚本
## [br]2. 重写 [method _activate] 实现具体逻辑
## [br]3. 在编辑器中将脚本添加为 Ability 的子节点
## [br][br]
## [b]示例：[/b]
## [codeblock]
## class_name AbilityDealDamage extends AbilityComponent
## 
## @export var damage: float = 10.0
## 
## func _activate(context: AbilityContext) -> void:
##     for target in context.targets:
##         var health = target.get_component(HealthComponent)
##         if health:
##             health.take_damage(damage)
## [/codeblock]
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityComponent
extends Node

enum ExecutePhase {
	WINDUP,
	ACTIVE,
	RECOVERY,
}

## 执行延迟时间（秒）。
## [br]设置后，组件会在 [method activate] 被调用后等待指定时间再执行 [method _activate]。
## [br]用于实现技能前摇、延迟触发等效果。
@export var exec_delay: float = 0.0
## 组件执行阶段：由 Ability 三阶段计时器调度。
## [br]默认 ACTIVE（触发伤害期）执行。
@export var execute_phase: ExecutePhase = ExecutePhase.ACTIVE


## 激活组件（由 Ability 调用）。
## [br]处理延迟逻辑后调用 [method _activate]。
## [br][br]
## [b]注意：[/b] 不要重写此方法，请重写 [method _activate]。
func activate(context: AbilityContext) -> void:
	if context.ability and not context.ability.is_casting and not context.ability.is_passive_skill():
		return
	if exec_delay > 0.0:
		await get_tree().create_timer(exec_delay, false).timeout
		if context.ability and not context.ability.is_casting and not context.ability.is_passive_skill():
			return
	
	_activate(context)


func should_execute_in_phase(phase: Ability.CastPhase) -> bool:
	match phase:
		Ability.CastPhase.WINDUP:
			return execute_phase == ExecutePhase.WINDUP
		Ability.CastPhase.ACTIVE:
			return execute_phase == ExecutePhase.ACTIVE
		Ability.CastPhase.RECOVERY:
			return execute_phase == ExecutePhase.RECOVERY
		_:
			return false


## 执行组件的具体逻辑（子类重写）。
## [br]当技能激活且延迟结束后被调用。
## [br][br]
## @param context 技能上下文，包含施法者 [member AbilityContext.caster]、
## 目标列表 [member AbilityContext.targets]、施法位置等信息。
func _activate(_context: AbilityContext) -> void:
	pass
