## Headless: verify SkillRepository reads explicit catalog entries and bindings.
extends SceneTree


func _init() -> void:
	var ok: bool = _run()
	quit(0 if ok else 1)


func _run() -> bool:
	if not is_instance_valid(SkillRepository):
		push_error("SkillRepository autoload is unavailable")
		return false
	if not SkillRepository.has_skill(&"20005"):
		push_error("SkillRepository catalog missing skill 20005")
		return false
	var row: Dictionary = SkillRepository.get_skill_row(&"20005")
	if String(row.get("stats_path", "")).is_empty():
		push_error("SkillRepository row for 20005 is missing stats_path")
		return false
	if SkillRepository.get_skill_type(&"21113") == &"":
		push_error("SkillRepository catalog returned empty skill_type for 21113")
		return false
	var binding: Dictionary = SkillRepository.get_binding("garen", "slot_1")
	if String(binding.get("skill_id", "")) != "20005":
		push_error("SkillRepository binding for garen slot_1 is incorrect")
		return false
	print("[OK] test_skill_repository_catalog")
	return true
