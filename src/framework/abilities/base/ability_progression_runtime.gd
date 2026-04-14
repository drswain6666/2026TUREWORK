## Ability progression helpers.
##
## Keeps upgrade state and skill progression bookkeeping outside the main
## controller so the controller can stay as a façade over smaller runtimes.
class_name AbilityProgressionRuntime
extends RefCounted

const ProgressionRejectReasonScript = preload("res://src/core/progression/progression_reject_reason.gd")
## 与 `tables` 导表产物一致；当 AbilityStats `.tres` 在运行时未还原 [member AbilityStats.parameters]（字典恒空）时，用此处键补全缺失项，避免击退等玩法键丢失。
const SKILL_DB_JSON_PATH: String = "res://resources/luban_json/skill_db.json"
static var _skill_db_params_by_id: Dictionary = {}
static var _skill_db_cache_loaded: bool = false


static func _ensure_skill_db_parameters_cache() -> void:
	if _skill_db_cache_loaded:
		return
	_skill_db_cache_loaded = true
	if not FileAccess.file_exists(SKILL_DB_JSON_PATH):
		return
	var f: FileAccess = FileAccess.open(SKILL_DB_JSON_PATH, FileAccess.READ)
	if f == null:
		return
	var txt: String = f.get_as_text()
	var j := JSON.new()
	if j.parse(txt) != OK:
		return
	var root: Variant = j.data
	if typeof(root) != TYPE_DICTIONARY:
		return
	var skills: Variant = (root as Dictionary).get("skills", null)
	if typeof(skills) != TYPE_DICTIONARY:
		return
	for sk: Variant in (skills as Dictionary).keys():
		var entry: Variant = (skills as Dictionary)[sk]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var params: Variant = (entry as Dictionary).get("parameters", null)
		var sid: String = String(sk).strip_edges()
		if sid.is_empty():
			continue
		if typeof(params) != TYPE_DICTIONARY:
			_skill_db_params_by_id[sid] = {}
		else:
			_skill_db_params_by_id[sid] = (params as Dictionary).duplicate(true)


static func _skill_db_parameters_for_skill(skill_id: StringName) -> Dictionary:
	var sid: String = String(skill_id).strip_edges()
	if sid.is_empty():
		return {}
	_ensure_skill_db_parameters_cache()
	if not _skill_db_params_by_id.has(sid):
		return {}
	var got: Variant = _skill_db_params_by_id[sid]
	if typeof(got) == TYPE_DICTIONARY:
		return got as Dictionary
	return {}


static func initialize_skill_progression(
	controller: AbilityController,
	initial_skill_points: int,
	upgrade_cost: int
) -> void:
	controller.available_skill_points = maxi(0, initial_skill_points)
	controller.upgrade_cost_constant = maxi(0, upgrade_cost)
	build_skill_states(controller)
	ProgressionEventBus.emit_skill_points_changed(controller.entity, controller.available_skill_points)
	recompute_upgrade_states(controller, true)


static func grant_skill_points(controller: AbilityController, points: int) -> void:
	if points <= 0:
		return
	controller.available_skill_points = maxi(0, controller.available_skill_points + points)
	ProgressionEventBus.emit_skill_points_changed(controller.entity, controller.available_skill_points)
	recompute_upgrade_states(controller, true)


static func try_spend_skill_points(controller: AbilityController, amount: int) -> bool:
	if amount <= 0:
		return true
	if controller.available_skill_points < amount:
		return false
	controller.available_skill_points = maxi(0, controller.available_skill_points - amount)
	ProgressionEventBus.emit_skill_points_changed(controller.entity, controller.available_skill_points)
	recompute_upgrade_states(controller, true)
	return true


