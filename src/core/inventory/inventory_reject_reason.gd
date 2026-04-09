class_name InventoryRejectReason
extends RefCounted

enum Type {
	NONE = 0,
	MISSING_RUNTIME = 1,
	INVALID_SLOT_INDEX = 2,
	EMPTY_SLOT = 3,
	USE_FAILED = 4,
}

enum RequestKind {
	NONE = 0,
	USE_SLOT = 1,
}
