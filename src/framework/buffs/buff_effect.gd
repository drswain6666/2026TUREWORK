## Buff 效果基类 (Buff Effect Base)
##
## 所有 Buff 效果的抽象基类，定义效果的生命周期接口。
## [br]具体效果（属性修改、周期伤害、护盾等）通过继承此类实现。
## [br][br]
## [b]设计理念：[/b]
## [br]类似 [AbilityComponent]，通过子类扩展实现不同效果类型。
## [br]一个 [BuffData] 可以包含多个 BuffEffect，组合成复杂效果。
## [br][br]
## [b]生命周期方法：[/b]
## [br]• [method apply] - Buff 首次生效时调用
## [br]• [method tick] - 每帧更新（用于周期性效果）
## [br]• [method on_stack_changed] - 堆叠层数变化时调用
## [br]• [method remove] - Buff 结束时调用
## [br][br]
## [b]内置效果类型：[/b]
## [br]• [StatModifierEffect] - 属性修改（攻击力、移速等）
## [br]• [HealOverTimeEffect] - 周期回血
## [br]• [CleanseDebuffEffect] - 驱散可驱散减益
## [br]• [ConsumeOnHitEffect] - 攻击后消耗
## [br]• [SilverBoltsEffect] - 印记触发（薇恩W）
## [br]• [MarkVisualEffect] - 印记视觉效果
## [br][br]
## [b]创建自定义效果：[/b]
## [codeblock]
## class_name MyCustomEffect extends BuffEffect
## 
## @export var damage_per_tick: float = 5.0
## 
## func apply(context: BuffContext) -> void:
##     print("效果开始")
## 
## func tick(context: BuffContext, delta: float) -> void:
##     # 每帧造成伤害
##     var health = context.get_target_component(HealthComponent)
##     if health:
##         health.take_damage(damage_per_tick * delta)
## 
## func remove(context: BuffContext) -> void:
##     print("效果结束")
## [/codeblock]
## [br]
## [b]注意事项：[/b]
## [br]• BuffEffect 是 [Resource]，会被多个实例共享
## [br]• [BuffInstance] 会自动 [method Resource.duplicate] 每个效果
## [br]• 不要在效果中存储实例状态，使用 [BuffContext] 或 [BuffInstance]
## @tutorial(Buff系统指南): res://学习报告/系统指南/Buff系统指南.md
class_name BuffEffect
extends Resource


## 效果应用时调用（Buff 首次生效）。
## [br]用于初始化效果、连接信号、应用即时效果等。
## [br][br]
## [b]常见用途：[/b]
## [br]• 应用属性修改器
## [br]• 连接攻击/受伤信号
## [br]• 生成视觉效果
## [br][br]
## @param context 包含目标、来源、Buff实例等信息的上下文对象
func apply(_context: BuffContext) -> void:
	pass


## 效果移除时调用（Buff 结束、被驱散、死亡等）。
## [br]用于清理资源、断开信号、移除视觉效果等。
## [br][br]
## [b]注意：[/b] 必须清理 [method apply] 中创建的所有内容
## [br][br]
## @param context 上下文对象
func remove(_context: BuffContext) -> void:
	pass


## 每帧更新（用于周期性效果、护盾衰减等）。
## [br]只有当 Buff 处于激活状态时才会被调用。
## [br][br]
## [b]性能提示：[/b] 避免在此方法中执行重计算
## [br][br]
## @param context 上下文对象
## @param delta 帧间隔时间（秒）
func tick(_context: BuffContext, _delta: float) -> void:
	pass


## 堆叠层数变化时调用。
## [br]用于根据层数调整效果强度、触发特殊效果等。
## [br][br]
## [b]使用场景：[/b]
## [br]• 印记达到指定层数时触发爆发伤害
## [br]• 根据层数缩放视觉效果
## [br]• 层数归零时提前结束 Buff
## [br][br]
## @param context 上下文对象
## @param old_stacks 变化前的层数
## @param new_stacks 变化后的层数
func on_stack_changed(_context: BuffContext, _old_stacks: int, _new_stacks: int) -> void:
	pass


## 获取效果的调试描述（用于日志输出）。
## [br]默认返回脚本文件名。
func get_debug_description() -> String:
	return get_script().get_path().get_file().get_basename()
