## 角色血条 (Character Health Bar)
##
## 监听 EventBus 信号自动更新的角色血条。
## [br]继承 HealthBar 的显示逻辑。
class_name CharacterHealthBar
extends HealthBar


func _ready() -> void:
	super._ready()
	
	# 监听全局信号
	EventBus.character_health_changed.connect(_on_character_health_changed)
	EventBus.character_ready.connect(_on_character_ready)
	
	# 尝试获取已存在的角色
	var character = get_tree().get_first_node_in_group("character")
	if character:
		_on_character_ready(character)


func _on_character_ready(character: Node) -> void:
	if character.get("stats") and character.stats:
		set_health(character.current_health, character.stats.max_health)
		snap()


func _on_character_health_changed(current: float, max_hp: float) -> void:
	set_health(current, max_hp)
