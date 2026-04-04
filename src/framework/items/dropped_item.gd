@tool
## 地面掉落物：可悬停高亮、右键拾取（由 [PlayScene] 与 [PlayerInputController] 协同）
##
## 整体缩放：调 [member 世界视觉缩放]（根节点 scale，图标/碰撞/影子/头顶 UI 与走向拾取环一起变）。图标最长边上限见 [member 图标最大边长像素]。
## [br]头顶文案为子节点 [Label]（[code]ItemNameLabel[/code]），可在编辑器中换 Theme / theme_type_variation / 字体与字号。
## [br]右键走向拾取时的椭圆指示环由子节点 [code]WalkPickupRing[/code] 绘制，参数见分组「走向拾取指示环」。
## [br][b]编辑器里看走向拾取环：[/b] 打开 [code]dropped_item.tscn[/code]，在 2D 视口即可预览；可在子节点 [code]WalkPickupRing[/code] 上关闭 [member DroppedItemWalkPickupRing.编辑器显示走向拾取环]。
## [br]稀有度表现：图标 [Sprite2D] 使用 GPU 描边 + 轻微脉冲（[code]dropped_item_rarity_glow.gdshader[/code]），刻意不做脚下光圈，避免与走向拾取环视觉冲突。
## [br][b]编辑器里调稀有度描边：[/b] 根节点分组「编辑器 · 稀有度描边预览」；可选「预览参数覆盖」微调描边/脉冲（仅编辑器里看得见，运行游戏仍按物品表稀有度计算）。
## [br][b]运行中调浓度：[/b] 根节点「稀有度描边效果」分组（倍率、自定义色）；改完后可调用 [method refresh_rarity_visual] 立即刷新材质。
class_name DroppedItemEntity
extends Node2D

const GameDataScript = preload("res://src/core/runtime/game_data.gd")
const ItemDataScript = preload("res://src/framework/items/item_data.gd")
const _GLOW_SHADER: Shader = preload("res://src/framework/items/dropped_item_rarity_glow.gdshader")

@export_group("外观缩放")
## 掉落物整体在世界中的视觉缩放。默认 **0.5** 与历史地面掉落尺寸一致；若场景里该导出项未正确写入（例如序列化异常），脚本默认仍能避免被放大成 1.0。
@export_range(0.35, 1.5, 0.01) var 世界视觉缩放: float = 0.5
## 物品图标纹理最长边（像素）的上限。超过则先等比缩小再乘 [member 世界视觉缩放]，避免大图标占满屏幕；与项目内原 36 像素档一致。
@export_range(16.0, 64.0, 1.0) var 图标最大边长像素: float = 36.0

@export_group("走向拾取指示环")
## 椭圆环未旋转时的水平半轴长度（逻辑单位）。略大于 [code]PickupArea[/code] 半径时，玩家容易看出可拾取范围。
@export_range(4.0, 96.0, 0.5) var 拾取环横向半径: float = 30.0
## 椭圆环未旋转时的垂直半轴。小于横向半径时呈「压扁」透视感，像贴在地面上。
@export_range(2.0, 64.0, 0.5) var 拾取环纵向半径: float = 14.0
## 整个椭圆绕中心的旋转角（弧度）。0 表示长轴水平；常用 ±0.2 做轻微倾斜。
@export_range(-3.14159, 3.14159, 0.01) var 拾取环旋转弧度: float = 0.0
## 环心相对 [code]WalkPickupRing[/code] 节点原点的平移。常用正 Y 把环移到图标脚下（例如 30）。
@export var 拾取环中心偏移: Vector2 = Vector2.ZERO
## 用多少条线段逼近椭圆；越大越圆滑，略增绘制开销。一般 40～72 即可。
@export_range(16, 96, 1) var 拾取环分段数: int = 56
## 椭圆周上每一小段的线宽（像素向粗细）。
@export_range(0.5, 8.0, 0.1) var 拾取环线宽: float = 2.5
## 沿环周方向流动的「波纹」重复次数；越大波纹越密。
@export_range(2.0, 16.0, 0.5) var 拾取环波纹周数: float = 6.0
## 波纹亮度低于该阈值的小段不画，形成断续、跑动的高亮段。调高则更「断」，调低则更连贯。
@export_range(0.0, 0.6, 0.01) var 拾取环波纹截断阈值: float = 0.38
## 高亮段沿环周「流动」的角速度感（与相位推进相乘）。0 为静止波纹。
@export_range(0.0, 2.0, 0.05) var 拾取环流动速度: float = 0.35
## 波纹亮段颜色（含透明度）。走向拾取激活时常显示偏亮的一段。
@export var 拾取环高亮色: Color = Color(1.0, 0.78, 0.2, 0.88)
## 波纹暗段颜色。与 [member 拾取环高亮色] 插值形成流动对比。
@export var 拾取环暗色: Color = Color(1.0, 0.78, 0.2, 0.22)
@export_subgroup("走向拾取环 · 运行对齐")
## 仅在**运行游戏**绘制走向拾取环时生效（[code]WalkPickupRing[/code] 的 [code]_draw[/code]），**编辑器里预览不乘**。单独打开 [code]dropped_item.tscn[/code] 时没有主 [Camera2D]、视口比例与战斗内不一致，容易出现「游戏里环比编辑器里显大」。默认略小于 1 以折中常见战斗视口；仍偏大则继续调低，偏小则调高（与主相机 zoom 改动的联动请在此一并微调）。
@export_range(0.15, 1.5, 0.01) var 走向拾取环游戏里绘制缩放: float = 0.58

