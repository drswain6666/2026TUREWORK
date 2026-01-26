## 技能按钮 (Spell Button)
##
## HUD 上的技能图标按钮，显示技能图标、冷却时间和快捷键。
## [br]支持主动技能和被动技能的不同显示样式。
## [br][br]
## [b]功能：[/b]
## [br]• 显示技能图标和冷却进度
## [br]• 支持键盘快捷键绑定
## [br]• 被动技能自动切换为缩小+变暗样式
## [br]• 点击或按键触发技能释放
class_name SpellButton
extends TextureButton

## 绑定的技能实例
var ability: Ability = null

## 技能图标显示节点
@export var icon: TextureRect

## 冷却进度条
@export var progress_bar: TextureProgressBar

## 冷却时间文本标签
@export var cooldownlabel: Label

## 快捷键绑定标签
@export var keybind_label: Label

## 被动技能标签
@export var passive_label: Label

## 被动技能图标变暗程度
const PASSIVE_MODULATE: Color = Color(0.6, 0.6, 0.6, 1.0)

## 主动技能默认尺寸
const ACTIVE_SIZE: Vector2 = Vector2(128, 128)

## 被动技能缩小尺寸
const PASSIVE_SIZE: Vector2 = Vector2(80, 80)


# 在 GDScript 中，普通变量赋值只是简单的数值替换
# 但通过set(参数名):定义 setter 后，每次给该变量赋值时，都会先执行 setter 里的代码，再完成赋值

# 定义内部变量存储实际值（加下划线区分）
var _binded_key: String = ""
# 对外暴露的变量，绑定自定义setter
var binded_key: String:
	# 获取值时返回内部变量（可选的getter）用来当外部调用binded_key，可以获得_binded_key里的实际值
	get:
		return _binded_key
	# 设置值时执行自定义逻辑
	set(key):
		# 先把新值存到内部变量，避免递归
		_binded_key = key
		# 同步创建/更新快捷键
		var new_shortcut = Shortcut.new()
		var input_key = InputEventKey.new()
		# 注意：unicode_at(0)仅适用于单字符（如"a"），多字符需额外处理
		if key != "":
			input_key.keycode = key.unicode_at(0)
			new_shortcut.events = [input_key]
			self.shortcut = new_shortcut
		
		cooldownlabel.text = ""
		keybind_label.text = key

func _process(_delta: float):
	if ability == null:
		return
	
	# 被动技能不处理冷却显示
	if ability.stats and ability.stats.is_passive:
		return
	
	disabled = ability.current_cooldown > 0.0
	progress_bar.value = ability.current_cooldown
	# 3.1f中，f是浮点数类型标识，.1表示保留 1 位小数，3表示字符串最小宽度为 3（不足补空格），让字符串大小保持一致；

	if disabled:
		cooldownlabel.text = "%3.1f" % ability.current_cooldown
	else:
		cooldownlabel.text = ""

## 绑定技能到按钮
## [br][br]
## @param _ability 要绑定的技能实例
func set_ability(_ability: Ability) -> void:
	# print("绑定技能：%s" % _ability.name)

	# 自带的禁用技能按钮功能，disabled=false表示启用按钮
	disabled = false
	ability = _ability
	
	# 数据驱动：强制从 stats 获取图标和冷却上限
	var cd = 1.0
	var tex = _ability.icon_texture
	var is_passive = false
	
	if _ability.stats:
		cd = _ability.stats.cooldown
		is_passive = _ability.stats.is_passive
		if _ability.stats.icon:
			tex = _ability.stats.icon
	else:
		push_error("Ability %s is missing its stats resource!" % _ability.name)
			
	icon.texture = tex
	progress_bar.max_value = cd
	cooldownlabel.text = ""
	
	# 被动技能特殊表现
	if is_passive:
		_setup_passive_display()
	else:
		_setup_active_display()


## 设置被动技能的显示样式
func _setup_passive_display() -> void:
	icon.modulate = PASSIVE_MODULATE  # 图标变暗
	if passive_label:
		passive_label.visible = true
		passive_label.text = "被动"
	# 被动技能隐藏冷却条
	progress_bar.visible = false
	# 被动技能缩小显示
	custom_minimum_size = PASSIVE_SIZE
	size = PASSIVE_SIZE
	# 隐藏键位标签（被动不需要按键触发）
	if keybind_label:
		keybind_label.visible = false


## 设置主动技能的显示样式
func _setup_active_display() -> void:
	icon.modulate = Color.WHITE
	if passive_label:
		passive_label.visible = false
	progress_bar.visible = true
	# 主动技能正常尺寸
	custom_minimum_size = ACTIVE_SIZE
	size = ACTIVE_SIZE
	if keybind_label:
		keybind_label.visible = true

func _on_pressed() -> void:
	# print("点击了技能按钮")
	if ability == null: 
		# print("技能没有绑定") 
		return
	
	# 被动技能不可点击释放
	if ability.stats and ability.stats.is_passive:
		return
	
	if disabled:
		# print("技能冷却中，无法释放")
		return

	disabled = true
	
	EventBus.play_cast_ability.emit(ability)