static func try_upgrade_skill(controller: AbilityController, skill_id: StringName) -> bool:
	if skill_id.is_empty():
		_emit_upgrade_reject(
			controller,
			ProgressionRejectReasonScript.Type.INVALID_SKILL_ID,
			skill_id
		)
		return false
	if not controller._skill_states.has(skill_id):
		_emit_upgrade_reject(
			controller,
			ProgressionRejectReasonScript.Type.SKILL_NOT_FOUND,
			skill_id
		)
		return false
	if _skill_has_fixed_level_no_points(controller, skill_id):
		_emit_upgrade_reject(
			controller,
			ProgressionRejectReasonScript.Type.SKILL_FIXED_LEVEL,
			skill_id
		)
		return false
	var state: Dictionary = controller._skill_states[skill_id]
	var current_skill_level: int = floori(float(state.get("current_level", 0)))
	var skill_max_level: int = maxi(1, floori(float(state.get("max_level", 1))))
	if current_skill_level >= skill_max_level:
		_emit_upgrade_reject(
			controller,
			ProgressionRejectReasonScript.Type.SKILL_MAX_LEVEL,
			skill_id
		)
		return false
	var cost: int = maxi(0, controller.upgrade_cost_constant)
	if controller.available_skill_points < cost:
		_emit_upgrade_reject(
			controller,
			ProgressionRejectReasonScript.Type.SKILL_POINTS_NOT_ENOUGH,
			skill_id
		)
		return false

	controller.available_skill_points = maxi(0, controller.available_skill_points - cost)
	var old_level: int = current_skill_level
	var new_level: int = clampi(current_skill_level + 1, 1, skill_max_level)
	state["current_level"] = new_level
	controller._skill_states[skill_id] = state
	controller.apply_skill_level_stats(skill_id, new_level)
	ProgressionEventBus.emit_skill_level_changed(controller.entity, skill_id, old_level, new_level)
	ProgressionEventBus.emit_skill_points_changed(controller.entity, controller.available_skill_points)
	recompute_upgrade_states(controller, true)
	controller.register_embedded_passive_hooks()
	return true


static func _emit_upgrade_reject(controller: AbilityController, reason: int, skill_id: StringName) -> void:
	if controller == null:
		return
	var entity_instance_id: int = 0
	if controller.entity != null and is_instance_valid(controller.entity):
		entity_instance_id = controller.entity.get_instance_id()
	ProgressionEventBus.emit_progression_request_rejected(
		entity_instance_id,
		reason,
		ProgressionRejectReasonScript.RequestKind.SKILL_UPGRADE,
		skill_id
	)


static func get_all_skill_states(controller: AbilityController) -> Dictionary:
	return controller._skill_states.duplicate(true)


static func get_skill_level(controller: AbilityController, skill_id: StringName) -> int:
	if skill_id.is_empty() or not controller._skill_states.has(skill_id):
		return 0
	var state: Dictionary = controller._skill_states[skill_id]
	return maxi(0, floori(float(state.get("current_level", 0))))


static func apply_initial_stats(controller: AbilityController, ability: Ability) -> void:
	if ability == null or ability.stats == null:
		return
	var skill_id: StringName = ability.stats.skill_id
	if skill_id.is_empty():
		return
	apply_skill_level_stats(controller, skill_id, 1)


static func apply_skill_level_stats(
	controller: AbilityController,
	skill_id: StringName,
	level: int
) -> void:
	if skill_id.is_empty():
		return
	var touched_basic_attack: bool = false
	for ability in controller._get_all_abilities():
		if ability == null or ability.stats == null:
			continue
		if ability.stats.skill_id != skill_id:
			continue
		var source_stats: AbilityStats = ability.stats
		var stats_for_level: AbilityStats = source_stats.get_stats_for_level(level)
		if stats_for_level == null:
			continue
		var duplicated_stats: AbilityStats = stats_for_level.duplicate(true)
		if duplicated_stats.damage_strategy == null and source_stats.damage_strategy != null:
			duplicated_stats.damage_strategy = source_stats.damage_strategy.duplicate(true)
		duplicated_stats.initial_level = source_stats.initial_level
		duplicated_stats.max_level = source_stats.max_level
		duplicated_stats.level_stats = source_stats.level_stats.duplicate(true)
		## 等级子资源 .tres 通常不含该标记；须从成长根 [source_stats] 保留，否则 [method build_skill_states] 会误判为未学技能。
		duplicated_stats.fixed_skill_level_no_points = source_stats.fixed_skill_level_no_points
		## [Resource.duplicate(true)] 对脚本资源的 [member AbilityStats.parameters] 可能出现未深拷贝或丢字典的情况；
		## HitboxSpawner 等仅从 [member Ability.stats.parameters] 读击退等键，这里用「成长根 ⊕ 本级覆盖」显式合并，保证与表/等级 .tres 一致。
		var merged_params: Dictionary = {}
		if source_stats.parameters is Dictionary:
			merged_params = source_stats.parameters.duplicate(true)
		if stats_for_level.parameters is Dictionary:
			for pk: Variant in stats_for_level.parameters.keys():
				merged_params[pk] = stats_for_level.parameters[pk]
		## 表 → `skill_db.json` 为权威参数镜像；仅填充 .tres 未带入运行时的缺失键（不覆盖已有等级/根合并结果）。
		var db_fill: Dictionary = _skill_db_parameters_for_skill(skill_id)
		for pk: Variant in db_fill.keys():
			if not merged_params.has(pk):
				merged_params[pk] = db_fill[pk]
		duplicated_stats.parameters = merged_params
		ability.stats = duplicated_stats
		if ability == controller.basic_attack:
			touched_basic_attack = true
	if touched_basic_attack:
		controller.invalidate_basic_attack_range_cache()
		controller._sync_sensor_range()


