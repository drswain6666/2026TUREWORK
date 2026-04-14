@tool
class_name HitboxSpawner
extends Node2D

## 伤害判定盒生成器 (Hitbox Spawner)
## 负责在运行时动态生成 Hitbox 和 CollisionPolygon2D。
## 支持在编辑器中预览形状，并由 AbilityManifest 从数据配置中驱动。
## 挂在 [Ability] 下且由 [member Ability.hitbox_toggle] 自动管理时：若技能子节点含 [AbilityPassiveDeathExplosion]，会自动走「瞬时扫重叠 + 施法者世界中心挂关卡层」自爆路径；手雷/溅射等 Manifest 仍可对 [method spawn_hitbox] 显式传入 [code]pulse_overlap_only[/code]。
## [br][b]生命周期：[/b][code]hitbox_toggle == false[/code] 时会 [method Node.queue_free] 当次活动盒并清空 [member active_hitbox]，避免 Area2D 常驻场景占内存、或与下一判定窗的 dedupe/重叠语义纠缠（仅关 [member Area2D.monitoring] 时节点仍在树内）。

enum ShapeType {
	SECTOR,    ## 扇形
	CIRCLE,    ## 圆形
	RECTANGLE, ## 矩形
	ELLIPSE    ## 椭圆（半轴见 [member ellipse_size]）
}

## 放置/朝向语义：单一入口，避免仅靠 [member snap_hitbox_to_cardinal_facing] 与父节点类型推断。
enum SpawnerPlacementType {
	FULL_FACING,          ## 使用 [param facing_dir] 的连续角（或施法者朝向）
	CARDINAL_SNAP,        ## 吸附到主坐标轴四向（原 snap 语义）
	HORIZONTAL_LR,        ## 横版近战：仅左右（扇形/矩形前向沿 ±X）
	FIXED_LOCAL,          ## 不随施法者朝向旋转，仅用 [member rotation_offset_deg]（自爆圆心、固定地效等）
	FOLLOW_HOST_TRANSFORM ## 宿主（通常为 Manifest）局部变换权威；Hitbox 本地旋转为 0，不叠施法者朝向
}

enum TargetMode {
	OPPONENT,  ## 敌对：打对方阵营
	ALLY,      ## 友方：打相同阵营 (用于增益/治疗，需配合逻辑)
	ALL        ## 全选：无差别攻击
}

# --- 战斗配置 (从 Ability 组件自动获取，不再本地存储) ---
@export_group("目标选择")
## 触发阵营模式 (敌对: 自动指向对方阵营 | 友方: 指向相同阵营 | 全部: 无差别攻击)
@export var target_team_mode: TargetMode = TargetMode.OPPONENT

# --- 形状配置 ---
@export_group("形状配置")
## 碰撞盒形状类型
@export var shape_type: ShapeType = ShapeType.SECTOR:
	set(value):
		shape_type = value
		queue_redraw()

## 形状在 **Hitbox 本地空间** 内的平移（扇形圆心、椭圆中心等）；顶点生成见 [_generate_points]。
## [br]运行时挂到施法者时，Hitbox 节点原点取 [method _hitbox_node_position_in_caster_space]（经 [method _global_origin_composed_through_node2d_chain] 得到 Spawner 世界原点，再映射到施法者局部），**不会**再与 [member center_offset] 相加，避免与多边形顶点重复偏移。
## [br][b]尺寸与编辑器：[/b]编辑器 [_draw_shape_preview] 会应用本节点 [member Node2D.scale]；挂到施法者时通过 [method _shape_scale_ratio_relative_to] 写入 [Hitbox] 的 scale，使碰撞与预览一致。单独打开技能子场景时看不到角色根 [Entity] 的 scale，运行中世界尺寸仍会再乘实体缩放，属预期。
@export var center_offset: Vector2 = Vector2.ZERO:
	set(value):
		center_offset = value
		queue_redraw()

## 旋转偏移 (角度)
@export var rotation_offset_deg: float = 0.0:
	set(value):
		rotation_offset_deg = value
		queue_redraw()

@export_group("放置")
## 与索敌 footprint、[method spawn_hitbox] 挂到施法者时的旋转一致；见 [enum SpawnerPlacementType]。
@export var placement_type: SpawnerPlacementType = SpawnerPlacementType.FULL_FACING:
	set(value):
		placement_type = value
		queue_redraw()

## 为 true 时，判定盒朝向取 [member Entity.facing_direction] 的**主坐标轴**四向（左/右/上/下），
## 避免纯竖直相对时旧逻辑把 |x|≈0 误判为朝右导致扇形永远罩不到正上/正下的目标（贴脸仍不进 footprint）。
## 依赖鼠标连续角瞄准的技能请保持 false。
## [br][b]兼容：[/b]若 [member placement_type] 为 [enum SpawnerPlacementType.FULL_FACING] 且本项为 true，运行时等效 [enum SpawnerPlacementType.CARDINAL_SNAP]。新资源请直接写 [member placement_type]。
@export var snap_hitbox_to_cardinal_facing: bool = false:
	set(value):
		snap_hitbox_to_cardinal_facing = value
		queue_redraw()

# --- 尺寸参数 ---
@export_group("尺寸参数")

## 无 [member AbilityStats.damage_strategy] 时写入 Hitbox 的固定伤害（场景级调试/临时盒；常规技能应配置策略）
@export var damage_fallback: float = 10.0

## 备用击退力：当 [AbilityStats.parameters] 未提供正数 [code]knockback_force[/code] 时使用（场景级覆盖）
@export var knockback_fallback: float = 0.0

