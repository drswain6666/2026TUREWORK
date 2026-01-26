## 伤害盒组件 (Hitbox)
##
## 定义伤害范围及属性，负责与其重叠的 [Hurtbox] 进行伤害结算。
## [br]自动根据阵营设置碰撞层，实现敌我识别。
class_name Hitbox
extends Area2D

## 命中受击盒时触发
signal hit_hurtbox(hurtbox: Hurtbox)

## 伤害数值
@export var damage_amount: float = 10.0

## 击退力度
@export var knockback_force: float = 0.0

## 打击表现资源（震动、闪白、粒子等）
@export var hit_effect_data: HitEffectData

## 阵营标识（更改时会自动同步物理层掩码）
@export_enum("Player", "Enemy", "Neutral") var team: String = "Neutral":
	set(value):
		team = value
		if is_inside_tree():
			_update_collision_masks()

func _ready() -> void:
	# 自动设置监控属性
	monitoring = true
	monitorable = false # 攻击盒不需要被别人监控，它去监控别人
	
	_update_collision_masks()
	
	# 连接自身的区域进入信号
	area_entered.connect(_on_area_entered)

## 根据阵营更新物理层掩码
func _update_collision_masks() -> void:
	# 统一物理层：自身在第 5 格(16)
	collision_layer = CollisionConfig.layer(CollisionConfig.LAYER_HITBOX)
	
	# 物理掩码：根据阵营盯着对方看
	if team == "Player":
		collision_mask = CollisionConfig.layer(CollisionConfig.LAYER_ENEMY)
	elif team == "Enemy":
		collision_mask = CollisionConfig.layer(CollisionConfig.LAYER_PLAYER)
	else:
		# 中立阵营或者未定义，可能两边都看
		collision_mask = CollisionConfig.layer(CollisionConfig.LAYER_PLAYER) | CollisionConfig.layer(CollisionConfig.LAYER_ENEMY)

func _on_area_entered(area: Area2D) -> void:
	if area is Hurtbox:
		var hurtbox = area as Hurtbox
		
		# print("[Hitbox 调试] 击中受击盒，归属: ", hurtbox.entity.name if hurtbox.entity else "未知", " | 对方阵营: ", hurtbox.team, " vs 我方阵营: ", self.team)

		# 1. 简单的阵营检查
		if hurtbox.team == self.team:
			return
		
		# 优先使用注入的打击效果，如果没有则尝试从同级寻找（旧版兼容）
		var effect_data = hit_effect_data
		if not effect_data:
			var effect_comp = get_node_or_null("../HitEffectComponent")
			if effect_comp and "hit_effect_data" in effect_comp:
				effect_data = effect_comp.hit_effect_data

		# 2. 构造战斗载荷数据
		var damage_data = DamageData.new()
		damage_data.amount = damage_amount
		damage_data.source_node = owner # 伤害来源是挂载该场景的根节点
		damage_data.knockback_force = knockback_force
		damage_data.hit_effect = effect_data # 注入打击反馈数据
		
		# 核心优化：方向优先从施法者中心算起，而不是攻击盒中心，防止大型攻击盒导致方向偏移
		var source_pos = global_position
		if owner is Node2D:
			source_pos = owner.global_position
		damage_data.direction = (hurtbox.global_position - source_pos).normalized()
		
		# 3. "握手"：把数据交给受击盒
		hurtbox.handle_hit(damage_data)
		
		hit_hurtbox.emit(hurtbox)
		
		# 4. 通知施法者攻击命中（用于消耗型Buff等机制）
		_notify_attack_landed(hurtbox.entity)


## 通知施法者攻击命中
func _notify_attack_landed(target: Node) -> void:
	# 寻找拥有此 Hitbox 的 Entity（施法者）
	var caster: Node = owner
	
	# 向上查找直到找到 Entity
	while caster and not (caster is Entity):
		caster = caster.get_parent()
	
	# 如果找到施法者且有 attack_landed 信号，触发它
	if caster and caster.has_signal("attack_landed"):
		caster.attack_landed.emit(target)