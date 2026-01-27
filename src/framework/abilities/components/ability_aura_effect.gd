## 光环特效组件 (Ability Aura Effect)
##
## 在技能激活时在施法者身上显示圆形光晕特效。
## [br]适用于技能释放时的视觉反馈。
## [br][br]
## [b]功能特性：[/b]
## [br]• 可配置光晕颜色、大小、持续时间
## [br]• 支持缩放动画（从中心向外扩散）
## [br]• 自动清理特效实例
## [br][br]
## [b]配置示例：[/b]
## [codeblock]
## aura_color: Color(1.0, 0.8, 0.2, 0.6)  # 金黄色
## aura_radius: 40.0                       # 光晕半径
## duration: 0.5                          # 持续时间
## [/codeblock]
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityAuraEffect
extends AbilityComponent

## 光晕颜色
@export var aura_color: Color = Color(1.0, 0.8, 0.2, 0.6)

## 光晕半径（像素）
@export var aura_radius: float = 40.0

## 特效持续时间（秒）
@export var duration: float = 0.5

## 是否从中心向外扩散
@export var expand_from_center: bool = true

## 光晕场景（可选，不配置则使用默认实现）
## [br]推荐使用粒子系统场景以获得更好的视觉效果。
@export var aura_scene: PackedScene

## 当前特效实例
var _aura_instance: Node2D = null


func _activate(context: AbilityContext) -> void:
	var caster = context.caster
	if not caster or not (caster is Node2D):
		return
	
	var visual = caster.get_visual()
	if not visual:
		return
	
	# 创建光晕特效
	_create_aura_effect(visual as Node2D)


func _create_aura_effect(parent: Node2D) -> void:
	# 如果配置了场景，使用场景
	if aura_scene:
		_aura_instance = aura_scene.instantiate() as Node2D
		if _aura_instance:
			parent.add_child(_aura_instance)
			if _aura_instance.has_method("setup"):
				_aura_instance.setup(aura_color, aura_radius, duration)
			if _aura_instance.has_method("play"):
				_aura_instance.play()
			elif _aura_instance.has_method("play_expand_fade"):
				_aura_instance.play_expand_fade(duration)
			else:
				await get_tree().create_timer(duration).timeout
				_cleanup_aura()
		return
	
	# 默认实现：创建简单的圆形光晕
	var aura = Node2D.new()
	aura.name = "AuraEffect"
	aura.z_index = -1  # 在角色下方
	parent.add_child(aura)
	_aura_instance = aura
	
	# 创建多层圆形光晕（使用多个ColorRect叠加，模拟圆形）
	# 外层光晕（较大，较透明）
	var outer = ColorRect.new()
	outer.name = "Outer"
	outer.size = Vector2(aura_radius * 2.4, aura_radius * 2.4)
	outer.position = Vector2(-aura_radius * 1.2, -aura_radius * 1.2)
	outer.color = Color(aura_color.r, aura_color.g, aura_color.b, aura_color.a * 0.3)
	aura.add_child(outer)
	
	# 内层光晕（较小，较不透明）
	var inner = ColorRect.new()
	inner.name = "Inner"
	inner.size = Vector2(aura_radius * 1.6, aura_radius * 1.6)
	inner.position = Vector2(-aura_radius * 0.8, -aura_radius * 0.8)
	inner.color = Color(aura_color.r, aura_color.g, aura_color.b, aura_color.a * 0.6)
	aura.add_child(inner)
	
	# 如果expand_from_center，添加缩放动画（从中心向外扩散）
	if expand_from_center:
		var tween = create_tween()
		aura.scale = Vector2.ZERO
		# 快速扩散到1.2倍，然后渐隐
		tween.tween_property(aura, "scale", Vector2(1.2, 1.2), duration * 0.3).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(outer, "modulate:a", 0.0, duration).set_delay(duration * 0.3)
		tween.parallel().tween_property(inner, "modulate:a", 0.0, duration).set_delay(duration * 0.3)
		tween.tween_callback(_cleanup_aura)
	else:
		# 渐隐效果
		var tween = create_tween()
		tween.tween_property(outer, "modulate:a", 0.0, duration)
		tween.parallel().tween_property(inner, "modulate:a", 0.0, duration)
		tween.tween_callback(_cleanup_aura)


func _cleanup_aura() -> void:
	if _aura_instance and is_instance_valid(_aura_instance):
		_aura_instance.queue_free()
		_aura_instance = null
