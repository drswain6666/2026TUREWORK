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
@export_group("尺寸参数")

## 备用伤害（当没有 damage_strategy 时使用，仅用于 fallback）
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


## 从另一 Spawner 复制形状、目标模式与 fallback（用于运行时克隆编辑器内摆好的模板，如内嵌被动爆炸）。
func copy_shape_settings_from(other: HitboxSpawner) -> void:
	if other == null:
		return
	target_team_mode = other.target_team_mode
	shape_type = other.shape_type
	center_offset = other.center_offset
	rotation_offset_deg = other.rotation_offset_deg
	radius = other.radius
	sector_angle = other.sector_angle
	rect_size = other.rect_size
	damage_fallback = other.damage_fallback
	knockback_fallback = other.knockback_fallback
	queue_redraw()


## 生成的 Hitbox 引用
var spawned_hitbox: Hitbox

## 自动管理模式下的活动 Hitbox (用于直接挂载在 Ability 下的情况)
var active_hitbox: Hitbox

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	set_process(false)
	# 检查是否直接挂载在 Ability 下，开启自动管理模式
	var p = get_parent()
	if p is Ability:
		p.hitbox_toggle_changed.connect(_on_ability_hitbox_toggle)
		# 初始状态同步
		_on_ability_hitbox_toggle(p.hitbox_toggle)

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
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
		
		active_hitbox.set_deferred("monitoring", true)
		active_hitbox.set_deferred("monitorable", true)
	else:
		if active_hitbox:
			active_hitbox.set_deferred("monitoring", false)
			active_hitbox.set_deferred("monitorable", false)
		set_process(false)

## 内部方法：递归向上寻找负责施法的实体
func _get_caster_entity() -> Entity:
	# 优先从 AbilityManifest.context 获取施法者（最可靠）
	var manifest: AbilityManifest = null
	var p = get_parent()
	while p and not (p is AbilityManifest):
		p = p.get_parent()
	manifest = p as AbilityManifest
	
	if manifest and manifest.context:
		var caster = manifest.context.caster
		if is_instance_valid(caster) and caster is Entity:
			return caster as Entity
	
	# Fallback: 向上查找 Entity（兼容直接挂载在 Ability 下的情况）
	return NodeUtils.get_first_parent_of_type(self, Entity)


## 击退：优先 [AbilityStats.parameters.knockback_force]（>0），否则 [member knockback_fallback]
func _resolve_hitbox_knockback(ability: Ability) -> float:
	if ability and ability.stats:
		var params: Dictionary = ability.stats.parameters
		if params.has("knockback_force"):
			var kbf: float = float(params["knockback_force"])
			if kbf > 0.0:
				return kbf
	return knockback_fallback


func _deferred_add_hitbox_to_parent(hitbox: Hitbox, parent_node: Node, local_position: Vector2, local_rotation: float) -> void:
	if not is_instance_valid(hitbox) or not is_instance_valid(parent_node):
		return
	hitbox.position = local_position
	hitbox.rotation = local_rotation
	parent_node.add_child(hitbox)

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
		# Fallback：使用旧逻辑（从 parameters 读取或使用 fallback）
		var damage_val = damage_fallback
		if ability.stats and ability.stats.parameters.has("damage"):
			damage_val = ability.stats.parameters["damage"]
		elif ability.stats and ability.stats.parameters.has("base_damage"):
			damage_val = ability.stats.parameters["base_damage"]
		
		hitbox.damage_amount = damage_val
		hitbox.damage_strategy = null
	
	# 同步其他属性（击退、打击效果等）
	hitbox.knockback_force = _resolve_hitbox_knockback(ability)
	# hit_effect_data 保持原值，不在这里修改

## 核心方法：执行生成过程
## @param caster_team: 施法者阵营
## @param ability_override: 可选的 Ability 引用（如果提供，直接使用，跳过查找）
## @param caster_entity_override: 无 Manifest/Entity 父链时（如事件里临时生成的 Spawner）传入施法者实体
## @param pulse_overlap_only: 为真时 [Hitbox] 不连接 [signal Area2D.area_entered]，仅由调用方 [method Hitbox.apply_overlapping_hurtboxes_now] 做一次结算（手雷落地爆炸等）。
func spawn_hitbox(caster_team: String = "Neutral", ability_override: Ability = null, caster_entity_override: Entity = null, pulse_overlap_only: bool = false) -> Hitbox:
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
		# Fallback：使用旧逻辑（从 parameters 读取或使用 fallback）
		var damage_val = damage_fallback
		if ability and ability.stats:
			if ability.stats.parameters.has("damage"):
				damage_val = ability.stats.parameters["damage"]
			elif ability.stats.parameters.has("base_damage"):
				damage_val = ability.stats.parameters["base_damage"]
		
		hitbox.damage_amount = damage_val
		hitbox.damage_strategy = null
	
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
	# monitoring / monitorable 由 Hitbox._ready 内 set_deferred 设置。
	var local_pos: Vector2 = center_offset
	var local_rot: float = 0.0
	
	if caster_entity and not (get_parent() is Node2D):
		local_pos = center_offset + position
		if caster_entity.facing_direction.length() > 0.01:
			local_rot = caster_entity.facing_direction.angle() + deg_to_rad(rotation_offset_deg)
		call_deferred("_deferred_add_hitbox_to_parent", hitbox, caster_entity, local_pos, local_rot)
	else:
		call_deferred("_deferred_add_hitbox_to_parent", hitbox, self, center_offset, 0.0)
	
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
