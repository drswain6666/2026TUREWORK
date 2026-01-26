## Buff 效果基类 (Buff Effect Base)
## 所有 Buff 效果的抽象基类，定义效果的生命周期接口。
## 具体效果（属性修改、周期伤害、护盾等）通过继承此类实现。
## 设计理念：类似 AbilityComponent，通过子类扩展实现不同效果类型。
class_name BuffEffect
extends Resource

## 效果应用时调用（Buff 首次生效）
## @param context: 包含目标、来源、实例等信息的上下文对象
func apply(context: BuffContext) -> void:
	pass


## 效果移除时调用（Buff 结束、被驱散、死亡等）
## @param context: 上下文对象
func remove(context: BuffContext) -> void:
	pass


## 每帧更新（用于周期性效果、护盾衰减等）
## @param context: 上下文对象
## @param delta: 帧间隔时间
func tick(context: BuffContext, delta: float) -> void:
	pass


## 堆叠层数变化时调用
## @param context: 上下文对象
## @param old_stacks: 变化前的层数
## @param new_stacks: 变化后的层数
func on_stack_changed(context: BuffContext, old_stacks: int, new_stacks: int) -> void:
	pass


## 获取效果的调试描述（用于日志输出）
func get_debug_description() -> String:
	return get_script().get_path().get_file().get_basename()
