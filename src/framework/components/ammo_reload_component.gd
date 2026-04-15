## 玩家弹药与换弹（与主 FSM 并行，不切换状态机状态）。
class_name AmmoReloadComponent
extends Node

signal ammo_counts_changed(current_magazine: int, magazine_max: int, current_reserve: int, reserve_max: int)
signal reload_state_changed(is_reloading: bool, progress01: float)
## 卡壳等待中：[code]fuse_progress01[/code]=自动换弹引信已消耗时间比例（0→1）；[code]magazine_spent01[/code]=本匣已消耗发数/匣容（0=轨左未打，1=轨右打空匣）。未卡壳且 [code]is_jammed==false[/code] 时后两参数可忽略。
signal jam_state_changed(is_jammed: bool, fuse_progress01: float, magazine_spent01: float)

var _entity: Entity = null
var _current_magazine: int = 0
var _current_reserve: int = 0
var _is_reloading: bool = false
var _reload_duration: float = 1.0
var _reload_time_remaining: float = 0.0
var _pending_auto_reload: bool = false
## 本轮换弹是否仍允许发一条 [code]RELOADING[/code] 施法失败飘字（追击态/点普攻与 500ms 防抖叠在一起会连飘两次）。
var _reload_cast_fail_float_pending: bool = false

var _jam_waiting: bool = false
var _jam_auto_remaining: float = 0.0
var _jam_fuse_duration: float = 2.0


func _ready() -> void:
	_entity = NodeUtils.get_first_parent_of_type(self, Entity) as Entity
	if _entity == null:
		return
	if not ProgressionEventBus.progression_initialized.is_connected(_on_progression_initialized):
		ProgressionEventBus.progression_initialized.connect(_on_progression_initialized)
	if not ProgressionEventBus.level_up.is_connected(_on_level_up):
		ProgressionEventBus.level_up.connect(_on_level_up)


func _exit_tree() -> void:
	if ProgressionEventBus.progression_initialized.is_connected(_on_progression_initialized):
		ProgressionEventBus.progression_initialized.disconnect(_on_progression_initialized)
	if ProgressionEventBus.level_up.is_connected(_on_level_up):
		ProgressionEventBus.level_up.disconnect(_on_level_up)


func _physics_process(delta: float) -> void:
	if _jam_waiting:
		_jam_auto_remaining = maxf(0.0, _jam_auto_remaining - delta)
		var fuse_p01: float = 0.0
		if _jam_fuse_duration > 0.001:
			fuse_p01 = clampf(1.0 - (_jam_auto_remaining / _jam_fuse_duration), 0.0, 1.0)
		jam_state_changed.emit(true, fuse_p01, get_magazine_consumed_ratio01())
		if _jam_auto_remaining <= 0.0:
			_on_jam_fuse_expired()

	if _is_reloading:
		_reload_time_remaining = maxf(0.0, _reload_time_remaining - delta)
		var p01: float = 1.0
		if _reload_duration > 0.001:
			p01 = clampf(1.0 - (_reload_time_remaining / _reload_duration), 0.0, 1.0)
		reload_state_changed.emit(true, p01)
		if _reload_time_remaining <= 0.0:
			_finish_reload_timer()

	if not _jam_waiting and not _is_reloading:
		set_physics_process(false)


func get_current_magazine() -> int:
	return _current_magazine


func get_current_reserve() -> int:
	return _current_reserve


func get_magazine_max() -> int:
	return _magazine_max_int()


func get_reserve_max() -> int:
	return _reserve_max_int()


func is_reloading() -> bool:
	return _is_reloading


func is_jam_waiting() -> bool:
	return _jam_waiting


func get_reload_progress01() -> float:
	if not _is_reloading or _reload_duration <= 0.001:
		return 0.0
	return clampf(1.0 - (_reload_time_remaining / _reload_duration), 0.0, 1.0)


func can_fire_basic_attack() -> bool:
	if _entity == null or _entity.is_dead:
		return false
	if _is_reloading:
		return false
	if _jam_waiting:
		return false
	return _current_magazine > 0


## 普攻 ACTIVE 阶段调用：先按 [member StatType.Type.JAM_CHANCE] 判定本发是否卡壳；通过后再消耗 1 发。若打空匣可排队自动换弹（在 [method notify_basic_attack_finished] 触发）。
func consume_one_round() -> bool:
	if _current_magazine <= 0:
		return false
	if not _try_roll_jam_before_shot():
		return false
	_current_magazine -= 1
	_emit_ammo_changed()
	return true


func notify_basic_attack_finished() -> void:
	if not _pending_auto_reload:
		return
	_pending_auto_reload = false
	request_reload()


## 开始换弹（X 技能或自动）；若无备弹可补、或匣已满，返回 false。
func request_reload() -> bool:
	if _entity == null:
		return false
	_clear_jam_waiting_for_reload()
	var mag_max: int = _magazine_max_int()
	var need: int = mag_max - _current_magazine
	if need <= 0:
		return false
	if _current_reserve <= 0:
		return false
	if _is_reloading:
		return false
	_reload_duration = maxf(0.05, float(_entity.get_stat(StatType.Type.RELOAD_TIME_SECONDS)))
	_reload_time_remaining = _reload_duration
	_is_reloading = true
	_reload_cast_fail_float_pending = true
	set_physics_process(true)
	reload_state_changed.emit(true, 0.0)
	return true


## [code]CastFailReason.RELOADING[/code] 飘字最多消费一次；返回是否仍有一次额度。
func consume_reload_cast_fail_float_pending() -> bool:
	if not _reload_cast_fail_float_pending:
		return false
	_reload_cast_fail_float_pending = false
	return true


