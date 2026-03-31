## 敌人击退状态：击退持续期间停 Mover 输入，播占位动画；击退衰减结束后回 idle，由 idle 再决定是否 chase。
class_name EnemyKnockbackState
extends State

const _CCComponentScript = preload("res://src/framework/components/cc_component.gd")

var _mover: MoverComponent = null
var _cc_comp: Node = null


func enter() -> void:
	_mover = entity.get_component(MoverComponent) as MoverComponent
	_cc_comp = entity.get_component(_CCComponentScript) as Node
	if _mover:
		_mover.stop()
	entity.play_anim("idle")


func physics_update(_delta: float) -> void:
	if not entity or entity.is_dead:
		fsm.change_state("idle")
		return
	if (
		_cc_comp == null
		or not _cc_comp.has_method("has_cc")
		or not bool(_cc_comp.call("has_cc", CCComponent.Type.KNOCKBACK))
	):
		fsm.change_state("idle")
