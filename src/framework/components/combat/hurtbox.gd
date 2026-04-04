## 受击盒组件 (Hurtbox)
##
## 作为实体的受击判定区域，负责接收伤害信号并校验阵营属性。
## [br]与 [Hitbox] 配合，实现伤害结算逻辑。
class_name Hurtbox
extends Area2D

## 收到伤害时触发
signal received_hit(damage_data: DamageData)

## 阵营标识（决定物理层，实现敌我识别）
@export_enum("Character", "Enemy", "Neutral") var team: String = "Neutral":
	set(value):
		team = value
		if is_inside_tree():
			_update_collision_layer()

## 是否处于无敌状态
@export var is_invincible: bool = false

## 生命组件引用（用于扣血）
var health_component: HealthComponent

## 所属实体引用
var entity: Node

func _ready() -> void:
	# 自动寻找所属实体的组件
	entity = owner
	if entity and entity.has_method("get_component"):
		health_component = entity.get_component(HealthComponent)
	
	# 设置属性
	monitoring = false # 受击盒不需要主动探测，它等着被撞
	monitorable = true
	
	_update_collision_layer()

func _update_collision_layer() -> void:
	# 统一物理层：根据阵营选择 2(Character) 或 4(Enemy)
	if team == "Character":
		collision_layer = CollisionConfig.layer(CollisionConfig.LAYER_CHARACTER)
	elif team == "Enemy":
		var is_flying_enemy: bool = entity is Enemy and (entity as Enemy).is_flying_enemy()
		collision_layer = CollisionConfig.get_enemy_body_mask(is_flying_enemy)
	else:
		# 中立受击盒可能在其他层，这里暂定为交互层 6
		collision_layer = CollisionConfig.layer(CollisionConfig.LAYER_INTERACTABLE)
	
	collision_mask = 0

## 处理被命中的核心逻辑
func handle_hit(damage_data: DamageData) -> void:
	# 尝试延迟获取 health_component，防止初始化顺序导致为空
	if not health_component and entity:
		health_component = entity.get_component(HealthComponent)

	# print("[Hurtbox 调试] 目标=", entity.name if entity else "空", 
	# 	" 来源=", damage_data.source_node.name if damage_data.source_node else "空",
	# 	" 伤害=", damage_data.amount,
	# 	" 生命与组件=", health_component)

	if is_invincible:
		return
	
	# 触发反馈信号（可以用于播特效或音效）
	received_hit.emit(damage_data)
	
	# 1. 扣除血量
	if entity:
		entity.apply_damage(damage_data.amount, damage_data)
	elif health_component:
		health_component.apply_damage(damage_data.amount)
	else:
		var entity_label: String = "未知"
		if entity:
			entity_label = entity.name
		push_warning("[Hurtbox] 在实体上未找到生命组件: %s" % [entity_label])
