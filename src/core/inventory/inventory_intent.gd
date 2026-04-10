class_name InventoryIntent
extends RefCounted

enum Kind {
	NONE = 0,
	USE_SLOT = 1,
	MOVE_SLOT = 2,
	DISCARD_SLOT = 3,
	ADD_ITEM = 4,
	CLEAR_ALL_DEBUG = 5,
}

var kind: int = Kind.NONE
var slot_index: int = -1
var from_slot: int = -1
var to_slot: int = -1
var world_position: Vector2 = Vector2.ZERO
var item_id: StringName = &""
var count: int = 0


static func use_slot(slot_index_in: int):
	var intent = new()
	intent.kind = Kind.USE_SLOT
	intent.slot_index = slot_index_in
	return intent


static func move_slot(from_slot_in: int, to_slot_in: int):
	var intent = new()
	intent.kind = Kind.MOVE_SLOT
	intent.from_slot = from_slot_in
	intent.to_slot = to_slot_in
	return intent


static func discard_slot(slot_index_in: int, world_position_in: Vector2):
	var intent = new()
	intent.kind = Kind.DISCARD_SLOT
	intent.slot_index = slot_index_in
	intent.world_position = world_position_in
	return intent


static func add_item(item_id_in: StringName, count_in: int):
	var intent = new()
	intent.kind = Kind.ADD_ITEM
	intent.item_id = item_id_in
	intent.count = count_in
	return intent


static func clear_all_debug():
	var intent = new()
	intent.kind = Kind.CLEAR_ALL_DEBUG
	return intent