@export_group("稀有度描边效果")
## 对本体着色、描边宽度、边缘加亮整体乘算；**1** 为内置默认强度。
@export_range(0.0, 3.0, 0.05) var 稀有度效果总倍率: float = 1.0:
	set(v):
		稀有度效果总倍率 = clampf(v, 0.0, 3.0)
		_notify_rarity_visual_changed()
## 在内部档位基础上，只放大「图标本体吃品质色」的程度；**1** 为默认。
@export_range(0.0, 2.5, 0.05) var 稀有度本体着色倍率: float = 1.0:
	set(v):
		稀有度本体着色倍率 = clampf(v, 0.0, 2.5)
		_notify_rarity_visual_changed()
## 相对内置公式的描边采样宽度倍率。
@export_range(0.35, 2.5, 0.05) var 稀有度描边宽度倍率: float = 1.0:
	set(v):
		稀有度描边宽度倍率 = clampf(v, 0.35, 2.5)
		_notify_rarity_visual_changed()
## 相对内置公式的外缘加亮（rim）倍率。
@export_range(0.35, 2.5, 0.05) var 稀有度边缘加亮倍率: float = 1.0:
	set(v):
		稀有度边缘加亮倍率 = clampf(v, 0.35, 2.5)
		_notify_rarity_visual_changed()
## 抛物飞行**起点**时，本体着色为「满强度」的比例；越大起飞时越浓。
@export_range(0.2, 1.0, 0.02) var 抛物稀有度起点强度比例: float = 0.72:
	set(v):
		抛物稀有度起点强度比例 = clampf(v, 0.2, 1.0)
		_notify_rarity_visual_changed()

@export_subgroup("稀有度 · 自定义颜色")
## 为 true 时，下面五色覆盖内置品质色（仍按物品表稀有度 **0～4** 选色）。
@export var 使用自定义稀有度颜色: bool = false:
	set(v):
		使用自定义稀有度颜色 = v
		_notify_rarity_visual_changed()
@export var 自定义颜色_普通: Color = Color(0.82, 0.82, 0.86, 1.0):
	set(v):
		自定义颜色_普通 = v
		_notify_rarity_visual_changed_custom_color()
@export var 自定义颜色_优秀: Color = Color(0.15, 0.95, 0.38, 1.0):
	set(v):
		自定义颜色_优秀 = v
		_notify_rarity_visual_changed_custom_color()
@export var 自定义颜色_稀有: Color = Color(0.22, 0.58, 1.0, 1.0):
	set(v):
		自定义颜色_稀有 = v
		_notify_rarity_visual_changed_custom_color()
@export var 自定义颜色_史诗: Color = Color(0.92, 0.32, 1.0, 1.0):
	set(v):
		自定义颜色_史诗 = v
		_notify_rarity_visual_changed_custom_color()
@export var 自定义颜色_传说: Color = Color(1.0, 0.58, 0.12, 1.0):
	set(v):
		自定义颜色_传说 = v
		_notify_rarity_visual_changed_custom_color()

