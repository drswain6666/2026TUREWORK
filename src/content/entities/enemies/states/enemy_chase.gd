class_name EnemyChaseState
extends State

const _EnemySkillAI = preload("res://src/framework/entities/enemy_ai/enemy_skill_ai_runtime.gd")

var _last_path_update_time: float = 0.0
const PATH_UPDATE_INTERVAL: float = 0.2
var _path_stuck_timer: float = 0.0
const PATH_STUCK_VELOCITY: float = 12.0
const PATH_STUCK_SECONDS: float = 0.45
var _disp_last_pos: Vector2 = Vector2.ZERO
var _disp_timer: float = 0.0
const DISP_CHECK_INTERVAL: float = 0.5
const DISP_MIN_MOVE: float = 8.0
const WALL_CHASE_DIR_SMOOTH_SPEED: float = 10.0
const ATTACK_COMMIT_GRACE_SECONDS: float = 0.18
const CHASE_SKILL_RESELECT_INTERVAL: float = 0.25
const TARGET_REFRESH_INTERVAL: float = 0.12
const BLOCKED_TO_IDLE_COOLDOWN_MS: int = 500

var _chase_skill_reselect_timer: float = 0.0
var _target_refresh_timer: float = 0.0
var _chase_dir_smoothed: Vector2 = Vector2.ZERO
var _ability_controller: AbilityController = null
var _pathfinding: PathfindingComponent = null
var _mover: MoverComponent = null
var _force_direct_melee_approach: bool = false
var _attack_commit_timer: float = 0.0
var _cached_locked_skill: Ability = null
var _cached_target: Node2D = null
var _cached_attack_range: float = 0.0
var _cached_tracking_range: float = 0.0


func enter() -> void:
	if entity:
		entity.play_anim("run")
		_ability_controller = entity.get_component(AbilityController) as AbilityController
		_pathfinding = entity.get_component(PathfindingComponent) as PathfindingComponent
		_mover = entity.get_component(MoverComponent) as MoverComponent

	_last_path_update_time = randf_range(0, PATH_UPDATE_INTERVAL)
	if entity:
		_disp_last_pos = entity.global_position
	_chase_dir_smoothed = Vector2.ZERO
	_disp_timer = 0.0
	_force_direct_melee_approach = false
	_attack_commit_timer = 0.0
	_chase_skill_reselect_timer = 0.0
	_target_refresh_timer = TARGET_REFRESH_INTERVAL
	_cached_locked_skill = null
	_cached_target = null
	_cached_attack_range = 0.0
	_cached_tracking_range = 0.0

	if _ability_controller == null:
		return
	var probe: Node = _EnemySkillAI.get_probe_target(_ability_controller)
	if probe == null or not is_instance_valid(probe):
		fsm.change_state("idle")
		return
	if _EnemySkillAI.get_locked_skill(_ability_controller) == null:
		if _EnemySkillAI.select_and_lock(_ability_controller, [probe]) == null:
			fsm.change_state("idle")
			return
	_refresh_locked_skill_snapshot(true)


