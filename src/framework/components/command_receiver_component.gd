## 指令接收器 (Command Receiver)
## 存储和管理实体的当前“意图(Intent)”，作为输入层与状态机之间的中介逻辑。
class_name CommandReceiverComponent
extends Node

signal command_changed(new_command: PlayerCommand)
signal command_completed(command: PlayerCommand)

## 当前正在执行的指令
var current_command: PlayerCommand = null : set = _set_command

## 检查是否拥有有效指令
func has_command() -> bool:
	if current_command == null:
		return false
	if current_command.type == PlayerCommand.Type.NONE:
		return false
	# ATTACK_TARGET 若目标已失效，视为无效指令，避免状态机在 chase/idle 间空转。
	if current_command.type == PlayerCommand.Type.ATTACK_TARGET:
		var target_valid: bool = get_target_entity() != null
		return target_valid
	return true

## 设置新指令（通常由输入层或AI层调用）
func _set_command(cmd: PlayerCommand) -> void:
	current_command = cmd
	command_changed.emit(current_command)
	# if current_command:
	# 	print("[Command] New command: ", PlayerCommand.Type.keys()[current_command.type], " at ", current_command.target_position)

## 清除指令（当任务完成或被强制停止时）
func clear_command() -> void:
	var old_cmd = current_command
	current_command = null
	command_completed.emit(old_cmd)

## 提供给状态机查询的快捷辅助
func get_target_position() -> Vector2:
	return current_command.target_position if current_command else Vector2.ZERO

func get_target_entity() -> Node2D:
	if current_command == null:
		return null
	var target := current_command.target_entity
	if target and not is_instance_valid(target):
		# 目标已释放，清理悬空引用，避免上层状态机触发 freed object 访问。
		current_command.target_entity = null
		return null
	return target

func get_command_type() -> int:
	if current_command == null:
		return PlayerCommand.Type.NONE
	if current_command.type == PlayerCommand.Type.ATTACK_TARGET and get_target_entity() == null:
		return PlayerCommand.Type.NONE
	return current_command.type
