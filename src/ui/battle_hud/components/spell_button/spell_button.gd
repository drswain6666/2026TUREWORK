## 技能按钮 (Spell Button)
##
## HUD 上的技能图标按钮，显示技能图标、冷却时间和快捷键。
## [br][br]
## [b]功能：[/b]
## [br]• 显示技能图标和冷却进度
## [br]• 支持键盘快捷键绑定
## [br]• 点击或按键触发技能释放
class_name SpellButton
extends TextureButton

const GameDataScript = preload("res://src/core/runtime/game_data.gd")
const StaminaComponentScript = preload("res://src/framework/components/stamina_component.gd")

signal upgrade_requested(skill_id: StringName)

## 绑定的技能实例
var ability: Ability = null
var _skill_id: StringName = &""

## 技能图标显示节点
@export var icon: TextureRect

## 冷却进度条
@export var progress_bar: TextureProgressBar

## 冷却时间文本标签
@export var cooldownlabel: Label

## 快捷键绑定标签
@export var keybind_label: Label
## 是否强制隐藏键位显示（用于左侧专属被动槽）
@export var hide_keybind: bool = false
## 是否强制隐藏等级点（用于左侧专属被动槽）
@export var hide_level_dots: bool = false

## 被动技能旋转环效果
@export var passive_ring: ColorRect
## 是否允许被动技能显示环绕效果（最左侧被动槽可关闭）
@export var enable_passive_ring: bool = true

## 能量消耗标签（右上角）
@export var energy_cost_label: Label
## 升级按钮（+）
@export var upgrade_button: Button
## 技能等级指示器（圆点文本）
@export var level_dots_label: Label
## 悬停提示面板
@export var tooltip_panel: Control
## 悬停提示标题
@export var tooltip_title_label: Label
## 悬停提示描述
@export var tooltip_desc_label: Label
## 悬停提示参数（冷却/消耗）
@export var tooltip_meta_label: Label


# 在 GDScript 中，普通变量赋值只是简单的数值替换
# 但通过set(参数名):定义 setter 后，每次给该变量赋值时，都会先执行 setter 里的代码，再完成赋值

# 定义内部变量存储实际值（加下划线区分）
var _bound_action: StringName = &""

## 绑定的 InputMap action；标签由 KeybindManager 从 InputMap 解析。
var bound_key: StringName:
	get:
		return _bound_action
	set(key):
		_set_bound_action(key)

## 旧命名兼容：binded_key（建议改用 bound_key）
var binded_key: StringName:
	get:
		return _bound_action
	set(key):
		_set_bound_action(key)


func _set_bound_action(action: StringName) -> void:
	_bound_action = action
	self.shortcut = null
	set_process_unhandled_input(not _bound_action.is_empty())
	cooldownlabel.text = ""
	if keybind_label:
		keybind_label.text = KeybindManager.get_display_label(_bound_action)
	_refresh_keybind_visibility()


func _unhandled_input(event: InputEvent) -> void:
	if _bound_action.is_empty():
		return
	if not is_visible_in_tree():
		return
	if event.is_action_pressed(_bound_action):
		if disabled:
			return
		AudioEventBus.emit_request_play_ui_sound(UI_CLICK_CONFIG)
		_on_pressed()
		get_viewport().set_input_as_handled()


var _cooldown_update_interval: float = 0.1
var _cooldown_update_timer: float = 0.0
var _last_disabled: bool = false
var _last_progress: float = -1.0
var _last_label_text: String = ""
var _last_modulate: Color = Color.WHITE
var _passive_ring_angle_deg: float = 0.0
var _passive_ring_speed_deg: float = 180.0
var _is_skill_unactivated: bool = false
var _is_passive_skill: bool = false
var _is_sustained_skill: bool = false
var _sustained_active: bool = false
var _is_hovering: bool = false
var _base_scale: Vector2 = Vector2.ONE
var _scale_tween: Tween = null
var _current_scale_target: Vector2 = Vector2.ZERO
var _tooltip_tween: Tween = null
var _feedback_tween: Tween = null
var _current_energy: float = 99999.0
var _tracked_character: Entity = null
var _upgrade_attention_time: float = 0.0
var _upgrade_button_base_scale: Vector2 = Vector2.ONE
var _is_locked_visual_applied: bool = false
var _can_upgrade_now: bool = false
const TOOLTIP_VERTICAL_GAP: float = 14.0
const TOOLTIP_SCREEN_PADDING: float = 16.0
const UI_CLICK_CONFIG: AudioConfig = preload("res://resources/audio/configs/ui_click.tres")
const UI_HOVER_CONFIG: AudioConfig = preload("res://resources/audio/configs/ui_hover.tres")


