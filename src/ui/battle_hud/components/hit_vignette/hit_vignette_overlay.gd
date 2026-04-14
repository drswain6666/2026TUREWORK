## 玩家受击时全屏两侧红色渐晕（屏幕空间，随 viewport 宽高比校正）。
extends ColorRect

const _FADE_IN_SEC: float = 0.08
const _FADE_OUT_SEC: float = 0.58

var _pulse_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not CombatEventBus.character_received_damage.is_connected(_on_character_received_damage):
		CombatEventBus.character_received_damage.connect(_on_character_received_damage)
	var vp := get_viewport()
	if not vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.connect(_on_viewport_size_changed)
	_on_viewport_size_changed()


func _exit_tree() -> void:
	if CombatEventBus.character_received_damage.is_connected(_on_character_received_damage):
		CombatEventBus.character_received_damage.disconnect(_on_character_received_damage)
	var vp := get_viewport()
	if vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.disconnect(_on_viewport_size_changed)
	if _pulse_tween != null and is_instance_valid(_pulse_tween):
		_pulse_tween.kill()
		_pulse_tween = null


func _on_viewport_size_changed() -> void:
	var sm := material as ShaderMaterial
	if sm == null:
		return
	var sz: Vector2 = get_viewport().get_visible_rect().size
	if sz.y < 1.0:
		sz.y = 1.0
	sm.set_shader_parameter("viewport_size", sz)


func _on_character_received_damage(entity: Node, _amount: float) -> void:
	if entity == null or not entity.is_in_group("character"):
		return
	_play_pulse()


func _play_pulse() -> void:
	var sm := material as ShaderMaterial
	if sm == null:
		return
	if _pulse_tween != null and is_instance_valid(_pulse_tween):
		_pulse_tween.kill()
	_pulse_tween = create_tween()
	_pulse_tween.set_parallel(false)
	sm.set_shader_parameter("intensity", 0.0)
	_pulse_tween.tween_method(_set_intensity, 0.0, 1.0, _FADE_IN_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pulse_tween.tween_method(_set_intensity, 1.0, 0.0, _FADE_OUT_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_intensity(v: float) -> void:
	var sm := material as ShaderMaterial
	if sm:
		sm.set_shader_parameter("intensity", clampf(v, 0.0, 1.0))
