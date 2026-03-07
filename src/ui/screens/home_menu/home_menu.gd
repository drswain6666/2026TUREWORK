extends Control


@onready var settings_dialog: AcceptDialog = get_node_or_null("SettingsDialog")


func _on_play_btn_pressed() -> void:
	if get_node_or_null("/root/GameFlow"):
		GameFlow.start_game_flow()
	else:
		ResourceLocator.go_to_play_scene()


func _on_settings_btn_pressed() -> void:
	if settings_dialog:
		settings_dialog.popup_centered()
	else:
		push_warning("[HomeScene] 设置功能制作中")


func _on_exit_btn_pressed() -> void:
	get_tree().quit()
