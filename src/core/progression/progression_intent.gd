class_name ProgressionIntent
extends RefCounted

enum Kind {
	NONE = 0,
	UPGRADE_SKILL = 1,
	OPEN_ATTRIBUTE_SELECT = 2,
	APPLY_ATTRIBUTE_OPTION = 3,
	GRANT_EXPERIENCE = 4,
}

var actor_id: int = 0
var kind: int = Kind.NONE
var skill_id: StringName = &""
var option: Variant = null
var exp_amount: int = 0


static func upgrade_skill(actor_id_in: int, skill_id_in: StringName):
	var intent = new()
	intent.actor_id = actor_id_in
	intent.kind = Kind.UPGRADE_SKILL
	intent.skill_id = skill_id_in
	return intent


static func open_attribute_select(actor_id_in: int):
	var intent = new()
	intent.actor_id = actor_id_in
	intent.kind = Kind.OPEN_ATTRIBUTE_SELECT
	return intent


static func apply_attribute_option(actor_id_in: int, option_in: Variant):
	var intent = new()
	intent.actor_id = actor_id_in
	intent.kind = Kind.APPLY_ATTRIBUTE_OPTION
	intent.option = option_in
	return intent


static func grant_experience(actor_id_in: int, exp_amount_in: int):
	var intent = new()
	intent.actor_id = actor_id_in
	intent.kind = Kind.GRANT_EXPERIENCE
	intent.exp_amount = exp_amount_in
	return intent
