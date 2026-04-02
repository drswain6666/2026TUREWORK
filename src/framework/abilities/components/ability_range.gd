## 技能范围组件 (Ability Range)
##
## 提供技能范围数据的查询接口。
## [br]本身不参与激活流程，仅作为数据访问组件。
## [br][br]
## [b]功能说明：[/b]
## [br]• 从绑定的 [AbilityStats] 读取范围配置
## [br]• 提供 [method get_range] 和 [method get_tracking_range] 接口
## [br][br]
## [b]范围类型：[/b]
## [br]• ability_range: 技能有效释放距离
## [br]• tracking_range: 传感器追踪范围（通常更大）
## [br][br]
## [b]使用场景：[/b]
## [br]• 检查目标是否在攻击范围内
## [br]• UI 显示技能范围指示器
## [br]• AI 决策时判断是否可以施法
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityRange
extends AbilityComponent


func _basic_attack_range_extension_pixels(ability: Ability) -> float:
	if ability == null:
		return 0.0
	var ac: AbilityController = NodeUtils.get_first_parent_of_type(ability, AbilityController) as AbilityController
	if ac == null or not ac.is_basic_attack_skill(ability):
		return 0.0
	return ac.get_basic_attack_range_extension_pixels()


## 获取技能的有效释放范围。
## [br]优先从绑定的 [AbilityStats] 资源获取。
## [br]未配置时返回 0。
func get_range() -> float:
	var ability: Ability = NodeUtils.get_first_parent_of_type(self, Ability) as Ability
	if ability == null or ability.stats == null:
		return 0.0
	var ext: float = _basic_attack_range_extension_pixels(ability)
	if ability.stats.uses_hitbox_range_authority():
		var sp: HitboxSpawner = ability.find_first_hitbox_spawner_in_subtree()
		if sp:
			var caster_node: Node2D = NodeUtils.get_first_parent_of_type(ability, Entity) as Node2D
			if caster_node:
				return sp.get_authoritative_reach_world_pixels(caster_node) + ext
			return sp.get_authoritative_reach_pixels() + ext
		push_warning(
			"AbilityRange: skill_id=%s 配置为 range_authority=hitbox 但未找到 HitboxSpawner，已回退 ability_range。"
			% String(ability.stats.skill_id)
		)
		return ability.stats.ability_range + ext
	return ability.stats.ability_range + ext


## 获取技能的追踪范围。
## [br]用于传感器感知边界，通常大于 ability_range。
func get_tracking_range() -> float:
	var ability: Ability = NodeUtils.get_first_parent_of_type(self, Ability) as Ability
	if ability and ability.stats:
		return ability.stats.tracking_range + _basic_attack_range_extension_pixels(ability)
	return 0.0


## 该组件不参与 activate 流程
func _activate(_context: AbilityContext) -> void:
	pass