func physics_update(delta: float) -> void:
	if not entity or entity.is_dead:
		fsm.change_state("idle")
		return
	if _combat_command_type() == CombatCommand.Type.CAST_ABILITY:
		fsm.change_state("attack")
		return

	if _ability_controller == null:
		_ability_controller = entity.get_component(AbilityController) as AbilityController
	if _ability_controller == null:
		fsm.change_state("idle")
		return

	var locked: Ability = _EnemySkillAI.get_locked_skill(_ability_controller)
	if locked == null:
		var probe_recover: Node = _EnemySkillAI.get_probe_target(_ability_controller)
		if probe_recover == null or not is_instance_valid(probe_recover):
			_EnemySkillAI.release_lock(_ability_controller)
			fsm.change_state("idle")
			return
		if _EnemySkillAI.select_and_lock(_ability_controller, [probe_recover]) == null:
			fsm.change_state("idle")
			return
		locked = _refresh_locked_skill_snapshot(true)
	else:
		locked = _refresh_locked_skill_snapshot()

	_chase_skill_reselect_timer += delta
	_target_refresh_timer += delta
	if _chase_skill_reselect_timer >= CHASE_SKILL_RESELECT_INTERVAL:
		_chase_skill_reselect_timer = 0.0
		var probe_for_reselect: Node = _EnemySkillAI.get_probe_target(_ability_controller)
		if probe_for_reselect != null and is_instance_valid(probe_for_reselect):
			_EnemySkillAI.reselect_lock_during_chase(_ability_controller, [probe_for_reselect])
			locked = _refresh_locked_skill_snapshot(true)

	var attack_range: float = _cached_attack_range
	if attack_range <= 0.0:
		fsm.change_state("attack")
		return

	var target: Node2D = _get_chase_target()
	if target == null or not is_instance_valid(target):
		_EnemySkillAI.release_lock(_ability_controller)
		fsm.change_state("idle")
		return

	var target_pos: Vector2 = target.get_physics_position() if target is Entity else target.global_position
	var self_pos: Vector2 = entity.get_physics_position()
	var dist_sq: float = self_pos.distance_squared_to(target_pos)
	var attack_range_sq: float = attack_range * attack_range
	var tracking_range: float = _cached_tracking_range
	var skill_ready: bool = _ability_controller.cooldowns.get(locked, 0.0) <= 0.0 and not locked.is_casting

	if dist_sq > tracking_range * tracking_range:
		_EnemySkillAI.release_lock(_ability_controller)
		fsm.change_state("idle")
		return

	# 先算 footprint（真实命中形状），再与 ability_range 圆环组合。
	# hitbox 权威射程是「施法者中心到形状最远点」的近似标量，用作圆环；椭圆/扇形在竖直方向可能覆盖超过该圆半径，
	# 若仅当 dist<=attack_range 才算 footprint，会出现「目标在椭圆内、脚距却略大于圆半径」——常见于目标在怪正上/正下方时，怪不攻击。
	var within_footprint: bool = _ability_controller.is_ability_target_within_hitbox_footprint(locked, target)
	var in_strike_envelope: bool = dist_sq <= attack_range_sq or within_footprint

	if in_strike_envelope:
		_attack_commit_timer += delta
		Enemy.face_toward_target(entity, target)
		var cast_context := AbilityContext.new(entity, locked)
		cast_context.targets = [target]
		# 追击态的“准备起手”判定必须与真正施法前校验一致；
		# 否则 Tank 这类 hitbox 权威近战会在“近距圆内、真实 footprint 外”反复进 attack 又立刻失败，表现为绕圈时 walk 首帧被不停重置。
		var can_cast_current_target: bool = _ability_controller._validate_prefilled_targets_for_cast(locked, cast_context)

		var force_attack_commit: bool = (
			skill_ready
			and _attack_commit_timer >= ATTACK_COMMIT_GRACE_SECONDS
			and can_cast_current_target
		)
		if can_cast_current_target and (within_footprint or force_attack_commit):
			_force_direct_melee_approach = false
			if not _ability_controller.should_defer_enemy_skill_request():
				fsm.change_state("attack")
				return
		else:
			# If target is already within circular envelope but outside directional footprint
			# (e.g. HORIZONTAL_LR melee while target is directly above/below), keep pathfinding
			# instead of forcing straight-line push, otherwise the enemy can pin in place.
			var in_circle_only_window: bool = dist_sq <= attack_range_sq and not within_footprint
			_force_direct_melee_approach = not in_circle_only_window
	else:
		_attack_commit_timer = 0.0
		_force_direct_melee_approach = false

	if _force_direct_melee_approach:
		if _mover:
			var precise_dir: Vector2 = self_pos.direction_to(target_pos)
			var precise_dist: float = sqrt(dist_sq)
			var precise_speed: float = minf(_mover.max_speed, maxf(18.0, precise_dist * 2.0))
			_mover.apply_velocity(precise_dir * precise_speed)
	else:
		_move_toward_target_with_pathfinding(delta, target_pos, dist_sq, attack_range)


func _chase_uses_navigation() -> bool:
	if entity == null:
		return true
	var es: EnemyStats = entity.stats as EnemyStats
	if es == null:
		return true
	return int(es.movement_type) != int(EnemyStats.MovementType.FLYING)


