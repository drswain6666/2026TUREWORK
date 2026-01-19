class_name CommandReceiverComponent
extends Node

## 指令接收组件 (Command Receiver Component)
## 核心职责：存储和管理实体的当前“意图(Intent)”
## 状态机通过查询此组件来决定下一帧的行为

signal command_changed(new_command: PlayerCommand)
signal command_completed(command: PlayerCommand)

## 当前正在执行的指令
var current_command: PlayerCommand = null : set = _set_command

## 检查是否拥有有效指令
func has_command() -> bool:
	return current_command != null and current_command.type != PlayerCommand.Type.NONE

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
	return current_command.target_entity if current_command else null

func get_command_type() -> int:
	return current_command.type if current_command else PlayerCommand.Type.NONE
