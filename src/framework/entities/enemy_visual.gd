extends EntityVisual

## 敌人表现中介 (Enemy Visual Bridge)

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
## 状态机名 -> 动画名 的可配置映射，用于复用一套表现脚本兼容不同怪物。
@export var state_animation_overrides: Dictionary = {
	"move": "walk",
	"chase": "walk",
	"run": "walk",
	"knockback": "idle",
}
## 可选：死亡时播放的一次性特效场景（方式1：表现层节点特效）
@export var death_vfx_scene: PackedScene
@export var death_vfx_offset: Vector2 = Vector2.ZERO
@export var death_sound: AudioConfig = preload("res://resources/audio/configs/enemy_death_common.tres")

## 位移表现去抖：Tank 低速环绕时常出现瞬时 0 速帧或短暂 idle/chase 抖动，若立即切 idle 会反复重播 walk 首帧。
const _LOCOMOTION_VISUAL_IDLE_SETTLE_SECONDS: float = 0.12
## 左右翻转滞回：贴墙滑移时 raw velocity.x 常在 0 两侧抖，直接用来翻 scale 会高频摇头
const _FLIP_HYSTERESIS: float = 0.35
const _LOCOMOTION_STATES: PackedStringArray = ["idle", "move", "chase", "run", "knockback"]
const _CHASE_FAMILY_STATES: PackedStringArray = ["move", "chase", "run"]
## [method Entity.play_anim] 非高优先级请求：位移表现由 [_handle_movement_visuals] 驱动，此处拦截以免反复 [method AnimatedSprite2D.play] 重置 walk 首帧。
const _LOCOMOTION_ANIM_REQUEST_BLOCKLIST: PackedStringArray = [
	"idle", "move", "chase", "run", "knockback", "walk",
]
var _sprite_flip_x: float = 1.0
var _locomotion_idle_settle_elapsed: float = 0.0

func _ready() -> void:
	super._ready()
	if abs(scale.x) > 0.001:
		_sprite_flip_x = signf(scale.x)

## 驱动怪物基础行走/待机表现。
func _process(delta: float) -> void:
	if not entity or entity.is_dead:
		return
	
	_handle_movement_visuals(delta)


## 敌人移动态（idle/chase/knockback）由 [method _handle_movement_visuals] 连续驱动，避免受击切态时重复重置 walk 首帧。
func _on_fsm_state_changed(new_state: String, old_state: String) -> void:
	try_arm_weapon_post_attack_hold(old_state, new_state)
	if _is_high_priority_playing:
		return
	var state_key: String = new_state.to_lower()
	if _LOCOMOTION_STATES.has(state_key):
		return
	_play_visual_animation(state_key)


func _on_animation_requested(anim_name: String, is_high_priority: bool) -> void:
	if not is_high_priority:
		var key: String = anim_name.to_lower()
		if _LOCOMOTION_ANIM_REQUEST_BLOCKLIST.has(key):
			return
	super._on_animation_requested(anim_name, is_high_priority)

func _is_fsm_knockback_state() -> bool:
	var fsm: FiniteStateMachine = entity.get_component(FiniteStateMachine) as FiniteStateMachine
	if fsm == null or fsm.current_state == null:
		return false
	return String(fsm.current_state.name).to_lower() == "knockback"


func _get_fsm_state_key() -> String:
	var fsm: FiniteStateMachine = entity.get_component(FiniteStateMachine) as FiniteStateMachine
	if fsm == null or fsm.current_state == null:
		return ""
	return String(fsm.current_state.name).to_lower()


## 根据速度与朝向刷新动画和左右翻转。
func _handle_movement_visuals(delta: float) -> void:
	if not sprite or not sprite.sprite_frames:
		return

	# 普攻/受击等高优先级片段仍须每帧对齐左右翻转，否则会在「physics 里已改 facing、_process 整段不翻」时整刀砍反方向
	if _is_high_priority_playing:
		_apply_sprite_horizontal_flip(true)
		return

	var in_kb_cc: bool = entity.knockback_velocity.length() > CCComponent.KNOCKBACK_ACTIVE_THRESHOLD
	## has_cc 仅看 knockback_velocity 阈值，与 FSM「knockback」可能不同步（如撞墙当帧清空击退、_process 早于物理帧），仍会误切 walk，故 FSM 为准一并拦截。
	if in_kb_cc or _is_fsm_knockback_state():
		_play_visual_animation("knockback")
		_locomotion_idle_settle_elapsed = 0.0
		_apply_sprite_horizontal_flip(false)
		return

	var state_key: String = _get_fsm_state_key()
	var moving_for_visual: bool = entity.is_moving_for_visual() if entity.has_method("is_moving_for_visual") else entity.velocity.length() > Entity.VISUAL_MOVE_SPEED_THRESHOLD
	var prefers_walk_now: bool = moving_for_visual or _CHASE_FAMILY_STATES.has(state_key)
	if prefers_walk_now:
		_locomotion_idle_settle_elapsed = 0.0
		_play_first_available(["walk", "run", "idle"])
	else:
		_locomotion_idle_settle_elapsed += delta
		if _locomotion_idle_settle_elapsed < _LOCOMOTION_VISUAL_IDLE_SETTLE_SECONDS and sprite.animation == &"walk":
			_apply_sprite_horizontal_flip(false)
			return
		_play_first_available(["idle", "walk", "run"])

	# 翻转：行走/待机用滞回，减轻贴墙滑移时摇头
	_apply_sprite_horizontal_flip(false)


