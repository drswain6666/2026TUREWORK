## 消耗型 Buff 效果 (Consume On Hit Effect)
##
## 当施法者的攻击命中目标后，自动移除此 Buff。
## [br]适用于"强化下次攻击"类技能。
## [br][br]
## [b]使用场景：[/b]
## [br]• 薇恩Q（翻滚突袭）- 下次攻击伤害提升
## [br]• 盖伦Q（致命打击）- 强化普攻
## [br]• 任何攻击后消失的增益 Buff
## [br][br]
## [b]工作原理：[/b]
## [codeblock]
## 1. Buff 应用时连接 source.attack_landed 信号
## 2. 攻击命中时信号触发
## 3. 自动移除此 Buff
## [/codeblock]
## [br]
## [b]信号要求：[/b]
## [br]Buff 来源（source）必须有 [signal Entity.attack_landed] 信号。
## [br]该信号在 [Hitbox] 命中时自动触发。
## [br][br]
## [b]注意事项：[/b]
## [br]• 使用 CONNECT_ONE_SHOT 确保只触发一次
## [br]• 使用 call_deferred 避免在信号中修改集合
## @tutorial(Buff系统指南): res://学习报告/系统指南/Buff系统指南.md
class_name ConsumeOnHitEffect
extends BuffEffect

## 是否已触发消耗
var _consumed: bool = false

## 缓存的上下文
var _context: BuffContext = null


func apply(context: BuffContext) -> void:
	# 先清理之前的连接（如果存在）
	if _context and _context.source:
		var old_source = _context.source
		if old_source.has_signal("attack_landed") and old_source.attack_landed.is_connected(_on_attack_landed):
			old_source.attack_landed.disconnect(_on_attack_landed)
	
	_consumed = false
	_context = context
	
	var source = context.source
	if not source:
		push_warning("[ConsumeOnHitEffect] Buff 没有来源，无法监听攻击")
		return
	
	if source.has_signal("attack_landed"):
		# 确保没有重复连接
		if source.attack_landed.is_connected(_on_attack_landed):
			source.attack_landed.disconnect(_on_attack_landed)
		source.attack_landed.connect(_on_attack_landed, CONNECT_ONE_SHOT)
	else:
		push_warning("[ConsumeOnHitEffect] 来源没有 attack_landed 信号")


func remove(context: BuffContext) -> void:
	var source = context.source
	if source and source.has_signal("attack_landed"):
		if source.attack_landed.is_connected(_on_attack_landed):
			source.attack_landed.disconnect(_on_attack_landed)
	
	_context = null


func _on_attack_landed(_target: Node) -> void:
	if _consumed:
		return
	
	_consumed = true
	
	if _context:
		var buff_comp = _context.get_target_component(BuffComponent)
		if buff_comp:
			buff_comp.call_deferred("remove_buff", _context.buff_id)
