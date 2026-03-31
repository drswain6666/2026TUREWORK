## 技能内嵌被动组件基类
##
## 与按键施放的三阶段时间轴解耦，由 [method Ability.register_embedded_passives] 在英雄就绪时统一 [method register_passive]。
## 子类应实现注册/注销（如连接 [CombatEventBus]），避免在 [method AbilityComponent._activate] 里写常驻逻辑。
class_name AbilityEmbeddedPassiveComponent
extends AbilityComponent


func should_execute_in_phase(_phase: Ability.CastPhase) -> bool:
	return false


## 英雄入战就绪时调用一次（可多次调用时需子类内防重复连接）。
func register_passive(_caster: Node, _host_ability: Ability) -> void:
	pass


func unregister_passive() -> void:
	pass