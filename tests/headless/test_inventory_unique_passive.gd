## Headless：验证 [method InventoryEquipmentSync.build_unique_passive_min_slot_map]（装备唯一被动取最小槽位）。
## [br]运行：在项目根执行 [code]godot --path . --headless -s res://tests/headless/test_inventory_unique_passive.gd[/code]
extends SceneTree


func _init() -> void:
	var ok: bool = _run()
	quit(0 if ok else 1)


func _run() -> bool:
	var eq: EquipmentData = EquipmentData.new()
	eq.inventory_stats_unique = true
	var rows: Array[Dictionary] = [
		{"slot": 7, "item_id": &"2101", "eq": eq},
		{"slot": 2, "item_id": &"2101", "eq": eq},
	]
	var m: Dictionary = InventoryEquipmentSync.build_unique_passive_min_slot_map(rows)
	if int(m.get(&"2101", -1)) != 2:
		push_error("build_unique_passive_min_slot_map: expected min slot 2 for item 2101")
		return false
	var rows2: Array[Dictionary] = [{"slot": 0, "item_id": &"x", "eq": eq}]
	var m2: Dictionary = InventoryEquipmentSync.build_unique_passive_min_slot_map(rows2)
	if int(m2.get(&"x", -1)) != 0:
		push_error("build_unique_passive_min_slot_map: expected slot 0")
		return false
	print("[OK] test_inventory_unique_passive")
	return true