func _ready() -> void:
	_base_scale = scale
	_current_scale_target = _base_scale
	set_process(false)
	if upgrade_button and not upgrade_button.pressed.is_connected(_on_upgrade_button_pressed):
		upgrade_button.pressed.connect(_on_upgrade_button_pressed)
	if upgrade_button:
		_upgrade_button_base_scale = upgrade_button.scale
	if not CombatEventBus.character_energy_changed.is_connected(_on_character_energy_changed):
		CombatEventBus.character_energy_changed.connect(_on_character_energy_changed)
	if not CombatEventBus.character_ready.is_connected(_on_character_ready):
		CombatEventBus.character_ready.connect(_on_character_ready)
	var character := get_tree().get_first_node_in_group("character") as Entity
	if character:
		_on_character_ready(character)
	if not mouse_entered.is_connected(_on_mouse_entered):
		mouse_entered.connect(_on_mouse_entered)
	if not mouse_exited.is_connected(_on_mouse_exited):
		mouse_exited.connect(_on_mouse_exited)
	if not button_down.is_connected(_on_button_down):
		button_down.connect(_on_button_down)
	if not button_up.is_connected(_on_button_up):
		button_up.connect(_on_button_up)
	if tooltip_panel:
		_setup_tooltip_panel()
		call_deferred("_prime_tooltip_layout")


func _exit_tree() -> void:
	if CombatEventBus.character_energy_changed.is_connected(_on_character_energy_changed):
		CombatEventBus.character_energy_changed.disconnect(_on_character_energy_changed)
	if ability != null and ability.sustained_state_changed.is_connected(_on_sustained_state_changed):
		ability.sustained_state_changed.disconnect(_on_sustained_state_changed)
	if CombatEventBus.character_ready.is_connected(_on_character_ready):
		CombatEventBus.character_ready.disconnect(_on_character_ready)
	_unbind_stamina_listener()
	if _scale_tween and _scale_tween.is_valid():
		_scale_tween.kill()
	if _tooltip_tween and _tooltip_tween.is_valid():
		_tooltip_tween.kill()
	if _feedback_tween and _feedback_tween.is_valid():
		_feedback_tween.kill()


func _process(_delta: float):
	if ability == null:
		return

	if _is_skill_unactivated:
		_apply_locked_visual(true)
		if passive_ring:
			passive_ring.visible = false
		var locked_modulate := Color(0.45, 0.45, 0.45, 1.0)
		if _last_modulate != locked_modulate:
			_last_modulate = locked_modulate
			self_modulate = locked_modulate
		return
	_apply_locked_visual(false)

	# 被动技能显示环绕旋转线条，不处理冷却显示。
	if _is_passive_skill:
		_update_passive_ring(_delta)
		return

	if passive_ring and enable_passive_ring:
		var show_ring: bool = _is_sustained_skill and _sustained_active
		passive_ring.visible = show_ring
		if show_ring:
			_update_passive_ring(_delta)

	# 检查冷却和施放状态
	var has_cooldown: bool = progress_bar != null and progress_bar.visible and progress_bar.max_value > 0.0
	var is_on_cooldown = has_cooldown and ability.current_cooldown > 0.0
	var is_casting = ability.is_casting

	# 冷却中也允许接收点击/快捷键，用于显示“技能冷却中”提示；
	# 不再使用 disabled 阻断输入，仅通过颜色与文本表达不可释放状态。
	var should_disable: bool = false
	if disabled != should_disable:
		disabled = should_disable
	# 3.1f中，f是浮点数类型标识，.1表示保留 1 位小数，3表示字符串最小宽度为 3（不足补空格），让字符串大小保持一致；
	# 径向遮罩每帧同步：避免仅靠 0.1s 节流时首帧不赋值、TextureProgressBar 仍停留在 set_ability 时的 0。
	if has_cooldown and is_on_cooldown:
		var cd_val: float = ability.current_cooldown
		if not is_equal_approx(progress_bar.value, cd_val):
			progress_bar.value = cd_val
		_last_progress = cd_val
	elif has_cooldown and not is_casting:
		if not is_equal_approx(progress_bar.value, 0.0):
			progress_bar.value = 0.0
			_last_progress = 0.0

	_cooldown_update_timer -= _delta
	var should_update_label: bool = _cooldown_update_timer <= 0.0 or _last_disabled != disabled
	if should_update_label:
		_cooldown_update_timer = _cooldown_update_interval
		var next_text: String = ""
		if is_on_cooldown or is_casting:
			if is_casting:
				next_text = "施放中"
			else:
				next_text = "%3.1f" % ability.current_cooldown
		if _last_label_text != next_text:
			_last_label_text = next_text
			cooldownlabel.text = next_text
	_last_disabled = disabled

	# 根据施放状态修改按钮颜色
	var next_modulate: Color = Color.WHITE
	if is_casting:
		# 施放中：使用黄色/橙色调（表示正在使用）
		next_modulate = Color(1.2, 1.0, 0.8, 1.0)  # 偏黄橙色
	elif is_on_cooldown:
		# 冷却中：使用灰色调（表示不可用）
		next_modulate = Color(0.5, 0.5, 0.5, 1.0)  # 灰色
	if _last_modulate != next_modulate:
		_last_modulate = next_modulate
		self_modulate = next_modulate

	if not _is_hovering and scale != _base_scale:
		_animate_scale(_base_scale, 0.1)
	_update_upgrade_attention(_delta, is_on_cooldown, is_casting)

