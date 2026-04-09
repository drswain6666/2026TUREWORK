## Match-scoped player inventory runtime.
##
## Lives under PlayScene so mutable inventory state is owned by the current
## match instead of a process-wide autoload.
class_name PlayerInventoryRuntime
extends Node

const GameDataScript = preload("res://src/core/runtime/game_data.gd")
const InventoryRuntimeScript = preload("res://src/core/runtime/inventory_runtime.gd")
const _INVENTORY_EQUIPMENT_SYNC_SCRIPT: Script = preload("res://src/framework/items/inventory_equipment_sync.gd")

const HOTBAR_SIZE: int = 6
const TOTAL_SLOTS: int = 12
const COOLDOWN_UI_EMIT_INTERVAL: float = 0.05

var owner_entity: Node = null

var _slot_item_id: Array[StringName] = []
var _slot_count: Array[int] = []
var _slot_cooldown: Array[float] = []
var _slot_cooldown_max: Array[float] = []
var _equipment_sync: RefCounted = null
var _cooldown_ui_accum: float = 0.0


func _ready() -> void:
	if _equipment_sync == null:
		_equipment_sync = _INVENTORY_EQUIPMENT_SYNC_SCRIPT.new() as RefCounted
	_reset_arrays()


func _exit_tree() -> void:
	InventoryRuntimeScript.unbind_runtime(self)


func _process(delta: float) -> void:
	var had_cd: bool = false
	for i: int in range(TOTAL_SLOTS):
		if _slot_cooldown[i] > 0.0:
			had_cd = true
			break
	for i2: int in range(TOTAL_SLOTS):
		if _slot_cooldown[i2] > 0.0:
			_slot_cooldown[i2] = maxf(0.0, _slot_cooldown[i2] - delta)
			if _slot_cooldown[i2] <= 0.0:
				_slot_cooldown_max[i2] = 0.0
	var has_cd: bool = false
	for j: int in range(TOTAL_SLOTS):
		if _slot_cooldown[j] > 0.0:
			has_cd = true
			break

	if not has_cd:
		if had_cd:
			InventoryEventBus.emit_player_inventory_cooldown_tick()
		_cooldown_ui_accum = 0.0
		set_process(false)
		return

	_cooldown_ui_accum += delta
	if _cooldown_ui_accum >= COOLDOWN_UI_EMIT_INTERVAL:
		_cooldown_ui_accum = 0.0
		InventoryEventBus.emit_player_inventory_cooldown_tick()


func set_owner_entity(entity: Node) -> void:
	owner_entity = entity
	_sync_equipment_modifiers_to_owner()


func get_slot_item_id(slot_index: int) -> StringName:
	if slot_index < 0 or slot_index >= TOTAL_SLOTS:
		return &""
	return _slot_item_id[slot_index]


func get_slot_count(slot_index: int) -> int:
	if slot_index < 0 or slot_index >= TOTAL_SLOTS:
		return 0
	return _slot_count[slot_index]


func get_slot_cooldown_remaining(slot_index: int) -> float:
	if slot_index < 0 or slot_index >= TOTAL_SLOTS:
		return 0.0
	return _slot_cooldown[slot_index]


func get_slot_cooldown_max_for_slot(slot_index: int) -> float:
	if slot_index < 0 or slot_index >= TOTAL_SLOTS:
		return 0.0
	var id: StringName = get_slot_item_id(slot_index)
	if not id.is_empty():
		var c: ConsumableData = GameDataScript.get_consumable_data(id)
		if c != null:
			return maxf(0.0, c.use_cooldown)
	if _slot_cooldown[slot_index] > 0.0:
		return maxf(_slot_cooldown_max[slot_index], _slot_cooldown[slot_index])
	return 0.0


func add_item(item_id: StringName, amount: int) -> int:
	if item_id.is_empty() or amount <= 0:
		return amount
	var base: ItemData = GameDataScript.get_item_data(item_id)
	if base == null:
		push_warning("[PlayerInventoryRuntime] Unknown item_id: %s" % String(item_id))
		return amount
	var max_stack: int = maxi(1, base.max_stack)
	var stackable: bool = base.is_stackable
	var left: int = amount
	if stackable:
		left = _merge_into_existing_stacks(item_id, left, max_stack)
	while left > 0:
		var empty_idx: int = _find_empty_slot_prefer_hotbar()
		if empty_idx < 0:
			break
		var put: int = mini(left, max_stack) if stackable else 1
		_slot_item_id[empty_idx] = item_id
		_slot_count[empty_idx] = put
		left -= put
		InventoryEventBus.emit_player_item_added(item_id, put, empty_idx)
	if left < amount:
		_sync_equipment_modifiers_to_owner()
		InventoryEventBus.emit_player_inventory_changed()
	return left


