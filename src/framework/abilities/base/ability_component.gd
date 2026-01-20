## 技能组件基类 (Ability Component Base)
## 技能逻辑的原子单元。支持执行延迟，每一个具体的技能效果（如伤害、特效、位移）都应继承自此类。
class_name AbilityComponent
extends Node

@export var exec_delay:float = 0.0

func activate(context: AbilityContext):

	if exec_delay > 0.0:
		await get_tree().create_timer(exec_delay,false).timeout

	_activate(context)

func _activate(_context: AbilityContext):
	print("AbilityComponent %s" % self.name)
