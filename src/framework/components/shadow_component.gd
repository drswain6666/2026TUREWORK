@tool
## 像素阴影组件 (Shadow Component)
##
## 自动根据父级或指定实体的物理碰撞盒生成像素风格的阴影。
## [br]挂载方式：作为 [Entity] 或其他物体的子节点即可。
## [br]@tool：在编辑器中也会执行生成逻辑，便于对齐碰撞体与阴影。
class_name ShadowComponent
extends Node2D

@export_group("设置")
## 是否启用阴影
@export var enabled: bool = true:
	set(v):
		enabled = v
		if is_inside_tree():
			set_process(enabled)
			if enabled and _shadow_sprite == null:
				_request_shadow_rebuild()
			else:
				_update_visibility()

## 阴影不透明度
@export_range(0, 1) var shadow_opacity: float = 0.4:
	set(v):
		shadow_opacity = v
		_refresh()

## 阴影宽度倍率 (相对于物理碰撞盒宽度的比例)
@export var shadow_width_ratio: float = 1.2:
	set(v):
		shadow_width_ratio = v
		_refresh()

## 浮空高度 (模拟飞行单位，值越大阴影越小越淡；**会写入场景**，请用本项调节而非拖动子节点 ShadowSprite)。
@export var height_offset: float = 0.0:
	set(v):
		height_offset = v
		_refresh()

## 在自动对齐基础上的额外偏移（本组件局部坐标，**会保存**；用于把影子再挪远/挪近）。
@export var extra_shadow_offset: Vector2 = Vector2.ZERO:
	set(v):
		extra_shadow_offset = v
		_refresh()

## 手动指定物理形状 (可选，如果不指定则自动寻找)
@export var target_shape: CollisionShape2D

@export_group("与图标脚底对齐")
## 为 true 时：影子落点的 **Y** 与 [Sprite2D] 贴图底部对齐，**X** 仍用拾取碰撞底部中心。拾取 [Area2D] 常比像素图标大很多，否则影子会落到很远的「地面」上，看起来像悬空。
@export var align_feet_to_sprite: bool = false
@export_node_path("Sprite2D") var feet_reference_sprite: NodePath = ^"../Sprite2D"

var _shadow_sprite: Sprite2D
var _setup_shadow_queued: bool = false
var _tracked_shape: CollisionShape2D = null

func _ready() -> void:
	set_process(enabled)
	if not enabled: return
	# 延时执行，确保父节点的物理形状已初始化
	_request_shadow_rebuild()


func _process(_delta: float) -> void:
	if not enabled:
		return
	if _shadow_sprite == null or not is_instance_valid(_shadow_sprite):
		return
	_update_shadow_position()


func _request_shadow_rebuild() -> void:
	if _setup_shadow_queued:
		return
	_setup_shadow_queued = true
	call_deferred("_setup_shadow_deferred")

func _update_visibility() -> void:
	if _shadow_sprite:
		_shadow_sprite.visible = enabled

## 供外部在父节点缩放/位姿稳定后强制重建阴影（例如 [DroppedItemEntity] 抛物落地后），使与编辑器子场景预览一致。
func refresh_shadow() -> void:
	if not enabled:
		return
	_refresh()


func _refresh() -> void:
	## 勿要求 _shadow_sprite 已存在：编辑器里改导出项时，deferred 的首次生成可能尚未执行，否则会永远不再生成。
	if not is_inside_tree():
		return
	if not enabled:
		set_process(false)
		_free_shadow_visual()
		return
	set_process(true)
	_request_shadow_rebuild()


func _free_shadow_visual() -> void:
	if _shadow_sprite != null and is_instance_valid(_shadow_sprite):
		_dispose_shadow_sprite(_shadow_sprite)
	_shadow_sprite = null


func _remove_shadow_sprites_immediate() -> void:
	_shadow_sprite = null
	var stale: Array[Node] = []
	for c in get_children():
		if c is Sprite2D and str(c.name) == "ShadowSprite":
			stale.append(c)
	for n in stale:
		_dispose_shadow_sprite(n)