@export_group("编辑器 · 稀有度描边预览")
## 仅在 Godot 编辑器中生效：给 [Sprite2D] 挂上稀有度描边 Shader，便于在 2D 视口里对齐效果。运行游戏时仍由物品数据里的稀有度驱动，不受此项影响。
@export var 编辑器启用稀有度描边预览: bool = true:
	set(v):
		编辑器启用稀有度描边预览 = v
		_notify_editor_rarity_preview_refresh()
## 预览用的稀有度档位：0 普通、1 优秀、2 稀有、3 史诗、4 传说（与 [enum ItemData.Rarity] 一致）。用于看颜色与默认描边粗细。
@export_range(0, 4) var 编辑器预览稀有度等级: int = 2:
	set(v):
		编辑器预览稀有度等级 = clampi(v, 0, 4)
		_notify_editor_rarity_preview_refresh()

@export_subgroup("预览参数覆盖")
## 描边采样宽度（像素级，对应 Shader 的 [code]outline_px[/code]）。**小于 0** 时按 [member 编辑器预览稀有度等级] 自动计算；**≥ 0** 时用你填的固定值做预览。
@export_range(-1.0, 5.0, 0.05) var 编辑器描边宽度覆盖: float = -1.0:
	set(v):
		编辑器描边宽度覆盖 = v
		_notify_editor_rarity_preview_refresh()
## 描边边缘加亮强度（对应 Shader 的 [code]rim_boost[/code]）。**小于 0** 为自动；**≥ 0** 为预览固定值。
@export_range(-1.0, 3.5, 0.05) var 编辑器描边强度覆盖: float = -1.0:
	set(v):
		编辑器描边强度覆盖 = v
		_notify_editor_rarity_preview_refresh()
## 亮度脉冲幅度（对应 [code]pulse_amt[/code]）。**小于 0** 用默认轻微呼吸；**≥ 0** 为预览值，过大可能刺眼。
@export_range(-1.0, 0.25, 0.01) var 编辑器脉冲幅度覆盖: float = -1.0:
	set(v):
		编辑器脉冲幅度覆盖 = v
		_notify_editor_rarity_preview_refresh()
## 脉冲频率（对应 [code]pulse_hz[/code]，约等于每秒周期数）。**小于 0** 用默认；**≥ 0** 为预览值。
@export_range(-1.0, 6.0, 0.05) var 编辑器脉冲频率覆盖: float = -1.0:
	set(v):
		编辑器脉冲频率覆盖 = v
		_notify_editor_rarity_preview_refresh()

var item_id: StringName = &""
var stack_count: int = 1

var _rarity_mat: ShaderMaterial = null
var _flight_trail: GPUParticles2D = null
var _current_rarity: int = 0
## 与 [method _apply_rarity_glow] 的 [code]on[/code] 同步，供 [method refresh_rarity_visual] 恢复开关状态。
var _rarity_glow_enabled_state: bool = true

var _pop_p0: Vector2 = Vector2.ZERO
var _pop_p1: Vector2 = Vector2.ZERO
var _pop_p2: Vector2 = Vector2.ZERO

static var _shared_trail_blob_tex: Texture2D = null

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _area: Area2D = $PickupArea
@onready var _name_label: Label = $ItemNameLabel
@onready var _walk_ring: Node2D = $WalkPickupRing

const HOVER_MODULATE: Color = Color(1.28, 1.22, 0.92, 1.0)
var _base_modulate: Color = Color.WHITE


func _ready() -> void:
	scale = Vector2.ONE * 世界视觉缩放
	if Engine.is_editor_hint():
		set_process(true)
	else:
		set_process(false)
	if _sprite:
		_base_modulate = _sprite.modulate
	if _area:
		_area.mouse_entered.connect(_on_mouse_entered)
		_area.mouse_exited.connect(_on_mouse_exited)
	if Engine.is_editor_hint():
		call_deferred("_refresh_editor_rarity_preview")


func _notify_rarity_visual_changed() -> void:
	if not is_inside_tree():
		return
	if Engine.is_editor_hint():
		_notify_editor_rarity_preview_refresh()
	else:
		call_deferred("_deferred_refresh_rarity_visual_runtime")