## 绑定技能到按钮
## [br][br]
## @param _ability 要绑定的技能实例
func set_ability(_ability: Ability) -> void:
	if ability != null and ability.sustained_state_changed.is_connected(_on_sustained_state_changed):
		ability.sustained_state_changed.disconnect(_on_sustained_state_changed)

	if _ability == null:
		ability = null
		_skill_id = &""
		_is_passive_skill = false
		_is_sustained_skill = false
		_sustained_active = false
		disabled = true
		self_modulate = Color(0.55, 0.55, 0.55, 1.0)
		if icon:
			icon.texture = null
		if progress_bar:
			progress_bar.visible = false
		if cooldownlabel:
			cooldownlabel.text = ""
		if energy_cost_label:
			energy_cost_label.visible = false
		if level_dots_label and not hide_level_dots:
			level_dots_label.text = _build_level_dots(0, 5)
		if upgrade_button:
			upgrade_button.visible = false
		if passive_ring:
			passive_ring.visible = false
		_hide_tooltip(true)
		set_process(false)
		return

	# 自带的禁用技能按钮功能，disabled=false表示启用按钮
	disabled = false
	self_modulate = Color.WHITE
	ability = _ability
	_skill_id = &""
	_is_skill_unactivated = false
	_is_passive_skill = false

	# 数据驱动：从 stats 获取图标和冷却上限
	var cd = 1.0
	var tex: Texture2D = null
	var is_passive = false
	var skill_type: StringName = &"active_skill"
	var energy_cost: float = 0.0

	if _ability.stats:
		cd = _ability.stats.cooldown
		if _ability.stats.has_method("get_skill_type"):
			skill_type = _ability.stats.get_skill_type()
		is_passive = (
			skill_type == &"passive_ability"
			or skill_type == &"hero_passive_skill"
			or skill_type == &"passive_skill"
		)
		_is_passive_skill = is_passive
		_is_sustained_skill = skill_type == AbilityStats.SKILL_TYPE_SUSTAINED_SKILL
		tex = _ability.stats.icon
		energy_cost = float(_ability.stats.energy_cost)
		_skill_id = _ability.stats.skill_id
	else:
		push_error("Ability %s is missing its stats resource!" % _ability.name)
		_is_sustained_skill = false

	if tex == null and not _skill_id.is_empty():
		var path_s: String = GameDataScript.get_skill_icon_path(_skill_id)
		if not path_s.is_empty() and ResourceLoader.exists(path_s):
			tex = load(path_s) as Texture2D

	if tex == null:
		push_warning("Ability %s has no icon configured in stats!" % _ability.name)

	icon.texture = tex
	var normalized_cd: float = maxf(0.0, cd)
	progress_bar.visible = normalized_cd > 0.0
	# max_value 不能为 0，否则黑色遮罩可能异常覆盖整张图标。
	progress_bar.max_value = maxf(normalized_cd, 0.001)
	progress_bar.value = 0.0
	cooldownlabel.text = ""
	_last_disabled = false
	_last_progress = -1.0
	_last_label_text = ""
	_last_modulate = Color.WHITE
	_cooldown_update_timer = randf_range(0.0, _cooldown_update_interval)
	_update_tooltip_content()

	# 被动技能显示"被动"标签，隐藏快捷键
	if passive_ring:
		passive_ring.visible = (is_passive or (_is_sustained_skill and _sustained_active)) and enable_passive_ring
		_passive_ring_angle_deg = 0.0
		var passive_ring_mat := passive_ring.material as ShaderMaterial
		if passive_ring_mat:
			passive_ring_mat.set_shader_parameter("angle_deg", _passive_ring_angle_deg)
	_refresh_keybind_visibility()

	# 仅展示有实际消耗的技能；被动技能和 0 消耗技能隐藏。
	# 纯体力开关持续技（F 槽疾跑等）角标不显示每秒体力，避免误读为能量；消耗见悬停说明。
	if energy_cost_label:
		var en_dps: float = 0.0
		var dpa: float = 0.0
		var st_dps: float = 0.0
		if _ability.stats:
			en_dps = maxf(0.0, float(_ability.stats.sustained_energy_drain_per_second))
			dpa = maxf(0.0, float(_ability.stats.sustained_energy_drain_per_basic_attack))
			st_dps = maxf(0.0, float(_ability.stats.sustained_stamina_drain_per_second))
		var dps: float = st_dps if st_dps > 0.0 else en_dps
		var hide_stamina_toggle_corner_cost: bool = (
			_is_sustained_skill
			and st_dps > 0.0
			and energy_cost <= 0.0
			and en_dps <= 0.0
			and dpa <= 0.0
		)
		var show_energy_cost: bool = (
			(not is_passive)
			and not hide_stamina_toggle_corner_cost
			and (energy_cost > 0.0 or dps > 0.0 or dpa > 0.0)
		)
		energy_cost_label.visible = show_energy_cost
		if show_energy_cost:
			if dps > 0.0 and energy_cost <= 0.0 and dpa <= 0.0:
				energy_cost_label.text = str(int(round(dps)))
			elif energy_cost > 0.0:
				energy_cost_label.text = str(int(round(energy_cost)))
			else:
				energy_cost_label.text = str(int(round(maxf(dps, dpa))))
	_refresh_energy_cost_visual()
	if level_dots_label:
		level_dots_label.visible = not hide_level_dots
	if upgrade_button:
		upgrade_button.visible = false
	_hide_tooltip(true)
	if _is_sustained_skill and _ability != null:
		if not _ability.sustained_state_changed.is_connected(_on_sustained_state_changed):
			_ability.sustained_state_changed.connect(_on_sustained_state_changed)
		_sync_sustained_active_from_controller()
	set_process(true)
	_apply_locked_visual(false)


