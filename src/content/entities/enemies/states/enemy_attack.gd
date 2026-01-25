class_name EnemyAttackState
extends State

func enter() -> void:
	if not entity or not entity.get_component(AbilityController): return
	
	if entity.get_component(MoverComponent):
		entity.get_component(MoverComponent).stop()
	
	# 触发攻击技能（默认使用配置的普攻）
	# 注意：朝向由技能内部的目标搜索组件自动同步
	entity.get_component(AbilityController).trigger_ability(entity.get_component(AbilityController).basic_attack)

func physics_update(_delta: float) -> void:
	if not entity or entity.is_dead: return
	
	# 如果动作结束且不在攻击冷却，可以回到追击状态
	if not entity.is_acting:
		fsm.change_state("chase")