func _notify_rarity_visual_changed_custom_color() -> void:
	if not 使用自定义稀有度颜色:
		return
	_notify_rarity_visual_changed()


func _deferred_refresh_rarity_visual_runtime() -> void:
	if Engine.is_editor_hint():
		return
	refresh_rarity_visual()


func _notify_editor_rarity_preview_refresh() -> void:
	if not Engine.is_editor_hint():
		return
	if not is_inside_tree():
		return
	call_deferred("_refresh_editor_rarity_preview")


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		return
	var ring: CanvasItem = get_node_or_null("WalkPickupRing") as CanvasItem
	if ring:
		ring.queue_redraw()
	if 编辑器启用稀有度描边预览 and _sprite and _sprite.material is ShaderMaterial:
		_sprite.queue_redraw()


func _refresh_editor_rarity_preview() -> void:
	if not Engine.is_editor_hint():
		return
	if _sprite == null:
		_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _sprite == null:
		return
	if not 编辑器启用稀有度描边预览:
		_sprite.material = null
		_rarity_mat = null
		_sprite.queue_redraw()
		return
	_ensure_rarity_material()
	var r: int = clampi(编辑器预览稀有度等级, 0, 4)
	var c: Color = _effective_rarity_color(r)
	var o_px: float
	if 编辑器描边宽度覆盖 >= 0.0:
		o_px = 编辑器描边宽度覆盖
	else:
		o_px = _base_outline_px(r) * 稀有度描边宽度倍率 * 稀有度效果总倍率
	var r_boost: float
	if 编辑器描边强度覆盖 >= 0.0:
		r_boost = 编辑器描边强度覆盖
	else:
		r_boost = _base_rim_boost(r) * 稀有度边缘加亮倍率 * 稀有度效果总倍率
	var p_amt: float = 编辑器脉冲幅度覆盖 if 编辑器脉冲幅度覆盖 >= 0.0 else 0.08
	var p_hz: float = 编辑器脉冲频率覆盖 if 编辑器脉冲频率覆盖 >= 0.0 else 1.05
	_rarity_mat.set_shader_parameter(&"rarity_tint", c)
	_rarity_mat.set_shader_parameter(&"outline_px", o_px)
	_rarity_mat.set_shader_parameter(&"rim_boost", r_boost)
	_rarity_mat.set_shader_parameter(&"pulse_amt", p_amt)
	_rarity_mat.set_shader_parameter(&"pulse_hz", p_hz)
	_rarity_mat.set_shader_parameter(&"use_time_pulse", true)
	_rarity_mat.set_shader_parameter(&"body_rarity_mix", _effective_body_rarity_mix(r))
	_rarity_mat.set_shader_parameter(&"glow_enabled", true)
	_sprite.queue_redraw()


func setup(id: StringName, count: int, defer_rarity_glow: bool = false) -> void:
	item_id = id
	stack_count = maxi(1, count)
	if _sprite == null:
		_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _name_label == null:
		_name_label = get_node_or_null("ItemNameLabel") as Label
	if _walk_ring == null:
		_walk_ring = get_node_or_null("WalkPickupRing") as Node2D
	var tex: Texture2D = null
	var display_name: String = ""
	var base: ItemData = GameDataScript.get_item_data(item_id)
	if base:
		_current_rarity = int(base.rarity)
		display_name = base.item_name
		if base.icon:
			tex = base.icon
		elif base.icon_path != "":
			tex = load(base.icon_path) as Texture2D
	if _sprite:
		_sprite.texture = tex
		_sprite.centered = true
		if tex:
			var s: Vector2 = tex.get_size()
			var m: float = maxf(s.x, s.y)
			var cap: float = maxf(16.0, 图标最大边长像素)
			if m > cap:
				_sprite.scale = Vector2.ONE * (cap / m)
			else:
				_sprite.scale = Vector2.ONE
		_base_modulate = _sprite.modulate
	_apply_name_label(display_name, stack_count)
	if not defer_rarity_glow:
		_apply_rarity_glow(_current_rarity, true)
		_refresh_drop_shadow()


