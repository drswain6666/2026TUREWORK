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

# --- 战斗参数 ---
@export_group("Combat Config")
## 基础伤害值
@export var damage: float = 10.0
## 击退力度
@export var knockback: float = 0.0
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

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	# 保持 visible = true，否则 Godot 的 Debug Collision Shapes 也无法显示生成的子节点
	pass

## 核心方法：执行生成过程
func spawn_hitbox(caster_team: String = "Neutral") -> Hitbox:
	# 1. 创建 Hitbox 节点
	var hitbox = Hitbox.new()
	hitbox.name = "Hitbox" # 名字为了调试好看
	hitbox.damage_amount = damage
	hitbox.knockback_force = knockback
	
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
	
	# 2. 创建物理形状
	var poly = CollisionPolygon2D.new()
	poly.name = "CollisionPolygon2D"
	poly.polygon = _generate_points()
	
	# 3. 组装并添加到场景
	# 注意：为了让 Hitbox 跟随 Manifest 移动，它应该作为我们的父类(Manifest)的子节点，或者直接作为我们的子节点
	# 如果 HitboxSpawner 本身在 Manifest 下，作为子节点最方便
	add_child(hitbox)
	hitbox.add_child(poly)
	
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
