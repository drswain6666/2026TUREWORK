## 技能栏 (Spell Bar)
##
## 显示角色技能的 UI 容器。
## [br]使用场景中预置的按钮，从 AbilityController 读取槽位配置绑定技能。
extends PanelContainer

## 被动技能按钮（单独显示在左侧）
@export var passive_button: Control

## 主动技能按钮数组（Q/W/E/R 对应 0-3）
@export var spell_buttons: Array[Control] = []

var _last_character: Entity = null


func _ready() -> void:
	EventBus.character_ready.connect(_on_character_ready)
	
	# 如果角色已经存在（场景加载顺序导致信号遗漏），手动初始化一次
	var character = get_tree().get_first_node_in_group("character") as Entity
	if character:
		_on_character_ready(character)


func _on_character_ready(character: Entity) -> void:
	if _last_character == character:
		return
	_last_character = character
	
	# 如果角色没有技能控制器，直接返回
	var ac = character.get_component(AbilityController)
	if not ac:
		push_warning("[SpellBar] Character has no AbilityController")
		return

	# 使用槽位数据驱动 UI 绑定
	var slot_data = ac.get_ui_slot_data()
	
	# 槽位到按钮索引的映射
	var slot_to_index: Dictionary = {
		AbilityController.Slot.SLOT_1: 0,
		AbilityController.Slot.SLOT_2: 1,
		AbilityController.Slot.SLOT_3: 2,
		AbilityController.Slot.SLOT_4: 3,
	}
	
	for data in slot_data:
		var ability: Ability = data["ability"]
		var key: String = data["key"]
		var slot: int = data["slot"]
		
		# 被动技能单独处理
		if slot == AbilityController.Slot.PASSIVE:
			_setup_passive_button(ability)
			continue
		
		# 获取对应的预置按钮
		var btn_index: int = slot_to_index.get(slot, -1)
		if btn_index < 0 or btn_index >= spell_buttons.size():
			push_warning("[SpellBar] No button for slot %d" % slot)
			continue
		
		var btn = spell_buttons[btn_index]
		if not btn:
			continue
		
		# 设置技能内容
		if btn.has_method("set_ability"):
			btn.set_ability(ability)
		
		# 绑定槽位指定的键位（覆盖场景中的 shortcut）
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
