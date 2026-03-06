## 技能施加 Buff 组件 (Ability Apply Buff)
##
## 在技能激活时给指定目标施加 Buff 效果。
## [br][br]
## [b]功能说明：[/b]
## [br]• 支持对自身（SELF）或技能目标（TARGET）施加 Buff
## [br]• 自动获取目标的 [BuffComponent] 并调用 [method BuffComponent.apply_buff]
## [br]• Buff 的持续时间、堆叠行为等由 [BuffData] 资源配置
## [br][br]
## [b]使用场景：[/b]
## [br]• 自身增益：移速提升、护盾、攻击力加成
## [br]• 敌方减益：减速、中毒、沉默
## [br][br]
## [b]配置步骤：[/b]
## [br]1. 将此组件添加为 Ability 的子节点
## [br]2. 设置 [member buff_data] 指向要施加的 BuffData 资源
## [br]3. 设置 [member target_type] 选择目标类型
## [br][br]
## [b]注意事项：[/b]
## [br]• 目标必须拥有 [BuffComponent] 组件
## [br]• 目标实体必须实现 [method Entity.get_component] 方法
## @tutorial(Buff系统指南): res://学习报告/系统指南/Buff系统指南.md
class_name AbilityApplyBuff
extends AbilityComponent

## 应用目标类型枚举
enum TargetType {
	SELF,    ## 对施法者自身应用 Buff
	TARGET,  ## 对技能目标应用 Buff（从 context.targets 获取）
}

## 要施加的 Buff ID（优先从 BuffRepository 读取）。
## [br]留空时回退使用 [member buff_data]。
@export var buff_id: StringName = &""

## 要施加的 Buff 数据资源（兼容旧配置）。
## [br]当 [member buff_id] 为空时使用。
@export var buff_data: BuffData

## Buff 应用的目标类型。
## [br]• [code]SELF[/code]: 给施法者自己加 Buff
## [br]• [code]TARGET[/code]: 给技能目标加 Buff
@export var target_type: TargetType = TargetType.TARGET

## 是否在Buff移除时通知技能结束（用于延迟冷却时间）
## [br]如果为 true，当Buff被移除（时间到期或被消耗）时，会调用 ability.finish()
@export var notify_ability_finish_on_buff_removed: bool = true

var _buff_comp: BuffComponent = null
var _buff_id: StringName = ""
var _ability: Ability = null


func _activate(context: AbilityContext) -> void:
	var resolved_buff_data := _resolve_buff_data()
	if not resolved_buff_data:
		push_warning("[AbilityApplyBuff] 未找到有效 Buff 配置")
		return
	
	var target: Node = null
	var source: Node = context.caster
	
	match target_type:
		TargetType.SELF:
			target = context.caster
		TargetType.TARGET:
			# 从 targets 数组获取第一个目标
			if context.targets.size() > 0:
				var first_target = context.targets[0]
				if first_target is Node:
					target = first_target
	
	if not target:
		# 对于 SELF 类型，如果没有目标也使用 caster
		if target_type == TargetType.SELF:
			target = context.caster
		else:
			push_warning("[AbilityApplyBuff] 无法获取目标")
			return
	
	# 获取目标的 BuffComponent
	if not target.has_method("get_component"):
		push_warning("[AbilityApplyBuff] 目标没有 get_component 方法")
		return
	
	var buff_comp = target.get_component(BuffComponent)
	if not buff_comp:
		push_warning("[AbilityApplyBuff] 目标没有 BuffComponent")
		return
	
	# 应用 Buff
	var buff_instance = buff_comp.apply_buff(resolved_buff_data, source)
	
	# 如果需要通知技能结束，监听Buff移除
	if notify_ability_finish_on_buff_removed and buff_instance:
		_ability = context.ability
		_buff_comp = buff_comp
		_buff_id = resolved_buff_data.buff_id
		
		# 连接Buff移除信号（注意：buff_removed 会在任何Buff移除时触发，需要在回调中检查buff_id）
		if not buff_comp.buff_removed.is_connected(_on_buff_removed):
			buff_comp.buff_removed.connect(_on_buff_removed)


func _exit_tree() -> void:
	# 断开信号连接，防止内存泄漏
	if _buff_comp and _buff_comp.buff_removed.is_connected(_on_buff_removed):
		_buff_comp.buff_removed.disconnect(_on_buff_removed)
	_buff_comp = null
	_buff_id = ""
	_ability = null


func _on_buff_removed(removed_buff_id: StringName) -> void:
	if removed_buff_id == _buff_id and _ability:
		_ability.finish()
		# 断开信号连接（只监听一次）
		if _buff_comp and _buff_comp.buff_removed.is_connected(_on_buff_removed):
			_buff_comp.buff_removed.disconnect(_on_buff_removed)
		# 清理引用
		_buff_comp = null
		_buff_id = ""
		_ability = null


func _resolve_buff_data() -> BuffData:
	if not buff_id.is_empty():
		var repo := get_node_or_null("/root/BuffRepository")
		if repo == null:
			push_warning("[AbilityApplyBuff] 未找到 BuffRepository 自动加载")
			return null
		var data = repo.get_buff_data(buff_id)
		if data:
			return data
		push_warning("[AbilityApplyBuff] BuffRepository 找不到 buff_id: %s" % buff_id)
		return null
	return buff_data