static func build_skill_states(controller: AbilityController) -> void:
	controller._skill_states.clear()
	var skill_repo: Node = controller._get_skill_repository()
	if skill_repo == null:
		return

	var owner_id: String = ""
	if controller.entity != null and controller.entity.stats != null:
		owner_id = String(controller.entity.stats.profession_id)

	var slot_data: Array[Dictionary] = controller.get_ui_slot_data()
	for item in slot_data:
		var ability: Ability = item.get("ability", null)
		if ability == null or ability.stats == null:
			continue
		var skill_id: StringName = ability.stats.skill_id
		if skill_id.is_empty():
			continue
		var init_level: int = skill_repo.get_skill_initial_level(skill_id)
		var max_skill_level: int = skill_repo.get_skill_max_level(skill_id)
		var skill_type: StringName = controller._resolve_skill_type(ability.stats, skill_repo, skill_id)
		if skill_type == &"basic_attack":
			continue

		var has_bind: bool = skill_repo.has_method("has_skill_binding") and skill_repo.has_skill_binding(
			owner_id, skill_id
		)

		var current_skill_level: int = 0
		if has_bind:
			var min_l: int = 0
			if skill_repo.has_method("get_skill_min_learn_level"):
				min_l = skill_repo.get_skill_min_learn_level(owner_id, skill_id)
			var def_gr: int = 0
			if skill_repo.has_method("get_skill_default_granted_level"):
				def_gr = skill_repo.get_skill_default_granted_level(owner_id, skill_id)
			var ent_lv: int = 1
			if controller.entity != null:
				ent_lv = maxi(1, int(controller.entity.current_level))
			var eligible: bool = controller.entity == null or min_l <= 0 or ent_lv >= min_l

			if skill_type == &"passive_ability" or skill_type == &"hero_passive_skill":
				if eligible and def_gr > 0:
					current_skill_level = clampi(def_gr, 1, max_skill_level)
				else:
					current_skill_level = maxi(1, init_level)
				max_skill_level = current_skill_level
			elif eligible and def_gr > 0:
				current_skill_level = clampi(def_gr, 1, maxi(1, max_skill_level))
			elif eligible and ability.stats.fixed_skill_level_no_points:
				current_skill_level = maxi(1, init_level)
				max_skill_level = maxi(1, max_skill_level)
			elif eligible:
				current_skill_level = 0
			else:
				current_skill_level = 0
		else:
			if skill_type == &"passive_ability" or skill_type == &"hero_passive_skill":
				current_skill_level = maxi(1, init_level)
				max_skill_level = current_skill_level
			elif ability.stats.fixed_skill_level_no_points:
				current_skill_level = maxi(1, init_level)
				max_skill_level = maxi(1, max_skill_level)
			else:
				current_skill_level = 0

		if current_skill_level <= 0 and controller.entity is Enemy:
			current_skill_level = maxi(1, init_level)

		controller._skill_states[skill_id] = {
			"current_level": current_skill_level,
			"max_level": max_skill_level,
			"can_upgrade": false
		}
		if current_skill_level > 0:
			controller.apply_skill_level_stats(skill_id, current_skill_level)


