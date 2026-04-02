## Flow-routing helpers for PlayScene variants.
##
## Centralizes scene-to-global flow transitions so gameplay/session helpers do
## not depend on process-wide autoloads directly.
class_name PlaySceneFlowRouter
extends RefCounted


static func notify_level_started() -> void:
	if is_instance_valid(GameFlow):
		GameFlow.on_level_started()


static func notify_level_result(is_win: bool) -> void:
	if is_instance_valid(GameFlow):
		if is_win:
			GameFlow.on_level_win()
		else:
			GameFlow.on_level_fail()
		return
	ResourceLocator.go_to_home_scene()
