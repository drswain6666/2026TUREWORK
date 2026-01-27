## 审判旋转宝剑表现 (Judgment Sword Manifest)
##
## 盖伦E技能的视觉表现：宝剑围绕角色旋转。
## [br]宝剑会持续旋转，直到技能结束。
class_name JudgmentSwordManifest
extends AbilityManifest

## 宝剑Sprite节点
@onready var sword_sprite: Sprite2D = $SwordSprite

## 触发盒生成器
@onready var hitbox_spawner: HitboxSpawner = $HitboxSpawner

## 旋转速度（度/秒）
@export var rotation_speed: float = 360.0

## 旋转半径（像素）
@export var orbit_radius: float = 50.0

## 当前旋转角度（弧度）
var _current_angle: float = 0.0

## 施法者实体引用
var _caster: Node2D = null

## 生成的触发盒引用
var _generated_hitbox: Hitbox = null


func _activate(_context: AbilityContext) -> void:
	# 使用基类的 context 变量（已在 activate() 中设置）
	_caster = context.caster as Node2D
	if not _caster:
		push_warning("[JudgmentSwordManifest] 施法者不是 Node2D")
		return
	
	# 初始位置：在角色右侧
	_current_angle = 0.0
	_update_position()
	
	# 生成触发盒（跟随宝剑）
	if hitbox_spawner:
		var caster_team = "Neutral"
		var hurtbox = _caster.get_component(Hurtbox)
		if hurtbox:
			caster_team = hurtbox.team
		elif _caster.is_in_group("character"):
			caster_team = "Character"
		elif _caster.is_in_group("enemy"):
			caster_team = "Enemy"
		
		# 直接传递 ability 引用确保能正确获取 damage_strategy
		_generated_hitbox = hitbox_spawner.spawn_hitbox(caster_team, context.ability if context else null)
		if _generated_hitbox:
			# 触发盒会跟随宝剑的位置和旋转（因为 HitboxSpawner 是宝剑的子节点）
			_generated_hitbox.monitoring = true
			_generated_hitbox.monitorable = false
	
	# 开始旋转
	set_process(true)


func _process(delta: float) -> void:
	if not _caster or not is_instance_valid(_caster):
		queue_free()
		return
	
	# 更新旋转角度（逆时针旋转）
	_current_angle += deg_to_rad(rotation_speed) * delta
	
	# 更新位置和朝向
	_update_position()
	_update_rotation()
	
	# 更新触发盒旋转（跟随宝剑朝向）
	if _generated_hitbox and is_instance_valid(_generated_hitbox):
		_generated_hitbox.rotation = sword_sprite.rotation if sword_sprite else 0.0


## 更新宝剑位置（围绕角色旋转）
func _update_position() -> void:
	if not _caster:
		return
	
	# 计算轨道位置
	var offset = Vector2(cos(_current_angle), sin(_current_angle)) * orbit_radius
	global_position = _caster.global_position + offset


## 更新宝剑旋转（修正图片的斜45度）
func _update_rotation() -> void:
	if not sword_sprite:
		return
	
	# 宝剑应该垂直于轨道方向（指向旋转中心）
	# 图片是斜45度（从右上到左下），所以需要减去45度（π/4）来修正
	# 轨道方向是 _current_angle，垂直于轨道方向是 _current_angle + PI/2
	var tangent_angle = _current_angle + PI / 2.0  # 垂直于半径方向（指向中心）
	var corrected_angle = tangent_angle - deg_to_rad(45.0)  # 修正图片的斜45度
	sword_sprite.rotation = corrected_angle


## 停用表现
func deactivate() -> void:
	set_process(false)
	
	# 销毁触发盒
	if _generated_hitbox and is_instance_valid(_generated_hitbox):
		_generated_hitbox.queue_free()
		_generated_hitbox = null
	
	queue_free()
