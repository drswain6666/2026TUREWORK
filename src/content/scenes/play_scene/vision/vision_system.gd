@tool
class_name VisionSystem
extends Node2D

signal snapshot_updated(snapshot)
signal enemy_visibility_changed(entity: Node, enemy_visible: bool)

@export_group("视野逻辑")
## 玩家视野半径（像素），同时影响怪物可见性判定范围。
@export var 视野半径: float = 256.0
## 视野边界射线采样数量。越高边界越平滑，但开销更大。
@export_range(32, 1024, 1) var 射线采样数量: int = 256
## 用于射线遮挡判定的 2D 物理层掩码（需要和阻挡体层一致）。
@export_flags_2d_physics var 遮挡层掩码: int = 1

@export_group("光照表现")
## 全局环境暗色。数值越暗，夜晚感越强。
@export var 环境暗色: Color = Color(0.18, 0.18, 0.18, 1.0)
## 玩家点光源颜色，建议使用偏暖色。
@export var 光源颜色: Color = Color(1.0, 0.97, 0.92, 1.0)
## 玩家点光源强度。越高可视区域越亮。
@export var 光源强度: float = 1.35
## 光源纹理尺寸。越大边缘越细腻，但更耗性能。
@export var 光源纹理尺寸: int = 512
## 光源边缘柔和度。越大边缘越软；同时会提升遮挡阴影边缘的柔和度。
@export var 光源边缘柔和度: float = 1.8
## 是否启用阴影投射（需场景有 Occluder 才可见效果）。
@export var 启用阴影: bool = true

@export_group("编辑器预览")
## 在编辑器中显示光照预览（不运行战斗逻辑）。
@export var 启用编辑器预览: bool = true
## 编辑器预览光源位置（世界坐标）。
@export var 编辑器预览位置: Vector2 = Vector2.ZERO

var _viewer: Node2D = null
const VisionSnapshotScript = preload("res://src/content/scenes/play_scene/vision/vision_snapshot.gd")

var _snapshot: RefCounted = VisionSnapshotScript.new()
var _visibility_cache: Dictionary = {}
var _dimmer: CanvasModulate = null
var _vision_light: PointLight2D = null
var _cached_light_texture: Texture2D = null
var _cached_texture_size: int = 0
var _cached_edge_softness: float = -1.0


func _ready() -> void:
	set_physics_process(true)
	z_as_relative = false
	z_index = 500
	_setup_visual_nodes()


func set_viewer(viewer: Node2D) -> void:
	_viewer = viewer


func get_snapshot() -> RefCounted:
	return _snapshot


func is_entity_visible(entity: Node2D) -> bool:
	if entity == null or not is_instance_valid(entity):
		return false
	var id: int = entity.get_instance_id()
	if _visibility_cache.has(id):
		return bool(_visibility_cache[id])
	return _is_point_visible(entity.global_position)


func is_point_visible(world_point: Vector2) -> bool:
	return _is_point_visible(world_point)


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		_update_editor_preview()
		return
	if _viewer == null or not is_instance_valid(_viewer):
		_clear_runtime_state()
		return
	var origin: Vector2 = _viewer.global_position
	var polygon_world: PackedVector2Array = _build_visibility_polygon(origin)
	_snapshot.origin = origin
	_snapshot.radius = 视野半径
	_snapshot.polygon = polygon_world
	_update_light_visual(origin)
	_refresh_enemy_visibility(polygon_world, origin)
	snapshot_updated.emit(_snapshot)


func _setup_visual_nodes() -> void:
	_dimmer = get_node_or_null("VisionDimmer") as CanvasModulate
	if _dimmer == null:
		_dimmer = CanvasModulate.new()
		_dimmer.name = "VisionDimmer"
		add_child(_dimmer)
	_dimmer.color = 环境暗色

	_vision_light = get_node_or_null("PlayerVisionLight") as PointLight2D
	if _vision_light == null:
		_vision_light = PointLight2D.new()
		_vision_light.name = "PlayerVisionLight"
		add_child(_vision_light)
	_vision_light.enabled = true
	_vision_light.shadow_enabled = 启用阴影
	_vision_light.energy = 光源强度
	_vision_light.color = 光源颜色
	_apply_shadow_softness()
	var tex_size: int = maxi(光源纹理尺寸, 64)
	_vision_light.texture = _get_or_build_light_texture(tex_size)
	_vision_light.texture_scale = _calc_light_texture_scale(视野半径, tex_size)
	_vision_light.visible = false


