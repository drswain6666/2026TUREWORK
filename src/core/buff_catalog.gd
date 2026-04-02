## Thin buff-data facade over BuffRepository.
##
## Keeps gameplay callers from depending on repository autoloads directly.
class_name BuffCatalog
extends RefCounted


static func get_buff_data(buff_id: StringName) -> BuffData:
	if not is_instance_valid(BuffRepository):
		return null
	return BuffRepository.get_buff_data(buff_id)