## 怪物 / 宝箱掉落：沿二次贝塞尔曲线自 [param from_world] 飞到 [param to_world]，带 GPU 粒子拖尾；落地后启用稀有度描边。
## [param flight_lateral] 左右偏移控制点（约 -1～1），同批多件时分叉弧线。
func play_spawn_pop(from_world: Vector2, to_world: Vector2, rarity: int, flight_lateral: float = 0.0) -> void:
	if Engine.is_editor_hint():
		global_position = to_world
		scale = Vector2.ONE * 世界视觉缩放
		_apply_rarity_glow(rarity, true)
		return
	global_position = from_world
	scale = Vector2.ZERO
	_current_rarity = rarity
	_apply_rarity_glow_progress(rarity, 0.0)
	_set_pickup_enabled(false)
	_pop_p0 = from_world
	_pop_p2 = to_world
	var delta: Vector2 = to_world - from_world
	var dist: float = delta.length()
	var mid: Vector2 = (from_world + to_world) * 0.5
	var perp: Vector2 = Vector2(-delta.y, delta.x)
	if perp.length_squared() < 1e-4:
		perp = Vector2.RIGHT
	else:
		perp = perp.normalized()
	var arc_h: float = clampf(dist * 0.46, 56.0, 220.0)
	var lateral_px: float = clampf(dist * 0.28, 18.0, 92.0) * clampf(flight_lateral, -1.2, 1.2)
	_pop_p1 = mid + Vector2(0.0, -arc_h * 0.92) + perp * lateral_px
	_configure_flight_trail(rarity)
	_set_flight_trail_emitting(true)
	var tw: Tween = create_tween()
	tw.tween_method(_tick_spawn_pop_motion, 0.0, 1.0, 0.58).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	await tw.finished
	_set_flight_trail_emitting(false)
	_schedule_discard_flight_trail()
	global_position = to_world
	scale = Vector2.ONE * 世界视觉缩放
	_apply_rarity_glow(rarity, true)
	_set_pickup_enabled(true)
	_refresh_drop_shadow()


func _refresh_drop_shadow() -> void:
	var sc: Node = get_node_or_null("ShadowComponent")
	if sc != null and sc.has_method("refresh_shadow"):
		(sc as Object).call("refresh_shadow")


func _tick_spawn_pop_motion(t: float) -> void:
	var u: float = 1.0 - t
	global_position = _pop_p0 * (u * u) + _pop_p1 * (2.0 * u * t) + _pop_p2 * (t * t)
	var s0: float = 世界视觉缩放
	var sc: float
	if t < 0.16:
		sc = lerpf(0.0, s0 * 1.08, smoothstep(0.0, 1.0, t / 0.16))
	else:
		sc = lerpf(s0 * 1.08, s0, smoothstep(0.0, 1.0, (t - 0.16) / (1.0 - 0.16)))
	scale = Vector2.ONE * sc
	_apply_rarity_glow_progress(_current_rarity, t)


func set_walk_pickup_pending(active: bool) -> void:
	if _walk_ring == null:
		_walk_ring = get_node_or_null("WalkPickupRing") as Node2D
	if _walk_ring and _walk_ring.has_method("set_ring_active"):
		_walk_ring.call("set_ring_active", active)


func refresh_world_label() -> void:
	if _name_label == null:
		_name_label = get_node_or_null("ItemNameLabel") as Label
	var nm: String = ""
	var base2: ItemData = GameDataScript.get_item_data(item_id)
	if base2:
		nm = base2.item_name
		_current_rarity = int(base2.rarity)
	_apply_name_label(nm, stack_count)
	if not Engine.is_editor_hint():
		_apply_rarity_glow(_current_rarity, true)


func _set_pickup_enabled(on: bool) -> void:
	if _area == null:
		_area = get_node_or_null("PickupArea") as Area2D
	if _area:
		_area.set_deferred(&"monitorable", on)
		_area.set_deferred(&"monitoring", on)


func _ensure_rarity_material() -> void:
	if _rarity_mat != null:
		return
	if _sprite == null:
		_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _sprite == null:
		return
	_rarity_mat = ShaderMaterial.new()
	_rarity_mat.shader = _GLOW_SHADER
	_sprite.material = _rarity_mat


func _rarity_body_mix(r: int) -> float:
	var rr: int = clampi(r, 0, 4)
	if rr <= int(ItemDataScript.Rarity.COMMON):
		return 0.0
	# 1～4 档（优秀→传说）逐步提高浓度，便于一眼区分
	return lerpf(0.28, 0.55, float(rr - 1) / 3.0)