## 未配置打击效果时使用的默认资源（与 Hitbox 一致，技能通过 HitEffectComponent 可配置）
const DEFAULT_HIT_EFFECT_PATH := "res://resources/system/hit_effects/standard_hit.tres"

## 半径 (用于扇形和圆形)
@export var radius: float = 40.0:
	set(value):
		radius = value
		queue_redraw()

## 扇形角度 (用于扇形)
@export_range(0, 360) var sector_angle: float = 120.0:
	set(value):
		sector_angle = value
		queue_redraw()

## 矩形尺寸 (长=x, 宽=y)
@export var rect_size: Vector2 = Vector2(50, 50):
	set(value):
		rect_size = value
		queue_redraw()

## 椭圆外接矩形尺寸（全宽、全高）；仅 [enum ShapeType.ELLIPSE] 使用。
@export var ellipse_size: Vector2 = Vector2(100, 50):
	set(value):
		ellipse_size = value
		queue_redraw()

@export_group("调试")
## 为真时仅在 [method spawn_hitbox]（及 Ability 自动开盒）后，给对应 [Hitbox] 挂运行时可见轮廓线；**仅影响游戏运行**，与编辑器画布预览无关。
## 若已开启「调试 → 可见碰撞形状」，引擎会为碰撞体再画一层，与本线叠成双圈时将自动跳过本线。
@export var debug_preview_hitbox_in_game: bool = false:
	set(value):
		debug_preview_hitbox_in_game = value
		queue_redraw()


## 从另一 Spawner 复制形状、目标模式与 fallback（用于运行时克隆编辑器内摆好的模板，如内嵌被动爆炸）。
func copy_shape_settings_from(other: HitboxSpawner) -> void:
	if other == null:
		return
	target_team_mode = other.target_team_mode
	shape_type = other.shape_type
	center_offset = other.center_offset
	rotation_offset_deg = other.rotation_offset_deg
	placement_type = other.placement_type
	snap_hitbox_to_cardinal_facing = other.snap_hitbox_to_cardinal_facing
	radius = other.radius
	sector_angle = other.sector_angle
	rect_size = other.rect_size
	ellipse_size = other.ellipse_size
	damage_fallback = other.damage_fallback
	knockback_fallback = other.knockback_fallback
	queue_redraw()


## 从本 Spawner 本地形状推导「施法者身上该节点原点」到判定最远点的近似距离，供 [member AbilityStats.RANGE_AUTHORITY_HITBOX] 与 AI/索敌共用。
func get_authoritative_reach_pixels() -> float:
	match shape_type:
		ShapeType.SECTOR, ShapeType.CIRCLE:
			return center_offset.length() + radius
		ShapeType.RECTANGLE:
			return center_offset.length() + Vector2(rect_size.x * 0.5, rect_size.y * 0.5).length()
		ShapeType.ELLIPSE:
			return center_offset.length() + maxf(ellipse_size.x, ellipse_size.y) * 0.5
	return 0.0


## 与 [method is_world_point_in_melee_shape] 一致：footprint 在「施法者 [param caster] 的 global_transform」下变换本地形状；
## 未缩放时 [method get_authoritative_reach_pixels] 与之一致；缩放后须乘世界缩放，否则 AI 距离圆大于真实 footprint，会表现为贴脸绕圈不进攻击。
func get_authoritative_reach_world_pixels(caster: Node2D) -> float:
	var base: float = get_authoritative_reach_pixels()
	if caster == null:
		return base
	var sc: Vector2 = caster.global_transform.get_scale()
	var factor: float = maxf(absf(sc.x), absf(sc.y))
	if factor < 1e-4:
		return base
	var rel_shape: Vector2 = _shape_scale_ratio_relative_to(caster)
	var shape_factor: float = maxf(absf(rel_shape.x), absf(rel_shape.y))
	return base * factor * shape_factor


## 判断世界坐标是否落在与 [method spawn_hitbox]（施法者子挂点路径）一致的几何 footprint 内。
## [param facing_dir] 为施法者「指向该点」的平面朝向（通常 [code](目标 - 施法者).normalized()[/code]），与施法前 [method AbilityTargetSearcher.apply_facing_to_primary_target] 对齐，避免预填目标校验仍用旧 [member Entity.facing_direction]。
func is_world_point_in_melee_shape_with_facing(
	caster: Entity, world_point: Vector2, facing_dir: Vector2
) -> bool:
	if caster == null:
		return false
	if get_parent() is Node2D:
		return true
	var hit_pos: Vector2 = _hitbox_node_position_in_caster_space(caster)
	var hit_rot: float = _resolve_forward_angle_rad_from_facing_dir(facing_dir, caster)
	var sc: Vector2 = _shape_scale_ratio_relative_to(caster)
	var c: float = cos(hit_rot)
	var s: float = sin(hit_rot)
	var shape_xf := Transform2D(Vector2(c, s) * sc.x, Vector2(-s, c) * sc.y, hit_pos)
	var to_world: Transform2D = caster.global_transform * shape_xf
	var local_pt: Vector2 = to_world.affine_inverse() * world_point
	return _is_point_in_shape_local(local_pt)


## 使用施法者当前 [member Entity.facing_direction] 的 [method is_world_point_in_melee_shape_with_facing] 便捷封装。
func is_world_point_in_melee_shape(caster: Entity, world_point: Vector2) -> bool:
	if caster == null:
		return false
	return is_world_point_in_melee_shape_with_facing(caster, world_point, _resolve_caster_facing_direction(caster))


