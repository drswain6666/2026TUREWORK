class_name Ability
extends Node

@export var icon_texture: Texture2D
@export var stats: AbilityStats # 新增：引用外部数据资源

## 表现控制开关：用于 AnimationPlayer 精确控制 Manifest 的生成与销毁
@export var manifest_toggle: bool = false:
	set(v):
		if manifest_toggle != v:
			manifest_toggle = v
			manifest_toggle_changed.emit(v)

## 伤害判定开关：用于 AnimationPlayer 精确控制 Hitbox 的开启与关闭
@export var hitbox_toggle: bool = false:
	set(v):
		if hitbox_toggle != v:
			hitbox_toggle = v
			hitbox_toggle_changed.emit(v)

signal manifest_toggle_changed(state: bool)
signal hitbox_toggle_changed(state: bool)

var current_cooldown: float

## 获取该技能定义的范围组件
func get_range_component() -> AbilityRange:
	for child in get_children():
		if child is AbilityRange:
			return child
	return null

## 获取该技能定义的目标搜索组件
func get_target_searcher() -> AbilityTargetSearcher:
	for child in get_children():
		if child is AbilityTargetSearcher:
			return child
	return null

func activate(entity: Entity):

	# .new会自动调用_init函数
	var context	= AbilityContext.new(entity, self)

	# print("Ability %s activated!" % self.name)
	_activate_components(context)

func _activate_components(context: AbilityContext):
	for child in get_children():
		if child is AbilityComponent:
			# print("Activating component: %s" % child.name)
			child.activate(context)
		else:
			print("Child %s is not an AbilityComponent." % child.name)
