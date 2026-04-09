class_name InventoryIntent
extends RefCounted

enum Kind {
	NONE = 0,
	USE_SLOT = 1,
}

var kind: int = Kind.NONE
var slot_index: int = -1


static func use_slot(slot_index_in: int):
	var intent = new()
	intent.kind = Kind.USE_SLOT
	intent.slot_index = slot_index_in
	return intent