## 与 [_generate_points] 同一本地空间下的形状包含判定（不含施法者全局变换，调用方已变到 Hitbox 本地）。
func _is_point_in_shape_local(local_pt: Vector2) -> bool:
	var rot_rad: float = deg_to_rad(rotation_offset_deg)
	match shape_type:
		ShapeType.CIRCLE:
			return local_pt.distance_squared_to(center_offset) <= radius * radius
		ShapeType.SECTOR:
			var rel: Vector2 = local_pt - center_offset
			var r2: float = rel.length_squared()
			if r2 > radius * radius:
				return false
			if r2 <= 1e-6:
				return true
			var forward: Vector2 = Vector2.RIGHT.rotated(rot_rad)
			var half_span: float = deg_to_rad(sector_angle * 0.5)
			return absf(forward.angle_to(rel)) <= half_span + 1e-4
		ShapeType.RECTANGLE:
			var half_w: float = rect_size.x * 0.5
			var half_h: float = rect_size.y * 0.5
			var q: Vector2 = (local_pt - center_offset).rotated(-rot_rad)
			return absf(q.x) <= half_w + 1e-4 and absf(q.y) <= half_h + 1e-4
		ShapeType.ELLIPSE:
			var a: float = ellipse_size.x * 0.5
			var b: float = ellipse_size.y * 0.5
			if a <= 1e-6 or b <= 1e-6:
				return false
			var rel_el: Vector2 = (local_pt - center_offset).rotated(-rot_rad)
			var nx: float = rel_el.x / a
			var ny: float = rel_el.y / b
			return nx * nx + ny * ny <= 1.0 + 1e-4
	return true


## 生成的 Hitbox 引用
var spawned_hitbox: Hitbox

## 自动管理模式下的活动 Hitbox (用于直接挂载在 Ability 下的情况)
var active_hitbox: Hitbox
## 当前 [member active_hitbox] 是否挂在世界层且不应再按施法者每帧同步（如 [AbilityPassiveDeathExplosion] 自爆路径）。
var _world_detached_active_hitbox: bool = false
## 自上次 [code]hitbox_toggle == false[/code] 以来尚未开启过新判定窗；仅此时在 [code]true[/code] 上应 [method Hitbox.reset_strike_window]。
## 避免动画/时间轴对同一帧窗连续发两次 [code]true[/code]（未夹 [code]false[/code]）时清空 [member Hitbox._struck_hurtbox_ids] 导致同一目标二次出伤。
var _strike_window_needs_reset: bool = true


func _wants_custom_game_hitbox_outline() -> bool:
	if Engine.is_editor_hint() or not debug_preview_hitbox_in_game:
		return false
	var st := get_tree()
	return st == null or not st.debug_collisions_hint


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_update_process_for_active_hitbox_sync()
	# 检查是否直接挂载在 Ability 下，开启自动管理模式
	var p = get_parent()
	if p is Ability:
		if not p.hitbox_toggle_changed.is_connected(_on_ability_hitbox_toggle):
			p.hitbox_toggle_changed.connect(_on_ability_hitbox_toggle)
		# 初始状态同步
		_on_ability_hitbox_toggle(p.hitbox_toggle)


func _pulse_hitbox_owner_group() -> StringName:
	return StringName("pulse_hb_spawner_%d" % get_instance_id())


func _ability_has_passive_death_explosion(ability: Ability) -> bool:
	if ability == null:
		return false
	for child: Node in ability.get_children():
		if child is AbilityPassiveDeathExplosion:
			return true
	return false


func _exit_tree() -> void:
	if Engine.is_editor_hint():
		return
	# 瞬时世界判定盒按本 Spawner 实例分组扫尾；非该路径的盒未进组。退出时若仍持有 active_hitbox 须 queue_free，否则调试圈/盒可残留。
	var tree := get_tree()
	var gn: StringName = _pulse_hitbox_owner_group()
	if tree:
		var nodes: Array[Node] = tree.get_nodes_in_group(gn)
		for n: Node in nodes:
			if n is Hitbox and is_instance_valid(n):
				n.queue_free()
	if active_hitbox != null and is_instance_valid(active_hitbox):
		active_hitbox.queue_free()
	active_hitbox = null
	_world_detached_active_hitbox = false
	set_process(false)


func _update_process_for_active_hitbox_sync() -> void:
	var need_process: bool = (
		active_hitbox != null
		and is_instance_valid(active_hitbox)
		and _is_hitbox_world_pose_from_caster()
		and not _world_detached_active_hitbox
	)
	set_process(need_process)


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	# 自动跟随施法者本地变换（挂到 Entity 下时生效；复用同一 Hitbox 时每帧对齐朝向）
	if active_hitbox and is_instance_valid(active_hitbox) and _is_hitbox_world_pose_from_caster():
		var ent := _get_caster_entity()
		if ent:
			_ensure_active_hitbox_under_caster(ent)
			_sync_active_hitbox_transform(ent)

