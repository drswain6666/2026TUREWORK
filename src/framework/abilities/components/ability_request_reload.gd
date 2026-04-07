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
		_emit_reload_float_text(context.caster, "开始换弹")
		ammo.suppress_reload_cast_fail_float_pending()
		return

	var mag_max: int = ammo.get_magazine_max()
	var need: int = mag_max - ammo.get_current_magazine()
	## 匣已满且仍有备弹：无需换弹，不进入 [method AmmoReloadComponent.request_reload]（其已因 need<=0 返回 false）。
	if need <= 0:
		if mag_max > 0 and ammo.get_current_reserve() > 0:
			_emit_reload_float_text(context.caster, "子弹充足")
		return
	if ammo.is_reloading():
		return
	## 有匣位、备弹大于 0 时 [method request_reload] 应已成功；此处仅「有匣位但备弹为 0」提示备弹不足。
	if ammo.get_current_reserve() > 0:
		return
	var ac: AbilityController = context.caster.get_component(AbilityController) as AbilityController
	if ac != null and context.ability != null:
		ac._emit_cast_failed(AbilityController.CastFailReason.NO_RESERVE_AMMO, context.ability, 0, true)


func _emit_reload_float_text(caster: Node, message: String) -> void:
	var caster2d: Node2D = caster as Node2D
	if caster2d == null:
		return
	var float_pos: Vector2 = caster2d.global_position + Vector2(0.0, -18.0)
	var vis: Node = caster2d.get_node_or_null("Visual")
	if vis is Node2D:
		float_pos = (vis as Node2D).global_position + Vector2(0.0, -10.0)
	CombatEventBus.emit_combat_ui_float_text(float_pos, message, FloatTextStyleTypes.Id.COMBAT_UI_NEUTRAL)
