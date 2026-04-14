## Runtime session state for a single PlayScene match.
##
## Keeps mutable per-match state in one place so orchestration scripts do not
## keep adding ad-hoc fields on the scene root.
class_name PlaySceneSessionState
extends RefCounted

var current_character: Node = null
var hero_select_ui: Control = null
var level_ended: bool = false
var world_items: PlaySceneWorldItems = null
var level_progression: LevelProgressionRuntime = null
var death_sequence_running: bool = false
var death_sequence_token: int = 0
var pending_fail_character: Entity = null
