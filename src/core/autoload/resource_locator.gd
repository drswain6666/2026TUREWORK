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
extends Node

const MANIFEST_PATH = "res://resources/system/game_manifest.tres"

var _play_scene: PlayScene = null
var manifest: GameManifest

func _ready() -> void:
	if FileAccess.file_exists(MANIFEST_PATH):
		manifest = load(MANIFEST_PATH)
	
	_play_scene = get_tree().get_root().get_node_or_null("PlayScene") as PlayScene

## 获取当前对局场景节点（若未加载则从根节点查找）
func get_play_scene() -> PlayScene:
	if _play_scene == null:
		_play_scene = get_tree().get_root().get_node_or_null("PlayScene") as PlayScene
	
	return _play_scene

## 切换到对局场景（使用 GameManifest.play_scene）
func go_to_play_scene() -> void:
	if manifest and manifest.play_scene:
		get_tree().change_scene_to_packed(manifest.play_scene)
	else:
		push_error("Manifest or PlayScene missed!")

## 切换到主菜单场景（使用 GameManifest.home_scene）
func go_to_home_scene() -> void:
	if manifest and manifest.home_scene:
		get_tree().change_scene_to_packed(manifest.home_scene)
	else:
		push_error("Manifest or HomeScene missed!")
