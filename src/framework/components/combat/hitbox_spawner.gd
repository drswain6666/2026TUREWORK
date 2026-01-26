@tool
class_name HitboxSpawner
extends Node2D

## 伤害判定盒生成器 (Hitbox Spawner)
## 负责在运行时动态生成 Hitbox 和 CollisionPolygon2D。
## 支持在编辑器中预览形状，并由 AbilityManifest 从数据配置中驱动。

enum ShapeType {
	SECTOR,    ## 扇形
	CIRCLE,    ## 圆形
	RECTANGLE  ## 矩形
}

enum TargetMode {
	OPPONENT,  ## 敌对：打对方阵营
	ALLY,      ## 友方：打相同阵营 (用于增益/治疗，需配合逻辑)
	ALL        ## 全选：无差别攻击
}

# --- 战斗配置 (从 Ability 组件自动获取，不再本地存储) ---
@export_group("Targeting")
## 触发阵营模式 (敌对: 自动指向对方阵营 | 友方: 指向相同阵营 | 全部: 无差别攻击)
@export var target_team_mode: TargetMode = TargetMode.OPPONENT

# --- 形状配置 ---
@export_group("Shape Config")
## 碰撞盒形状类型
@export var shape_type: ShapeType = ShapeType.SECTOR:
	set(value):
		shape_type = value
		queue_redraw()

## 整体坐标偏移
@export var center_offset: Vector2 = Vector2.ZERO:
	set(value):
		center_offset = value
		queue_redraw()

## 旋转偏移 (角度)
@export var rotation_offset_deg: float = 0.0:
	set(value):
		rotation_offset_deg = value
		queue_redraw()

# --- 尺寸参数 ---
@export_group("Dimensions")

## 备用伤害（当没有 DamageComponent 时使用）
@export var damage_fallback: float = 10.0

## 备用击退力
@export var knockback_fallback: float = 0.0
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

## 生成的 Hitbox 引用
var spawned_hitbox: Hitbox

## 自动管理模式下的活动 Hitbox (用于直接挂载在 Ability 下的情况)
var active_hitbox: Hitbox

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	
	# 检查是否直接挂载在 Ability 下，开启自动管理模式
	var p = get_parent()
	if p is Ability:
		p.hitbox_toggle_changed.connect(_on_ability_hitbox_toggle)
		# 初始状态同步
		_on_ability_hitbox_toggle(p.hitbox_toggle)

func _process(_delta: float) -> void:
	if Engine.is_editor_hint(): return
	
	# 自动跟随实体的朝向旋转 (仅在自动管理模式下生效)
	if active_hitbox and is_instance_valid(active_hitbox):
		var ent = _get_caster_entity()
		if ent and ent.facing_direction.length() > 0.01:
			# 如果 Hitbox 的父节点是 Entity，需要加上配置的旋转偏移
			active_hitbox.rotation = ent.facing_direction.angle() + deg_to_rad(rotation_offset_deg)

func _on_ability_hitbox_toggle(state: bool):
	if state:
		# 自动获取阵营
		var team = "Neutral"
		var ent = _get_caster_entity()
		var hurtbox = ent.get_component(Hurtbox)
		if ent and hurtbox:
			team = hurtbox.team

		if not active_hitbox:
			active_hitbox = spawn_hitbox(team)
		else:
			# 每次开启时重新同步一次战斗数据，防止数值在运行时变化没更新
			_refresh_hitbox_data(active_hitbox)
		
		active_hitbox.monitoring = true
		active_hitbox.monitorable = true
	else:
		if active_hitbox:
			active_hitbox.monitoring = false
			active_hitbox.monitorable = false

## 内部方法：递归向上寻找负责施法的实体
func _get_caster_entity() -> Entity:
	return NodeUtils.get_first_parent_of_type(self, Entity)