func _base_outline_px(rarity_idx: int) -> float:
	return 2.35 + float(clampi(rarity_idx, 0, 4)) * 0.48


func _base_rim_boost(rarity_idx: int) -> float:
	return 1.65 + float(clampi(rarity_idx, 0, 4)) * 0.55


func _effective_body_rarity_mix(r: int) -> float:
	var raw: float = _rarity_body_mix(r) * 稀有度本体着色倍率 * 稀有度效果总倍率
	return clampf(raw, 0.0, 0.65)


func _effective_rarity_color(r: int) -> Color:
	var rr: int = clampi(r, 0, 4)
	if 使用自定义稀有度颜色:
		match rr:
			int(ItemDataScript.Rarity.COMMON):
				return 自定义颜色_普通
			int(ItemDataScript.Rarity.UNCOMMON):
				return 自定义颜色_优秀
			int(ItemDataScript.Rarity.RARE):
				return 自定义颜色_稀有
			int(ItemDataScript.Rarity.EPIC):
				return 自定义颜色_史诗
			_:
				return 自定义颜色_传说
	return _rarity_color(rr)


func _rarity_color(r: int) -> Color:
	match clampi(r, 0, 4):
		int(ItemDataScript.Rarity.COMMON):
			return Color(0.82, 0.82, 0.86, 1.0)
		int(ItemDataScript.Rarity.UNCOMMON):
			return Color(0.15, 0.95, 0.38, 1.0)
		int(ItemDataScript.Rarity.RARE):
			return Color(0.22, 0.58, 1.0, 1.0)
		int(ItemDataScript.Rarity.EPIC):
			return Color(0.92, 0.32, 1.0, 1.0)
		_:
			return Color(1.0, 0.58, 0.12, 1.0)


func _apply_rarity_glow(rarity: int, on: bool) -> void:
	if _sprite == null:
		_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _sprite == null:
		return
	_ensure_rarity_material()
	_rarity_glow_enabled_state = on
	var r: int = clampi(rarity, 0, 4)
	var c: Color = _effective_rarity_color(r)
	var o_px: float = _base_outline_px(r) * 稀有度描边宽度倍率 * 稀有度效果总倍率
	var r_boost: float = _base_rim_boost(r) * 稀有度边缘加亮倍率 * 稀有度效果总倍率
	_rarity_mat.set_shader_parameter(&"rarity_tint", c)
	_rarity_mat.set_shader_parameter(&"rim_boost", r_boost)
	_rarity_mat.set_shader_parameter(&"outline_px", o_px)
	_rarity_mat.set_shader_parameter(&"pulse_amt", 0.1)
	_rarity_mat.set_shader_parameter(&"pulse_hz", 1.05)
	_rarity_mat.set_shader_parameter(&"use_time_pulse", false)
	_rarity_mat.set_shader_parameter(&"body_rarity_mix", _effective_body_rarity_mix(r))
	_rarity_mat.set_shader_parameter(&"glow_enabled", on)


## 抛物飞行中：自起点即有描边（约半强度），随 [param flight_t]（0～1）过渡到落地满强度，避免「落地瞬间才变色」。
func _apply_rarity_glow_progress(rarity: int, flight_t: float) -> void:
	if _sprite == null:
		_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _sprite == null:
		return
	_ensure_rarity_material()
	var r: int = clampi(rarity, 0, 4)
	var c: Color = _effective_rarity_color(r)
	var o_scaled: float = _base_outline_px(r) * 稀有度描边宽度倍率 * 稀有度效果总倍率
	var rb_scaled: float = _base_rim_boost(r) * 稀有度边缘加亮倍率 * 稀有度效果总倍率
	var u: float = clampf(flight_t, 0.0, 1.0)
	var k: float = lerpf(0.58, 1.0, smoothstep(0.0, 1.0, u))
	var o_k: float = lerpf(0.75, 1.0, u)
	_rarity_mat.set_shader_parameter(&"rarity_tint", c)
	_rarity_mat.set_shader_parameter(&"rim_boost", rb_scaled * k)
	_rarity_mat.set_shader_parameter(&"outline_px", o_scaled * o_k)
	_rarity_mat.set_shader_parameter(&"pulse_amt", 0.1)
	_rarity_mat.set_shader_parameter(&"pulse_hz", 1.05)
	_rarity_mat.set_shader_parameter(&"use_time_pulse", false)
	var bm: float = _effective_body_rarity_mix(r)
	_rarity_mat.set_shader_parameter(
		&"body_rarity_mix", lerpf(bm * 抛物稀有度起点强度比例, bm, u)
	)
	_rarity_mat.set_shader_parameter(&"glow_enabled", true)


