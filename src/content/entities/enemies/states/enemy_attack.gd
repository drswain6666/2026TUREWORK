class_name EnemyAttackState
extends State

func enter() -> void:
	if not entity or not entity.ability_controller: return
	
	if entity.mover_component:
		entity.mover_component.stop()
	
	# 获取当前目标进行朝向同步
	var target = entity.ability_controller.get_basic_attack_target()
	if target:
		entity.facing_direction = (target.global_position - entity.global_position).normalized()
	
	# 触发攻击技能（默认使用配置的普攻）
	entity.ability_controller.trigger_ability(entity.ability_controller.basic_attack)

func physics_update(_delta: float) -> void:
	if not entity or entity.is_dead: return
	
	# 如果动作结束且不在攻击冷却，可以回到追击状态
	if not entity.is_acting:
		fsm.change_state("chase")