func set_upgrade_state(current_level: int, max_level: int, can_upgrade: bool) -> void:
	var safe_max: int = maxi(1, max_level)
	var safe_current: int = clampi(current_level, 0, safe_max)
	_is_skill_unactivated = safe_current <= 0
	if level_dots_label:
		level_dots_label.text = _build_level_dots(safe_current, safe_max)
	if passive_ring:
		var show_passive_ring: bool = (_is_passive_skill or (_is_sustained_skill and _sustained_active)) and enable_passive_ring and not _is_skill_unactivated
		passive_ring.visible = show_passive_ring
	if upgrade_button:
		var fixed_no_points: bool = (
			ability != null
			and ability.stats != null
			and ability.stats.fixed_skill_level_no_points
		)
		upgrade_button.visible = (
			not fixed_no_points
			and can_upgrade
			and safe_current < safe_max
			and ability != null
		)
		upgrade_button.disabled = not can_upgrade or fixed_no_points
	var new_can_upgrade: bool = (
		not (ability != null and ability.stats != null and ability.stats.fixed_skill_level_no_points)
		and can_upgrade
		and safe_current < safe_max
		and ability != null
		and not _is_skill_unactivated
	)
	if new_can_upgrade and not _can_upgrade_now:
		_play_upgrade_available_feedback()
	_can_upgrade_now = new_can_upgrade
	if _is_skill_unactivated:
		_apply_locked_visual(true)
		var locked_modulate := Color(0.45, 0.45, 0.45, 1.0)
		if _last_modulate != locked_modulate:
			_last_modulate = locked_modulate
			self_modulate = locked_modulate
	else:
		_apply_locked_visual(false)


func _build_level_dots(current_level: int, max_level: int) -> String:
	var dots: String = ""
	for i in range(max_level):
		if i < current_level:
			dots += "●"
		else:
			dots += "○"
	return dots