func _dispose_shadow_sprite(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node is Sprite2D:
		(node as Sprite2D).texture = null
	if node.get_parent() == self:
		remove_child(node)
	node.free()


func _setup_shadow_deferred() -> void:
	_setup_shadow_queued = false
	if not is_inside_tree() or not enabled:
		return
	_setup_shadow()


func _setup_shadow() -> void:
	## 必须同步移除旧节点：若用 queue_free，本帧内仍会占用子节点名 ShadowSprite，导致新建失败或状态错乱。
	_remove_shadow_sprites_immediate()

	if not enabled: return
	
	# 1. 获取物理数据作为参考标准
	var shape_node: CollisionShape2D = _resolve_target_collision_shape()
	_tracked_shape = shape_node
	
	# 如果找不到物理形状，给一个默认大小
	var shape_rect = Rect2(-10, -5, 20, 10)
	if shape_node:
		shape_rect = _get_shape_rect(shape_node)
	
	# 2. 计算阴影尺寸
	var target_width = shape_rect.size.x * shadow_width_ratio
	# 基础高度：2.5D 视角下，阴影高度通常是宽度的 35%
	var target_height = target_width * 0.35
	
	# 3. 处理浮空 (高度越高，阴影越小)
	if height_offset > 0:
		var shrink_factor = max(0.2, 1.0 - (height_offset / 100.0))
		target_width *= shrink_factor
		target_height *= shrink_factor
	
	# 4. 生成动态像素纹理
	# 设定像素密度：每 2 个游戏单位对应 1 个纹理像素
	var pixel_density = 0.5 
	var tex_w = max(4, int(target_width * pixel_density))
	var tex_h = max(2, int(target_height * pixel_density))
	
	# 强制为偶数，保证居中对齐
	if tex_w % 2 != 0: tex_w += 1
	if tex_h % 2 != 0: tex_h += 1
	
	var tex = _generate_pixel_shadow_texture(tex_w, tex_h)
	
	# 5. 创建节点
	_shadow_sprite = Sprite2D.new()
	_shadow_sprite.name = "ShadowSprite"
	_shadow_sprite.texture = tex
	_shadow_sprite.texture_filter = TextureFilter.TEXTURE_FILTER_NEAREST
	
	# 6. 计算最终位置（可对齐 Sprite 脚底，见 [member align_feet_to_sprite]）
	var pt_parent: Vector2 = _resolve_align_point_in_item_root(shape_node, shape_rect)
	var align_pos: Vector2 = get_transform().affine_inverse() * pt_parent

	align_pos += extra_shadow_offset
	# 浮空：在组件局部 Y 轴再下移，并参与缩小/变淡（见上文尺寸与 modulate）
	align_pos.y += height_offset

	_shadow_sprite.position = align_pos
	# 反向缩放以匹配目标尺寸
	_shadow_sprite.scale = Vector2(target_width / tex_w, target_height / tex_h)
	_shadow_sprite.modulate = Color(0, 0, 0, shadow_opacity * (0.8 if height_offset > 0 else 1.0))
	_shadow_sprite.z_index = -1 # 保证在脚下
	
	add_child(_shadow_sprite)
	# 地面掉落物根节点整体平移时，阴影与 PickupArea 的相对位置不变，无需每帧 to_global/to_local。
	if get_parent() is DroppedItemEntity:
		set_process(false)


func _update_shadow_position() -> void:
	var shape_node: CollisionShape2D = _tracked_shape
	if shape_node == null or not is_instance_valid(shape_node):
		shape_node = _resolve_target_collision_shape()
		_tracked_shape = shape_node
	var shape_rect := Rect2(-10, -5, 20, 10)
	if shape_node:
		shape_rect = _get_shape_rect(shape_node)
	_shadow_sprite.position = _compute_shadow_local_position(shape_node, shape_rect)


func _sprite_bottom_offset_local(sp: Sprite2D) -> Vector2:
	if sp.texture == null:
		return Vector2.ZERO
	var h: float = float(sp.texture.get_height())
	if sp.region_enabled:
		h = sp.region_rect.size.y
	var half_h: float = h * 0.5 * abs(sp.scale.y)
	return Vector2(0.0, half_h)


## 在 [ShadowComponent] 的父节点（如掉落物根）局部空间中的落点：优先 [member align_feet_to_sprite]，否则碰撞形状底部中心。
func _resolve_align_point_in_item_root(shape_node: CollisionShape2D, shape_rect: Rect2) -> Vector2:
	var item_root: Node2D = get_parent() as Node2D
	if item_root == null:
		return Vector2.ZERO
	if align_feet_to_sprite:
		var sp: Sprite2D = get_node_or_null(feet_reference_sprite) as Sprite2D
		if sp != null and sp.texture != null:
			var feet: Vector2 = sp.get_transform() * _sprite_bottom_offset_local(sp)
			if shape_node != null:
				var bottom_shape: Vector2 = shape_rect.position + Vector2(shape_rect.size.x * 0.5, shape_rect.size.y)
				var pickup: Node2D = shape_node.get_parent() as Node2D
				if pickup != null:
					var ground_x: Vector2 = pickup.get_transform() * bottom_shape
					return Vector2(ground_x.x, feet.y)
			return feet
	if shape_node != null:
		var bottom_in_shape_parent: Vector2 = shape_rect.position + Vector2(shape_rect.size.x * 0.5, shape_rect.size.y)
		var pickup2: Node2D = shape_node.get_parent() as Node2D
		if pickup2 != null and pickup2.get_parent() == item_root:
			return pickup2.get_transform() * bottom_in_shape_parent
		if pickup2 != null and is_inside_tree():
			return item_root.to_local(pickup2.to_global(bottom_in_shape_parent))
	return Vector2(0.0, 5.0)


func _compute_shadow_local_position(shape_node: CollisionShape2D, shape_rect: Rect2) -> Vector2:
	var pt_item: Vector2 = _resolve_align_point_in_item_root(shape_node, shape_rect)
	var align_pos: Vector2 = get_transform().affine_inverse() * pt_item
	align_pos += extra_shadow_offset
	align_pos.y += height_offset
	return align_pos

## 辅助：生成像素椭圆纹理
func _generate_pixel_shadow_texture(w: int, h: int) -> ImageTexture:
	var img = Image.create(w, h, false, Image.FORMAT_RGBA8)
	
	for y in range(h):
		for x in range(w):
			var u = (float(x) + 0.5) / w * 2.0 - 1.0
			var v = (float(y) + 0.5) / h * 2.0 - 1.0
			if (u * u) + (v * v) <= 0.95:
				img.set_pixel(x, y, Color.WHITE)
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)