func _on_ability_hitbox_toggle(state: bool) -> void:
	if state:
		var team: String = "Neutral"
		var ent: Entity = _get_caster_entity()
		if ent:
			var hurtbox: Hurtbox = ent.get_component(Hurtbox) as Hurtbox
			if hurtbox:
				team = hurtbox.team

		var ab: Ability = (get_parent() as Ability) if get_parent() is Ability else null
		var instant_overlap: bool = _ability_has_passive_death_explosion(ab)
		var world_center: Vector2 = Vector2.ZERO
		var use_world: bool = false
		if instant_overlap:
			if ent:
				world_center = ent.global_position
				use_world = true
			else:
				push_warning("[HitboxSpawner] 死亡自爆类技能需要施法者实体以放置世界层判定盒，未找到，回退为挂到施法者子树")

		if not active_hitbox:
			active_hitbox = spawn_hitbox(
				team, ab, ent, instant_overlap, world_center, instant_overlap and use_world
			)
			if active_hitbox == null:
				return
			_world_detached_active_hitbox = instant_overlap and use_world
			if instant_overlap:
				_pulse_resolve_overlaps_after_spawn(active_hitbox)
			if active_hitbox:
				active_hitbox.reset_strike_window()
			_strike_window_needs_reset = false
		else:
			if ent:
				_ensure_active_hitbox_under_caster(ent)
			_refresh_hitbox_data(active_hitbox)
			if ent:
				_sync_active_hitbox_transform(ent)
			# 复用同一 Hitbox 时不会再次触发 [signal Node.tree_entered]，需补挂调试线。
			# 新创建的盒仅在 [method spawn_hitbox] 内用 [code]tree_entered[/code] 挂线，避免与这里同帧双挂两条 [DebugHitboxPreview]。
			_ensure_debug_outline_on_hitbox(active_hitbox)
			# 首轮在 [method _deferred_add_hitbox_to_parent] 入树后已开 monitoring；复用同一盒时再 deferred 打开（避免在物理查询刷新栈内同步改状态）。
			active_hitbox.set_deferred("monitoring", true)
			active_hitbox.set_deferred("monitorable", false)
			if _strike_window_needs_reset:
				active_hitbox.reset_strike_window()
				_strike_window_needs_reset = false

		_update_process_for_active_hitbox_sync()
	else:
		_strike_window_needs_reset = true
		if active_hitbox != null and is_instance_valid(active_hitbox):
			var hb: Hitbox = active_hitbox
			active_hitbox = null
			_world_detached_active_hitbox = false
			if spawned_hitbox == hb:
				spawned_hitbox = null
			hb.queue_free()
		_update_process_for_active_hitbox_sync()


func _pulse_resolve_overlaps_after_spawn(hitbox: Hitbox) -> void:
	await get_tree().process_frame
	await get_tree().physics_frame
	# 新 Area2D 经 call_deferred 入树后，偶发首帧物理步尚未登记重叠；多等一帧再扫，避免自爆等脉冲 AOE 零命中。
	await get_tree().physics_frame
	if is_instance_valid(hitbox):
		hitbox.apply_overlapping_hurtboxes_now()


func _is_hitbox_world_pose_from_caster() -> bool:
	var ent := _get_caster_entity()
	return ent != null and not (get_parent() is Node2D)


## 父链若夹有纯 [Node]（如 Ability / AbilityController），[member Node2D.global_position] 可能未叠实体位移（常见为 (0,0)）。
## 仅对祖先与自身的 [Node2D] 自根向叶累乘 [member Node2D.transform]，得到与场景一致的 Spawner 原点世界坐标。
func _global_origin_composed_through_node2d_chain() -> Vector2:
	var chain: Array[Node2D] = []
	var n: Node = self
	while n != null:
		if n is Node2D:
			chain.append(n as Node2D)
		n = n.get_parent()
	var xf: Transform2D = Transform2D.IDENTITY
	for i: int in range(chain.size() - 1, -1, -1):
		xf = xf * chain[i].transform
	return xf.origin


## 施法者局部空间中 Hitbox 节点原点：与编辑器里本 Spawner 节点在世界中的原点一致（经 [method Node2D.to_local]）。
## 形状几何中心 = 该原点 + Hitbox 旋转后的 [member center_offset]（含于碰撞多边形顶点）。
func _hitbox_node_position_in_caster_space(caster: Entity) -> Vector2:
	if caster == null or not is_inside_tree():
		return center_offset + position
	return caster.to_local(_global_origin_composed_through_node2d_chain())


## Spawner 全局缩放相对 [param anchor]（即将作为 [Hitbox] 父节点的 [Node2D]）全局缩放的分量商。
## 使 [member radius] / [member rect_size] 等「画布上看到的尺寸」在挂到 anchor 下时与编辑器 [_draw_shape_preview] 一致（原先只同步 position/rotation 时，改 Spawner [member Node2D.scale] 会导致游戏里碰撞偏小或偏大）。
func _shape_scale_ratio_relative_to(anchor: Node2D) -> Vector2:
	if anchor == null or not is_instance_valid(anchor):
		return Vector2.ONE
	var sg: Vector2 = global_transform.get_scale()
	var ag: Vector2 = anchor.global_transform.get_scale()
	var rx: float = sg.x / ag.x if absf(ag.x) > 1e-6 else 1.0
	var ry: float = sg.y / ag.y if absf(ag.y) > 1e-6 else 1.0
	return Vector2(rx, ry)


## Hitbox 挂在施法者 [Entity] 上时，同步本地 position / rotation（与 [method spawn_hitbox] 规则一致）。
func _sync_active_hitbox_transform(caster: Entity) -> void:
	if not active_hitbox or not is_instance_valid(active_hitbox) or not caster:
		return
	active_hitbox.position = _hitbox_node_position_in_caster_space(caster)
	active_hitbox.rotation = _resolve_hitbox_forward_angle_rad(caster)
	active_hitbox.scale = _shape_scale_ratio_relative_to(caster)


func _effective_placement() -> SpawnerPlacementType:
	if placement_type != SpawnerPlacementType.FULL_FACING:
		return placement_type
	if snap_hitbox_to_cardinal_facing:
		return SpawnerPlacementType.CARDINAL_SNAP
	return SpawnerPlacementType.FULL_FACING


## 施法者前向：优先 [code]facing_direction[/code]（[Entity] 及兼容带该字段的宿主）；否则用 [CharacterBody2D] 速度；再否则 +X。
func _resolve_caster_facing_direction(caster: Node) -> Vector2:
	if caster == null or not is_instance_valid(caster):
		return Vector2.RIGHT
	if "facing_direction" in caster:
		var fd: Vector2 = caster.facing_direction
		if fd.length() > 0.01:
			return fd
	if caster is CharacterBody2D:
		var vel: Vector2 = (caster as CharacterBody2D).velocity
		if vel.length() > 1.0:
			return vel.normalized()
	return Vector2.RIGHT


