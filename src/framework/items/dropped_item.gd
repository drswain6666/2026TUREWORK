@tool
## 地面掉落物：可悬停高亮、右键拾取（由 [PlayScene] 与 [PlayerInputController] 协同）
##
## 整体缩小：调 [member world_visual_scale]（根节点 scale，图标/碰撞/影子/头顶 UI 与流动环一起缩）。图标最长边上限见 [member icon_max_screen_px]。
## [br]头顶文案为根下 [Label]（[code]ItemNameLabel[/code]），可在编辑器中换 Theme / theme_type_variation / 字体与字号。
## [br]右键走向拾取时的指示环由子节点 [code]WalkPickupRing[/code] 绘制，形状与颜色见「走向拾取指示环」导出项。
## [br][b]编辑器里怎么看指示环：[/b] 打开 [code]dropped_item.tscn[/code]，在 2D 视口即可看到（根节点为 [code]@tool[/code]，会驱动子节点刷新）。子节点 [code]WalkPickupRing[/code] 上可关闭 [code]editor_preview_pickup_ring[/code] 以隐藏预览。
class_name DroppedItemEntity
extends Node2D

const ItemCatalogScript = preload("res://src/core/item_catalog.gd")

## 根节点统一缩放（1 = 当前默认大小；0.65～0.8 常见为「更小掉落物」）
@export_range(0.35, 1.5, 0.01) var world_visual_scale: float = 1.0
## 贴图最长边超过该值会按比例缩小后再乘 [member world_visual_scale]（像素向逻辑单位，与项目里原 36 一致）
@export_range(16.0, 64.0, 1.0) var icon_max_screen_px: float = 36.0

@export_group("走向拾取指示环")
## 椭圆水平半轴（未旋转前）；通常略大于拾取碰撞半径。
@export_range(4.0, 96.0, 0.5) var walk_pickup_ring_radius_x: float = 30.0
## 椭圆垂直半轴；小于 [member walk_pickup_ring_radius_x] 时呈「压扁」透视感。
@export_range(2.0, 64.0, 0.5) var walk_pickup_ring_radius_y: float = 14.0
## 椭圆整体旋转（弧度），0 为长轴水平。
@export_range(-3.14159, 3.14159, 0.01) var walk_pickup_ring_rotation: float = 0.0
## 环心在 [code]WalkPickupRing[/code] 局部坐标下的平移（相对掉落物原点再细调脚下位置）。
@export var walk_pickup_ring_offset: Vector2 = Vector2.ZERO
@export_range(16, 96, 1) var walk_pickup_ring_segments: int = 56
@export_range(0.5, 8.0, 0.1) var walk_pickup_ring_line_width: float = 2.5
## 流动波纹沿环周重复次数（越大越密）。
@export_range(2.0, 16.0, 0.5) var walk_pickup_ring_wave_cycles: float = 6.0
## 低于此亮度的分段不绘制（形成断续流动感）。
@export_range(0.0, 0.6, 0.01) var walk_pickup_ring_wave_cutoff: float = 0.38
## 环沿参数角旋转速度（与旧版圆弧相位一致的量级）。
@export_range(0.0, 2.0, 0.05) var walk_pickup_ring_spin_speed: float = 0.35
@export var walk_pickup_ring_color_bright: Color = Color(1.0, 0.78, 0.2, 0.88)
@export var walk_pickup_ring_color_dim: Color = Color(1.0, 0.78, 0.2, 0.22)

var item_id: StringName = &""
var stack_count: int = 1

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _area: Area2D = $PickupArea
@onready var _name_label: Label = $ItemNameLabel
@onready var _walk_ring: Node2D = $WalkPickupRing

const HOVER_MODULATE: Color = Color(1.28, 1.22, 0.92, 1.0)
var _base_modulate: Color = Color.WHITE


func _ready() -> void:
	scale = Vector2.ONE * world_visual_scale
	if Engine.is_editor_hint():
		set_process(true)
	else:
		set_process(false)
	if _sprite:
		_base_modulate = _sprite.modulate
	if _area:
		_area.mouse_entered.connect(_on_mouse_entered)
		_area.mouse_exited.connect(_on_mouse_exited)


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		return
	var ring: CanvasItem = get_node_or_null("WalkPickupRing") as CanvasItem
	if ring:
		ring.queue_redraw()


func setup(id: StringName, count: int) -> void:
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
	var base: ItemData = ItemCatalogScript.get_item_data(item_id)
	if base:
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
			var cap: float = maxf(16.0, icon_max_screen_px)
			if m > cap:
				_sprite.scale = Vector2.ONE * (cap / m)
			else:
				_sprite.scale = Vector2.ONE
		_base_modulate = _sprite.modulate
	_apply_name_label(display_name, stack_count)


func set_walk_pickup_pending(active: bool) -> void:
	if _walk_ring == null:
		_walk_ring = get_node_or_null("WalkPickupRing") as Node2D
	if _walk_ring and _walk_ring.has_method("set_ring_active"):
		_walk_ring.call("set_ring_active", active)


func refresh_world_label() -> void:
	if _name_label == null:
		_name_label = get_node_or_null("ItemNameLabel") as Label
	var nm: String = ""
	var base2: ItemData = ItemCatalogScript.get_item_data(item_id)
	if base2:
		nm = base2.item_name
	_apply_name_label(nm, stack_count)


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
