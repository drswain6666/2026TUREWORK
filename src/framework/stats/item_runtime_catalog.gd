## Runtime item catalog.
##
## Keeps explicit item/equipment/consumable resource references plus the
## world-drop config path used by runtime repositories.
class_name ItemRuntimeCatalog
extends Resource

@export var item_entries: Array = []
@export var equipment_entries: Array = []
@export var consumable_entries: Array = []
@export var world_drop_config_path: String = ""
