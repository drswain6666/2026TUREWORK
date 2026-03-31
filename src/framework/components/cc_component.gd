## 控制类异常状态组件 (Crowd Control)
## [br]统一「施加击退」入口与 [method has_cc] 查询，供 [MoverComponent]、[EnemyVisual]、FSM 等消费。
## [br]击退向量仍存于 [member Entity.knockback_velocity]，由 [EntityKnockbackMotion] 做每帧积分与衰减。
class_name CCComponent
extends Node

## [b]注意：[/b]KNOCKBACK 须保持枚举首项（值为 0），与 [code]call("has_cc", 0)[/code] 等动态调用约定一致。
enum Type {
	KNOCKBACK,
	STUN,
}

## 与 [EntityKnockbackMotion.ZERO_LENGTH_THRESHOLD] 对齐，避免残余抖动与 CC 判定不一致
const KNOCKBACK_ACTIVE_THRESHOLD: float = 1.0

signal cc_started(type: Type)
signal cc_ended(type: Type)

var _entity: Entity = null
var _was_knockback_active: bool = false


func _ready() -> void:
	_entity = NodeUtils.get_first_parent_of_type(self, Entity) as Entity
	if _entity == null:
		push_error("CCComponent 必须挂在 Entity 子树下")


func _physics_process(_delta: float) -> void:
	if _entity == null or not is_instance_valid(_entity):
		return
	var kb_active: bool = _entity.knockback_velocity.length() > KNOCKBACK_ACTIVE_THRESHOLD
	if _was_knockback_active and not kb_active:
		_was_knockback_active = false
		cc_ended.emit(Type.KNOCKBACK)
	elif kb_active and not _was_knockback_active:
		_was_knockback_active = true
		cc_started.emit(Type.KNOCKBACK)


## 业务侧施加击退时请走此方法，以便发射 [signal cc_started] 并与 FSM 同步。
func apply_knockback(direction: Vector2, force: float) -> void:
	if _entity == null or not is_instance_valid(_entity):
		return
	var was_active: bool = _was_knockback_active
	_entity.knockback_velocity += direction * force
	if not was_active and _entity.knockback_velocity.length() > KNOCKBACK_ACTIVE_THRESHOLD:
		_was_knockback_active = true
		cc_started.emit(Type.KNOCKBACK)


func has_cc(type: Type) -> bool:
	if _entity == null or not is_instance_valid(_entity):
		return false
	match type:
		Type.KNOCKBACK:
			return _entity.knockback_velocity.length() > KNOCKBACK_ACTIVE_THRESHOLD
		Type.STUN:
			return _entity.stun_timer > 0.0
	return false