static func apply_binding_grants_on_level_up(controller: AbilityController) -> void:
	if controller.entity == null:
		return
	var skill_repo: Node = controller._get_skill_repository()
	if skill_repo == null or not skill_repo.has_method("get_skill_default_granted_level"):
		return
	var owner_id: String = ""
	if controller.entity.stats != null:
		owner_id = String(controller.entity.stats.profession_id)
	var ent_lv: int = maxi(1, int(controller.entity.current_level))
	var any_changed: bool = false
	for skill_id in controller._skill_states.keys():
		if not skill_repo.has_skill_binding(owner_id, skill_id):
			continue
		var state: Dictionary = controller._skill_states[skill_id]
		var cur: int = floori(float(state.get("current_level", 0)))
		if cur > 0:
			continue
		var min_l: int = skill_repo.get_skill_min_learn_level(owner_id, skill_id)
		var def_gr: int = skill_repo.get_skill_default_granted_level(owner_id, skill_id)
		if def_gr <= 0:
			continue
		var eligible: bool = min_l <= 0 or ent_lv >= min_l
		if not eligible:
			continue
		var max_lv: int = maxi(1, floori(float(state.get("max_level", 1))))
		var new_lv: int = clampi(def_gr, 1, maxi(1, max_lv))
		var old_level: int = cur
		state["current_level"] = new_lv
		controller._skill_states[skill_id] = state
		controller.apply_skill_level_stats(skill_id, new_lv)
		ProgressionEventBus.emit_skill_level_changed(controller.entity, skill_id, old_level, new_lv)
		any_changed = true
	if any_changed:
		recompute_upgrade_states(controller, true)
		controller.register_embedded_passive_hooks()


static func recompute_upgrade_states(controller: AbilityController, should_emit: bool) -> void:
	var any_can_upgrade: bool = false
	var need_cost: int = maxi(0, controller.upgrade_cost_constant)
	var skill_repo: Node = controller._get_skill_repository()
	var owner_id: String = ""
	if controller.entity != null and controller.entity.stats != null:
		owner_id = String(controller.entity.stats.profession_id)
	for skill_id in controller._skill_states.keys():
		var state: Dictionary = controller._skill_states[skill_id]
		var current_skill_level: int = floori(float(state.get("current_level", 0)))
		var skill_max_level: int = maxi(1, floori(float(state.get("max_level", 1))))
		var min_learn: int = 0
		if skill_repo != null and skill_repo.has_method("get_skill_min_learn_level"):
			min_learn = skill_repo.get_skill_min_learn_level(owner_id, skill_id)
		var level_ok: bool = min_learn <= 0 or controller.entity == null or controller.entity.current_level >= min_learn
		var can_upgrade: bool = (
			not _skill_has_fixed_level_no_points(controller, skill_id)
			and current_skill_level < skill_max_level
			and controller.available_skill_points >= need_cost
			and level_ok
		)
		state["can_upgrade"] = can_upgrade
		controller._skill_states[skill_id] = state
		any_can_upgrade = any_can_upgrade or can_upgrade
		if should_emit:
			ProgressionEventBus.emit_skill_upgrade_state_changed(
				controller.entity,
				skill_id,
				can_upgrade,
				current_skill_level,
				skill_max_level
			)
	if controller.global_can_upgrade != any_can_upgrade:
		controller.global_can_upgrade = any_can_upgrade
		ProgressionEventBus.emit_global_skill_upgrade_state_changed(
			controller.entity,
			controller.global_can_upgrade
		)


static func _skill_has_fixed_level_no_points(controller: AbilityController, skill_id: StringName) -> bool:
	if skill_id.is_empty():
		return false
	for ability in controller._get_all_abilities():
		if ability == null or ability.stats == null:
			continue
		if ability.stats.skill_id != skill_id:
			continue
		return ability.stats.fixed_skill_level_no_points
	return false
