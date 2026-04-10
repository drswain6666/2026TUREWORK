class_name ProgressionCommand
extends RefCounted

enum Type {
	NONE = 0,
	UPGRADE_SKILL = 1,
	OPEN_ATTRIBUTE_SELECT = 2,
	APPLY_ATTRIBUTE_OPTION = 3,
	GRANT_EXPERIENCE = 4,
}

var type: int = Type.NONE
var skill_id: StringName = &""
var option: Variant = null
var exp_amount: int = 0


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


static func grant_experience(exp_amount_in: int):
	var command = new()
	command.type = Type.GRANT_EXPERIENCE
	command.exp_amount = exp_amount_in
	return command
