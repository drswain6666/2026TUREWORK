## 技能按钮 (Spell Button)
##
## HUD 上的技能图标按钮，显示技能图标、冷却时间和快捷键。
## [br][br]
## [b]功能：[/b]
## [br]• 显示技能图标和冷却进度
## [br]• 支持键盘快捷键绑定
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

var _cooldown_update_interval: float = 0.1
var _cooldown_update_timer: float = 0.0
var _last_disabled: bool = false
var _last_progress: float = -1.0
var _last_label_text: String = ""
var _last_modulate: Color = Color.WHITE


func _ready() -> void:
	set_process(false)


func _process(_delta: float):
	if ability == null:
		return

	# 被动技能不处理冷却显示
	if ability.stats and ability.stats.is_passive:
		set_process(false)
		return

	# 检查冷却和施放状态
	var is_on_cooldown = ability.current_cooldown > 0.0
	var is_casting = ability.is_casting

	var should_disable: bool = is_on_cooldown or is_casting
	if disabled != should_disable:
		disabled = should_disable
	# 3.1f中，f是浮点数类型标识，.1表示保留 1 位小数，3表示字符串最小宽度为 3（不足补空格），让字符串大小保持一致；
	_cooldown_update_timer -= _delta
	var should_update_cooldown: bool = _cooldown_update_timer <= 0.0 or _last_disabled != disabled
	if should_update_cooldown:
		_cooldown_update_timer = _cooldown_update_interval
		var next_progress: float = ability.current_cooldown
		if not is_equal_approx(_last_progress, next_progress):
			_last_progress = next_progress
			progress_bar.value = next_progress

		var next_text: String = ""
		if disabled:
			if is_casting:
				next_text = "施放中"
			else:
				next_text = "%3.1f" % ability.current_cooldown
		if _last_label_text != next_text:
			_last_label_text = next_text
			cooldownlabel.text = next_text
	_last_disabled = disabled

	# 根据施放状态修改按钮颜色
	var next_modulate: Color = Color.WHITE
	if is_casting:
		# 施放中：使用黄色/橙色调（表示正在使用）
		next_modulate = Color(1.2, 1.0, 0.8, 1.0)  # 偏黄橙色
	elif is_on_cooldown:
		# 冷却中：使用灰色调（表示不可用）
		next_modulate = Color(0.5, 0.5, 0.5, 1.0)  # 灰色
	if _last_modulate != next_modulate:
		_last_modulate = next_modulate
		modulate = next_modulate

## 绑定技能到按钮
## [br][br]
## @param _ability 要绑定的技能实例
func set_ability(_ability: Ability) -> void:
	# print("绑定技能：%s" % _ability.name)

	# 自带的禁用技能按钮功能，disabled=false表示启用按钮
	disabled = false
	ability = _ability

	# 数据驱动：从 stats 获取图标和冷却上限
	var cd = 1.0
	var tex: Texture2D = null
	var is_passive = false

	if _ability.stats:
		cd = _ability.stats.cooldown
		is_passive = _ability.stats.is_passive
		tex = _ability.stats.icon
	else:
		push_error("Ability %s is missing its stats resource!" % _ability.name)

	if not tex:
		push_warning("Ability %s has no icon configured in stats!" % _ability.name)

	icon.texture = tex
	progress_bar.max_value = cd
	cooldownlabel.text = ""
	_cooldown_update_timer = randf_range(0.0, _cooldown_update_interval)

	# 被动技能显示"被动"标签，隐藏快捷键
	if passive_label:
		passive_label.visible = is_passive
	if is_passive and keybind_label:
		keybind_label.visible = false
	set_process(not is_passive)

func _on_pressed() -> void:
	if ability == null:
		return

	# 被动技能不可点击释放
	if ability.stats and ability.stats.is_passive:
		return

	if disabled:
		return

	disabled = true

	EventBus.play_cast_ability.emit(ability)
