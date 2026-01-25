extends PanelContainer

@onready var container: HBoxContainer = $MarginContainer/HBoxContainer

var _last_player: Player = null

func _ready() -> void:
	EventBus.player_ready.connect(_on_player_ready)
	
	# 如果玩家已经存在（场景加载顺序导致信号遗漏），手动初始化一次
	var player = get_tree().get_first_node_in_group("player") as Player
	if player:
		_on_player_ready(player)

func _on_player_ready(player: Player) -> void:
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

	# 使用控制器提供的 UI 专用技能列表（已排除普攻）
	var index = 1
	var ui_abilities = ac.get_ui_abilities()
	
	for ability: Ability in ui_abilities:
		var btn = ability_button_scene.instantiate()
		container.add_child(btn)
		
		# 设置技能内容
		if btn.has_method("set_ability"):
			btn.set_ability(ability)
		
		# 自动绑定数字键 1, 2, 3, 4...
		if "binded_key" in btn:
			btn.binded_key = str(index)
		
		index += 1
