## 敌人追击状态
##
## 基于 AbilityController 的“普攻目标/范围”进行追击：
## - 超出追踪范围 -> 回 idle
## - 进入攻击范围 -> 切 attack
## - 其余情况持续寻路逼近
class_name EnemyChaseState
extends State

var _last_path_update_time: float = 0.0
const PATH_UPDATE_INTERVAL: float = 0.2
var _path_stuck_timer: float = 0.0
const PATH_STUCK_VELOCITY: float = 12.0
const PATH_STUCK_SECONDS: float = 0.45
var _disp_last_pos: Vector2 = Vector2.ZERO
var _disp_timer: float = 0.0
const DISP_CHECK_INTERVAL: float = 0.5
const DISP_MIN_MOVE: float = 8.0
## 贴墙滑移：对寻路方向低通，减轻横向抖
const WALL_CHASE_DIR_SMOOTH_SPEED: float = 10.0
var _chase_dir_smoothed: Vector2 = Vector2.ZERO
## 常用组件缓存
var _ability_controller: AbilityController = null
# #region agent log
var _dbg_t: int = 0
# #endregion
var _pathfinding: PathfindingComponent = null
var _mover: MoverComponent = null

## 进入追击态：缓存组件并随机化首次寻路更新时间。
func enter() -> void:
	if entity:
		entity.play_anim("run")
		_ability_controller = entity.get_component(AbilityController) as AbilityController
		_pathfinding = entity.get_component(PathfindingComponent) as PathfindingComponent
		_mover = entity.get_component(MoverComponent) as MoverComponent

	_last_path_update_time = randf_range(0, PATH_UPDATE_INTERVAL) # 随机化初始时间，防止大量怪合同帧寻路
	if entity:
		_disp_last_pos = entity.global_position
	_chase_dir_smoothed = Vector2.ZERO
	_disp_timer = 0.0

## 追击态主循环：目标校验 -> 范围判定 -> 移动求解。
func physics_update(delta: float) -> void:
	if not entity or entity.is_dead:
		fsm.change_state("idle")
		return

	if _ability_controller == null:
		_ability_controller = entity.get_component(AbilityController) as AbilityController
	if _ability_controller == null:
		fsm.change_state("idle")
		return

	# 获取当前技能的目标
	var target: Node2D = _ability_controller.get_basic_attack_target() as Node2D
	if target == null or not is_instance_valid(target):
		fsm.change_state("idle")
		return

	# 1. 距离检查（射程/追踪距由 [AbilityController] 中心缓存，避免每怪每帧重复走 [AbilityRange]）
	var dist_sq: float = entity.get_physics_position().distance_squared_to(target.get_physics_position())
	var attack_range: float = _ability_controller.get_basic_attack_range()
	var tracking_range: float = _ability_controller.get_basic_attack_tracking_range()
	
	# 如果目标超出了追踪范围，放弃追击，回到待机
	if dist_sq > tracking_range * tracking_range:
		fsm.change_state("idle")
		return
		
	if dist_sq <= attack_range * attack_range:
		# 进攻击态前先对准目标，避免上一帧寻路方向与玩家方位不一致导致连续数次挥空朝向
		Enemy.face_toward_target(entity, target)
		# #region agent log
		var _dbg_now: int = Time.get_ticks_msec()
		if _dbg_now - _dbg_t > 1000:
			_dbg_t = _dbg_now
			var _fp: bool = _ability_controller.is_basic_attack_target_within_hitbox_footprint(target)
			var _df: bool = _ability_controller.should_defer_enemy_skill_request()
			var _ba_n: String = "NULL"
			if _ability_controller.basic_attack:
				_ba_n = String(_ability_controller.basic_attack.name)
			var _lf: FileAccess = FileAccess.open("debug-94e28a.log", FileAccess.READ_WRITE)
			if not _lf: _lf = FileAccess.open("debug-94e28a.log", FileAccess.WRITE)
			if _lf: _lf.seek_end(); _lf.store_line(JSON.stringify({"s":"94e28a","t":_dbg_now,"loc":"chase:in_range","hyp":"ABCD","ar":attack_range,"dist":sqrt(dist_sq),"fp":_fp,"defer":_df,"ba":_ba_n})); _lf.close()
		# #endregion
		# 扇形等形状：径向进圆不等于落在判定多边形内，须与 HitboxSpawner footprint 一致再切攻击
		if _ability_controller.is_basic_attack_target_within_hitbox_footprint(target):
			# 任意技能施法轴未结束前（含普攻后摇）勿切入攻击态，避免反复进 attack 而 trigger 因 is_casting 早退、只绕圈不出手。
			if not _ability_controller.should_defer_enemy_skill_request():
				fsm.change_state("attack")
				return
		# 仍在射程圆内但未进 footprint 时继续下面寻路微移，避免原地卡住

	# 2. 寻路/移动逻辑：追击该目标
	if _pathfinding:
		_last_path_update_time += delta
		if _last_path_update_time >= PATH_UPDATE_INTERVAL:
			_pathfinding.set_target_position(target.get_physics_position())
			_last_path_update_time = 0.0
		
		var next_pos: Vector2 = _pathfinding.get_next_path_position()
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

		if vel_len < PATH_STUCK_VELOCITY and still_far and not _pathfinding.is_navigation_finished():
			_path_stuck_timer += delta
		else:
			_path_stuck_timer = 0.0
		if _path_stuck_timer >= PATH_STUCK_SECONDS:
			_path_stuck_timer = 0.0
			_last_path_update_time = 0.0
			_pathfinding.set_target_position(target.get_physics_position())

		_disp_timer += delta
		if _disp_timer >= DISP_CHECK_INTERVAL:
			var disp: float = entity.global_position.distance_to(_disp_last_pos)
			_disp_last_pos = entity.global_position
			_disp_timer = 0.0
			if disp < DISP_MIN_MOVE and still_far and not _pathfinding.is_navigation_finished():
				_last_path_update_time = PATH_UPDATE_INTERVAL

		if _mover:
			_mover.move_in_direction(direction)
	else:
		var direction: Vector2 = entity.get_physics_position().direction_to(
			target.get_physics_position() if target is Entity else target.global_position
		)
		if _mover:
			_mover.move_in_direction(direction)

	var chase_targets: Array[Node] = [target]
	_ability_controller.try_trigger_auto_skills(chase_targets)