## 内部方法：从 Ability 重新提取并同步数据到既存的 Hitbox
func _refresh_hitbox_data(hitbox: Hitbox):
	var ability = NodeUtils.get_first_parent_of_type(self, Ability)
	if not ability: return
	
	var damage_data = DamageData.new()
	damage_data.amount = damage_fallback
	damage_data.knockback_force = knockback_fallback
	
	ability.populate_combat_data(damage_data)
	
	hitbox.damage_amount = damage_data.amount
	hitbox.knockback_force = damage_data.knockback_force
	hitbox.hit_effect_data = damage_data.hit_effect

## 核心方法：执行生成过程
func spawn_hitbox(caster_team: String = "Neutral") -> Hitbox:
	# 0. 尝试多路径获取 Ability 数据源
	var ability: Ability = null
	
	# 路径 A: 通过 AbilityManifest
	var manifest = owner as AbilityManifest
	if not manifest:
		var p = get_parent()
		while p and not (p is AbilityManifest):
			p = p.get_parent()
		manifest = p as AbilityManifest
	
	if manifest and manifest.context:
		ability = manifest.context.ability
	
	# 路径 B: 直接向上寻找 Ability (兼容怪物直接挂载方案)
	if not ability:
		var p = get_parent()
		while p and not (p is Ability):
			p = p.get_parent()
		ability = p as Ability

	# 1. 创建载荷模板
	var damage_data = DamageData.new()
	damage_data.amount = damage_fallback
	damage_data.knockback_force = knockback_fallback
	
	# 2. 注入数据
	if ability:
		ability.populate_combat_data(damage_data)

	# 3. 创建 Hitbox 节点
	var hitbox = Hitbox.new()
	hitbox.name = "Hitbox" 
	hitbox.damage_amount = damage_data.amount
	hitbox.knockback_force = damage_data.knockback_force
	hitbox.hit_effect_data = damage_data.hit_effect
	
	# 阵营逻辑映射
	match target_team_mode:
		TargetMode.OPPONENT:
			hitbox.team = caster_team # 我代表我方阵营说话，物理层会自动去找敌对层
		TargetMode.ALLY:
			# 逻辑上：如果要打友方，由于 Hitbox 逻辑是相同阵营不触发，
			# 所以我们要“伪装”成敌对阵营去撞友方。
			hitbox.team = "Enemy" if caster_team == "Player" else "Player"
		TargetMode.ALL:
			hitbox.team = "Neutral"
	
	# 设置 Hitbox 为监控模式
	hitbox.monitoring = true
	hitbox.monitorable = false
	
	# 3. 创建物理形状
	var poly = CollisionPolygon2D.new()
	poly.name = "CollisionPolygon2D"
	poly.polygon = _generate_points()
	
	# 4. 组装并添加到场景
	# 修复：如果 HitboxSpawner 挂在 Ability (Node) 下，需要将 Hitbox 添加到 Entity 身上
	# 这样才能获得正确的空间位置
	var entity = _get_caster_entity()
	var target_parent: Node = self
	
	# 检查是否挂在非空间节点下（如 Ability 是 Node 类型）
	if entity and not (get_parent() is Node2D):
		target_parent = entity
		entity.add_child(hitbox)
		hitbox.add_child(poly)
		
		# 使用 Entity 的位置加上配置的偏移
		hitbox.position = center_offset + position
		
		# 初始旋转对齐实体朝向
		if entity.facing_direction.length() > 0.01:
			hitbox.rotation = entity.facing_direction.angle() + deg_to_rad(rotation_offset_deg)
	else:
		# 如果挂在 Manifest 或其他 Node2D 下，作为子节点添加
		add_child(hitbox)
		hitbox.add_child(poly)
		hitbox.position = center_offset
	
	spawned_hitbox = hitbox
	return hitbox

## 编辑器绘制预览
func _draw() -> void:
	if not Engine.is_editor_hint():
		return
		
	var points = _generate_points()
	if points.size() > 2:
		# 绘制半透明填充
		draw_colored_polygon(points, Color(0, 1, 1, 0.3))
		# 绘制轮廓
		points.append(points[0]) # 闭合
		draw_polyline(points, Color(0, 1, 1, 0.8), 2.0)
		
	# 绘制中心点
	draw_circle(center_offset, 3, Color.YELLOW)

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
			
	return points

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
