## Runtime hero catalog.
##
## Keeps explicit CharacterStats resource references plus the gameplay config
## path consumed by CharacterRepository.
class_name CharacterRuntimeCatalog
extends Resource

@export var hero_entries: Array = []
@export var global_gameplay_config_path: String = ""
