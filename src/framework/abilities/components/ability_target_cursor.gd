class_name AbilityTargetCursor
extends AbilityTargetSearcher

func search_targets(_context: AbilityContext) -> Array:
	var mouse_pos = get_window().get_camera_2d().get_global_mouse_position()
	return [mouse_pos]
