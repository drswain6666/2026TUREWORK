class_name ConsumableEffectApplier
extends RefCounted

const GameDataScript = preload("res://src/core/runtime/game_data.gd")
const _AmmoReloadScr = preload("res://src/framework/components/ammo_reload_component.gd")
const BuffRuntimeGatewayScript = preload("res://src/framework/buffs/buff_runtime_gateway.gd")


static func try_apply_potion_buff(holder: Node, cons: ConsumableData) -> bool:
	if cons.consumable_type != ConsumableData.ConsumableType.POTION:
		return false
	if cons.buff_id.is_empty():
		push_warning("[ConsumableEffectApplier] Missing buff_id on consumable: %s" % String(cons.item_id))
		return false

	var buff_data: BuffData = GameDataScript.get_buff_data(cons.buff_id)
	if buff_data == null:
		push_warning("[ConsumableEffectApplier] BuffRepository missing buff: %s" % String(cons.buff_id))
		return false

	var to_apply: BuffData = buff_data.duplicate(true) as BuffData
	var apply_result: Dictionary = BuffRuntimeGatewayScript.try_apply(
		holder,
		to_apply,
		holder,
		"ConsumableEffectApplier"
	)
	return bool(apply_result.get("ok", false))


static func try_apply_magazine(holder: Node, cons: ConsumableData) -> int:
	if cons.consumable_type != ConsumableData.ConsumableType.MAGAZINE:
		return 0
	if holder == null or not holder.has_method("get_component"):
		return 0
	var ammo: Node = holder.get_component(_AmmoReloadScr)
	if ammo == null:
		return 0
	return ammo.try_add_reserve(maxi(0, cons.reserve_ammo_add))
