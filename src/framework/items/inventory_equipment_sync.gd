class_name InventoryEquipmentSync
extends RefCounted

const GameDataScript = preload("res://src/core/runtime/game_data.gd")
const BuffRuntimeGatewayScript = preload("res://src/framework/buffs/buff_runtime_gateway.gd")

var _applied_equipment_source_ids: Array[String] = []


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


func sync_to_owner(
	owner_entity: Node,
	slot_item_id: Array[StringName],
	slot_count: Array[int],
	buff_source: Node
) -> void:
	if owner_entity == null or not owner_entity.has_method("get_component"):
		return

	var n: int = mini(slot_item_id.size(), slot_count.size())
	var stat: StatContainer = owner_entity.get_component(StatContainer) as StatContainer
	if stat != null:
		for sid: String in _applied_equipment_source_ids:
			stat.remove_modifier(sid)
		_applied_equipment_source_ids.clear()

	BuffRuntimeGatewayScript.remove_by_source(owner_entity, buff_source, "InventoryEquipmentSync")

	if stat != null:
		for idx: int in range(n):
			var iid: StringName = slot_item_id[idx]
			if iid.is_empty() or slot_count[idx] <= 0:
				continue
			var base: ItemData = GameDataScript.get_item_data(iid)
			if base == null or base.item_type != ItemData.ItemType.EQUIPMENT:
				continue
			var eq: EquipmentData = GameDataScript.get_equipment_data(iid)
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

	var passive_rows: Array[Dictionary] = []
	for idx2: int in range(n):
		var iid2: StringName = slot_item_id[idx2]
		if iid2.is_empty() or slot_count[idx2] <= 0:
			continue
		var base2: ItemData = GameDataScript.get_item_data(iid2)
		if base2 == null or base2.item_type != ItemData.ItemType.EQUIPMENT:
			continue
		var eq2: EquipmentData = GameDataScript.get_equipment_data(iid2)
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
		if eq_apply.inventory_stats_unique and int(min_slot_passive_unique.get(eid2, slot_i)) != slot_i:
			continue

		for bid: StringName in eq_apply.passive_buff_ids:
			if bid.is_empty():
				continue
			var buff_data: BuffData = GameDataScript.get_buff_data(bid)
			if buff_data == null:
				push_warning("[InventoryEquipmentSync] Passive buff missing: %s (item %s)" % [String(bid), String(eid2)])
				continue
			var to_apply: BuffData = buff_data.duplicate(true) as BuffData
			BuffRuntimeGatewayScript.try_apply(
				owner_entity,
				to_apply,
				buff_source,
				"InventoryEquipmentSync"
			)
