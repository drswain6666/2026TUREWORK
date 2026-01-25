class_name EnemyIdleState
extends State

func enter() -> void:
	if entity:
		entity.play_anim("idle")
		if entity.get_component(MoverComponent):
			entity.get_component(MoverComponent).stop()

func physics_update(_delta: float) -> void:
	if not entity or entity.is_dead: return
	
	# 通过 AbilityController 获取普攻的首选目标
	# 这会自动调用 Ability 里的 TargetNearest/TargetSearcher 组件
	if entity.get_component(AbilityController):
		var target = entity.get_component(AbilityController).get_basic_attack_target()
		if target:
			fsm.change_state("chase")
