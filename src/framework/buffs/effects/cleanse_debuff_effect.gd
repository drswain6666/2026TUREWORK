## 驱散可驱散减益 (Cleanse Debuff Effect)
##
## 在 [method apply] 时调用目标 [BuffComponent] 的 [method BuffComponent.dispel]，移除所有
## [code]buff_type == DEBUFF[/code] 且 [code]is_dispellable == true[/code] 的 Buff。
## [br]用于净化药水等「通过 Buff 配置统一驱动」的驱散逻辑。
class_name CleanseDebuffEffect
extends BuffEffect


func apply(context: BuffContext) -> void:
	var buff_comp: BuffComponent = context.get_target_component(BuffComponent)
	if not buff_comp:
		push_warning("[CleanseDebuffEffect] 目标缺少 BuffComponent")
		return
	buff_comp.dispel(BuffData.BuffType.DEBUFF)


func get_debug_description() -> String:
	return "CleanseDebuffEffect"
