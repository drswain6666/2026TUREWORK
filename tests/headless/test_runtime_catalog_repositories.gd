## Headless: verify Item/Character/Buff repositories read explicit catalogs.
extends SceneTree


func _init() -> void:
	var ok: bool = _run()
	quit(0 if ok else 1)


func _run() -> bool:
	if not is_instance_valid(ItemRepository):
		push_error("ItemRepository autoload is unavailable")
		return false
	if not ItemRepository.has_item(&"2001"):
		push_error("ItemRepository catalog missing item 2001")
		return false
	if ItemRepository.get_consumable_data(&"2001") == null:
		push_error("ItemRepository catalog missing consumable 2001")
		return false
	if ItemRepository.get_equipment_data(&"2101") == null:
		push_error("ItemRepository catalog missing equipment 2101")
		return false

	if not is_instance_valid(CharacterRepository):
		push_error("CharacterRepository autoload is unavailable")
		return false
	if not CharacterRepository.has_hero("garen"):
		push_error("CharacterRepository catalog missing hero garen")
		return false
	if CharacterRepository.get_hero_scene_path("garen").is_empty():
		push_error("CharacterRepository returned empty scene path for garen")
		return false

	if not is_instance_valid(BuffRepository):
		push_error("BuffRepository autoload is unavailable")
		return false
	if not BuffRepository.has_buff(&"1001"):
		push_error("BuffRepository catalog missing buff 1001")
		return false
	if BuffRepository.get_buff_data(&"1001") == null:
		push_error("BuffRepository returned null for buff 1001")
		return false

	print("[OK] test_runtime_catalog_repositories")
	return true
