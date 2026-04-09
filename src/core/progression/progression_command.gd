class_name ProgressionCommand
extends RefCounted

enum Type {
	NONE = 0,
	UPGRADE_SKILL = 1,
	OPEN_ATTRIBUTE_SELECT = 2,
	APPLY_ATTRIBUTE_OPTION = 3,
}

var type: int = Type.NONE
var skill_id: StringName = &""
var option: Variant = null


static func upgrade_skill(skill_id_in: StringName):
	var command = new()
	command.type = Type.UPGRADE_SKILL
	command.skill_id = skill_id_in
	return command


static func open_attribute_select():
	var command = new()
	command.type = Type.OPEN_ATTRIBUTE_SELECT
	return command


static func apply_attribute_option(option_in: Variant):
	var command = new()
	command.type = Type.APPLY_ATTRIBUTE_OPTION
	command.option = option_in
	return command