func _on_pressed() -> void:
	if ability == null:
		return

	if _is_passive_skill or _is_skill_unactivated:
		_play_blocked_feedback(Color(1.0, 0.93, 0.65, 1.0))
		return

	if ability.current_cooldown > 0.0:
		_play_blocked_feedback(Color(1.0, 0.78, 0.78, 1.0))
		_show_cooldown_block_hint()
		return

	if ability.is_casting:
		_play_blocked_feedback(Color(1.0, 0.78, 0.78, 1.0))
		return

	if not _can_afford_energy():
		_play_blocked_feedback(Color(1.0, 0.62, 0.62, 1.0))
		_show_resource_block_hint()
		return

	var actor_id: int = 0
	if _tracked_character != null and is_instance_valid(_tracked_character):
		actor_id = _tracked_character.get_instance_id()
	else:
		var ch: Node = get_tree().get_first_node_in_group("character")
		if ch != null:
			actor_id = ch.get_instance_id()
	if actor_id == 0:
		return
	CombatInputGateway.submit_intent(
		CombatIntent.cast_ability_by_instance(actor_id, ability.get_instance_id(), CombatIntent.Source.UI)
	)
	_play_cast_feedback()


func _show_cooldown_block_hint() -> void:
	if not _tracked_character or not (_tracked_character is Node2D):
		return
	var pos: Vector2 = (_tracked_character as Node2D).global_position
	FloatText.show_with_style(FloatTextStyleTypes.Id.CAST_FAIL_COOLDOWN, "技能冷却中", pos)


func _show_resource_block_hint() -> void:
	if not _tracked_character or not (_tracked_character is Node2D):
		return
	var pos: Vector2 = (_tracked_character as Node2D).global_position
	if _is_sustained_skill and ability != null and ability.stats != null:
		if ability.stats.sustained_stamina_drain_per_second > 0.0:
			var need: float = maxf(0.0, float(ability.stats.sustained_stamina_drain_per_second))
			var sc: Node = _tracked_character.get_component(StaminaComponentScript)
			var cur: float = (
				sc.get_current_stamina()
				if sc != null and sc.has_method("get_current_stamina")
				else 0.0
			)
			if need > 0.0 and cur + 0.001 < need:
				FloatText.show_with_style(FloatTextStyleTypes.Id.CAST_FAIL_STAMINA, "体力不足", pos)
				return
	FloatText.show_with_style(FloatTextStyleTypes.Id.CAST_FAIL_ENERGY, "能量不足", pos)


func _on_upgrade_button_pressed() -> void:
	if _skill_id.is_empty():
		return
	AudioEventBus.emit_request_play_ui_sound(UI_CLICK_CONFIG)
	_play_upgrade_feedback()
	upgrade_requested.emit(_skill_id)


func _on_mouse_entered() -> void:
	_is_hovering = true
	AudioEventBus.emit_request_play_ui_sound(UI_HOVER_CONFIG)
	_show_tooltip()
	if disabled:
		return
	_animate_scale(_base_scale * 1.04, 0.08)


func _on_mouse_exited() -> void:
	_is_hovering = false
	_hide_tooltip()
	_animate_scale(_base_scale, 0.1)


func _on_button_down() -> void:
	if disabled:
		return
	AudioEventBus.emit_request_play_ui_sound(UI_CLICK_CONFIG)
	_animate_scale(_base_scale * 0.97, 0.05)


func _on_button_up() -> void:
	if disabled:
		return
	if _is_hovering:
		_animate_scale(_base_scale * 1.04, 0.08)
	else:
		_animate_scale(_base_scale, 0.08)


func _update_passive_ring(delta: float) -> void:
	if passive_ring == null or not passive_ring.visible:
		return
	var passive_ring_mat := passive_ring.material as ShaderMaterial
	if passive_ring_mat == null:
		return
	_passive_ring_angle_deg = fmod(_passive_ring_angle_deg + _passive_ring_speed_deg * delta, 360.0)
	passive_ring_mat.set_shader_parameter("angle_deg", _passive_ring_angle_deg)


func _refresh_keybind_visibility() -> void:
	var should_show_keybind: bool = (not hide_keybind) and (not _bound_action.is_empty())
	if keybind_label:
		keybind_label.visible = should_show_keybind


func _animate_scale(target_scale: Vector2, duration: float) -> void:
	if _current_scale_target == target_scale:
		return
	if scale.is_equal_approx(target_scale):
		_current_scale_target = target_scale
		return
	_current_scale_target = target_scale
	if _scale_tween and _scale_tween.is_valid():
		_scale_tween.kill()
	_scale_tween = create_tween()
	_scale_tween.set_ease(Tween.EASE_OUT)
	_scale_tween.set_trans(Tween.TRANS_CUBIC)
	_scale_tween.tween_property(self, "scale", target_scale, duration)