func _clear_runtime_state() -> void:
	if _vision_light != null:
		_vision_light.visible = false
	for key: Variant in _visibility_cache.keys():
		var entity: Node = CombatEntityRegistry.get_entity(int(key))
		if entity != null and is_instance_valid(entity):
			_set_enemy_visible(entity, true)
	_visibility_cache.clear()
	_snapshot.visible_enemy_ids = PackedInt64Array()


func _update_editor_preview() -> void:
	if _dimmer == null or _vision_light == null:
		return
	_dimmer.color = 环境暗色
	if not 启用编辑器预览:
		_vision_light.visible = false
		return
	_vision_light.visible = true
	_update_light_visual(编辑器预览位置)


func _build_visibility_polygon(origin: Vector2) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	var count: int = maxi(射线采样数量, 8)
	var step: float = TAU / float(count)
	var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	if space_state == null:
		return points

	for i in count:
		var angle: float = step * float(i)
		var target: Vector2 = origin + Vector2.RIGHT.rotated(angle) * 视野半径
		var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(origin, target, 遮挡层掩码)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		if is_instance_valid(_viewer):
			q.exclude = [_viewer.get_rid()]
		var hit: Dictionary = space_state.intersect_ray(q)
		if hit.is_empty():
			points.append(target)
		else:
			points.append(hit.get("position", target))
	return points


func _update_light_visual(origin: Vector2) -> void:
	if _vision_light == null:
		return
	_vision_light.visible = true
	_vision_light.global_position = origin
	_vision_light.color = 光源颜色
	_vision_light.energy = 光源强度
	_vision_light.shadow_enabled = 启用阴影
	_apply_shadow_softness()
	var tex_size: int = maxi(光源纹理尺寸, 64)
	_vision_light.texture = _get_or_build_light_texture(tex_size)
	_vision_light.texture_scale = _calc_light_texture_scale(视野半径, tex_size)


func _refresh_enemy_visibility(polygon_world: PackedVector2Array, origin: Vector2) -> void:
	var visible_ids: Array[int] = []
	var next_cache: Dictionary = {}
	for node: Node in get_tree().get_nodes_in_group("enemy"):
		var enemy: Node2D = node as Node2D
		if enemy == null or not is_instance_valid(enemy):
			continue
		if _enemy_opt_out_visibility(enemy):
			next_cache[enemy.get_instance_id()] = true
			continue
		var enemy_visible: bool = _is_enemy_visible_by_polygon(enemy, polygon_world, origin)
		next_cache[enemy.get_instance_id()] = enemy_visible
		if enemy_visible:
			visible_ids.append(enemy.get_instance_id())
		var prev_visible: bool = bool(_visibility_cache.get(enemy.get_instance_id(), true))
		if prev_visible != enemy_visible:
			_set_enemy_visible(enemy, enemy_visible)
			enemy_visibility_changed.emit(enemy, enemy_visible)
			if not enemy_visible:
				_try_clear_selected_enemy(enemy)

	_visibility_cache = next_cache
	var packed_ids: PackedInt64Array = PackedInt64Array()
	packed_ids.resize(visible_ids.size())
	for i in visible_ids.size():
		packed_ids[i] = visible_ids[i]
	_snapshot.visible_enemy_ids = packed_ids


func _is_enemy_visible_by_polygon(enemy: Node2D, polygon_world: PackedVector2Array, origin: Vector2) -> bool:
	var sample_pos: Vector2 = enemy.global_position
	if enemy is Entity:
		sample_pos = (enemy as Entity).get_physics_position()
	if origin.distance_squared_to(sample_pos) > 视野半径 * 视野半径:
		return false
	if polygon_world.is_empty():
		return false
	return Geometry2D.is_point_in_polygon(sample_pos, polygon_world)


