## 敌人攻击状态
##
## 进入时触发一次普攻，动作结束后回到追击态。
class_name EnemyAttackState
extends State

## 组件缓存
var _ability_controller: AbilityController = null
var _mover: MoverComponent = null

## 进入攻击态：停下移动并触发普攻。
func enter() -> void:
	if not entity:
		return
	_ability_controller = entity.get_component(AbilityController) as AbilityController
	if _ability_controller == null:
		return
	if _ability_controller.should_defer_enemy_skill_request():
		fsm.change_state("chase")
		return
	_mover = entity.get_component(MoverComponent) as MoverComponent
	if _mover:
		_mover.stop()
	
	var atk_target: Node2D = _ability_controller.get_basic_attack_target() as Node2D
	if atk_target:
		Enemy.face_toward_target(entity, atk_target)
	# 触发攻击技能（默认使用配置的普攻）；[Ability.activate] 内仍会再次对齐朝向
	_ability_controller.trigger_ability(_ability_controller.basic_attack)
	# #region agent log
	var _ba: Ability = _ability_controller.basic_attack
	var _ba_name: String = "NULL"
	var _ba_is_casting: bool = false
	if _ba:
		_ba_name = String(_ba.name)
		_ba_is_casting = _ba.is_casting
	var _lf := FileAccess.open("debug-94e28a.log", FileAccess.READ_WRITE)
	if not _lf: _lf = FileAccess.open("debug-94e28a.log", FileAccess.WRITE)
	if _lf: _lf.seek_end(); _lf.store_line(JSON.stringify({"s":"94e28a","t":Time.get_ticks_msec(),"loc":"attack:enter","hyp":"ADE","is_acting":entity.is_acting,"ba":_ba_name,"is_cast":_ba_is_casting})); _lf.close()
	# #endregion

## 攻击结束后切回追击。
func physics_update(_delta: float) -> void:
	if not entity or entity.is_dead: return
	
	# 如果动作结束且不在攻击冷却，可以回到追击状态
	if not entity.is_acting:
		# #region agent log
		var _ba2: Ability = null
		var _ba2_is_casting: bool = false
		if _ability_controller:
			_ba2 = _ability_controller.basic_attack
		if _ba2:
			_ba2_is_casting = _ba2.is_casting
		var _lf2 := FileAccess.open("debug-94e28a.log", FileAccess.READ_WRITE)
		if not _lf2: _lf2 = FileAccess.open("debug-94e28a.log", FileAccess.WRITE)
		if _lf2: _lf2.seek_end(); _lf2.store_line(JSON.stringify({"s":"94e28a","t":Time.get_ticks_msec(),"loc":"attack:to_chase","hyp":"DE","is_cast":_ba2_is_casting})); _lf2.close()
		# #endregion
		fsm.change_state("chase")