func _on_sustained_state_changed(active: bool) -> void:
	_sustained_active = active
	if passive_ring:
		var show_sustain_ring: bool = (_is_passive_skill or (_is_sustained_skill and _sustained_active)) and enable_passive_ring and not _is_skill_unactivated
		passive_ring.visible = show_sustain_ring


func _sync_sustained_active_from_controller() -> void:
	_sustained_active = false
	if ability == null or not _is_sustained_skill or _tracked_character == null:
		return
	var st: Node = ability.find_sustained_toggle_component()
	if st == null:
		return
	_sustained_active = st.is_active(_tracked_character)


func _on_character_ready(character: Node) -> void:
	if character is Entity:
		_unbind_stamina_listener()
		_tracked_character = character as Entity
		_bind_stamina_listener_for_character()
		_sync_sustained_active_from_controller()


func _bind_stamina_listener_for_character() -> void:
	if _tracked_character == null or not _tracked_character.has_method("get_component"):
		return
	var sc: Node = _tracked_character.get_component(StaminaComponentScript)
	if sc != null and sc.has_signal("stamina_changed") and not sc.stamina_changed.is_connected(_on_tracked_stamina_changed):
		sc.stamina_changed.connect(_on_tracked_stamina_changed)


func _unbind_stamina_listener() -> void:
	if _tracked_character == null or not _tracked_character.has_method("get_component"):
		return
	var sc: Node = _tracked_character.get_component(StaminaComponentScript)
	if sc != null and sc.stamina_changed.is_connected(_on_tracked_stamina_changed):
		sc.stamina_changed.disconnect(_on_tracked_stamina_changed)


func _on_tracked_stamina_changed(_c: float, _m: float) -> void:
	_refresh_energy_cost_visual()


func _on_character_energy_changed(entity: Node, current_energy: float, _max_energy: float) -> void:
	if _tracked_character and entity != _tracked_character:
		return
	_current_energy = maxf(0.0, current_energy)
	_refresh_energy_cost_visual()


func _can_afford_energy() -> bool:
	if ability == null or ability.stats == null or _is_passive_skill:
		return true
	if _is_sustained_skill and _sustained_active:
		return true
	if _is_sustained_skill:
		var min_need: float = 0.0
		if ability.stats.sustained_stamina_drain_per_second > 0.0:
			min_need = float(ability.stats.sustained_stamina_drain_per_second)
			var sc: Node = _tracked_character.get_component(StaminaComponentScript) if _tracked_character else null
			var st_cur: float = sc.get_current_stamina() if sc and sc.has_method("get_current_stamina") else 0.0
			if min_need > 0.0 and st_cur + 0.001 < min_need:
				return false
		elif ability.stats.sustained_energy_drain_per_second > 0.0:
			min_need = float(ability.stats.sustained_energy_drain_per_second)
			if min_need > 0.0 and _current_energy + 0.001 < min_need:
				return false
	var cost: float = maxf(0.0, float(ability.stats.energy_cost))
	if cost <= 0.0:
		return true
	return _current_energy + 0.001 >= cost


func _refresh_energy_cost_visual() -> void:
	if energy_cost_label == null or not energy_cost_label.visible:
		return
	var affordable: bool = _can_afford_energy()
	energy_cost_label.self_modulate = Color.WHITE if affordable else Color(1.0, 0.58, 0.58, 1.0)


func _play_cast_feedback() -> void:
	_animate_scale(_base_scale * 0.95, 0.04)
	if _feedback_tween and _feedback_tween.is_valid():
		_feedback_tween.kill()
	self_modulate = Color(1.0, 1.0, 1.0, 1.0)
	_feedback_tween = create_tween()
	_feedback_tween.tween_property(self, "self_modulate", Color(1.08, 1.05, 0.92, 1.0), 0.05)
	_feedback_tween.tween_property(self, "self_modulate", Color.WHITE, 0.12)


