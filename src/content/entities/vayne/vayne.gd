## 薇恩 (Vayne)
##
## 暗夜猎手，远程射手英雄。
## [br]继承自 [Entity]，实现薇恩专属的技能和表现。
## [br][br]
## [b]技能：[/b]
## [br]• 被动 - 暗夜猎手：追击敌人时加速
## [br]• Q - 翻滚突袭：短距离翻滚并强化下次攻击
## [br]• W - 圣银弩箭：三环真实伤害
## [br]• E - 恶魔审判：击退并可能眩晕
## [br]• R - 终极时刻：强化所有技能
class_name Vayne
extends Entity

## 脚步声音效配置
@export var footstep_clip: AudioConfig

var vayne_stats: CharacterStats:
	get: return stats as CharacterStats

var is_moving: bool = false
var spawn_location: Vector2

## 移动速度阀值，用于判断播放脚步声
const MOVE_SPEED_THRESHOLD: float = 10.0


func _ready() -> void:
	# 英雄死亡后不执行自动销毁，以便后续实现复活逻辑
	should_cleanup_on_death = false
	super._ready()

	# 将角色实体添加到"character"组，以便敌人可以轻松找到角色实例
	add_to_group("character")
	spawn_location = position


func _setup_collision_identity() -> void:
	# 英雄身份：第 2 格
	collision_layer = CollisionConfig.layer(CollisionConfig.LAYER_CHARACTER)
	
	# 英雄需要被墙(1)阻挡，且被怪物(4)阻挡防止穿体
	collision_mask = CollisionConfig.mask([
		CollisionConfig.LAYER_WORLD,
		CollisionConfig.LAYER_ENEMY
	])
	
	# 英雄的传感器视力：看敌军(4)和交互物(6)
	var sensor = get_component(SensorComponent)
	if sensor:
		sensor.collision_mask = CollisionConfig.mask([
			CollisionConfig.LAYER_ENEMY,
			CollisionConfig.LAYER_INTERACTABLE
		])

	if not EventBus.play_cast_ability.is_connected(_handle_ability):
		EventBus.play_cast_ability.connect(_handle_ability)
	if not EventBus.request_upgrade_skill.is_connected(_handle_upgrade_skill):
		EventBus.request_upgrade_skill.connect(_handle_upgrade_skill)
	
	# 连接生命值变化到全局信号
	if not health_changed.is_connected(_on_health_changed_bus_sync):
		health_changed.connect(_on_health_changed_bus_sync)
	
	# 被动技能现在由 AbilityController 管理
	
	# 通知 UI 角色已就绪
	EventBus.character_ready.emit(self)


func _on_health_changed_bus_sync(curr: float, m: float) -> void:
	EventBus.character_health_changed.emit(curr, m)


func _process(_delta: float) -> void:
	if is_dead: return

	# 更新移动状态，供表现层（如脚步声）使用
	is_moving = velocity.length() > MOVE_SPEED_THRESHOLD

	# MOBA 模式下，逻辑完全由组件和状态机接管
	# 外部 InputController 会向 CommandReceiver 填充数据
	# 状态机读取 CommandReceiver 执行动作
	pass


func _handle_input() -> void:
	pass


func _handle_ability(ability: Ability) -> void:
	var ac = get_component(AbilityController)
	if ac: ac.trigger_ability(ability)


func _handle_upgrade_skill(target_entity: Node, skill_id: StringName) -> void:
	if target_entity != self:
		return
	var progression = get_component(ProgressionComponentScript)
	if progression and progression.has_method("try_upgrade_skill"):
		progression.try_upgrade_skill(skill_id)
