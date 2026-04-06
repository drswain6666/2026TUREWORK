## 消耗品效果执行（与背包格子数据解耦）
##
## [InventoryRuntime] 只负责扣堆叠与冷却；具体「药水施加 Buff」等在此扩展，便于后续加读条、多效果类型等。
class_name ConsumableEffectApplier
extends RefCounted

const GameDataScript = preload("res://src/core/runtime/game_data.gd")
const _AmmoReloadScr = preload("res://src/framework/components/ammo_reload_component.gd")


## 对 [param holder]（须实现 [method Node.get_component]）执行药水：施加 [member ConsumableData.buff_id]。
## 失败时 [method push_warning] 并返回 false。
static func try_apply_potion_buff(holder: Node, cons: ConsumableData) -> bool:
	if cons.consumable_type != ConsumableData.ConsumableType.POTION:
		return false
	if cons.buff_id.is_empty():
		push_warning("[ConsumableEffectApplier] 消耗品未配置 buff_id: %s" % String(cons.item_id))
		return false
	var buff_data: BuffData = GameDataScript.get_buff_data(cons.buff_id)
	if buff_data == null:
		push_warning("[ConsumableEffectApplier] BuffRepository 找不到 buff: %s" % String(cons.buff_id))
		return false
	if not holder.has_method("get_component"):
		push_warning("[ConsumableEffectApplier] holder 无效，无法使用物品")
		return false
	var buff_comp: BuffComponent = holder.get_component(BuffComponent) as BuffComponent
	if buff_comp == null:
		push_warning("[ConsumableEffectApplier] 实体缺少 BuffComponent")
		return false
	var to_apply: BuffData = buff_data.duplicate(true) as BuffData
	buff_comp.apply_buff(to_apply, holder)
	return true


## [ConsumableType.MAGAZINE]：增加备弹，返回实际增加量（已满时为 0）。
static func try_apply_magazine(holder: Node, cons: ConsumableData) -> int:
	if cons.consumable_type != ConsumableData.ConsumableType.MAGAZINE:
		return 0
	if not holder.has_method("get_component"):
		return 0
	var ammo: Node = holder.get_component(_AmmoReloadScr)
	if ammo == null:
		return 0
	return ammo.try_add_reserve(maxi(0, cons.reserve_ammo_add))
