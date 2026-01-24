class_name EnemyIdleState
extends State

func enter() -> void:
	if entity:
		entity.play_anim("idle")
		if entity.mover_component:
			entity.mover_component.stop()

func physics_update(_delta: float) -> void:
	if not entity or entity.is_dead: return
	
	# 通过 AbilityController 获取普攻的首选目标
	# 这会自动调用 Ability 里的 TargetNearest/TargetSearcher 组件
	if entity.ability_controller:
		var target = entity.ability_controller.get_basic_attack_target()
		if target:
			fsm.change_state("chase")
