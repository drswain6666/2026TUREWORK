## Global game manifest resource.
##
## Stores scene and shared asset entry points used by GameFlow.
class_name GameManifest
extends Resource

@export_group("Core Scenes")

## Main gameplay scene.
@export var play_scene: PackedScene

## Main menu scene.
@export var home_scene: PackedScene

@export_group("UI Templates")

## Ability button scene template.
@export var ability_button: PackedScene

@export_group("Assets")

## Damage number font.
@export var damage_font: Font

