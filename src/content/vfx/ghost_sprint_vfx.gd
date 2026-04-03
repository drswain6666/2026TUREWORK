extends Node2D

const _GHOST_FADE_SCRIPT: GDScript = preload("res://src/content/vfx/ghost_fade_sprite.gd")

## 类 MOBA「开大」式残影：按间隔复制宿主 [AnimatedSprite2D] 当前帧到世界坐标并渐隐（思路对齐 [TrailEffect]）。
## 渐隐由 [code]ghost_fade_sprite.gd[/code] 在各自 [method Node._process] 内手搓插值（不用 [Tween]），避免 Buff/VFX 节点被移除后残影无人驱动而永久滞留。

@export_group("触发")
## 低于该速度（像素/秒）不产生残影。
@export var min_move_speed: float = 40.0
## 用于插值间隔；速度达到该值时采样最密。
@export var max_speed_for_interval: float = 520.0
## 速度最低时的采样间隔（秒），越大越稀疏。
@export var ghost_interval_at_slow: float = 0.09
## 速度达到上限时的采样间隔（秒），越小越密。
@export var ghost_interval_at_fast: float = 0.045

@export_group("外观")
## 残影着色（含初始 Alpha）；渐隐时 Alpha 过渡到 0。
@export var ghost_modulate: Color = Color(0.58, 0.52, 0.95, 0.52)
@export var ghost_lifetime: float = 0.32
## 相对精灵当前全局缩放的倍率（1 = 与本体等大）。
@export var ghost_scale_multiplier: float = 1.0
## 渐隐结束时相对开始时的缩放倍率（略小于 1 更有「消散」感）。
@export var ghost_scale_end_ratio: float = 1.0
@export var pixel_art_texture_filter: bool = true

@export_group("排序")
## 相对宿主 [CanvasItem.z_index] 的增量；保持为负才能让残影画在怪物背后（原先挂根节点 + 绝对 z≈100+y 会盖住 z_index=0 的实体）。
@export var ghost_z_index_delta: int = -24
## 是否与宿主同步 [member CanvasItem.z_as_relative]，便于与同父节点下的单位一起参与层级比较。
@export var match_host_z_as_relative: bool = true

@export_group("限流")
@export var max_simultaneous_ghosts: int = 22

var _sample_timer: float = 0.0
var _active_ghosts: int = 0


func _ready() -> void:
	set_process(true)


func _process(delta: float) -> void:
	var host: Node2D = get_parent() as Node2D
	if host == null or not is_instance_valid(host):
		return

	var speed: float = _read_velocity(host).length()
	var speed_ratio: float = clampf(
		(speed - min_move_speed) / maxf(max_speed_for_interval - min_move_speed, 1.0),
		0.0,
		1.0
	)

	_sample_timer -= delta
	if speed >= min_move_speed and _sample_timer <= 0.0:
		_sample_timer = lerpf(ghost_interval_at_slow, ghost_interval_at_fast, speed_ratio)
		# 延到帧末采样：避免早于 [AnimatedSprite2D] / [EnemyVisual] 本帧更新，残影停在上一帧的朝向或动作；
		# Buff REFRESH 重新挂载后也能与当前父节点一致（不依赖缓存的宿主引用）。
		call_deferred("_deferred_spawn_sprite_ghost")


func _deferred_spawn_sprite_ghost() -> void:
	var host: Node2D = get_parent() as Node2D
	if host == null or not is_instance_valid(host):
		return
	if _read_velocity(host).length() < min_move_speed:
		return
	if _active_ghosts >= max_simultaneous_ghosts:
		return

	var sprite: AnimatedSprite2D = _resolve_animated_sprite(host)
	if sprite == null or sprite.sprite_frames == null:
		return
	if not sprite.sprite_frames.has_animation(sprite.animation):
		return

	var tex: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if tex == null:
		return

	var ghost: Sprite2D = _GHOST_FADE_SCRIPT.new() as Sprite2D
	ghost.texture = tex
	ghost.flip_h = sprite.flip_h
	ghost.centered = sprite.centered
	ghost.offset = sprite.offset
	if pixel_art_texture_filter:
		ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	else:
		ghost.texture_filter = sprite.texture_filter

	ghost.modulate = ghost_modulate
	if match_host_z_as_relative:
		ghost.z_as_relative = host.z_as_relative
	else:
		ghost.z_as_relative = false
	ghost.z_index = host.z_index + ghost_z_index_delta

	var parent_node: Node = host.get_parent()
	if parent_node == null:
		parent_node = get_tree().root
	parent_node.add_child(ghost)
	# 入树后再写全局变换。敌人左右朝向在 [EnemyVisual] 里用 Visual.scale.x = ±1 实现，已含在 sprite.global_transform 里。
	# 切勿再写 [member CanvasItem.global_scale]：其 setter 会按「无镜像」重算，常把负 scale.x 弄丢，导致朝左残影异常。
	var xf: Transform2D = sprite.global_transform
	if absf(ghost_scale_multiplier - 1.0) > 0.0001:
		xf.x *= ghost_scale_multiplier
		xf.y *= ghost_scale_multiplier
	ghost.global_transform = xf

	ghost.begin_fade(ghost_lifetime, ghost_scale_end_ratio)
	ghost.fade_finished.connect(_on_ghost_fade_finished, CONNECT_ONE_SHOT)
	_active_ghosts += 1


func _on_ghost_fade_finished() -> void:
	_active_ghosts = maxi(_active_ghosts - 1, 0)


func _resolve_animated_sprite(host: Node2D) -> AnimatedSprite2D:
	if host is Entity:
		var visual: EntityVisual = (host as Entity).get_visual()
		if visual:
			return visual.get_sprite_node()
	return null


func _read_velocity(node: Node2D) -> Vector2:
	if node is CharacterBody2D:
		return (node as CharacterBody2D).velocity
	var v: Variant = node.get("velocity")
	if v is Vector2:
		return v
	return Vector2.ZERO
