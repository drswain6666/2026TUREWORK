## 英雄选择界面 (Hero Select)
##
## 让玩家选择英雄。
class_name HeroSelect
extends Control

## 英雄选择完成信号（传递 hero_id）
signal hero_selected(hero_id: String)

@onready var garen_button: Button = $CenterContainer/VBoxContainer/GarenButton
@onready var vayne_button: Button = $CenterContainer/VBoxContainer/VayneButton


func _ready() -> void:
	# 确保按钮连接
	if garen_button:
		garen_button.pressed.connect(_on_garen_button_pressed)
	if vayne_button:
		vayne_button.pressed.connect(_on_vayne_button_pressed)


func _on_garen_button_pressed() -> void:
	hero_selected.emit("garen")


func _on_vayne_button_pressed() -> void:
	hero_selected.emit("vayne")