## 与 [method spawn_hitbox] 挂到施法者、footprint、[method _sync_active_hitbox_transform] 共用。
func _resolve_forward_angle_rad_from_facing_dir(facing_dir: Vector2, caster: Entity) -> float:
	var rot_off: float = deg_to_rad(rotation_offset_deg)
	var eff: SpawnerPlacementType = _effective_placement()
	match eff:
		SpawnerPlacementType.FIXED_LOCAL, SpawnerPlacementType.FOLLOW_HOST_TRANSFORM:
			return rot_off
		SpawnerPlacementType.HORIZONTAL_LR:
			var fd: Vector2 = facing_dir
			if fd.length() <= 0.01:
				fd = _resolve_caster_facing_direction(caster) if caster else Vector2.RIGHT
			var sx: float = signf(fd.x)
			if absf(fd.x) < 1e-3:
				sx = signf(_resolve_caster_facing_direction(caster).x) if caster else 1.0
			if absf(sx) < 1e-4:
				sx = 1.0
			return (PI if sx < 0.0 else 0.0) + rot_off
		SpawnerPlacementType.CARDINAL_SNAP:
			var fd_card: Vector2 = facing_dir
			if fd_card.length() <= 0.01:
				fd_card = _resolve_caster_facing_direction(caster) if caster else Vector2.RIGHT
			var ax: float = absf(fd_card.x)
			var ay: float = absf(fd_card.y)
			var card: Vector2
			if ax > ay:
				var sx_c := signf(fd_card.x)
				card = Vector2.RIGHT if absf(sx_c) < 0.0001 else Vector2(sx_c, 0.0)
			else:
				var sy_c := signf(fd_card.y)
				card = Vector2.DOWN if absf(sy_c) < 0.0001 else Vector2(0.0, sy_c)
			return card.angle() + rot_off
		_:
			if facing_dir.length() <= 0.01:
				return rot_off
			return facing_dir.angle() + rot_off


func _resolve_hitbox_forward_angle_rad(caster: Entity) -> float:
	if not caster:
		return deg_to_rad(rotation_offset_deg)
	return _resolve_forward_angle_rad_from_facing_dir(_resolve_caster_facing_direction(caster), caster)


## 内部方法：解析施法者实体。
## [br][b]AbilityController 子树（怪/英雄普攻等）[/b]必须以 [member AbilityController.entity] 为准：它是当前技能槽的宿主，不受父链上残留的 [AbilityManifest] / 旧 [member AbilityContext.caster]（例如玩家弹道根仍挂在关卡下）影响；否则会出现 Hitbox 挂在玩家身上、AI 以为「得走到那只盒子里才算进范围」而只追不打。
## [br][b]Manifest 子树（弹道等）[/b]祖先链里通常没有 Controller，再退回 [AbilityManifest.context]；最后退回首个 [Entity] 祖先。
func _get_caster_entity() -> Entity:
	var ac: AbilityController = NodeUtils.get_first_parent_of_type(self, AbilityController) as AbilityController
	if ac != null and ac.entity != null and is_instance_valid(ac.entity) and ac.entity is Entity:
		return ac.entity as Entity

	var manifest_for_caster: AbilityManifest = null
	var n: Node = get_parent()
	while n != null:
		if n is AbilityManifest and manifest_for_caster == null:
			manifest_for_caster = n as AbilityManifest
		n = n.get_parent()
	if manifest_for_caster != null and manifest_for_caster.context != null:
		var c_from_m: Variant = manifest_for_caster.context.caster
		if is_instance_valid(c_from_m) and c_from_m is Entity:
			return c_from_m as Entity
	return NodeUtils.get_first_parent_of_type(self, Entity) as Entity


## 自动管理模式下，保证活动 Hitbox 的父节点就是当前施法者（修复历史帧误挂到其它实体后的复用路径）。
func _ensure_active_hitbox_under_caster(caster: Entity) -> void:
	if active_hitbox == null or not is_instance_valid(active_hitbox) or caster == null:
		return
	if active_hitbox.get_parent() == caster:
		return
	caster.add_child(active_hitbox)
	_sync_active_hitbox_transform(caster)


## 击退：优先 [AbilityStats.parameters.knockback_force]（>0），否则 [member knockback_fallback]
func _resolve_hitbox_knockback(ability: Ability) -> float:
	if ability and ability.stats:
		var params: Dictionary = ability.stats.parameters
		var kbf: float = AbilityStatsParameterRegistry.read_float_from_parameters_dict(
			params,
			&"knockback_force"
		)
		if kbf > 0.0:
			return kbf
	return knockback_fallback


func _deferred_add_hitbox_to_parent(hitbox: Hitbox, parent_node: Node, local_position: Vector2, local_rotation: float) -> void:
	if not is_instance_valid(hitbox) or not is_instance_valid(parent_node):
		return
	hitbox.position = local_position
	hitbox.rotation = local_rotation
	parent_node.add_child(hitbox)
	if parent_node is Node2D:
		hitbox.scale = _shape_scale_ratio_relative_to(parent_node as Node2D)
	else:
		hitbox.scale = Vector2.ONE
	# 必须在入树后同步开启；对孤儿 Area2D 的 set_deferred(monitoring) 与 add_child 的 deferred 顺序不可靠，会导致 monitoring 一直为 false（无命中、技能轴异常）。
	hitbox.monitorable = false
	hitbox.monitoring = true