## 按当前检视器上的倍率、自定义色与 [member _current_rarity] 重算并写入 Shader。导出项变更时会自动 deferred 调用；若脚本里改过稀有度或材质被外部替换，可主动调用。
func refresh_rarity_visual() -> void:
	if _sprite == null:
		_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _sprite == null:
		return
	_ensure_rarity_material()
	if Engine.is_editor_hint():
		if 编辑器启用稀有度描边预览:
			_refresh_editor_rarity_preview()
		return
	_apply_rarity_glow(_current_rarity, _rarity_glow_enabled_state)


func _trail_blob_texture() -> Texture2D:
	if _shared_trail_blob_tex != null:
		return _shared_trail_blob_tex
	var g: Gradient = Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	var gt: GradientTexture2D = GradientTexture2D.new()
	gt.gradient = g
	gt.width = 16
	gt.height = 16
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	_shared_trail_blob_tex = gt
	return gt


func _schedule_discard_flight_trail() -> void:
	if _flight_trail == null:
		return
	var trail: GPUParticles2D = _flight_trail
	var wait_sec: float = trail.lifetime + 0.12
	_flight_trail = null
	var tree: SceneTree = get_tree()
	if tree == null:
		trail.queue_free()
		return
	tree.create_timer(wait_sec).timeout.connect(_free_flight_trail_node.bind(trail))


func _free_flight_trail_node(trail: Node) -> void:
	if is_instance_valid(trail):
		trail.queue_free()


func _ensure_flight_trail() -> void:
	if _flight_trail != null:
		return
	var gp: GPUParticles2D = GPUParticles2D.new()
	gp.name = "DropFlightTrail"
	gp.z_index = -3
	gp.local_coords = false
	gp.texture = _trail_blob_texture()
	gp.amount = 28
	gp.lifetime = 0.28
	gp.explosiveness = 0.0
	gp.randomness = 0.35
	gp.visibility_rect = Rect2(-640, -720, 1280, 1200)
	gp.emitting = false

	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.0)])
	var grad_tex: GradientTexture1D = GradientTexture1D.new()
	grad_tex.gradient = grad

	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.particle_flag_disable_z = true
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	pm.direction = Vector3.ZERO
	pm.spread = 0.0
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = 0.0
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.22
	pm.scale_max = 0.52
	pm.color = Color.WHITE
	pm.color_ramp = grad_tex
	gp.process_material = pm
	var blend_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	blend_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	gp.material = blend_mat
	add_child(gp)
	_flight_trail = gp


func _configure_flight_trail(rarity: int) -> void:
	_ensure_flight_trail()
	if _flight_trail == null:
		return
	var c: Color = _effective_rarity_color(clampi(rarity, 0, 4))
	c.a = 1.0
	var pm: Material = _flight_trail.process_material
	if pm is ParticleProcessMaterial:
		(pm as ParticleProcessMaterial).color = Color(c.r * 1.15, c.g * 1.15, c.b * 1.15, 1.0)


func _set_flight_trail_emitting(on: bool) -> void:
	_ensure_flight_trail()
	if _flight_trail:
		_flight_trail.emitting = on


func _apply_name_label(display_name: String, stack: int) -> void:
	if _name_label == null:
		return
	if display_name.is_empty():
		_name_label.text = ""
		_name_label.visible = false
		return
	_name_label.visible = true
	if stack > 1:
		_name_label.text = "%s x%d" % [display_name, stack]
	else:
		_name_label.text = display_name


func _on_mouse_entered() -> void:
	if _sprite:
		_sprite.modulate = HOVER_MODULATE


func _on_mouse_exited() -> void:
	if _sprite:
		_sprite.modulate = _base_modulate
