## 在施法时间轴中请求 [AmmoReloadComponent] 开始换弹（用于 X 槽技能）。
class_name AbilityRequestReload
extends AbilityComponent

const _AmmoReloadScr = preload("res://src/framework/components/ammo_reload_component.gd")


func _activate(context: AbilityContext) -> void:
	if context == null or context.caster == null:
		return
	if not context.caster.has_method("get_component"):
		return
	var ammo: Node = context.caster.get_component(_AmmoReloadScr)
	if ammo == null:
		return
	if ammo.request_reload():
		var caster2d: Node2D = context.caster as Node2D
		if caster2d != null:
			## 贴在角色表现根（Visual）附近，避免用实体原点 + 大负 Y 导致飘字过高。
			var float_pos: Vector2 = caster2d.global_position + Vector2(0.0, -18.0)
			var vis: Node = caster2d.get_node_or_null("Visual")
			if vis is Node2D:
				float_pos = (vis as Node2D).global_position + Vector2(0.0, -10.0)
			CombatEventBus.emit_combat_ui_float_text(float_pos, "开始换弹", Color.WHITE)
			ammo.suppress_reload_cast_fail_float_pending()
		return

	## 与 [method AmmoReloadComponent.request_reload] 失败分支一致：仅「有弹匣空位但备弹为 0」时提示备弹不足。
	var mag_max: int = ammo.get_magazine_max()
	var need: int = mag_max - ammo.get_current_magazine()
	if need <= 0 or ammo.is_reloading():
		return
	if ammo.get_current_reserve() > 0:
		return
	var ac: AbilityController = context.caster.get_component(AbilityController) as AbilityController
	if ac != null and context.ability != null:
		ac._emit_cast_failed(AbilityController.CastFailReason.NO_RESERVE_AMMO, context.ability, 0, true)
