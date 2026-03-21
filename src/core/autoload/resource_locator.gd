## 全局资源定位器 (Resource Locator)
##
## 用于获取场景中的重要节点与全局配置。
## [br]通过 [GameManifest] 读取 play_scene、home_scene 等配置，并提供场景切换与 PlayScene 引用。
## [br][br]
## [b]使用示例：[/b]
## [codeblock]
## ResourceLocator.get_play_scene()  # 获取当前 PlayScene 节点
## ResourceLocator.go_to_play_scene()  # 切换到对局场景
## ResourceLocator.go_to_home_scene()  # 切换到主菜单
## [/codeblock]
## [br][b]注意：[/b]本脚本为 autoload 单例，不要在此声明 class_name，否则会与全局 ResourceLocator 冲突报错。
## [br][b]PlayScene 解析：[/b]优先 [member SceneTree.current_scene]（[method SceneTree.change_scene_to_packed] 后的根节点），其次组 [code]play_scene_root[/code]，最后兼容根视口下名为 [code]PlayScene[/code] 的子节点（旧测试场景）。
extends Node

const MANIFEST_PATH: String = "res://resources/system/game_manifest.tres"
const PLAY_SCENE_GROUP: StringName = &"play_scene_root"

var _play_scene: PlayScene = null
var manifest: GameManifest

func _ready() -> void:
	if FileAccess.file_exists(MANIFEST_PATH):
		manifest = load(MANIFEST_PATH)
	_play_scene = _resolve_play_scene()


## 获取当前对局场景根节点；未处于对局或节点已释放时返回 null。
func get_play_scene() -> PlayScene:
	if _play_scene != null and is_instance_valid(_play_scene):
		return _play_scene
	_play_scene = _resolve_play_scene()
	return _play_scene


func _resolve_play_scene() -> PlayScene:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var current: Node = tree.current_scene
	if current is PlayScene:
		return current as PlayScene
	var from_group: Node = tree.get_first_node_in_group(PLAY_SCENE_GROUP)
	if from_group is PlayScene:
		return from_group as PlayScene
	var legacy: Node = tree.get_root().get_node_or_null("PlayScene")
	if legacy is PlayScene:
		return legacy as PlayScene
	return null


## 切换到对局场景（使用 GameManifest.play_scene）
func go_to_play_scene() -> void:
	if manifest and manifest.play_scene:
		_play_scene = null
		get_tree().change_scene_to_packed(manifest.play_scene)
	else:
		push_error("Manifest or PlayScene missed!")

## 切换到主菜单场景（使用 GameManifest.home_scene）
func go_to_home_scene() -> void:
	if manifest and manifest.home_scene:
		_play_scene = null
		get_tree().change_scene_to_packed(manifest.home_scene)
	else:
		push_error("Manifest or HomeScene missed!")
