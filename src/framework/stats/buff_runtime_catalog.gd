## Runtime buff catalog.
##
## Keeps explicit BuffData resource references so runtime repositories no
## longer discover buffs by scanning directories.
class_name BuffRuntimeCatalog
extends Resource

@export var buff_entries: Array = []