func _play_upgrade_feedback() -> void:
	if upgrade_button:
		upgrade_button.scale = _upgrade_button_base_scale
		var upgrade_tween := create_tween()
		upgrade_tween.set_ease(Tween.EASE_OUT)
		upgrade_tween.set_trans(Tween.TRANS_BACK)
		upgrade_tween.tween_property(upgrade_button, "scale", _upgrade_button_base_scale * 0.86, 0.04)
		upgrade_tween.tween_property(upgrade_button, "scale", _upgrade_button_base_scale * 1.28, 0.1)
		upgrade_tween.tween_property(upgrade_button, "scale", _upgrade_button_base_scale, 0.14)
	if _feedback_tween and _feedback_tween.is_valid():
		_feedback_tween.kill()
	if _scale_tween and _scale_tween.is_valid():
		_scale_tween.kill()
	var pop_tween := create_tween()
	pop_tween.set_ease(Tween.EASE_OUT)
	pop_tween.set_trans(Tween.TRANS_BACK)
	pop_tween.tween_property(self, "scale", _base_scale * 1.05, 0.07)
	if _is_hovering:
		pop_tween.tween_property(self, "scale", _base_scale * 1.04, 0.11)
		_current_scale_target = _base_scale * 1.04
	else:
		pop_tween.tween_property(self, "scale", _base_scale, 0.11)
		_current_scale_target = _base_scale
	_feedback_tween = create_tween()
	_feedback_tween.tween_property(self, "self_modulate", Color(0.80, 1.0, 0.82, 1.0), 0.06)
	_feedback_tween.tween_property(self, "self_modulate", Color(1.0, 1.0, 1.0, 1.0), 0.16)


func _play_blocked_feedback(feedback_color: Color) -> void:
	if _feedback_tween and _feedback_tween.is_valid():
		_feedback_tween.kill()
	_feedback_tween = create_tween()
	_feedback_tween.tween_property(self, "self_modulate", feedback_color, 0.05)
	_feedback_tween.tween_property(self, "self_modulate", Color.WHITE, 0.12)


func _update_tooltip_content() -> void:
	if ability == null or ability.stats == null:
		return
	var title_text: String = ability.stats.ability_name
	if title_text.is_empty():
		title_text = str(ability.name)
	var desc_text: String = ability.stats.description.strip_edges()
	if desc_text.is_empty():
		desc_text = "暂无技能描述"
	var cooldown_text: String = "冷却 %.1fs" % maxf(0.0, float(ability.stats.cooldown))
	var energy_cost: float = maxf(0.0, float(ability.stats.energy_cost))
	var energy_text: String = "消耗 %d" % int(round(energy_cost))
	if _is_passive_skill:
		energy_text = "被动技能"
	elif _is_sustained_skill:
		var parts: Array[String] = []
		var dps2: float = maxf(0.0, float(ability.stats.sustained_energy_drain_per_second))
		var st_dps2: float = maxf(0.0, float(ability.stats.sustained_stamina_drain_per_second))
		var dpa2: float = maxf(0.0, float(ability.stats.sustained_energy_drain_per_basic_attack))
		if energy_cost > 0.0:
			parts.append("开启消耗 %d" % int(round(energy_cost)))
		if st_dps2 > 0.0:
			parts.append("每秒体力 %d" % int(round(st_dps2)))
		elif dps2 > 0.0:
			parts.append("每秒 %d" % int(round(dps2)))
		if dpa2 > 0.0:
			parts.append("每次普攻 %d" % int(round(dpa2)))
		if parts.is_empty():
			energy_text = "无能量消耗"
		else:
			energy_text = parts[0]
			for _ji in range(1, parts.size()):
				energy_text += " / " + parts[_ji]
	if tooltip_title_label:
		tooltip_title_label.text = title_text
	if tooltip_desc_label:
		tooltip_desc_label.text = desc_text
	if tooltip_meta_label:
		tooltip_meta_label.text = "%s    |    %s" % [cooldown_text, energy_text]


func _show_tooltip() -> void:
	if tooltip_panel == null:
		return
	_update_tooltip_content()
	tooltip_panel.scale = Vector2.ONE
	_layout_tooltip_position()
	if _tooltip_tween and _tooltip_tween.is_valid():
		_tooltip_tween.kill()
	tooltip_panel.visible = true
	tooltip_panel.modulate.a = 0.0
	_tooltip_tween = create_tween()
	_tooltip_tween.set_ease(Tween.EASE_OUT)
	_tooltip_tween.set_trans(Tween.TRANS_CUBIC)
	_tooltip_tween.tween_property(tooltip_panel, "modulate:a", 1.0, 0.1)


func _hide_tooltip(immediate: bool = false) -> void:
	if tooltip_panel == null:
		return
	if _tooltip_tween and _tooltip_tween.is_valid():
		_tooltip_tween.kill()
	if immediate:
		tooltip_panel.visible = false
		tooltip_panel.modulate.a = 0.0
		return
	_tooltip_tween = create_tween()
	_tooltip_tween.set_ease(Tween.EASE_OUT)
	_tooltip_tween.set_trans(Tween.TRANS_CUBIC)
	_tooltip_tween.tween_property(tooltip_panel, "modulate:a", 0.0, 0.08)
	_tooltip_tween.tween_callback(_on_tooltip_hide_tween_finished)


