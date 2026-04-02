extends Node2D

## 类 MOBA「开大」式残影：按间隔复制宿主 [AnimatedSprite2D] 当前帧到世界坐标并渐隐（思路对齐 [TrailEffect]）。
## 渐隐不用 [Tween]：Godot 4.x 在部分版本里，由 Tween/Timer 等从引擎侧回调进 GDScript 时可能触发 VM「Stack underflow」（见 godot#59997 等），故在 [method _process] 内手搓插值。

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

var _host: Node2D
var _sample_timer: float = 0.0
var _active_ghosts: int = 0
## 每条：node、已用时间、总时长、起始/结束 modulate 与 global_scale。
var _ghost_fade_entries: Array[Dictionary] = []


func _ready() -> void:
	var p: Node = get_parent()
	if p is Node2D:
		_host = p as Node2D
	set_process(true)


func _process(delta: float) -> void:
	if _host == null or not is_instance_valid(_host):
		return

	var speed: float = _read_velocity(_host).length()
	var speed_ratio: float = clampf(
		(speed - min_move_speed) / maxf(max_speed_for_interval - min_move_speed, 1.0),
		0.0,
		1.0
	)

	_sample_timer -= delta
	if speed >= min_move_speed and _sample_timer <= 0.0:
		_sample_timer = lerpf(ghost_interval_at_slow, ghost_interval_at_fast, speed_ratio)
		_spawn_sprite_ghost()

	_advance_ghost_fades(delta)


func _spawn_sprite_ghost() -> void:
	if _active_ghosts >= max_simultaneous_ghosts:
		return

	var sprite: AnimatedSprite2D = _resolve_animated_sprite()
	if sprite == null or sprite.sprite_frames == null:
		return
	if not sprite.sprite_frames.has_animation(sprite.animation):
		return

	var tex: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if tex == null:
		return

	var ghost := Sprite2D.new()
	ghost.texture = tex
	ghost.flip_h = sprite.flip_h
	ghost.centered = sprite.centered
	ghost.offset = sprite.offset
	if pixel_art_texture_filter:
		ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	else:
		ghost.texture_filter = sprite.texture_filter

	ghost.global_position = sprite.global_position
	ghost.global_rotation = sprite.global_rotation
	var gs: Vector2 = sprite.global_scale * ghost_scale_multiplier
	ghost.global_scale = gs

	ghost.modulate = ghost_modulate
	if match_host_z_as_relative:
		ghost.z_as_relative = _host.z_as_relative
	else:
		ghost.z_as_relative = false
	ghost.z_index = _host.z_index + ghost_z_index_delta

	var parent_node: Node = _host.get_parent()
	if parent_node == null:
		parent_node = get_tree().root
	parent_node.add_child(ghost)

	_active_ghosts += 1
	var end_mod: Color = ghost_modulate
	end_mod.a = 0.0
	var end_scale: Vector2 = gs * ghost_scale_end_ratio
	var life: float = maxf(ghost_lifetime, 0.001)
	_ghost_fade_entries.append(
		{
			"node": ghost,
			"elapsed": 0.0,
			"life": life,
			"start_mod": ghost.modulate,
			"end_mod": end_mod,
			"start_scale": gs,
			"end_scale": end_scale,
		}
	)


func _advance_ghost_fades(delta: float) -> void:
	var i: int = 0
	while i < _ghost_fade_entries.size():
		var e: Dictionary = _ghost_fade_entries[i]
		var sp: Sprite2D = e.get("node") as Sprite2D
		if sp == null or not is_instance_valid(sp):
			_ghost_fade_entries.remove_at(i)
			_active_ghosts = maxi(_active_ghosts - 1, 0)
			continue
		var life: float = float(e["life"])
		e["elapsed"] = float(e["elapsed"]) + delta
		var t: float = clampf(float(e["elapsed"]) / life, 0.0, 1.0)
		var sm: Color = e["start_mod"] as Color
		var em: Color = e["end_mod"] as Color
		var ss: Vector2 = e["start_scale"] as Vector2
		var es: Vector2 = e["end_scale"] as Vector2
		sp.modulate = sm.lerp(em, t)
		sp.global_scale = ss.lerp(es, t)
		if t >= 1.0:
			sp.queue_free()
			_ghost_fade_entries.remove_at(i)
			_active_ghosts = maxi(_active_ghosts - 1, 0)
			continue
		i += 1


func _resolve_animated_sprite() -> AnimatedSprite2D:
	if _host is Entity:
		var visual: EntityVisual = (_host as Entity).get_visual()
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