func _is_point_visible(world_point: Vector2) -> bool:
	if _viewer == null or not is_instance_valid(_viewer):
		return true
	if _snapshot.polygon.is_empty():
		return false
	var origin: Vector2 = _snapshot.origin
	if origin.distance_squared_to(world_point) > _snapshot.radius * _snapshot.radius:
		return false
	return Geometry2D.is_point_in_polygon(world_point, _snapshot.polygon)


func _set_enemy_visible(entity: Node, enemy_visible: bool) -> void:
	if entity == null or not is_instance_valid(entity):
		return
	if entity is CanvasItem:
		(entity as CanvasItem).visible = enemy_visible
		return
	if "visible" in entity:
		entity.visible = enemy_visible


func _try_clear_selected_enemy(enemy: Node) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	var current_character: Node = get_tree().get_first_node_in_group("character")
	if current_character == null:
		return
	CombatEventBus.emit_entity_deselected()
	var hidden_id: int = enemy.get_instance_id()
	if current_character.has_method("get_combat_actor_state"):
		var state: CombatActorState = current_character.get_combat_actor_state() as CombatActorState
		if state != null and state.target_id == hidden_id:
			CombatInputGateway.submit_intent(
				CombatIntent.stop(current_character.get_instance_id(), CombatIntent.Source.SYSTEM)
			)
			return
	if current_character.has_method("get_instance_id"):
		CombatInputGateway.submit_intent(
			CombatIntent.stop(current_character.get_instance_id(), CombatIntent.Source.SYSTEM)
		)


func _enemy_opt_out_visibility(enemy: Node) -> bool:
	if enemy == null:
		return false
	if "affected_by_player_vision" in enemy:
		return not bool(enemy.affected_by_player_vision)
	if enemy.has_method("is_affected_by_player_vision"):
		return not bool(enemy.call("is_affected_by_player_vision"))
	return false


func _calc_light_texture_scale(radius: float, texture_size_px: int) -> float:
	var half_tex: float = float(texture_size_px) * 0.5
	if half_tex <= 0.0:
		return 1.0
	return maxf(radius / half_tex, 0.01)


func _get_or_build_light_texture(size_px: int) -> Texture2D:
	var softness: float = maxf(光源边缘柔和度, 0.01)
	if (
		_cached_light_texture != null
		and _cached_texture_size == size_px
		and is_equal_approx(_cached_edge_softness, softness)
	):
		return _cached_light_texture
	_cached_light_texture = _create_radial_light_texture(size_px)
	_cached_texture_size = size_px
	_cached_edge_softness = softness
	return _cached_light_texture


func _apply_shadow_softness() -> void:
	if _vision_light == null:
		return
	if not 启用阴影:
		_vision_light.set("shadow_filter", 0)
		_vision_light.set("shadow_filter_smooth", 0.0)
		return
	var softness: float = maxf(光源边缘柔和度, 0.01)
	var filter_mode: int = 0
	if softness >= 1.6:
		filter_mode = 2
	elif softness >= 1.1:
		filter_mode = 1
	_vision_light.set("shadow_filter", filter_mode)
	var smooth_amount: float = clamp((softness - 1.0) * 0.85, 0.0, 2.0)
	_vision_light.set("shadow_filter_smooth", smooth_amount)


func _create_radial_light_texture(size_px: int) -> Texture2D:
	var image: Image = Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var center: float = float(size_px) * 0.5
	var radius: float = maxf(center - 1.0, 1.0)
	var inv_radius: float = 1.0 / radius
	for y in size_px:
		for x in size_px:
			var dx: float = (float(x) + 0.5) - center
			var dy: float = (float(y) + 0.5) - center
			var d: float = sqrt(dx * dx + dy * dy) * inv_radius
			var edge_t: float = clamp(d, 0.0, 1.0)
			var alpha: float = pow(1.0 - edge_t, maxf(光源边缘柔和度, 0.01))
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	return ImageTexture.create_from_image(image)