func _resolve_target_collision_shape() -> CollisionShape2D:
	if target_shape != null and is_instance_valid(target_shape):
		return target_shape
	# 非 Entity（如地面掉落物）且 .tscn 未写 node_paths 时 target_shape 常为 null；常见兄弟路径兜底
	var parent_node: Node = get_parent()
	if parent_node:
		var fallback: Node = parent_node.get_node_or_null(NodePath("PickupArea/CollisionShape2D"))
		if fallback is CollisionShape2D:
			return fallback as CollisionShape2D
	return _find_physics_shape()


## 辅助：寻找物理盒（优先实体根下的 PhysicsCollision，避免先命中 Components 内交互区等形状）
func _find_physics_shape() -> CollisionShape2D:
	var entity: Node = NodeUtils.get_first_parent_of_type(self, Entity)
	if entity == null:
		return null
	var named: Node = entity.get_node_or_null(NodePath("PhysicsCollision"))
	if named is CollisionShape2D:
		return named as CollisionShape2D
	for child in entity.get_children():
		if child is CollisionShape2D:
			return child as CollisionShape2D
	var deep: Node = NodeUtils.get_child_of_type(entity, CollisionShape2D, true)
	if deep is CollisionShape2D:
		return deep as CollisionShape2D
	return null

## 辅助：获取形状的边界矩形 (相对于父节点)
func _get_shape_rect(col_node: CollisionShape2D) -> Rect2:
	var default_rect = Rect2(-10, -10, 20, 20)
	if not col_node or not col_node.shape:
		return default_rect
		
	var shape = col_node.shape
	var rect = Rect2()
	
	if shape is CapsuleShape2D:
		rect.size = Vector2(shape.radius * 2, shape.height)
		rect.position = Vector2(-shape.radius, -shape.height / 2)
	elif shape is CircleShape2D:
		rect.size = Vector2(shape.radius * 2, shape.radius * 2)
		rect.position = Vector2(-shape.radius, -shape.radius)
	elif shape is RectangleShape2D:
		rect.size = shape.size
		rect.position = -shape.size / 2
	else:
		return default_rect
		
	# 加上节点本身的偏移
	rect.position += col_node.position
	return rect
