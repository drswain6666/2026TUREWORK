## 弹药信息行：位于 BuffBar 下方，仅「当前匣内」「当前备弹」为 0 时对应数字标红。
class_name AmmoHudRow
extends Control

const _AmmoReloadScr = preload("res://src/framework/components/ammo_reload_component.gd")
const _NORMAL_HEX: String = "#d9d9d9"
const _ALERT_HEX: String = "#ff5555"

@export var ammo_rich_text: RichTextLabel

var _character: Entity = null
var _ammo: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if ammo_rich_text:
		ammo_rich_text.bbcode_enabled = true
		ammo_rich_text.fit_content = true
		ammo_rich_text.scroll_active = false
	if not CombatEventBus.character_ready.is_connected(_on_character_ready):
		CombatEventBus.character_ready.connect(_on_character_ready)
	var character := get_tree().get_first_node_in_group("character") as Entity
	if character:
		_on_character_ready(character)


func _exit_tree() -> void:
	if CombatEventBus.character_ready.is_connected(_on_character_ready):
		CombatEventBus.character_ready.disconnect(_on_character_ready)
	_disconnect_ammo()


func _on_character_ready(character: Node) -> void:
	if not (character is Entity):
		return
	if _character == character:
		return
	_disconnect_ammo()
	_character = character as Entity
	_ammo = _character.get_component(_AmmoReloadScr)
	if _ammo and not _ammo.ammo_counts_changed.is_connected(_on_ammo_counts_changed):
		_ammo.ammo_counts_changed.connect(_on_ammo_counts_changed)
	_refresh_display()


func _disconnect_ammo() -> void:
	if _ammo and _ammo.ammo_counts_changed.is_connected(_on_ammo_counts_changed):
		_ammo.ammo_counts_changed.disconnect(_on_ammo_counts_changed)
	_ammo = null
	_character = null
	if ammo_rich_text:
		ammo_rich_text.clear()


func _on_ammo_counts_changed(
	current_magazine: int,
	magazine_max: int,
	current_reserve: int,
	reserve_max: int
) -> void:
	_apply_bbcode(current_magazine, magazine_max, current_reserve, reserve_max)


func _refresh_display() -> void:
	if _ammo == null or not is_instance_valid(_ammo):
		if ammo_rich_text:
			ammo_rich_text.clear()
		visible = false
		return
	visible = true
	_apply_bbcode(
		int(_ammo.get_current_magazine()),
		int(_ammo.get_magazine_max()),
		int(_ammo.get_current_reserve()),
		int(_ammo.get_reserve_max())
	)


func _num_col(cur: int) -> String:
	return _ALERT_HEX if cur <= 0 else _NORMAL_HEX


func _apply_bbcode(cur_mag: int, max_mag: int, cur_res: int, max_res: int) -> void:
	if ammo_rich_text == null:
		return
	var cm: String = _num_col(cur_mag)
	var cr: String = _num_col(cur_res)
	ammo_rich_text.text = (
		"匣内: [color=%s]%d[/color] / %d | 备弹: [color=%s]%d[/color] / %d"
		% [cm, cur_mag, max_mag, cr, cur_res, max_res]
	)
