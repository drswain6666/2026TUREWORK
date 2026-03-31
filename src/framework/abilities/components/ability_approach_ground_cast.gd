## 地面瞄准走近施法标记 (Approach Ground Cast)
##
## 挂在 [Ability] 下作为子节点（非 [AbilityComponent]），表示该技能以鼠标世界坐标为落点，
## 且玩家在超出 [AbilityStats.ability_range] 时应先走到可施放距离再施法。
## [br]实际逻辑由 [AbilityController] 处理。
class_name AbilityApproachGroundCast
extends Node


## 与 [AbilityTargetSearcher._get_ability_range] 优先级一致。
## [param caster] 施法实体；普攻时用于叠加 [StatType.Type.ATTACK_RANGE_POINTS] 折算距离。
static func get_cast_range_for(ability: Ability, caster: Node = null) -> float:
	if ability == null:
		return 999999.0
	var ext: float = _basic_attack_range_extension_pixels(ability, caster)
	var range_comp: AbilityRange = ability.get_range_component()
	if range_comp:
		var rv: float = range_comp.get_range()
		if rv > 0.0:
			return rv
	if ability.stats and ability.stats.ability_range > 0.0:
		return ability.stats.ability_range + ext
	return 999999.0


static func _basic_attack_range_extension_pixels(ability: Ability, caster: Node) -> float:
	if caster == null or not caster is Entity:
		return 0.0
	var ac: AbilityController = (caster as Entity).get_component(AbilityController) as AbilityController
	if ac == null or not ac.is_basic_attack_skill(ability):
		return 0.0
	return ac.get_basic_attack_range_extension_pixels()


static func get_cursor_aim_world(caster: Node) -> Vector2:
	if caster == null:
		return Vector2.ZERO
	var vp: Viewport = caster.get_viewport()
	if vp == null:
		return Vector2.ZERO
	var cam: Camera2D = vp.get_camera_2d()
	if cam:
		return cam.get_global_mouse_position()
	return Vector2.ZERO


static func find_on(ability: Ability) -> AbilityApproachGroundCast:
	if ability == null:
		return null
	for c in ability.get_children():
		if c is AbilityApproachGroundCast:
			return c as AbilityApproachGroundCast
	return null