## 内部方法：从 Ability 重新提取并同步数据到既存的 Hitbox
func _refresh_hitbox_data(hitbox: Hitbox):
	var ability = NodeUtils.get_first_parent_of_type(self, Ability)
	if not ability: return
	
	var caster_entity = _get_caster_entity()
	if not caster_entity:
		return

	# 使用新的伤害策略系统
	var strategy = ability.stats.damage_strategy if ability.stats else null

	if strategy:
		# 静态策略：预计算伤害
		if not strategy.requires_target():
			hitbox.damage_amount = strategy.calculate_static_damage(caster_entity)
			hitbox.damage_strategy = null
		else:
			# 动态策略：存储策略引用，命中时计算
			hitbox.damage_amount = 0.0  # 占位值
			hitbox.damage_strategy = strategy
	else:
		hitbox.damage_amount = damage_fallback
		hitbox.damage_strategy = null
	
	# 同步其他属性（击退、打击效果等）
	hitbox.knockback_force = _resolve_hitbox_knockback(ability)
	hitbox.logical_source_ability = ability
	# hit_effect_data 保持原值，不在这里修改

## 核心方法：执行生成过程
## @param caster_team: 施法者阵营
## @param ability_override: 可选的 Ability 引用（如果提供，直接使用，跳过查找）
## @param caster_entity_override: 无 Manifest/Entity 父链时（如事件里临时生成的 Spawner）传入施法者实体
## @param pulse_overlap_only: 为真时 [Hitbox] 不连接 [signal Area2D.area_entered]，仅由调用方 [method Hitbox.apply_overlapping_hurtboxes_now] 做一次结算。自动管理模式下若父 [Ability] 含 [AbilityPassiveDeathExplosion] 会走此路径；手雷/溅射等可显式传入 [code]true[/code]。
## @param world_shape_center_global: 与 [param use_world_shape_center] 联用：形状几何中心的世界坐标（如死亡自爆点）。
## @param use_world_shape_center: 为真且 [param pulse_overlap_only] 时，将 Hitbox 挂到施法者同级的 [Node2D] 关卡层（避免实体死亡剥壳后判定失效），并写入 [member Hitbox.logical_damage_caster]。
func spawn_hitbox(
	caster_team: String = "Neutral",
	ability_override: Ability = null,
	caster_entity_override: Entity = null,
	pulse_overlap_only: bool = false,
	world_shape_center_global: Vector2 = Vector2.ZERO,
	use_world_shape_center: bool = false
) -> Hitbox:
	# 0. 尝试多路径获取 Ability 数据源
	var ability: Ability = null
	
	# 如果提供了 ability_override，直接使用（最高优先级）
	if ability_override:
		ability = ability_override
	else:
		# 路径 A: 通过 AbilityManifest（优先使用，因为能拿到完整的 context）
		var manifest: AbilityManifest = null
		# 优先从父节点查找（HitboxSpawner 通常是 AbilityManifest 的直接子节点）
		var p = get_parent()
		while p and not (p is AbilityManifest):
			p = p.get_parent()
		manifest = p as AbilityManifest
		
		# 如果父节点查找失败，尝试 owner（场景预设的情况）
		if not manifest and owner is AbilityManifest:
			manifest = owner as AbilityManifest
		
		if manifest and manifest.context and manifest.context.ability:
			ability = manifest.context.ability
		
		# 路径 B: 直接向上寻找 Ability (兼容怪物直接挂载方案)
		if not ability:
			var p2 = get_parent()
			while p2 and not (p2 is Ability):
				p2 = p2.get_parent()
			ability = p2 as Ability

	# 1. 获取施法者实体
	var caster_entity: Entity = caster_entity_override if caster_entity_override else _get_caster_entity()
	if not caster_entity:
		push_warning("[HitboxSpawner] 无法找到施法者实体")
		return null

	# 2. 创建 Hitbox 节点
	var hitbox = Hitbox.new()
	hitbox.name = "Hitbox"
	hitbox.knockback_force = _resolve_hitbox_knockback(ability)
	if ability and ability.stats and not ability.stats.skill_id.is_empty():
		hitbox.damage_source_skill_id = ability.stats.skill_id
	# 打击效果：优先从表现体（Manifest，如子弹）取 HitEffectComponent，其次从技能取，无配置则留空由 Hitbox 命中时按“同级/默认”解析
	var effect_comp: Node = null
	var manifest_parent = get_parent()
	if manifest_parent is AbilityManifest:
		effect_comp = manifest_parent.get_node_or_null("HitEffectComponent")
	if not effect_comp and ability:
		effect_comp = ability.get_node_or_null("HitEffectComponent")
	if effect_comp and "hit_effect_data" in effect_comp and effect_comp.hit_effect_data:
		hitbox.hit_effect_data = effect_comp.hit_effect_data
	elif ResourceLoader.exists(DEFAULT_HIT_EFFECT_PATH):
		hitbox.hit_effect_data = load(DEFAULT_HIT_EFFECT_PATH) as HitEffectData
	
	# 3. 使用新的伤害策略系统
	# 防御性检查：先检查 ability 是否为 null，避免空引用错误
	var strategy = null
	if not ability:
		push_warning("[HitboxSpawner] 无法找到 Ability，使用 fallback 伤害值")
	elif not ability.stats:
		push_warning("[HitboxSpawner] Ability '%s' 没有配置 stats，使用 fallback 伤害值" % ability.name)
	else:
		strategy = ability.stats.damage_strategy
		if not strategy:
			push_warning("[HitboxSpawner] Ability '%s' 的 stats 没有配置 damage_strategy，使用 fallback 伤害值" % ability.name)

	if strategy:
		# 静态策略：预计算伤害
		if not strategy.requires_target():
			hitbox.damage_amount = strategy.calculate_static_damage(caster_entity)
			hitbox.damage_strategy = null
		else:
			# 动态策略：存储策略引用，命中时计算
			hitbox.damage_amount = 0.0  # 占位值
			hitbox.damage_strategy = strategy
	else:
		hitbox.damage_amount = damage_fallback
		hitbox.damage_strategy = null

	hitbox.logical_source_ability = ability
	
	# 阵营逻辑映射
	match target_team_mode:
		TargetMode.OPPONENT:
			hitbox.team = caster_team # 我代表我方阵营说话，物理层会自动去找敌对层
		TargetMode.ALLY:
			# 逻辑上：如果要打友方，由于 Hitbox 逻辑是相同阵营不触发，
			# 所以我们要“伪装”成敌对阵营去撞友方。
			hitbox.team = "Enemy" if caster_team == "Character" else "Character"
		TargetMode.ALL:
			hitbox.team = "Neutral"
	
	# 3. 创建物理形状（先在树外组装子节点，避免 Area2D 入树后再加形状触发同步物理刷新）
	var poly = CollisionPolygon2D.new()
	poly.name = "CollisionPolygon2D"
	poly.polygon = _generate_points()
	hitbox.add_child(poly)

	hitbox.use_area_entered_for_hits = not pulse_overlap_only

	# 4. 挂到场景：若在碰撞/物理信号链路中同步 add_child(Area2D)，会触发
	# "Can't change this state while flushing queries"，故统一 call_deferred。
	var local_pos: Vector2 = center_offset
	var local_rot: float = 0.0

	if pulse_overlap_only and use_world_shape_center:
		var lr_world: float = deg_to_rad(rotation_offset_deg)
		var world_parent: Node2D = _resolve_pulse_hitbox_world_parent(caster_entity)
		hitbox.logical_damage_caster = caster_entity
		if world_parent == null:
			push_warning(
				"[HitboxSpawner] 瞬时世界判定盒无可用世界父节点，回挂施法者（若已死亡可能被剥壳导致扫不到重叠）"
			)
			local_pos = caster_entity.to_local(world_shape_center_global) - center_offset.rotated(lr_world)
			local_rot = lr_world
			call_deferred("_deferred_add_hitbox_to_parent", hitbox, caster_entity, local_pos, local_rot)
		else:
			call_deferred(
				"_deferred_add_pulse_hitbox_in_world",
				hitbox,
				world_parent,
				world_shape_center_global,
				lr_world
			)
	elif caster_entity and not (get_parent() is Node2D):
		local_pos = _hitbox_node_position_in_caster_space(caster_entity)
		local_rot = _resolve_hitbox_forward_angle_rad(caster_entity)
		call_deferred("_deferred_add_hitbox_to_parent", hitbox, caster_entity, local_pos, local_rot)
	else:
		call_deferred("_deferred_add_hitbox_to_parent", hitbox, self, center_offset, 0.0)

	spawned_hitbox = hitbox
	if pulse_overlap_only:
		hitbox.add_to_group(_pulse_hitbox_owner_group(), false)
	var want_outline := _wants_custom_game_hitbox_outline()
	if want_outline:
		hitbox.tree_entered.connect(_on_spawned_hitbox_tree_entered.bind(hitbox), CONNECT_ONE_SHOT)
	return hitbox


