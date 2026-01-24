class_name AbilityManifest
extends Node2D

var context: AbilityContext

func activate(p_context: AbilityContext):
	self.context = p_context
	_activate(p_context)

func _activate(_context: AbilityContext):
	pass
