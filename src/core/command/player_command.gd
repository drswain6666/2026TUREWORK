class_name PlayerCommand
extends RefCounted

## 玩家意图/指令数据类 (Command Data Object)
## 将输入操作转化为可持久化、可查询的意图

enum Type {
	NONE,
	MOVE_TO_POS,        # 右键点击地面：移动到某处
	ATTACK_TARGET,      # 右键/A左键点击目标：攻击特定单位
	ATTACK_MOVE_TO_POS, # A左键点击地面：移动并自动攻击途中敌人
	STOP,               # S键/停止指令
}

## 指令类型
var type: Type = Type.NONE

## 目标坐标 (用于移动或区域攻击)
var target_position: Vector2 = Vector2.ZERO

## 目标实体 (用于锁定攻击)
var target_entity: Node2D = null

## 指令优先级或取消规则 (可选，用于处理指令覆盖)
var is_force_action: bool = false

func _init(_type: Type = Type.NONE, _pos: Vector2 = Vector2.ZERO, _entity: Node2D = null):
	self.type = _type
	self.target_position = _pos
	self.target_entity = _entity

static func move_to(pos: Vector2) -> PlayerCommand:
	return PlayerCommand.new(Type.MOVE_TO_POS, pos)

static func attack_target(entity: Node2D) -> PlayerCommand:
	return PlayerCommand.new(Type.ATTACK_TARGET, entity.global_position, entity)

static func attack_move(pos: Vector2) -> PlayerCommand:
	return PlayerCommand.new(Type.ATTACK_MOVE_TO_POS, pos)