func clear() -> void:
	_reset_arrays()
	_sync_equipment_modifiers_to_owner()
	InventoryEventBus.emit_player_inventory_changed()


func get_debug_dump() -> String:
	var lines: PackedStringArray = PackedStringArray()
	for i: int in range(TOTAL_SLOTS):
		if _slot_item_id[i].is_empty():
			continue
		lines.append("[%d] %s x%d" % [i, String(_slot_item_id[i]), _slot_count[i]])
	if lines.is_empty():
		return "(empty)"
	return "\n".join(lines)


func try_use_slot(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= TOTAL_SLOTS:
		return false
	var iid: StringName = _slot_item_id[slot_index]
	if iid.is_empty():
		return false
	var base: ItemData = GameDataScript.get_item_data(iid)
	if base == null or base.item_type != ItemData.ItemType.CONSUMABLE:
		return false
	var cons: ConsumableData = GameDataScript.get_consumable_data(iid)
	if cons == null:
		return false
	if _slot_cooldown[slot_index] > 0.0:
		return false
	if owner_entity == null:
		push_warning("[PlayerInventoryRuntime] owner_entity is missing; cannot use item")
		return false
	var applied: bool = false
	match cons.consumable_type:
		ConsumableData.ConsumableType.POTION:
			applied = ConsumableEffectApplier.try_apply_potion_buff(owner_entity, cons)
		ConsumableData.ConsumableType.MAGAZINE:
			var added: int = ConsumableEffectApplier.try_apply_magazine(owner_entity, cons)
			if added > 0:
				applied = true
				var pos: Vector2 = Vector2.ZERO
				if owner_entity is Node2D:
					pos = (owner_entity as Node2D).global_position
				CombatEventBus.emit_combat_ui_float_text(pos, "备弹+%d" % added, FloatTextStyleTypes.Id.AMMO_RESERVE_ADD)
			else:
				var pos2: Vector2 = Vector2.ZERO
				if owner_entity is Node2D:
					pos2 = (owner_entity as Node2D).global_position
				CombatEventBus.emit_combat_ui_float_text(pos2, "备弹已满", FloatTextStyleTypes.Id.AMMO_RESERVE_FULL)
				return false
		_:
			return false
	if not applied:
		return false
	_slot_count[slot_index] -= 1
	if _slot_count[slot_index] <= 0:
		_slot_item_id[slot_index] = &""
		_slot_count[slot_index] = 0
	var cd: float = maxf(0.0, cons.use_cooldown)
	_slot_cooldown[slot_index] = cd
	_slot_cooldown_max[slot_index] = cd
	if cd > 0.0:
		_ensure_process_for_cooldown()
	InventoryEventBus.emit_player_item_used(iid, slot_index)
	_sync_equipment_modifiers_to_owner()
	InventoryEventBus.emit_player_inventory_changed()
	return true


func swap_slots(a: int, b: int) -> void:
	if a == b:
		return
	if a < 0 or a >= TOTAL_SLOTS or b < 0 or b >= TOTAL_SLOTS:
		return
	var t_id: StringName = _slot_item_id[a]
	var t_ct: int = _slot_count[a]
	var t_cd: float = _slot_cooldown[a]
	var t_cd_max: float = _slot_cooldown_max[a]
	_slot_item_id[a] = _slot_item_id[b]
	_slot_count[a] = _slot_count[b]
	_slot_cooldown[a] = _slot_cooldown[b]
	_slot_cooldown_max[a] = _slot_cooldown_max[b]
	_slot_item_id[b] = t_id
	_slot_count[b] = t_ct
	_slot_cooldown[b] = t_cd
	_slot_cooldown_max[b] = t_cd_max
	_sync_equipment_modifiers_to_owner()
	InventoryEventBus.emit_player_inventory_changed()


func try_merge_or_move(from_idx: int, to_idx: int) -> bool:
	if from_idx == to_idx:
		return false
	if from_idx < 0 or from_idx >= TOTAL_SLOTS or to_idx < 0 or to_idx >= TOTAL_SLOTS:
		return false
	var from_id: StringName = _slot_item_id[from_idx]
	if from_id.is_empty():
		return false
	var to_id: StringName = _slot_item_id[to_idx]
	if to_id.is_empty():
		_slot_item_id[to_idx] = from_id
		_slot_count[to_idx] = _slot_count[from_idx]
		_slot_cooldown[to_idx] = _slot_cooldown[from_idx]
		_slot_cooldown_max[to_idx] = _slot_cooldown_max[from_idx]
		_slot_item_id[from_idx] = &""
		_slot_count[from_idx] = 0
		_slot_cooldown[from_idx] = 0.0
		_slot_cooldown_max[from_idx] = 0.0
		_sync_equipment_modifiers_to_owner()
		InventoryEventBus.emit_player_inventory_changed()
		return true
	if from_id != to_id:
		swap_slots(from_idx, to_idx)
		return true
	var base: ItemData = GameDataScript.get_item_data(from_id)
	if base == null:
		swap_slots(from_idx, to_idx)
		return true
	if not base.is_stackable:
		swap_slots(from_idx, to_idx)
		return true
	var max_stack: int = maxi(1, base.max_stack)
	var room: int = max_stack - _slot_count[to_idx]
	if room <= 0:
		swap_slots(from_idx, to_idx)
		return true
	var move_amt: int = mini(room, _slot_count[from_idx])
	_slot_count[to_idx] += move_amt
	_slot_count[from_idx] -= move_amt
	if _slot_count[from_idx] <= 0:
		_slot_item_id[from_idx] = &""
		_slot_count[from_idx] = 0
		_slot_cooldown[from_idx] = 0.0
		_slot_cooldown_max[from_idx] = 0.0
	_sync_equipment_modifiers_to_owner()
	InventoryEventBus.emit_player_inventory_changed()
	return true


func discard_slot(slot_index: int, world_position: Vector2) -> bool:
	if slot_index < 0 or slot_index >= TOTAL_SLOTS:
		return false
	var iid: StringName = _slot_item_id[slot_index]
	var ct: int = _slot_count[slot_index]
	if iid.is_empty() or ct <= 0:
		return false
	_slot_item_id[slot_index] = &""
	_slot_count[slot_index] = 0
	_slot_cooldown[slot_index] = 0.0
	_slot_cooldown_max[slot_index] = 0.0
	InventoryEventBus.emit_player_item_dropped(iid, ct, world_position)
	_sync_equipment_modifiers_to_owner()
	InventoryEventBus.emit_player_inventory_changed()
	return true


func _sync_equipment_modifiers_to_owner() -> void:
	if _equipment_sync != null and _equipment_sync.has_method("sync_to_owner"):
		_equipment_sync.call("sync_to_owner", owner_entity, _slot_item_id, _slot_count, self)


func _reset_arrays() -> void:
	_slot_item_id.clear()
	_slot_count.clear()
	_slot_cooldown.clear()
	_slot_cooldown_max.clear()
	_cooldown_ui_accum = 0.0
	for _i: int in range(TOTAL_SLOTS):
		_slot_item_id.append(&"")
		_slot_count.append(0)
		_slot_cooldown.append(0.0)
		_slot_cooldown_max.append(0.0)


func _merge_into_existing_stacks(item_id: StringName, amount: int, max_stack: int) -> int:
	var left: int = amount
	var order: Array[int] = []
	for h: int in range(HOTBAR_SIZE):
		order.append(h)
	for e: int in range(HOTBAR_SIZE, TOTAL_SLOTS):
		order.append(e)
	for idx: int in order:
		if left <= 0:
			break
		if _slot_item_id[idx] != item_id:
			continue
		var room: int = max_stack - _slot_count[idx]
		if room <= 0:
			continue
		var add: int = mini(room, left)
		_slot_count[idx] += add
		left -= add
		InventoryEventBus.emit_player_item_added(item_id, add, idx)
	return left


func _find_empty_slot_prefer_hotbar() -> int:
	for i: int in range(HOTBAR_SIZE):
		if _slot_item_id[i].is_empty():
			return i
	for j: int in range(HOTBAR_SIZE, TOTAL_SLOTS):
		if _slot_item_id[j].is_empty():
			return j
	return -1


func _ensure_process_for_cooldown() -> void:
	if not is_processing():
		set_process(true)