func _move_toward_target_with_pathfinding(
	delta: float,
	target_pos: Vector2,
	dist_sq: float,
	attack_range: float
) -> void:
	var pf: PathfindingComponent = _pathfinding if _chase_uses_navigation() else null
	if pf:
		_last_path_update_time += delta
		if _last_path_update_time >= PATH_UPDATE_INTERVAL:
			pf.set_target_position(target_pos)
			_last_path_update_time = 0.0

		var next_pos: Vector2 = pf.get_next_path_position()
		var raw_dir: Vector2 = entity.get_physics_position().direction_to(next_pos)
		var direction: Vector2
		var slide_n: int = entity.get_slide_collision_count()
		if slide_n > 0 and raw_dir.length_squared() > 0.0001:
			var t: float = minf(1.0, WALL_CHASE_DIR_SMOOTH_SPEED * delta)
			if _chase_dir_smoothed.length_squared() < 0.0001:
				_chase_dir_smoothed = raw_dir
			else:
				_chase_dir_smoothed = _chase_dir_smoothed.lerp(raw_dir, t).normalized()
			direction = _chase_dir_smoothed
		else:
			_chase_dir_smoothed = raw_dir
			direction = raw_dir

		var vel_len: float = entity.velocity.length()
		var still_far: bool = dist_sq > (attack_range + 32.0) * (attack_range + 32.0)

		if vel_len < PATH_STUCK_VELOCITY and still_far and not pf.is_navigation_finished():
			_path_stuck_timer += delta
		else:
			_path_stuck_timer = 0.0
		if _path_stuck_timer >= PATH_STUCK_SECONDS:
			_path_stuck_timer = 0.0
			_last_path_update_time = 0.0
			pf.set_target_position(target_pos)
			_mark_blocked_and_fallback_to_idle()
			return

		_disp_timer += delta
		if _disp_timer >= DISP_CHECK_INTERVAL:
			var disp: float = entity.global_position.distance_to(_disp_last_pos)
			_disp_last_pos = entity.global_position
			_disp_timer = 0.0
			if disp < DISP_MIN_MOVE and still_far and not pf.is_navigation_finished():
				_mark_blocked_and_fallback_to_idle()
				return

		if _mover:
			_mover.move_in_direction(direction)
		return

	if _mover:
		_mover.move_in_direction(entity.get_physics_position().direction_to(target_pos))


func _refresh_locked_skill_snapshot(force_target_refresh: bool = false) -> Ability:
	if _ability_controller == null:
		_cached_locked_skill = null
		_cached_target = null
		_cached_attack_range = 0.0
		_cached_tracking_range = 0.0
		return null

	var locked: Ability = _EnemySkillAI.get_locked_skill(_ability_controller)
	if locked == null:
		_cached_locked_skill = null
		_cached_target = null
		_cached_attack_range = 0.0
		_cached_tracking_range = 0.0
		return null

	if force_target_refresh or _cached_locked_skill == null or _cached_locked_skill.get_instance_id() != locked.get_instance_id():
		_cached_locked_skill = locked
		_cached_attack_range = _EnemySkillAI.get_attack_range(_ability_controller)
		_cached_tracking_range = _EnemySkillAI.get_tracking_range(_ability_controller)
		_cached_target = null
		_target_refresh_timer = TARGET_REFRESH_INTERVAL

	return locked


func _get_chase_target() -> Node2D:
	if _ability_controller == null:
		return null
	if _cached_target != null and is_instance_valid(_cached_target) and _target_refresh_timer < TARGET_REFRESH_INTERVAL:
		return _cached_target
	_cached_target = _EnemySkillAI.get_target(_ability_controller)
	_target_refresh_timer = 0.0
	return _cached_target


func _combat_command_type() -> int:
	if entity == null or not entity.has_method("get_combat_actor_state"):
		return CombatCommand.Type.NONE
	var st: CombatActorState = entity.get_combat_actor_state() as CombatActorState
	if st == null:
		return CombatCommand.Type.NONE
	return st.current_command


func _mark_blocked_and_fallback_to_idle() -> void:
	if entity == null or not is_instance_valid(entity):
		fsm.change_state("idle")
		return
	if entity.has_method("get_combat_blackboard"):
		var bb: CombatBlackboard = entity.get_combat_blackboard() as CombatBlackboard
		if bb != null:
			bb.set_blocked_until_msec(
				Time.get_ticks_msec() + BLOCKED_TO_IDLE_COOLDOWN_MS,
				CombatBlackboard.Writer.AI
			)
	if _mover != null:
		_mover.stop()
	fsm.change_state("idle")