## 已在别处展示换弹提示（如 X 槽「开始换弹」）时调用，避免再飘「换子弹中」。
func suppress_reload_cast_fail_float_pending() -> void:
	_reload_cast_fail_float_pending = false


## 弹匣道具：增加备弹，返回实际增加量（0 表示已满未加）。
func try_add_reserve(amount: int) -> int:
	if amount <= 0 or _entity == null:
		return 0
	var cap: int = _reserve_max_int()
	var room: int = cap - _current_reserve
	if room <= 0:
		return 0
	var add: int = mini(amount, room)
	_current_reserve += add
	_emit_ammo_changed()
	return add


func on_progression_applied(preserve_current: bool) -> void:
	if _entity == null:
		return
	var mag_max: int = _magazine_max_int()
	var res_max: int = _reserve_max_int()
	if not preserve_current:
		_current_magazine = mag_max
		_current_reserve = res_max
	else:
		_current_magazine = clampi(_current_magazine, 0, mag_max)
		_current_reserve = clampi(_current_reserve, 0, res_max)
	_emit_ammo_changed()


func _on_progression_initialized(entity: Node, _cl: int, _ml: int, _ce: int, _re: int) -> void:
	if entity != _entity:
		return
	on_progression_applied(false)


func _on_level_up(entity: Node, _from_level: int, _to_level: int) -> void:
	if entity != _entity:
		return
	on_progression_applied(true)


func _magazine_max_int() -> int:
	if _entity == null:
		return 0
	return maxi(0, int(round(_entity.get_stat(StatType.Type.MAGAZINE_MAX))))


func _reserve_max_int() -> int:
	if _entity == null:
		return 0
	return maxi(0, int(round(_entity.get_stat(StatType.Type.RESERVE_AMMO_MAX))))


## 本匣已消耗发数占匣容比例；卡壳条游标从左（未消耗）移向右（打空）。
func get_magazine_consumed_ratio01() -> float:
	var mx: int = _magazine_max_int()
	if mx <= 0:
		return 0.0
	return clampf(float(mx - _current_magazine) / float(mx), 0.0, 1.0)


func _emit_ammo_changed() -> void:
	ammo_counts_changed.emit(
		_current_magazine,
		_magazine_max_int(),
		_current_reserve,
		_reserve_max_int()
	)


func _finish_reload_timer() -> void:
	_is_reloading = false
	_reload_time_remaining = 0.0
	var mag_max: int = _magazine_max_int()
	var need: int = mag_max - _current_magazine
	var take: int = mini(need, _current_reserve)
	_current_magazine += take
	_current_reserve -= take
	reload_state_changed.emit(false, 1.0)
	_emit_ammo_changed()


## 在普攻消耗后若匣空且仍有备弹，调用以在普攻结束后自动换弹。
func mark_pending_auto_reload_if_empty() -> void:
	if _current_magazine == 0 and _current_reserve > 0:
		_pending_auto_reload = true


## 本发开火前抽签：触发卡壳则不入栈消耗，返回 false。
func _try_roll_jam_before_shot() -> bool:
	if _entity == null or _entity.is_dead:
		return true
	if _is_reloading:
		return true
	if _magazine_max_int() <= 0:
		return true
	if _jam_waiting:
		return false
	var p: float = clampf(_entity.get_stat(StatType.Type.JAM_CHANCE), 0.0, 1.0)
	if p <= 0.0:
		return true
	if randf() >= p:
		return true
	_enter_jam_waiting()
	return false


func _resolve_jam_fuse_seconds() -> float:
	var d: float = 2.0
	if _entity != null:
		d = float(_entity.get_stat(StatType.Type.JAM_AUTO_RELOAD_DELAY_SECONDS))
	if d <= 0.001:
		d = 2.0
	return maxf(0.05, d)


func _enter_jam_waiting() -> void:
	_jam_waiting = true
	_jam_fuse_duration = _resolve_jam_fuse_seconds()
	_jam_auto_remaining = _jam_fuse_duration
	set_physics_process(true)
	jam_state_changed.emit(true, 0.0, get_magazine_consumed_ratio01())
	## 卡壳飘字只走 [signal AbilityController.cast_failed](JAMMED)→BattleHUD，避免与 [method AbilityCooldownRuntime.try_emit_basic_attack_ammo_gate_feedback] 重复。


func _clear_jam_waiting_for_reload() -> void:
	if not _jam_waiting:
		return
	_jam_waiting = false
	_jam_auto_remaining = 0.0
	jam_state_changed.emit(false, 1.0, get_magazine_consumed_ratio01())


func _on_jam_fuse_expired() -> void:
	if not _jam_waiting:
		return
	if not request_reload():
		push_warning("[AmmoReloadComponent] jam fuse expired but could not start reload (no room or no reserve)")
		return
	## 与 X 槽 [AbilityRequestReload] 一致：自动开始换弹时给「开始换弹」提示，并消费 RELOADING 飘字额度，避免紧接着点普攻再飘「换子弹中」重复打扰。
	_emit_reload_started_float_text()
	suppress_reload_cast_fail_float_pending()


## 与 [AbilityRequestReload._emit_reload_float_text] 对齐的世界坐标与样式（换弹已开始）。
func _emit_reload_started_float_text() -> void:
	if _entity == null or not (_entity is Node2D):
		return
	var caster2d: Node2D = _entity as Node2D
	var float_pos: Vector2 = caster2d.global_position + Vector2(0.0, -18.0)
	var vis: Node = caster2d.get_node_or_null("Visual")
	if vis is Node2D:
		float_pos = (vis as Node2D).global_position + Vector2(0.0, -10.0)
	CombatEventBus.emit_combat_ui_float_text(float_pos, "开始换弹", FloatTextStyleTypes.Id.COMBAT_UI_NEUTRAL)
