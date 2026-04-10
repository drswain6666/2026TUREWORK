class_name InventoryCommand
extends RefCounted

enum Type {
	NONE = 0,
	USE_SLOT = 1,
	MOVE_SLOT = 2,
	DISCARD_SLOT = 3,
	ADD_ITEM = 4,
	CLEAR_ALL_DEBUG = 5,
}

var type: int = Type.NONE
var slot_index: int = -1
var from_slot: int = -1
var to_slot: int = -1
var world_position: Vector2 = Vector2.ZERO
var item_id: StringName = &""
var count: int = 0


static func use_slot(slot_index_in: int):
	var command = new()
	command.type = Type.USE_SLOT
	command.slot_index = slot_index_in
	return command


static func move_slot(from_slot_in: int, to_slot_in: int):
	var command = new()
	command.type = Type.MOVE_SLOT
	command.from_slot = from_slot_in
	command.to_slot = to_slot_in
	return command


static func discard_slot(slot_index_in: int, world_position_in: Vector2):
	var command = new()
	command.type = Type.DISCARD_SLOT
	command.slot_index = slot_index_in
	command.world_position = world_position_in
	return command


static func add_item(item_id_in: StringName, count_in: int):
	var command = new()
	command.type = Type.ADD_ITEM
	command.item_id = item_id_in
	command.count = count_in
	return command


static func clear_all_debug():
	var command = new()
	command.type = Type.CLEAR_ALL_DEBUG
	return command