func _on_spawned_hitbox_tree_entered(hitbox: Hitbox) -> void:
	if not is_instance_valid(hitbox) or not _wants_custom_game_hitbox_outline():
		return
	_attach_debug_outline_to_hitbox(hitbox)


func _ensure_debug_outline_on_hitbox(hitbox: Hitbox) -> void:
	if not _wants_custom_game_hitbox_outline():
		return
	if is_instance_valid(hitbox):
		_attach_debug_outline_to_hitbox(hitbox)


func _attach_debug_outline_to_hitbox(hitbox: Hitbox) -> void:
	if not _wants_custom_game_hitbox_outline():
		return
	var poly: CollisionPolygon2D = hitbox.get_node_or_null("CollisionPolygon2D") as CollisionPolygon2D
	if poly == null:
		return
	var preview_nodes: Array[Node] = []
	for c: Node in poly.get_children():
		if String(c.name) == "DebugHitboxPreview":
			preview_nodes.append(c)
	if preview_nodes.size() > 1:
		for i: int in range(1, preview_nodes.size()):
			if is_instance_valid(preview_nodes[i]):
				preview_nodes[i].queue_free()
	if preview_nodes.size() >= 1:
		return
	var line := Line2D.new()
	line.name = "DebugHitboxPreview"
	line.width = 2.0
	line.default_color = Color(0.0, 0.95, 1.0, 0.92)
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.z_as_relative = false
	line.z_index = 4096
	line.points = poly.polygon
	line.closed = true
	line.position = poly.position
	line.rotation = poly.rotation
	poly.add_child(line)


func _resolve_pulse_hitbox_world_parent(caster_entity: Entity) -> Node2D:
	if caster_entity == null:
		return null
	var p: Node = caster_entity.get_parent()
	if p is Node2D:
		return p as Node2D
	var tree: SceneTree = caster_entity.get_tree()
	if tree and tree.current_scene is Node2D:
		return tree.current_scene as Node2D
	return null


func _deferred_add_pulse_hitbox_in_world(
	hitbox: Hitbox,
	world_parent: Node2D,
	world_center: Vector2,
	lr: float
) -> void:
	if not is_instance_valid(hitbox) or not is_instance_valid(world_parent):
		return
	world_parent.add_child(hitbox)
	hitbox.rotation = lr
	hitbox.scale = _shape_scale_ratio_relative_to(world_parent)
	var off: Vector2 = center_offset.rotated(lr)
	hitbox.global_position = world_center - off
	hitbox.monitorable = false
	hitbox.monitoring = true

