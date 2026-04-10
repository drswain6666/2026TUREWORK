class_name InventoryRejectReason
extends RefCounted

enum Type {
	NONE = 0,
	MISSING_RUNTIME = 1,
	INVALID_SLOT_INDEX = 2,
	EMPTY_SLOT = 3,
	USE_FAILED = 4,
	MOVE_FAILED = 5,
	DISCARD_FAILED = 6,
	ADD_FAILED = 7,
	FORBIDDEN_IN_RELEASE = 8,
}

enum RequestKind {
	NONE = 0,
	USE_SLOT = 1,
	MOVE_SLOT = 2,
	DISCARD_SLOT = 3,
	ADD_ITEM = 4,
	DEBUG_CLEAR_ALL = 5,
}
