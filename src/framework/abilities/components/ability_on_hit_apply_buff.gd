## 命中施加 Buff 组件 (Ability On Hit Apply Buff)
##
## 当技能命中目标时，自动给目标或施法者施加指定 Buff。
## [br]通过监听父级 [Ability] 的 [signal Ability.ability_hit] 信号工作。
## [br][br]
## [b]使用场景：[/b]
## [br]• 薇恩普攻施加圣银印记
## [br]• 攻击附带减速/中毒效果
## [br]• 命中后给自己加护盾
## [br][br]
## [b]与 [AbilityApplyBuff] 的区别：[/b]
## [br]• [AbilityApplyBuff]: 技能激活时立即施加（无论是否命中）
## [br]• [AbilityOnHitApplyBuff]: 只有命中目标时才施加
## [br][br]
## [b]配置步骤：[/b]
## [br]1. 将此组件添加为 Ability 的子节点
## [br]2. 设置 [member buff_id]（须与 [BuffRepository] 索引一致）
## [br]3. 设置 [member target_type] 选择施加给谁
## [br][br]
## [b]注意事项：[/b]
## [br]• 需要技能的 Manifest 触发 [signal Ability.ability_hit] 信号
## [br]• [ProjectileManifest] 等含 Hitbox 命中逻辑的表现场景通常已触发此信号
## @tutorial(Buff系统指南): res://学习报告/系统指南/Buff系统指南.md
class_name AbilityOnHitApplyBuff
extends AbilityComponent

## 要施加的 Buff ID（从 [BuffRepository] 读取 [BuffData]）。
@export var buff_id: StringName = &""

## 目标类型枚举
enum TargetType {
	HIT_TARGET,  ## 施加给被命中的目标（敌人）
	SELF,        ## 施加给施法者自己
}

## Buff 施加的目标类型。
## [br]• [code]HIT_TARGET[/code]: 给被命中的敌人加 Buff（如减速）
## [br]• [code]SELF[/code]: 给自己加 Buff（如攻速提升）
@export var target_type: TargetType = TargetType.HIT_TARGET

## 缓存的上下文
var _cached_context: AbilityContext = null

## 缓存的父级 Ability 引用
var _parent_ability: Ability = null


func _ready() -> void:
	# 查找父级 Ability 并连接命中信号
	_parent_ability = _find_parent_ability()
	if _parent_ability:
		if not _parent_ability.ability_hit.is_connected(_on_ability_hit):
			_parent_ability.ability_hit.connect(_on_ability_hit)


func _exit_tree() -> void:
	# 断开信号连接，防止潜在的内存泄漏
	if _parent_ability and is_instance_valid(_parent_ability):
		if _parent_ability.ability_hit.is_connected(_on_ability_hit):
			_parent_ability.ability_hit.disconnect(_on_ability_hit)
	_parent_ability = null


## 查找父级 Ability 节点
func _find_parent_ability() -> Ability:
	var parent := get_parent()
	while parent:
		if parent is Ability:
			return parent
		parent = parent.get_parent()
	return null


## 技能命中回调
func _on_ability_hit(hit_target: Node, context: AbilityContext) -> void:
	var resolved: BuffData = _resolve_buff_data()
	if resolved == null:
		return
	
	var buff_target: Node = null
	var source: Node = context.caster
	
	match target_type:
		TargetType.HIT_TARGET:
			buff_target = hit_target
		TargetType.SELF:
			buff_target = context.caster
	
	if not buff_target:
		push_warning("[AbilityOnHitApplyBuff] 无法获取目标")
		return
	
	# 获取目标的 BuffComponent
	if not buff_target.has_method("get_component"):
		push_warning("[AbilityOnHitApplyBuff] 目标没有 get_component 方法")
		return
	
	var buff_comp = buff_target.get_component(BuffComponent)
	if not buff_comp:
		# 目标没有 BuffComponent，静默跳过（可能是不可 Buff 的对象）
		return
	
	# 施加 Buff
	buff_comp.apply_buff(resolved, source)


func _resolve_buff_data() -> BuffData:
	if buff_id.is_empty():
		push_warning("[AbilityOnHitApplyBuff] 未配置 buff_id")
		return null
	if not is_instance_valid(BuffRepository):
		push_warning("[AbilityOnHitApplyBuff] 未找到 BuffRepository 自动加载")
		return null
	var data: BuffData = BuffRepository.get_buff_data(buff_id)
	if data:
		return data
	push_warning("[AbilityOnHitApplyBuff] BuffRepository 找不到 buff_id: %s" % buff_id)
	return null


## 组件激活时缓存上下文（可选，用于其他逻辑）
func _activate(context: AbilityContext) -> void:
	_cached_context = context
