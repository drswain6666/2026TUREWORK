## 技能栏 (Spell Bar)
##
## 显示玩家技能的 UI 容器。
## [br]从 AbilityController 读取槽位配置，自动生成技能按钮。
extends PanelContainer

## 被动技能按钮（单独显示在左侧）
@export var passive_button: Control

## 主动技能容器
@onready var container: HBoxContainer = $MarginContainer/HBoxContainer

var _last_player: Entity = null


func _ready() -> void:
	EventBus.player_ready.connect(_on_player_ready)
	
	# 如果玩家已经存在（场景加载顺序导致信号遗漏），手动初始化一次
	var player = get_tree().get_first_node_in_group("player") as Entity
	if player:
		_on_player_ready(player)


func _on_player_ready(player: Entity) -> void:
	if _last_player == player:
		return
	_last_player = player
	
	# 清理旧按钮（仅清理容器内的按钮）
	for child in container.get_children():
		child.queue_free()
	
	# 如果玩家没有技能控制器，直接返回
	var ac = player.get_component(AbilityController)
	if not ac:
		return
	
	var ability_button_scene = null
	if ResourceLocator.manifest:
		ability_button_scene = ResourceLocator.manifest.ability_button
	
	if not ability_button_scene:
		push_error("Ability button scene not found in manifest!")
		return

	# 使用槽位数据驱动 UI 生成
	var slot_data = ac.get_ui_slot_data()
	
	for data in slot_data:
		var ability: Ability = data["ability"]
		var key: String = data["key"]
		var slot: int = data["slot"]
		
		# 被动技能单独处理
		if slot == AbilityController.Slot.PASSIVE:
			_setup_passive_button(ability)
			continue
		
		var btn = ability_button_scene.instantiate()
		container.add_child(btn)
		
		# 设置技能内容
		if btn.has_method("set_ability"):
			btn.set_ability(ability)
		
		# 绑定槽位指定的键位
		if key != "" and "binded_key" in btn:
			btn.binded_key = key


## 设置被动技能按钮
func _setup_passive_button(ability: Ability) -> void:
	if not passive_button:
		return
	
	passive_button.visible = true
	
	if passive_button.has_method("set_ability"):
		passive_button.set_ability(ability)
	
	# 被动技能不需要快捷键
	if "binded_key" in passive_button:
		passive_button.binded_key = ""