## 仅在编辑器中绘制形状预览；运行时的调试轮廓见 [member debug_preview_hitbox_in_game]（随 [method spawn_hitbox] 挂到 Hitbox 上）。
func _draw() -> void:
	if Engine.is_editor_hint():
		_draw_shape_preview()


func _draw_shape_preview() -> void:
	var points: PackedVector2Array = _generate_points()
	var marker_point: Vector2 = center_offset
	var projected := _project_editor_preview_points_to_runtime(points)
	if projected.size() == points.size() and projected.size() > 0:
		points = projected
		marker_point = _project_editor_preview_point_to_runtime(center_offset)
	if points.size() > 2:
		draw_colored_polygon(points, Color(0, 1, 1, 0.3))
		points.append(points[0])
		draw_polyline(points, Color(0, 1, 1, 0.8), 2.0)
	draw_circle(marker_point, 3, Color.YELLOW)


func _project_editor_preview_points_to_runtime(points: PackedVector2Array) -> PackedVector2Array:
	var caster: Entity = _resolve_editor_preview_caster_for_runtime_projection()
	if caster == null:
		return PackedVector2Array()
	var xf: Transform2D = _editor_runtime_projection_xform(caster)
	var out := PackedVector2Array()
	out.resize(points.size())
	for i: int in range(points.size()):
		out[i] = xf * points[i]
	return out


func _project_editor_preview_point_to_runtime(point: Vector2) -> Vector2:
	var caster: Entity = _resolve_editor_preview_caster_for_runtime_projection()
	if caster == null:
		return point
	var xf: Transform2D = _editor_runtime_projection_xform(caster)
	return xf * point


## 返回命中盒局部坐标 -> 当前 Spawner 画布局部坐标 的投影变换。
func _editor_runtime_projection_xform(caster: Entity) -> Transform2D:
	var hit_pos: Vector2 = _hitbox_node_position_in_caster_space(caster)
	var hit_rot: float = _resolve_hitbox_forward_angle_rad(caster)
	var sc: Vector2 = _shape_scale_ratio_relative_to(caster)
	var c: float = cos(hit_rot)
	var s: float = sin(hit_rot)
	var hitbox_local_to_world := caster.global_transform * Transform2D(
		Vector2(c, s) * sc.x,
		Vector2(-s, c) * sc.y,
		hit_pos
	)
	return global_transform.affine_inverse() * hitbox_local_to_world


## 编辑器内查找可用于运行时投影的施法者实体（与 spawn_hitbox 挂到 Entity 语义对齐）。
func _resolve_editor_preview_caster_for_runtime_projection() -> Entity:
	if not Engine.is_editor_hint():
		return null
	# 运行时若直接挂到 Spawner（Manifest/Projectile 等 Node2D 父链），现有本地预览即等价。
	if get_parent() is Node2D:
		return null
	if absf(global_transform.determinant()) <= 1e-6:
		return null
	var n: Node = self
	while n != null:
		if n is Entity:
			return n as Entity
		n = n.get_parent()
	return null

## 生成多边形顶点数据
func _generate_points() -> PackedVector2Array:
	var points = PackedVector2Array()
	var rot_rad = deg_to_rad(rotation_offset_deg)
	
	match shape_type:
		ShapeType.SECTOR:
			points = _get_sector_points(radius, sector_angle, center_offset, rot_rad)
		ShapeType.CIRCLE:
			# 圆形就是360度的扇形
			points = _get_sector_points(radius, 360, center_offset, rot_rad)
		ShapeType.RECTANGLE:
			points = _get_rect_points(rect_size, center_offset, rot_rad)
		ShapeType.ELLIPSE:
			points = _get_ellipse_points(ellipse_size, center_offset, rot_rad)

	return points


func _get_ellipse_points(size: Vector2, offset: Vector2, global_rot: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var a: float = size.x * 0.5
	var b: float = size.y * 0.5
	var segs: int = 32
	for i in range(segs + 1):
		var t: float = float(i) / float(segs) * TAU
		var p_local: Vector2 = Vector2(cos(t) * a, sin(t) * b)
		pts.append(p_local.rotated(global_rot) + offset)
	return pts

func _get_sector_points(r: float, angle_deg: float, offset: Vector2, global_rot: float) -> PackedVector2Array:
	var pts = PackedVector2Array()
	
	# 如果不是全圆，需要包含圆心
	if angle_deg < 360:
		pts.append(offset)
	
	var point_count = max(8, int(angle_deg / 10)) # 每10度一个点，至少8个
	var start_angle = deg_to_rad(-angle_deg / 2)
	var total_rad = deg_to_rad(angle_deg)
	
	for i in range(point_count + 1):
		var t = float(i) / point_count
		var a = start_angle + total_rad * t
		
		# 应用旋转
		var p_local = Vector2(cos(a), sin(a)) * r
		var p_rotated = p_local.rotated(global_rot)
		
		# 应用平移
		pts.append(p_rotated + offset)
		
	return pts

func _get_rect_points(size: Vector2, offset: Vector2, global_rot: float) -> PackedVector2Array:
	var half_w = size.x / 2.0 # Length, local X
	var half_h = size.y / 2.0 # Width, local Y
	
	# 本地坐标系的四个角：左上，右上，右下，左下
	var corners = [
		Vector2(half_w, -half_h),  # 右上 (Forward is X+)
		Vector2(half_w, half_h),   # 右下
		Vector2(-half_w, half_h),  # 左下
		Vector2(-half_w, -half_h)  # 左上
	]
	
	var pts = PackedVector2Array()
	for p in corners:
		pts.append(p.rotated(global_rot) + offset)
		
	return pts
