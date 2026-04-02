## 武器光效组件 (Ability Weapon Glow)
##
## 在技能激活时为武器添加光效（如金色光晕）。
## [br]适用于技能释放时武器的视觉强化。
## [br][br]
## [b]功能特性：[/b]
## [br]• 可配置光效颜色、强度
## [br]• 支持持续时间控制
## [br]• 支持粒子特效和modulate光效
## [br]• 自动恢复武器原始状态
## [br][br]
## [b]配置示例：[/b]
## [codeblock]
## glow_color: Color(1.0, 0.8, 0.2, 1.0)  # 金黄色
## glow_intensity: 0.5                     # 光效强度
## duration: 3.0                          # 持续时间（与Buff持续时间一致）
## use_particles: true                     # 使用粒子特效
## [/codeblock]
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityWeaponGlow
extends AbilityComponent

## 光效颜色（金黄色）
@export var glow_color: Color = Color(1.0, 0.8, 0.2, 1.0)

## 光效强度（0-1，影响modulate混合程度）
@export var glow_intensity: float = 0.5

## 持续时间（秒，-1表示跟随Buff持续时间）
@export var duration: float = -1.0

## 是否使用粒子特效
@export var use_particles: bool = true

## 粒子特效场景（可选）
@export var particle_scene: PackedScene

## 原始武器modulate（用于恢复）
var _original_modulate: Color = Color.WHITE

## 武器节点引用
var _weapon_node: CanvasItem = null

## 粒子特效实例
var _particle_instance: Node2D = null

## Buff ID（用于监听Buff移除）
var _buff_id: StringName = ""


func _activate(context: AbilityContext) -> void:
	var caster = context.caster
	if not caster:
		return
	
	var visual = caster.get_visual()
	if not visual:
		return
	
	# 获取武器节点
	_weapon_node = visual.get_weapon_node() as CanvasItem
	if not _weapon_node:
		return
	
	# 保存原始modulate
	_original_modulate = _weapon_node.modulate
	
	# 应用光效（混合金色）
	var glow_modulate = _original_modulate.lerp(glow_color, glow_intensity)
	_weapon_node.modulate = glow_modulate
	
	# 如果使用粒子特效，创建粒子
	if use_particles:
		_create_particle_effect(visual)
	
	# 如果duration > 0，设置定时器恢复
	if duration > 0.0:
		await get_tree().create_timer(duration).timeout
		_remove_glow()
	else:
		# duration = -1 时，尝试从Buff获取持续时间
		# 查找技能应用的Buff（通过AbilityApplyBuff组件）
		_find_and_track_buff(caster)


## 查找并跟踪Buff持续时间
func _find_and_track_buff(caster: Node) -> void:
	var buff_comp = caster.get_component(BuffComponent)
	if not buff_comp:
		# 没有BuffComponent，使用默认持续时间
		await get_tree().create_timer(3.0).timeout
		_remove_glow()
		return
	
	# 监听Buff移除信号
	if not buff_comp.buff_removed.is_connected(_on_buff_removed):
		buff_comp.buff_removed.connect(_on_buff_removed)
	
	# 查找技能相关的Buff
	# 通过查找AbilityApplyBuff组件获取buff_id
	var ability = NodeUtils.get_first_parent_of_type(self, Ability)
	if ability:
		for child in ability.get_children():
			if child is AbilityApplyBuff:
				var apply_buff_comp := child as AbilityApplyBuff
				if not apply_buff_comp.buff_id.is_empty():
					_buff_id = apply_buff_comp.buff_id
					break
	
	# 如果找到了buff_id，查找对应的Buff实例
	if not _buff_id.is_empty():
		var buff_instance = buff_comp.get_buff(_buff_id)
		if buff_instance:
			# 如果Buff不是永久的，使用其剩余时间
			if buff_instance.remaining_time > 0:
				await get_tree().create_timer(buff_instance.remaining_time).timeout
				_remove_glow()
			# 如果是永久的，等待Buff被移除信号
			return
	
	# 没找到特定Buff，查找所有BUFF类型的Buff，使用第一个
	var buffs = buff_comp.get_all_buffs()
	for buff_instance in buffs:
		if buff_instance.buff_data.buff_type == BuffData.BuffType.BUFF:
			_buff_id = buff_instance.get_buff_id()
			# 如果Buff不是永久的，使用其剩余时间
			if buff_instance.remaining_time > 0:
				await get_tree().create_timer(buff_instance.remaining_time).timeout
				_remove_glow()
			return
	
	# 完全没找到，使用默认持续时间（3秒）
	await get_tree().create_timer(3.0).timeout
	_remove_glow()


## Buff移除时恢复武器光效
func _on_buff_removed(buff_id: StringName) -> void:
	if buff_id == _buff_id:
		_remove_glow()


## 创建粒子特效
func _create_particle_effect(visual: Node2D) -> void:
	if particle_scene:
		_particle_instance = particle_scene.instantiate() as Node2D
		if _particle_instance:
			# 将粒子添加到武器节点上
			if _weapon_node and _weapon_node is Node2D:
				(_weapon_node as Node2D).add_child(_particle_instance)
				_particle_instance.position = Vector2.ZERO
			else:
				# 如果武器不是Node2D，添加到Visual节点
				visual.add_child(_particle_instance)
				# 尝试定位到武器位置
				var weapon_pos = visual.get_weapon_node()
				if weapon_pos and weapon_pos is Node2D:
					_particle_instance.position = (weapon_pos as Node2D).position
			
			if _particle_instance.has_method("setup"):
				_particle_instance.setup(glow_color, glow_intensity)
			if _particle_instance.has_method("start"):
				_particle_instance.start()


## 移除光效，恢复原始状态
func _remove_glow() -> void:
	if _weapon_node and is_instance_valid(_weapon_node):
		_weapon_node.modulate = _original_modulate
	
	# 停止并清理粒子特效
	if _particle_instance and is_instance_valid(_particle_instance):
		if _particle_instance.has_method("stop"):
			_particle_instance.stop()
		_particle_instance.queue_free()
		_particle_instance = null
	
	_weapon_node = null
	_buff_id = ""
