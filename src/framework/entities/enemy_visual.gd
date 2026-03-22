extends EntityVisual

## 敌人表现中介 (Enemy Visual Bridge)

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
## 状态机名 -> 动画名 的可配置映射，用于复用一套表现脚本兼容不同怪物。
@export var state_animation_overrides: Dictionary = {
	"move": "walk",
	"chase": "walk",
	"run": "walk"
}
## 可选：死亡时播放的一次性特效场景（方式1：表现层节点特效）
@export var death_vfx_scene: PackedScene
@export var death_vfx_offset: Vector2 = Vector2.ZERO
@export var death_sound: AudioConfig = preload("res://resources/audio/configs/enemy_death_common.tres")

## 驱动怪物基础行走/待机表现。
func _process(_delta: float) -> void:
	if not entity or entity.is_dead:
		return
	
	_handle_movement_visuals()

## 根据速度与朝向刷新动画和左右翻转。
func _handle_movement_visuals() -> void:
	if _is_high_priority_playing or not sprite or not sprite.sprite_frames:
		return

	if entity.velocity.length() > 0.1:
		_play_first_available(["walk", "run", "idle"])
	else:
		_play_first_available(["idle", "walk", "run"])

	var facing_x: float = entity.facing_direction.x
	if abs(entity.velocity.x) > 0.1:
		facing_x = entity.velocity.x

	if abs(facing_x) > 0.1:
		scale.x = -1.0 if facing_x < 0.0 else 1.0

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
		sprite.play(mapped_anim)
		return
	if sprite.sprite_frames.has_animation(anim_name):
		sprite.play(anim_name)
		return

	# 统一降级策略：缺帧资源时按语义回退，避免为特殊怪单独写 visual 脚本。
	if anim_name == "move" or anim_name == "chase" or anim_name == "run":
		_play_first_available(["walk", "run", "idle"])
		return
	if anim_name == "die":
		_play_first_available(["die", "idle"])
		return
	_play_first_available(["idle", "walk", "run", "die"])


func _play_first_available(candidates: Array[String]) -> void:
	if not sprite or not sprite.sprite_frames:
		return
	for anim: String in candidates:
		if sprite.sprite_frames.has_animation(anim):
			sprite.play(anim)
			return


func _on_died(entity_node: Node) -> void:
	super._on_died(entity_node)
	if death_sound:
		AudioController.play_sfx(death_sound, global_position)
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
