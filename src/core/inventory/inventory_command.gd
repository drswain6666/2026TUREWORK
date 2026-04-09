class_name InventoryCommand
extends RefCounted

enum Type {
	NONE = 0,
	USE_SLOT = 1,
}

var type: int = Type.NONE
var slot_index: int = -1


static func use_slot(slot_index_in: int):
	var command = new()
	command.type = Type.USE_SLOT
	command.slot_index = slot_index_in
	return command