func _on_tooltip_hide_tween_finished() -> void:
	if not is_instance_valid(self):
		return
	if tooltip_panel and is_instance_valid(tooltip_panel):
		tooltip_panel.visible = false


func _layout_tooltip_position() -> void:
	if tooltip_panel == null:
		return
	var preferred_size: Vector2 = tooltip_panel.custom_minimum_size
	if preferred_size == Vector2.ZERO:
		preferred_size = Vector2(360.0, 220.0)
	tooltip_panel.size = preferred_size

	var local_target := Vector2(
		(size.x - preferred_size.x) * 0.5,
		-preferred_size.y - TOOLTIP_VERTICAL_GAP
	)
	var target_global: Vector2 = global_position + local_target
	var viewport_rect: Rect2 = get_viewport_rect()
	var min_x: float = TOOLTIP_SCREEN_PADDING
	var max_x: float = viewport_rect.size.x - preferred_size.x - TOOLTIP_SCREEN_PADDING
	target_global.x = clampf(target_global.x, min_x, max_x)

	if target_global.y < TOOLTIP_SCREEN_PADDING:
		target_global.y = global_position.y + size.y + TOOLTIP_VERTICAL_GAP

	tooltip_panel.global_position = target_global


func _setup_tooltip_panel() -> void:
	if tooltip_panel == null:
		return
	tooltip_panel.top_level = true
	tooltip_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tooltip_panel.anchor_left = 0.0
	tooltip_panel.anchor_top = 0.0
	tooltip_panel.anchor_right = 0.0
	tooltip_panel.anchor_bottom = 0.0
	tooltip_panel.visible = false
	tooltip_panel.modulate.a = 0.0
	tooltip_panel.scale = Vector2.ONE


func _prime_tooltip_layout() -> void:
	if tooltip_panel == null:
		return
	var preferred_size: Vector2 = tooltip_panel.custom_minimum_size
	if preferred_size == Vector2.ZERO:
		preferred_size = Vector2(380.0, 210.0)
	tooltip_panel.visible = true
	tooltip_panel.modulate.a = 0.0
	tooltip_panel.scale = Vector2.ONE
	tooltip_panel.size = preferred_size
	tooltip_panel.global_position = Vector2(-4096.0, -4096.0)
	if not is_inside_tree():
		tooltip_panel.visible = false
		return
	await get_tree().process_frame
	if tooltip_panel == null:
		return
	if not is_inside_tree():
		tooltip_panel.visible = false
		return
	tooltip_panel.size = preferred_size
	tooltip_panel.visible = false


func _update_upgrade_attention(delta: float, is_on_cooldown: bool, is_casting: bool) -> void:
	if upgrade_button == null:
		return
	var should_attention: bool = _can_upgrade_now and upgrade_button.visible and not upgrade_button.disabled and not is_on_cooldown and not is_casting
	if not should_attention:
		_upgrade_attention_time = 0.0
		upgrade_button.scale = _upgrade_button_base_scale
		return
	_upgrade_attention_time += delta
	var pulse: float = 0.5 + 0.5 * sin(_upgrade_attention_time * 6.4)
	upgrade_button.scale = _upgrade_button_base_scale * (1.0 + pulse * 0.1)


func _play_upgrade_available_feedback() -> void:
	if upgrade_button == null:
		return
	var appear_tween := create_tween()
	appear_tween.set_ease(Tween.EASE_OUT)
	appear_tween.set_trans(Tween.TRANS_BACK)
	upgrade_button.scale = _upgrade_button_base_scale * 0.82
	appear_tween.tween_property(upgrade_button, "scale", _upgrade_button_base_scale * 1.22, 0.11)
	appear_tween.tween_property(upgrade_button, "scale", _upgrade_button_base_scale, 0.14)


func _apply_locked_visual(locked: bool) -> void:
	if _is_locked_visual_applied == locked:
		return
	_is_locked_visual_applied = locked
	var tint: Color = Color(0.45, 0.45, 0.45, 1.0) if locked else Color.WHITE
	if icon:
		icon.self_modulate = tint
	if progress_bar:
		progress_bar.self_modulate = tint
	if cooldownlabel:
		cooldownlabel.self_modulate = tint
	if keybind_label:
		keybind_label.self_modulate = tint
	if level_dots_label:
		level_dots_label.self_modulate = tint
	if energy_cost_label:
		energy_cost_label.self_modulate = tint if locked else Color.WHITE
