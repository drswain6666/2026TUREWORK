## 将背包槽位中的装备 [StatModifier] 与装备被动 [BuffData] 同步到实体（与 [PlayerInventory] 数据层解耦）。
class_name InventoryEquipmentSync
extends RefCounted

const ItemCatalogScript = preload("res://src/core/item_catalog.gd")
const BuffCatalogScript = preload("res://src/core/buff_catalog.gd")

## 上次写入 [StatContainer] 的装备修饰器 source_id（[code]inv_equip:item_id:slot[/code]）
var _applied_equipment_source_ids: Array[String] = []


## 同一 [member EquipmentData.item_id] 多格且 [member EquipmentData.inventory_stats_unique] 时，应施加被动的最小槽位索引（供单测与逻辑复用）。
static func build_unique_passive_min_slot_map(passive_rows: Array[Dictionary]) -> Dictionary:
	var min_slot_passive_unique: Dictionary = {}
	for row: Dictionary in passive_rows:
		var eq_r: EquipmentData = row.get("eq") as EquipmentData
		if eq_r == null or not eq_r.inventory_stats_unique:
			continue
		var uid2: StringName = row.get("item_id", &"") as StringName
		var si2: int = int(row.get("slot", 0))
		if not min_slot_passive_unique.has(uid2):
			min_slot_passive_unique[uid2] = si2
		else:
			min_slot_passive_unique[uid2] = mini(int(min_slot_passive_unique[uid2]), si2)
	return min_slot_passive_unique


## [param buff_source] 作为 Buff 施加源，便于 [method BuffComponent.remove_buffs_by_source] 整批移除。
func sync_to_owner(
	owner_entity: Node,
	slot_item_id: Array[StringName],
	slot_count: Array[int],
	buff_source: Node,
) -> void:
	if owner_entity == null or not owner_entity.has_method("get_component"):
		return
	var n: int = mini(slot_item_id.size(), slot_count.size())
	var stat: StatContainer = owner_entity.get_component(StatContainer) as StatContainer
	var buff_comp: BuffComponent = owner_entity.get_component(BuffComponent) as BuffComponent
	if stat != null:
		for sid: String in _applied_equipment_source_ids:
			stat.remove_modifier(sid)
		_applied_equipment_source_ids.clear()
	if buff_comp != null:
		buff_comp.remove_buffs_by_source(buff_source)

	if stat != null:
		for idx: int in range(n):
			var iid: StringName = slot_item_id[idx]
			if iid.is_empty() or slot_count[idx] <= 0:
				continue
			var base: ItemData = ItemCatalogScript.get_item_data(iid)
			if base == null or base.item_type != ItemData.ItemType.EQUIPMENT:
				continue
			var eq: EquipmentData = ItemCatalogScript.get_equipment_data(iid)
			if eq == null:
				continue
			var mods: Array[StatModifier] = eq.stat_modifiers
			if mods.is_empty():
				continue
			var src: String = "inv_equip:%s:%d" % [String(iid), idx]
			for m: StatModifier in mods:
				if m == null:
					continue
				var sm: StatModifier = m.duplicate(true) as StatModifier
				sm.source_id = src
				stat.add_modifier(sm)
			_applied_equipment_source_ids.append(src)

	if buff_comp == null:
		return

	var passive_rows: Array[Dictionary] = []
	for idx2: int in range(n):
		var iid2: StringName = slot_item_id[idx2]
		if iid2.is_empty() or slot_count[idx2] <= 0:
			continue
		var base2: ItemData = ItemCatalogScript.get_item_data(iid2)
		if base2 == null or base2.item_type != ItemData.ItemType.EQUIPMENT:
			continue
		var eq2: EquipmentData = ItemCatalogScript.get_equipment_data(iid2)
		if eq2 == null:
			continue
		var arr: Array[StringName] = eq2.passive_buff_ids
		var any_passive: bool = false
		for p: StringName in arr:
			if not p.is_empty():
				any_passive = true
				break
		if not any_passive:
			continue
		passive_rows.append({
			"slot": idx2,
			"item_id": iid2,
			"eq": eq2,
		})

	var min_slot_passive_unique: Dictionary = build_unique_passive_min_slot_map(passive_rows)

	for row2: Dictionary in passive_rows:
		var slot_i: int = int(row2.get("slot", 0))
		var eid2: StringName = row2.get("item_id", &"") as StringName
		var eq_apply: EquipmentData = row2.get("eq") as EquipmentData
		if eq_apply == null:
			continue
		if eq_apply.inventory_stats_unique:
			if int(min_slot_passive_unique.get(eid2, slot_i)) != slot_i:
				continue
		for bid: StringName in eq_apply.passive_buff_ids:
			if bid.is_empty():
				continue
			var buff_data: BuffData = BuffCatalogScript.get_buff_data(bid)
			if buff_data == null:
				push_warning("[InventoryEquipmentSync] 装备被动 Buff 未找到: %s (item %s)" % [String(bid), String(eid2)])
				continue
			var to_apply: BuffData = buff_data.duplicate(true) as BuffData
			buff_comp.apply_buff(to_apply, buff_source)