func _apply_sprite_horizontal_flip(snap: bool) -> void:
	var hint_x: float = entity.facing_direction.x
	if snap:
		if absf(hint_x) > 0.001:
			_sprite_flip_x = signf(hint_x)
	else:
		if hint_x > _FLIP_HYSTERESIS:
			_sprite_flip_x = 1.0
		elif hint_x < -_FLIP_HYSTERESIS:
			_sprite_flip_x = -1.0
	scale.x = _sprite_flip_x

## 覆盖基类方法：怪物被选中时使用红色描边
func set_highlight(active: bool) -> void:
	if sprite and sprite.material:
		if active:
			# 设置为红色描边 (R=1.0, G=0.0, B=0.0)
			sprite.material.set_shader_parameter("outline_color", Color(1.0, 0.0, 0.0, 1.0))
		sprite.material.set_shader_parameter("is_highlighted", active)

## 视觉动画映射：状态机名 -> 怪物动画名。
func _play_visual_animation(anim_name: String) -> void:
	if not sprite or not sprite.sprite_frames:
		return

	var mapped_anim: String = str(state_animation_overrides.get(anim_name, ""))
	if mapped_anim != "" and sprite.sprite_frames.has_animation(mapped_anim):
		_play_sprite_animation_if_needed(mapped_anim)
		_release_high_priority_if_current_anim_loops()
		return
	if sprite.sprite_frames.has_animation(anim_name):
		_play_sprite_animation_if_needed(anim_name)
		_release_high_priority_if_current_anim_loops()
		return

	# 统一降级策略：缺帧资源时按语义回退，避免为特殊怪单独写 visual 脚本。
	if anim_name == "move" or anim_name == "chase" or anim_name == "run":
		_play_first_available(["walk", "run", "idle"])
		_release_high_priority_if_current_anim_loops()
		return
	if anim_name == "die":
		_play_first_available(["die", "idle"])
		_release_high_priority_if_current_anim_loops()
		return
	_play_first_available(["idle", "walk", "run", "die"])
	_release_high_priority_if_current_anim_loops()


## 技能等高优先级施法请求了不存在的动画名（如 cast）时会降级到 walk/idle 等循环动画；
## 循环动画不会触发 [signal AnimatedSprite2D.animation_finished]，[member Entity.is_acting] 无法清除，
## [MoverComponent] 会永久禁止加速 → 表现为不追击。此处若当前实为循环片段则立即结束动作锁。
func _release_high_priority_if_current_anim_loops() -> void:
	if not _is_high_priority_playing:
		return
	if sprite == null or sprite.sprite_frames == null:
		return
	var current: StringName = sprite.animation
	if String(current).is_empty():
		return
	if not sprite.sprite_frames.get_animation_loop(current):
		return
	_is_high_priority_playing = false
	if entity:
		entity.on_action_finished()


func _play_first_available(candidates: Array[String]) -> void:
	if not sprite or not sprite.sprite_frames:
		return
	for anim: String in candidates:
		if sprite.sprite_frames.has_animation(anim):
			_play_sprite_animation_if_needed(anim)
			return


func _play_sprite_animation_if_needed(anim_name: String) -> void:
	if not sprite or not sprite.sprite_frames:
		return
	if anim_name.is_empty():
		return
	var want: StringName = StringName(anim_name)
	if sprite.animation == want:
		if not sprite.is_playing():
			sprite.play()
		return
	sprite.play(anim_name)


func _on_died(entity_node: Node) -> void:
	super._on_died(entity_node)
	if death_sound:
		AudioEventBus.emit_request_play_sfx_sound(death_sound, global_position)
	_play_death_vfx_once()


func _play_death_vfx_once() -> void:
	if death_vfx_scene == null:
		return
	var vfx_node: Node = death_vfx_scene.instantiate()
	if vfx_node == null:
		return
	var scene_root: Node = get_tree().current_scene
	if scene_root == null:
		scene_root = get_tree().root
	if scene_root == null:
		return
	scene_root.add_child(vfx_node)
	if vfx_node is Node2D:
		var vfx_2d := vfx_node as Node2D
		vfx_2d.global_position = global_position + death_vfx_offset
	if vfx_node.has_method("restart"):
		vfx_node.call("restart")
		return
	# 兼容无自销毁能力的通用特效场景（WeakRef 避免捕获已释放节点）
	var vfx_wr: WeakRef = weakref(vfx_node)
	get_tree().create_timer(1.5).timeout.connect(_queue_free_death_vfx.bind(vfx_wr), CONNECT_ONE_SHOT)


func _queue_free_death_vfx(wr: WeakRef) -> void:
	var n: Variant = wr.get_ref()
	if n is Node and is_instance_valid(n):
		(n as Node).queue_free()
