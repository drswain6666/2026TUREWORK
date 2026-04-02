## Flow-routing helpers for HomeMenu.
##
## Keeps UI entry points from reaching process-wide flow autoloads directly.
class_name HomeMenuFlowRouter
extends RefCounted


static func start_game() -> void:
	if is_instance_valid(GameFlow):
		GameFlow.start_game_flow()
		return
	ResourceLocator.go_to_play_scene()
